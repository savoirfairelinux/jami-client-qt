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
 * along with this program; if not, see <https://www.gnu.org/licenses/>.
 */

#include "conversationlistproxymodel.h"
#include "conversationsadapter.h"
#include "dbus/configurationmanager.h"
#include "globaltestenvironment.h"

#include <QScopeGuard>

#include <gtest/gtest.h>

namespace {
using Mode = lrc::api::conversation::Mode;
using Role = ConversationList::Role;

struct Row
{
    QString uid;
    Mode mode;
    bool request = false;
    int timestamp = 100;
    bool banned = false;
    ConversationList::FeedSection feedSection = ConversationList::JoinedFeeds;
};

class ConversationRows : public QAbstractListModel
{
public:
    QList<Row> rows {
        {"dialog", Mode::ONE_TO_ONE, false, 600},
        {"legacy", Mode::NON_SWARM, false, 500},
        {"group", Mode::INVITES_ONLY, false, 400},
        {"feed", Mode::FEED, false, 300},
        {"dialog-invite", Mode::ONE_TO_ONE, true, 200},
        {"group-invite", Mode::INVITES_ONLY, true, 100},
        {"feed-invite", Mode::FEED, true, 50, false, ConversationList::AvailableFeeds},
    };

    int rowCount(const QModelIndex& parent = {}) const override
    {
        return parent.isValid() ? 0 : rows.size();
    }

    QVariant data(const QModelIndex& index, int role) const override
    {
        if (!index.isValid() || index.row() >= rows.size())
            return {};
        const auto& row = rows[index.row()];
        switch (role) {
        case Role::UID:
        case Role::Title:
            return row.uid;
        case Role::Uris:
            return QStringList {row.uid};
        case Role::Mode:
            return static_cast<int>(row.mode);
        case Role::IsRequest:
            return row.request;
        case Role::FeedSectionRole:
            return row.feedSection;
        case Role::LastInteractionTimeStamp:
            return row.timestamp;
        case Role::IsBanned:
            return row.banned;
        default:
            return {};
        }
    }

    void changed(int row)
    {
        Q_EMIT dataChanged(index(row), index(row));
    }
};

QStringList
ids(const ConversationListProxyModel& proxy)
{
    QStringList result;
    for (int row = 0; row < proxy.rowCount(); ++row)
        result.append(proxy.index(row, 0).data(Role::UID).toString());
    return result;
}

// Generous, as CI machines can be loaded; waits end as soon as they succeed.
constexpr int networkTimeout = 60000;

// An announced account and a peer that can send it a request, then go offline.
struct PeerAccounts
{
    lrc::api::AccountModel& accountModel = globalEnv.lrcInstance->accountModel();
    ConfigurationManagerInterface& configuration = ConfigurationManager::instance();
    QString accountId;
    QString peerId;
    QString self;
    QString peer;

    ~PeerAccounts()
    {
        accountModel.removeAccount(accountId);
        accountModel.removeAccount(peerId);
        EXPECT_TRUE(
            QTest::qWaitFor([&] { return !accountModel.hasAccount(accountId) && !accountModel.hasAccount(peerId); }));
    }

    void create()
    {
        accountId = accountModel.createNewAccount(lrc::api::profile::Type::JAMI, {{"alias", "Swarm test"}});
        peerId = accountModel.createNewAccount(lrc::api::profile::Type::JAMI, {{"alias", "Swarm peer"}});
        ASSERT_TRUE(QTest::qWaitFor(
            [&] {
                return accountModel.hasAccount(accountId) && accountModel.hasAccount(peerId)
                       && configuration.getVolatileAccountDetails(accountId).value("Account.deviceAnnounced") == "true"
                       && configuration.getVolatileAccountDetails(peerId).value("Account.deviceAnnounced") == "true";
            },
            networkTimeout));
        self = accountModel.getAccountInfo(accountId).profileInfo.uri;
        peer = accountModel.getAccountInfo(peerId).profileInfo.uri;
    }

    QString receiveRequest()
    {
        configuration.sendTrustRequest(peerId, self, {});
        EXPECT_TRUE(
            QTest::qWaitFor([&] { return !configuration.getTrustRequests(accountId).isEmpty(); }, networkTimeout));
        const auto requests = configuration.getTrustRequests(accountId);
        return requests.isEmpty() ? QString() : requests.front().value("conversationId");
    }

    void takePeerOffline()
    {
        configuration.sendRegister(peerId, false);
        ASSERT_TRUE(QTest::qWaitFor(
            [&] {
                return configuration.getVolatileAccountDetails(peerId).value("Account.registrationStatus")
                       == "UNREGISTERED";
            },
            networkTimeout));
    }
};
} // namespace

namespace lrc::api {
TEST(ConversationModel, SortsParticipantlessConversations)
{
    auto& accountModel = globalEnv.lrcInstance->accountModel();
    const auto accountId = accountModel.createNewAccount(profile::Type::SIP, {});
    ASSERT_FALSE(accountId.isEmpty());
    const auto cleanup = qScopeGuard([&] {
        accountModel.removeAccount(accountId);
        EXPECT_TRUE(QTest::qWaitFor([&] { return !accountModel.hasAccount(accountId); }));
    });
    ASSERT_TRUE(QTest::qWaitFor([&] { return accountModel.hasAccount(accountId); }));
    const auto& account = accountModel.getAccountInfo(accountId);
    auto& model = *account.conversationModel;

    ConversationModel::ConversationQueue rows;
    auto& older = rows.emplace_back("older", &account);
    auto& first = rows.emplace_back("syncing-first", &account);
    auto& newer = rows.emplace_back("newer", &account);
    auto& second = rows.emplace_back("syncing-second", &account);
    for (auto& row : rows)
        row.mode = Mode::FEED;
    first.needsSyncing = second.needsSyncing = true;
    older.participants = newer.participants = {{"peer", member::Role::MEMBER}};
    interaction::Info message;
    message.type = interaction::Type::TEXT;
    message.timestamp = 100;
    ASSERT_TRUE(older.interactions->append("old-message", message));
    message.timestamp = 200;
    ASSERT_TRUE(newer.interactions->append("new-message", message));

    ASSERT_FALSE(model.sortConversation(first, first));
    ASSERT_FALSE(model.sortConversation(first, second));
    ASSERT_FALSE(model.sortConversation(second, first));

    ConversationModel::ConversationQueueProxy sorted;
    sorted.bindSortCallback(&model, &ConversationModel::sortConversation);
    sorted.reset(rows).sort();
    EXPECT_TRUE(sorted.at(0).needsSyncing);
    EXPECT_TRUE(sorted.at(1).needsSyncing);
    EXPECT_EQ(sorted.at(2).uid, newer.uid);
    EXPECT_EQ(sorted.at(3).uid, older.uid);
}
} // namespace lrc::api

TEST(ConversationModel, ConversationAddedPromotesInvitationBeforeRepositoryIsReady)
{
    auto* instance = globalEnv.lrcInstance.data();
    PeerAccounts accounts;
    ASSERT_NO_FATAL_FAILURE(accounts.create());
    auto& configuration = accounts.configuration;
    const auto& accountId = accounts.accountId;
    instance->set_currentAccountId(accountId);

    auto& model = *accounts.accountModel.getAccountInfo(accountId).conversationModel;
    ConversationListProxyModel proxy(&model);
    SelectableListProxyModel searchProxy(nullptr);
    ConversationsAdapter adapter(globalEnv.systemTray.data(), instance, &proxy, &searchProxy);
    const auto dialogId = accounts.receiveRequest();
    ASSERT_FALSE(dialogId.isEmpty());
    configuration.acceptConversationRequest(accountId, dialogId);
    ASSERT_TRUE(QTest::qWaitFor(
        [&] {
            return configuration.conversationInfos(accountId, dialogId).value("mode") == "0"
                   && !configuration.getConversationMembers(accountId, dialogId).isEmpty();
        },
        networkTimeout));
    const QString title = "Offline feed";
    const auto convId = configuration.startFeedConversation(accounts.peerId, {{"title", title}}, false);
    ASSERT_FALSE(convId.isEmpty());
    QSignalSpy requestSpy(&instance->behaviorController(), &BehaviorController::newTrustRequest);
    configuration.addConversationMemberWithOptions(accounts.peerId, convId, accounts.self, true);
    ASSERT_TRUE(QTest::qWaitFor([&] { return model.getConversationForUid(convId).has_value(); }, networkTimeout));
    ASSERT_TRUE(model.getConversationForUid(convId)->get().isRequest);
    ASSERT_EQ(requestSpy.count(), 1);
    EXPECT_EQ(requestSpy.front().at(1).toString(), convId);
    EXPECT_TRUE(requestSpy.front().at(3).toBool());
    ASSERT_FALSE(ids(proxy).contains(convId));
    instance->set_selectedConvUid(convId);
    ASSERT_NO_FATAL_FAILURE(accounts.takePeerOffline());

    QSignalSpy newConversationSpy(&model, &ConversationModel::newConversation);
    QSignalSpy addedSpy(&model, &ConversationModel::conversationAdded);
    model.acceptConversationRequest(convId);
    ASSERT_TRUE(QTest::qWaitFor([&] { return addedSpy.count() == 1; }));

    ASSERT_TRUE(model.getConversationForUid(convId));
    const auto& conversation = model.getConversationForUid(convId)->get();
    EXPECT_FALSE(conversation.isRequest);
    EXPECT_TRUE(conversation.needsSyncing);
    EXPECT_EQ(conversation.mode, Mode::FEED);
    EXPECT_EQ(conversation.infos.value("syncing"), "true");
    EXPECT_EQ(model.title(convId), title);
    EXPECT_EQ(model.peersForConversation(convId), VectorString {accounts.peer});
    EXPECT_TRUE(ids(proxy).contains(convId));
    EXPECT_FALSE(adapter.get_invitationsOnly());
    EXPECT_EQ(instance->get_selectedConvUid(), convId);
    EXPECT_EQ(newConversationSpy.count(), 0);

    // Replay the addition without a client-side invitation, using the same offline daemon entry.
    Q_EMIT configuration.conversationRemoved(accountId, convId);
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);
    ASSERT_FALSE(model.getConversationForUid(convId));
    Q_EMIT configuration.conversationAdded(accountId, convId);
    Q_EMIT configuration.conversationAdded(accountId, convId);
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);

    const auto listed = model.getConversationForUid(convId);
    ASSERT_TRUE(listed);
    EXPECT_EQ(listed->get().mode, Mode::FEED);
    EXPECT_TRUE(listed->get().needsSyncing);
    EXPECT_EQ(model.peersForConversation(convId), VectorString {accounts.peer});
    EXPECT_EQ(model.dataForItem(listed->get(), Role::FeedAuthor).toString(),
              accounts.accountModel.getAccountInfo(accountId).contactModel->bestNameForContact(accounts.peer));
    EXPECT_EQ(model.title(convId), title);
    EXPECT_TRUE(ids(proxy).contains(convId));
    EXPECT_EQ(newConversationSpy.count(), 1);
}

TEST(ConversationModel, ConversationAddedReplacesLegacyEntryWhileSyncing)
{
    PeerAccounts accounts;
    ASSERT_NO_FATAL_FAILURE(accounts.create());
    auto& configuration = accounts.configuration;
    const auto& accountId = accounts.accountId;
    const auto& account = accounts.accountModel.getAccountInfo(accountId);
    auto& model = *account.conversationModel;
    ConversationListProxyModel proxy(&model);
    const auto convId = accounts.receiveRequest();
    ASSERT_FALSE(convId.isEmpty());

    // Accept while the peer is offline so the conversation stays uncloned.
    ASSERT_NO_FATAL_FAILURE(accounts.takePeerOffline());
    configuration.acceptConversationRequest(accountId, convId);
    ASSERT_TRUE(QTest::qWaitFor([&] { return configuration.getConversations(accountId).contains(convId); }, 15000));
    ASSERT_EQ(configuration.conversationInfos(accountId, convId).value("syncing"), "true");

    // As on a linked device: a call from the peer left a non-swarm entry, then sync lists the swarm.
    Q_EMIT configuration.conversationRemoved(accountId, convId);
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);
    ASSERT_FALSE(model.getConversationForUid(convId));
    Q_EMIT account.contactModel->newCall(accounts.peer, "legacy-call", false, accounts.self);
    ASSERT_TRUE(model.getConversationForUid(accounts.peer));
    ASSERT_EQ(model.getConversationForUid(accounts.peer)->get().mode, Mode::NON_SWARM);

    Q_EMIT configuration.conversationAdded(accountId, convId);
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);

    ASSERT_TRUE(model.getConversationForUid(convId));
    EXPECT_TRUE(model.getConversationForUid(convId)->get().needsSyncing);
    EXPECT_FALSE(model.getConversationForUid(accounts.peer));
    proxy.setInvitationsOnly(false);
    EXPECT_EQ(ids(proxy), QStringList {convId});
    proxy.setInvitationsOnly(true);
    EXPECT_TRUE(ids(proxy).isEmpty());
}

TEST(ConversationModel, ConversationAddedIgnoresMissingSwarm)
{
    auto& accountModel = globalEnv.lrcInstance->accountModel();
    const auto accountId = accountModel.createNewAccount(lrc::api::profile::Type::JAMI, {{"alias", "Swarm sync test"}});
    const auto cleanup = qScopeGuard([&] {
        accountModel.removeAccount(accountId);
        EXPECT_TRUE(QTest::qWaitFor([&] { return !accountModel.hasAccount(accountId); }));
    });
    ASSERT_TRUE(QTest::qWaitFor([&] { return accountModel.hasAccount(accountId); }));

    auto& model = *accountModel.getAccountInfo(accountId).conversationModel;
    ConversationListProxyModel proxy(&model);
    auto& configuration = ConfigurationManager::instance();
    const QString convId = "missing-swarm";
    QSignalSpy newConversationSpy(&model, &ConversationModel::newConversation);
    Q_EMIT configuration.conversationAdded(accountId, convId);
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);
    EXPECT_FALSE(model.getConversationForUid(convId));
    EXPECT_FALSE(ids(proxy).contains(convId));
    EXPECT_EQ(newConversationSpy.count(), 0);

    QStringList events;
    QObject::connect(&model, &ConversationModel::conversationAdded, &proxy, [&](const QString& id) {
        events.append("added:" + id);
    });
    QObject::connect(&model, &ConversationModel::conversationReady, &proxy, [&](const QString& id) {
        events.append("ready:" + id);
    });
    QString createdId;
    ASSERT_TRUE(QTest::qWaitFor([&] {
        createdId = configuration.startConversation(accountId);
        return !createdId.isEmpty();
    }));
    ASSERT_TRUE(QTest::qWaitFor([&] { return events.size() >= 2; }));
    EXPECT_EQ(events, (QStringList {"added:" + createdId, "ready:" + createdId}));
    ASSERT_TRUE(model.getConversationForUid(createdId));
    EXPECT_FALSE(model.getConversationForUid(createdId)->get().needsSyncing);
}

TEST(ConversationsAdapter, SelectingInvitationKeepsAllInvitationsCategory)
{
    auto* instance = globalEnv.lrcInstance.data();
    QSignalSpy accountAddedSpy(&instance->accountModel(), &lrc::api::AccountModel::accountAdded);
    globalEnv.accountAdapter->createSIPAccount(QVariantMap());
    ASSERT_TRUE(accountAddedSpy.wait());
    const auto accountId = accountAddedSpy.takeFirst().at(0).toString();
    instance->set_currentAccountId(accountId);

    auto* model = instance->getCurrentConversationModel();
    QSignalSpy contactUpdatedSpy(instance->getCurrentContactModel(), &lrc::api::ContactModel::contactUpdated);
    model->setFilter("invitation-navigation-test");
    ASSERT_EQ(contactUpdatedSpy.count(), 1);
    const auto peerUri = contactUpdatedSpy.takeFirst().at(0).toString();
    const auto convId = instance->getConversationFromPeerUri(peerUri).uid;
    auto conversation = model->getConversationForUid(convId);
    ASSERT_TRUE(conversation);

    ConversationListProxyModel proxy(model);
    SelectableListProxyModel searchProxy(nullptr);
    ConversationsAdapter adapter(globalEnv.systemTray.data(), instance, &proxy, &searchProxy);
    for (const auto mode : {Mode::ONE_TO_ONE, Mode::INVITES_ONLY}) {
        instance->deselectConversation();
        conversation->get().mode = mode;
        conversation->get().isRequest = true;
        adapter.set_category(ConversationListProxyModel::All);
        adapter.set_invitationsOnly(true);

        instance->set_selectedConvUid(convId);
        EXPECT_EQ(adapter.get_category(), ConversationListProxyModel::All);
        EXPECT_TRUE(adapter.get_invitationsOnly());

        instance->deselectConversation();
        adapter.set_invitationsOnly(false);
        instance->set_selectedConvUid(convId);
        EXPECT_EQ(adapter.get_category(), ConversationListProxyModel::categoryForMode(mode));
        EXPECT_TRUE(adapter.get_invitationsOnly());
    }

    instance->deselectConversation();
    conversation->get().mode = Mode::FEED;
    adapter.set_category(ConversationListProxyModel::All);
    adapter.set_invitationsOnly(true);
    instance->set_selectedConvUid(convId);
    EXPECT_EQ(adapter.get_category(), ConversationListProxyModel::Feeds);
    EXPECT_TRUE(adapter.get_invitationsOnly());

    QSignalSpy accountRemovedSpy(&instance->accountModel(), &lrc::api::AccountModel::accountRemoved);
    instance->accountModel().removeAccount(accountId);
    ASSERT_TRUE(accountRemovedSpy.wait());
}

TEST(ConversationListProxyModel, AllCanToggleBetweenConversationsAndAllInvitations)
{
    ConversationRows source;
    ConversationListProxyModel proxy(&source);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog", "legacy", "group", "feed"}));
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog-invite", "group-invite"}));
    proxy.setInvitationsOnly(false);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog", "legacy", "group", "feed"}));
}

TEST(ConversationListProxyModel, ModesMapToCategories)
{
    ConversationRows source;
    source.rows.append({"admin-group", Mode::ADMIN_INVITES_ONLY, false, 350});
    source.rows.append({"public-group", Mode::PUBLIC, false, 250});
    source.rows.append({"legacy-invite", Mode::NON_SWARM, true, 150});
    ConversationListProxyModel proxy(&source);
    proxy.setCategory(ConversationListProxyModel::OneToOne);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog", "legacy"}));
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog-invite", "legacy-invite"}));
    proxy.setInvitationsOnly(false);
    proxy.setCategory(ConversationListProxyModel::Groups);
    EXPECT_EQ(ids(proxy), (QStringList {"group", "admin-group", "public-group"}));
}

TEST(ConversationListProxyModel, FeedsKeepMembershipSectionsAndSearchRemainsGlobal)
{
    ConversationRows source;
    source.rows.append({"older-feed", Mode::FEED, false, 25});
    source.rows.append({"owned-feed", Mode::FEED, false, 20, false, ConversationList::OwnedFeeds});
    source.rows.append({"new-feed-invite", Mode::FEED, true, 1000, false, ConversationList::AvailableFeeds});
    ConversationListProxyModel proxy(&source);
    proxy.setCategory(ConversationListProxyModel::Feeds);
    const QStringList sections {"owned-feed", "feed", "older-feed", "new-feed-invite", "feed-invite"};
    EXPECT_EQ(ids(proxy), sections);
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(ids(proxy), sections);
    proxy.setFilter("feed");
    EXPECT_EQ(ids(proxy), (QStringList {"new-feed-invite", "feed", "feed-invite", "older-feed", "owned-feed"}));
    proxy.setFilter("");
    EXPECT_EQ(ids(proxy), sections);
    proxy.selectSourceRow(6);
    source.rows[6].request = false;
    source.rows[6].feedSection = ConversationList::JoinedFeeds;
    source.changed(6);
    EXPECT_EQ(ids(proxy), (QStringList {"owned-feed", "feed", "feed-invite", "older-feed", "new-feed-invite"}));
    EXPECT_EQ(proxy.get_currentFilteredRow(), 2);
}

TEST(ConversationListProxyModel, InvitationToggleSeparatesRows)
{
    ConversationRows source;
    ConversationListProxyModel proxy(&source);
    proxy.setCategory(ConversationListProxyModel::OneToOne);
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(ids(proxy), (QStringList {"dialog-invite"}));
    proxy.setCategory(ConversationListProxyModel::Groups);
    EXPECT_EQ(ids(proxy), (QStringList {"group-invite"}));
    proxy.setInvitationsOnly(false);
    EXPECT_EQ(ids(proxy), (QStringList {"group"}));
}

TEST(ConversationListProxyModel, SearchIncludesInvitationsAcrossCategories)
{
    ConversationRows source;
    ConversationListProxyModel proxy(&source);
    proxy.setCategory(ConversationListProxyModel::Groups);
    proxy.setFilter("feed");
    EXPECT_EQ(ids(proxy), (QStringList {"feed", "feed-invite"}));
    proxy.setFilter("");
    EXPECT_EQ(ids(proxy), (QStringList {"group"}));
    proxy.setInvitationsOnly(true);
    proxy.setFilter("feed");
    EXPECT_EQ(ids(proxy), (QStringList {"feed", "feed-invite"}));
    proxy.setFilter("");
    EXPECT_EQ(ids(proxy), (QStringList {"group-invite"}));
}

TEST(ConversationListProxyModel, InvitationModeSortsByActivityAndRemovesAcceptedRows)
{
    ConversationRows source;
    source.rows.append({"other-group-invite", Mode::PUBLIC, true, 150});
    ConversationListProxyModel proxy(&source);
    proxy.setCategory(ConversationListProxyModel::Groups);
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(ids(proxy), (QStringList {"other-group-invite", "group-invite"}));
    source.rows[5].timestamp = 2000;
    source.changed(5);
    EXPECT_EQ(ids(proxy), (QStringList {"group-invite", "other-group-invite"}));
    source.rows[5].request = false;
    source.changed(5);
    EXPECT_EQ(ids(proxy), (QStringList {"other-group-invite"}));
    source.rows.last().request = false;
    source.changed(source.rows.size() - 1);
    EXPECT_EQ(proxy.rowCount(), 0);
}

TEST(ConversationListProxyModel, CategoryChangeKeepsSourceSelection)
{
    ConversationRows source;
    ConversationListProxyModel proxy(&source);
    proxy.selectSourceRow(0);
    proxy.setCategory(ConversationListProxyModel::OneToOne);
    proxy.setInvitationsOnly(true);
    EXPECT_EQ(proxy.get_currentFilteredRow(), -1);
    proxy.setInvitationsOnly(false);
    EXPECT_EQ(proxy.get_currentFilteredRow(), 0);
    proxy.setCategory(ConversationListProxyModel::Groups);
    EXPECT_EQ(proxy.get_currentFilteredRow(), -1);
    proxy.setCategory(ConversationListProxyModel::All);
    EXPECT_EQ(proxy.get_currentFilteredRow(), 0);
}

TEST(ConversationListProxyModel, SearchPreservesBannedExactMatchAndHighlightedMembers)
{
    ConversationRows source;
    source.rows[0].banned = true;
    ConversationListProxyModel proxy(&source);
    proxy.setFilter("dia");
    EXPECT_EQ(ids(proxy), (QStringList {"dialog-invite"}));
    proxy.setFilter("dialog");
    EXPECT_EQ(ids(proxy), (QStringList {"dialog", "dialog-invite"}));
    proxy.ignoreFiltering({"legacy"});
    proxy.setFilter("no-match");
    EXPECT_EQ(ids(proxy), (QStringList {"legacy"}));
}
