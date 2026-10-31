/*
 * Copyright (C) 2021-2026 Savoir-faire Linux Inc.
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include "globaltestenvironment.h"
#include "authority/storagehelper.h"
#include "utilsadapter.h"
#include "api/devicemodel.h"
#include "dbus/configurationmanager.h"

#include <QScopeGuard>

#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>

/*!
 * Test fixture for AccountAdapter testing
 */
class AccountFixture : public ::testing::Test
{
public:
    // Prepare unit test context. Called at
    // prior each unit test execution
    void SetUp() override {}

    // Close unit test context. Called
    // after each unit test ending
    void TearDown() override {}
};

/*!
 * WHEN  There is no account initially.
 * THEN  Account list should be empty.
 */
TEST_F(AccountFixture, InitialAccountListCheck)
{
    auto accountListSize = globalEnv.lrcInstance->accountModel().getAccountCount();

    ASSERT_EQ(accountListSize, 0);
}

/*!
 * WHEN  Account data is requested for an unknown account id.
 * THEN  The account model reports that the account is unavailable.
 */
TEST_F(AccountFixture, UnknownAccountIsNotAvailable)
{
    EXPECT_FALSE(globalEnv.lrcInstance->accountModel().hasAccount("missing-account-id"));
}

/*!
 * WHEN  Bot owner is requested for an unknown account id.
 * THEN  The helper returns an empty owner without throwing.
 */
TEST_F(AccountFixture, UnknownAccountHasNoBotOwner)
{
    UtilsAdapter utilsAdapter(globalEnv.settingsManager.data(),
                              globalEnv.systemTray.data(),
                              globalEnv.lrcInstance.data());

    EXPECT_TRUE(utilsAdapter.getBotOwner("missing-account-id").isEmpty());
}

TEST_F(AccountFixture, AccountAvatarSkipsEmptyPhotoEntries)
{
    using namespace lrc::authority;

    ASSERT_TRUE(QDir().mkpath(storage::getPath()));
    QTemporaryDir profileDir(storage::getPath() + "avatar-test-XXXXXX");
    ASSERT_TRUE(profileDir.isValid());
    const auto accountId = QFileInfo(profileDir.path()).fileName();
    const QByteArray photo
        = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR42mNgAAAAAgAB9HFkPgAAAABJRU5ErkJggg==";
    const QList<QByteArray> photoKeys {"PHOTO", "PHOTO;ENCODING=BASE64;TYPE=PNG"};
    auto populatedKeys = photoKeys;
    populatedKeys.append(QByteArray {});

    for (const auto& lineEnding : {QByteArray("\n"), QByteArray("\r\n")}) {
        // Both value placements must work regardless of QHash iteration order.
        for (const auto& populatedKey : populatedKeys) {
            SCOPED_TRACE(populatedKey.constData());
            QByteArray vcard = "BEGIN:VCARD" + lineEnding + "VERSION:2.1" + lineEnding;
            for (const auto& key : photoKeys) {
                vcard += key + ':';
                if (key == populatedKey)
                    vcard += photo;
                vcard += lineEnding;
            }
            vcard += "END:VCARD" + lineEnding;

            QFile file(profileDir.path() + "/profile.vcf");
            ASSERT_TRUE(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
            ASSERT_EQ(file.write(vcard), vcard.size());
            file.close();

            const auto expected = populatedKey.isEmpty() ? QByteArray {} : photo;
            EXPECT_EQ(storage::getAccountAvatar(accountId).toLatin1(), expected);
        }
    }
}

/*!
 * WHEN  QML-reachable helpers target an account that is not loaded.
 * THEN  They degrade to no-ops/invalid results instead of throwing.
 */
TEST_F(AccountFixture, UnknownAccountHelpersDoNotThrow)
{
    auto* lrc = globalEnv.lrcInstance.data();
    const QString missing = "missing-account-id";

    EXPECT_NO_THROW(lrc->accountModel().setAccountEnabled(missing, false));
    EXPECT_TRUE(lrc->getConversationFromConvUid("conv", missing).uid.isEmpty());
    EXPECT_TRUE(lrc->getConversationFromPeerUri("peer", missing).uid.isEmpty());
    EXPECT_TRUE(lrc->getConversationFromCallId("call", missing).uid.isEmpty());
}

TEST_F(AccountFixture, DeviceChangesReloadDaemonDetails)
{
    auto& accountModel = globalEnv.lrcInstance->accountModel();
    QSignalSpy accountAddedSpy(&accountModel, &AccountModel::accountAdded);
    const auto accountId = accountModel.createNewAccount(lrc::api::profile::Type::JAMI, {{"alias", "Device sync test"}});
    const auto cleanup = qScopeGuard([&] {
        accountModel.removeAccount(accountId);
        EXPECT_TRUE(QTest::qWaitFor([&] { return !accountModel.hasAccount(accountId); }));
    });
    ASSERT_TRUE(accountAddedSpy.count() > 0 || accountAddedSpy.wait(15000));

    auto& configuration = ConfigurationManager::instance();
    ASSERT_TRUE(QTest::qWaitFor([&] { return !configuration.getDeviceList(accountId).isEmpty(); }));
    const auto details = configuration.getDeviceList(accountId).constFirst();
    const auto deviceId = details.value("id");
    auto& devices = *accountModel.getAccountInfo(accountId).deviceModel;

    Q_EMIT configuration.knownDevicesChanged(accountId, {{deviceId, "Stale notification label"}});
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);

    const auto device = devices.getDevice(deviceId);
    EXPECT_EQ(device.id, deviceId);
    EXPECT_EQ(device.name, details.value("label"));
    EXPECT_TRUE(device.isCurrent);
    EXPECT_EQ(device.lastSync, details.value("lastSync").toLongLong());
}

/*!
 * WHEN  The current account id is empty or stale.
 * THEN  Updating the current account display name should be ignored.
 */
TEST_F(AccountFixture, SetCurrentDisplayNameWithoutCurrentAccountDoesNotThrow)
{
    ASSERT_EQ(globalEnv.lrcInstance->accountModel().getAccountCount(), 0);

    globalEnv.lrcInstance->set_currentAccountId("");
    EXPECT_NO_THROW(globalEnv.lrcInstance->setCurrAccDisplayName("Alice"));

    globalEnv.lrcInstance->set_currentAccountId("stale-account-id");
    EXPECT_NO_THROW(globalEnv.lrcInstance->setCurrAccDisplayName("Alice"));
}

/*!
 * WHEN  An SIP account is created.
 * THEN  The size of the account list should be one.
 */
TEST_F(AccountFixture, CreateSIPAccountTest)
{
    // AccountAdded signal spy
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);

    // Create SIP Acc
    globalEnv.accountAdapter->createSIPAccount(QVariantMap());

    accountAddedSpy.wait();
    EXPECT_EQ(accountAddedSpy.count(), 1);

    QList<QVariant> accountAddedArguments = accountAddedSpy.takeFirst();
    EXPECT_TRUE(accountAddedArguments.at(0).typeId() == qMetaTypeId<QString>());

    // Select the created account
    globalEnv.lrcInstance->set_currentAccountId(accountAddedArguments.at(0).toString());

    auto accountListSize = globalEnv.lrcInstance->accountModel().getAccountCount();
    ASSERT_EQ(accountListSize, 1);

    // Make sure the account setup is done
    QSignalSpy accountStatusChangedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountStatusChanged);

    accountStatusChangedSpy.wait();
    EXPECT_GE(accountStatusChangedSpy.count(), 1);

    // Remove the account
    QSignalSpy accountRemovedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountRemoved);

    globalEnv.lrcInstance->accountModel().removeAccount(globalEnv.lrcInstance->get_currentAccountId());

    accountRemovedSpy.wait();
    EXPECT_EQ(accountRemovedSpy.count(), 1);

    accountListSize = globalEnv.lrcInstance->accountModel().getAccountCount();
    ASSERT_EQ(accountListSize, 0);
}
/*!
 * WHEN  A bot account is created from an existing account.
 * THEN  The current account should stay on the creator account.
 */
TEST_F(AccountFixture, CreateBotAccountKeepsCreatorAsCurrentAccount)
{
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);

    globalEnv.accountAdapter->createSIPAccount(QVariantMap());

    ASSERT_TRUE(accountAddedSpy.wait());
    ASSERT_EQ(accountAddedSpy.count(), 1);

    const auto creatorAccountId = accountAddedSpy.takeFirst().at(0).toString();
    globalEnv.lrcInstance->set_currentAccountId(creatorAccountId);

    QSignalSpy accountAdapterAddedSpy(globalEnv.accountAdapter.get(), &AccountAdapter::accountAdded);

    QVariantMap botSettings;
    botSettings["alias"] = "Bot account";
    botSettings["registeredName"] = "";
    botSettings["password"] = "";
    botSettings["archivePath"] = "";
    botSettings["avatar"] = "";
    botSettings["botOwner"] = "jami:" + creatorAccountId;

    globalEnv.accountAdapter->createJamiAccount(botSettings);

    ASSERT_TRUE(accountAdapterAddedSpy.wait());
    ASSERT_EQ(accountAdapterAddedSpy.count(), 1);

    const auto botAccountId = accountAdapterAddedSpy.takeFirst().at(0).toString();
    EXPECT_NE(botAccountId, creatorAccountId);
    EXPECT_EQ(globalEnv.lrcInstance->get_currentAccountId(), creatorAccountId);

    globalEnv.lrcInstance->accountModel().removeAccount(botAccountId);
    globalEnv.lrcInstance->accountModel().removeAccount(creatorAccountId);

    QTRY_COMPARE(globalEnv.lrcInstance->accountModel().getAccountCount(), 0);
}

/*!
 * WHEN  Current account is deleted through AccountAdapter.
 * THEN  All API tokens for that account are revoked.
 */
TEST_F(AccountFixture, DeleteCurrentAccountRevokesAllApiTokens)
{
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);

    globalEnv.accountAdapter->createSIPAccount(QVariantMap());

    accountAddedSpy.wait();
    ASSERT_EQ(accountAddedSpy.count(), 1);

    const auto accountId = accountAddedSpy.takeFirst().at(0).toString();
    globalEnv.lrcInstance->set_currentAccountId(accountId);

    auto firstToken = globalEnv.apiTokenManager->createToken(accountId, "token-a");
    auto secondToken = globalEnv.apiTokenManager->createToken(accountId, "token-b");

    ASSERT_EQ(globalEnv.apiTokenManager->listTokens(accountId).size(), 2);
    ASSERT_NE(globalEnv.apiTokenManager->validateToken(firstToken.rawToken), nullptr);
    ASSERT_NE(globalEnv.apiTokenManager->validateToken(secondToken.rawToken), nullptr);

    QSignalSpy accountRemovedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountRemoved);

    globalEnv.accountAdapter->deleteCurrentAccount();

    accountRemovedSpy.wait();
    ASSERT_EQ(accountRemovedSpy.count(), 1);

    EXPECT_EQ(globalEnv.apiTokenManager->listTokens(accountId).size(), 0);
    EXPECT_EQ(globalEnv.apiTokenManager->validateToken(firstToken.rawToken), nullptr);
    EXPECT_EQ(globalEnv.apiTokenManager->validateToken(secondToken.rawToken), nullptr);
}

/*!
 * WHEN  The AccountAdapter that called deleteCurrentAccount() is destroyed before the
 *       asynchronous accountRemoved signal fires (e.g. a QML engine/singleton torn down
 *       mid-teardown, as happens between QML test files).
 * THEN  The pending one-shot callback must not run against the destroyed adapter. It
 *       previously captured a raw `this` with no lifetime-bound context, so the callback
 *       fired against freed memory and crashed reading apiTokenManager_.
 */
TEST_F(AccountFixture, DeleteCurrentAccountSurvivesAdapterDestroyedBeforeSignal)
{
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);

    globalEnv.accountAdapter->createSIPAccount(QVariantMap());

    accountAddedSpy.wait();
    ASSERT_EQ(accountAddedSpy.count(), 1);

    const auto accountId = accountAddedSpy.takeFirst().at(0).toString();
    globalEnv.lrcInstance->set_currentAccountId(accountId);

    QSignalSpy accountRemovedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountRemoved);

    {
        // Scoped adapter mirrors a QML-engine-owned singleton: it outlives the call that
        // triggers the async removal, but not the wait for the removal to complete.
        AccountAdapter scopedAdapter(globalEnv.settingsManager.get(),
                                     globalEnv.apiTokenManager.get(),
                                     globalEnv.systemTray.get(),
                                     globalEnv.lrcInstance.data());
        scopedAdapter.deleteCurrentAccount();
    }
    // scopedAdapter is now destroyed; the real accountRemoved signal has not fired yet.

    // This must not crash: the pending one-shot connection should have been severed
    // when scopedAdapter was destroyed, instead of firing against freed memory.
    ASSERT_TRUE(accountRemovedSpy.wait());
    EXPECT_EQ(accountRemovedSpy.count(), 1);
}
