/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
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
#include "currentconversation.h"

#include "api/swarmpermissions.h"
#include "dbus/configurationmanager.h"

#include <QSignalSpy>

#include <gtest/gtest.h>

TEST(CurrentConversationMembers, PreservesBannedMemberRowsInOrder)
{
    using lrc::api::member::Role;
    CurrentConversationMembers members;

    members.setMembers({{"admin", Role::ADMIN},
                        {"banned", Role::BANNED},
                        {"invited", Role::INVITED},
                        {"left", Role::LEFT},
                        {"member", Role::MEMBER}});

    EXPECT_EQ(members.rowCount(), 5);
    EXPECT_EQ(members.index(1, 0).data(Members::MemberUri).toString(), "banned");
    EXPECT_EQ(members.index(1, 0).data(Members::MemberRole).value<Role>(), Role::BANNED);
}

TEST(CurrentConversation, OnlyShowsBannedMembersToAdmins)
{
    using lrc::api::member::Role;
    auto* instance = globalEnv.lrcInstance.data();
    auto& accountModel = instance->accountModel();
    const auto accountId = accountModel.createNewAccount(lrc::api::profile::Type::JAMI, {}, "Member visibility test");
    const auto cleanup = qScopeGuard([&] {
        accountModel.removeAccount(accountId);
        EXPECT_TRUE(QTest::qWaitFor([&] { return !accountModel.hasAccount(accountId); }));
    });
    ASSERT_TRUE(QTest::qWaitFor([&] {
        return accountModel.hasAccount(accountId) && !accountModel.getAccountInfo(accountId).profileInfo.uri.isEmpty();
    }));
    instance->set_currentAccountId(accountId);

    const auto& account = accountModel.getAccountInfo(accountId);
    auto& model = *account.conversationModel;
    QString convId;
    ASSERT_TRUE(QTest::qWaitFor([&] {
        convId = ConfigurationManager::instance().startConversation(accountId);
        return !convId.isEmpty();
    }));
    ASSERT_TRUE(QTest::qWaitFor([&] { return model.getConversationForUid(convId).has_value(); }));
    auto& conversation = model.getConversationForUid(convId)->get();
    conversation.participants = {{account.profileInfo.uri, Role::ADMIN},
                                 {"banned", Role::BANNED},
                                 {"other-admin", Role::ADMIN},
                                 {"invited", Role::INVITED}};

    CurrentConversation currentConversation(instance);
    auto* members = currentConversation.property("members").value<CurrentConversationMembers*>();
    ASSERT_NE(members, nullptr);
    instance->set_selectedConvUid(convId);
    ASSERT_EQ(members->rowCount(), 4);
    EXPECT_EQ(members->index(1, 0).data(Members::MemberRole).value<Role>(), Role::BANNED);

    conversation.participants[0].role = Role::MEMBER;
    Q_EMIT model.conversationUpdated(convId);
    EXPECT_EQ(members->rowCount(), 3);
    EXPECT_EQ(members->index(1, 0).data(Members::MemberUri).toString(), "other-admin");
    EXPECT_EQ(members->index(2, 0).data(Members::MemberUri).toString(), "invited");

    conversation.participants.removeFirst();
    Q_EMIT model.conversationUpdated(convId);
    EXPECT_EQ(members->rowCount(), 2);
}

TEST(CurrentConversation, DeselectsConversationBeforeAccountRemoval)
{
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);
    globalEnv.accountAdapter->createSIPAccount(QVariantMap());
    ASSERT_TRUE(accountAddedSpy.wait());

    const auto accountId = accountAddedSpy.takeFirst().at(0).toString();
    globalEnv.lrcInstance->set_currentAccountId(accountId);
    globalEnv.lrcInstance->set_selectedConvUid("conversation-id");

    QSignalSpy accountRemovedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountRemoved);
    globalEnv.lrcInstance->accountModel().removeAccount(accountId);
    ASSERT_TRUE(accountRemovedSpy.wait());
    EXPECT_TRUE(globalEnv.lrcInstance->get_selectedConvUid().isEmpty());
}

TEST(CurrentConversation, DeniesPermissionsWhenConversationInfoIsMissing)
{
    QSignalSpy accountAddedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountAdded);
    globalEnv.accountAdapter->createSIPAccount(QVariantMap());
    ASSERT_TRUE(accountAddedSpy.wait());

    const auto accountId = accountAddedSpy.takeFirst().at(0).toString();
    globalEnv.lrcInstance->set_currentAccountId(accountId);
    globalEnv.lrcInstance->set_selectedConvUid("missing-conversation-id");

    auto* conversationModel = globalEnv.lrcInstance->getCurrentConversationModel();
    ASSERT_NE(conversationModel, nullptr);
    EXPECT_FALSE(
        conversationModel->isActionPermitted("missing-conversation-id", lrc::api::permissions::Permission::Text));
    EXPECT_FALSE(conversationModel->isActionPermitted("missing-conversation-id",
                                                      lrc::api::permissions::Permission::CreateDocument));
    EXPECT_FALSE(conversationModel->isProfileUpdatePermitted("missing-conversation-id"));

    {
        CurrentConversation currentConversation(globalEnv.lrcInstance.data());
        const auto canCreateDocument = currentConversation.property("canCreateDocument");
        ASSERT_TRUE(canCreateDocument.isValid());
        EXPECT_FALSE(canCreateDocument.toBool());
        EXPECT_FALSE(currentConversation.property("canSendText").toBool());
        EXPECT_FALSE(currentConversation.property("canSendFile").toBool());
        EXPECT_FALSE(currentConversation.property("canReplyText").toBool());
        EXPECT_FALSE(currentConversation.property("canReplyFile").toBool());
        EXPECT_FALSE(currentConversation.property("canReact").toBool());
        const auto canEdit = currentConversation.property("canEdit");
        ASSERT_TRUE(canEdit.isValid());
        EXPECT_FALSE(canEdit.toBool());
        const auto canDelete = currentConversation.property("canDelete");
        ASSERT_TRUE(canDelete.isValid());
        EXPECT_FALSE(canDelete.toBool());
        EXPECT_FALSE(currentConversation.property("canCall").toBool());
        EXPECT_FALSE(currentConversation.property("canAddMember").toBool());
        EXPECT_FALSE(currentConversation.property("canChangeConversationProfile").toBool());
        EXPECT_FALSE(currentConversation.property("canBanUnbanMember").toBool());
    }

    QSignalSpy accountRemovedSpy(&globalEnv.lrcInstance->accountModel(), &AccountModel::accountRemoved);
    globalEnv.lrcInstance->accountModel().removeAccount(accountId);
    ASSERT_TRUE(accountRemovedSpy.wait());
}
