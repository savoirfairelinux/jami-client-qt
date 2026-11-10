#include "app/circlemodel.h"
#include "globaltestenvironment.h"
#include "dbus/configurationmanager.h"
#include "api/messagelistmodel.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QScopeGuard>
#include <QSettings>
#include <QTest>
#include <gtest/gtest.h>

namespace {
QJsonObject
policy()
{
    return QJsonDocument::fromJson(R"({
        "admin":"admin", "ended":false,
        "defaults":{"allow":["read-channel","text"],"deny":[]},
        "roles":{"moderator":{"allow":["ban-unban-member","manage-channels"],"deny":["text"]}},
        "members":{"admin":{"state":"active","roles":[]},
                   "member":{"state":"active","roles":["moderator"]}},
        "channels":{"channel":{"defaults":null,"roles":{},"archived":false}}
    })")
        .object();
}
} // namespace

TEST(CircleModel, DenyWinsAcrossRoles)
{
    const auto permissions = CircleModel::effectivePermissions(policy(), "member", "channel");
    EXPECT_TRUE(permissions.contains("read-channel"));
    EXPECT_TRUE(permissions.contains("ban-unban-member"));
    EXPECT_FALSE(permissions.contains("text"));
}

TEST(CircleModel, ChannelOverridesReplaceWholeRules)
{
    auto snapshot = policy();
    auto channels = snapshot["channels"].toObject();
    auto channel = channels["channel"].toObject();
    channel["defaults"] = QJsonObject {{"allow", QJsonArray {"read-channel"}}, {"deny", QJsonArray {}}};
    channel["roles"] = QJsonObject {
        {"moderator", QJsonObject {{"allow", QJsonArray {"text"}}, {"deny", QJsonArray {}}}}};
    channels["channel"] = channel;
    snapshot["channels"] = channels;
    const auto permissions = CircleModel::effectivePermissions(snapshot, "member", "channel");
    EXPECT_TRUE(permissions.contains("text"));
    EXPECT_FALSE(permissions.contains("manage-channels"));
}

TEST(CircleModel, ReadAccessIsRequiredForChannelPermissions)
{
    auto snapshot = policy();
    snapshot["defaults"] = QJsonObject {{"allow", QJsonArray {"text"}}, {"deny", QJsonArray {"read-channel"}}};
    EXPECT_TRUE(CircleModel::effectivePermissions(snapshot, "member", "channel").isEmpty());
    EXPECT_TRUE(CircleModel::effectivePermissions(snapshot, "member", "missing").isEmpty());
}

TEST(CircleModel, ArchivedChannelsDenyContentEvenToAdmin)
{
    auto snapshot = policy();
    auto channels = snapshot["channels"].toObject();
    auto channel = channels["channel"].toObject();
    channel["archived"] = true;
    channels["channel"] = channel;
    snapshot["channels"] = channels;
    for (const auto& member : {QString("admin"), QString("member")}) {
        const auto permissions = CircleModel::effectivePermissions(snapshot, member, "channel");
        EXPECT_TRUE(permissions.contains("read-channel"));
        EXPECT_TRUE(permissions.contains("manage-channels"));
        EXPECT_FALSE(permissions.contains("text"));
    }
}

TEST(CircleModel, EndedCirclesAreReadOnlyAndInactiveMembersHaveNoAccess)
{
    auto snapshot = policy();
    snapshot["ended"] = true;
    EXPECT_EQ(CircleModel::effectivePermissions(snapshot, "admin", "channel"), QStringList {"read-channel"});
    auto members = snapshot["members"].toObject();
    members["member"] = QJsonObject {{"state", "banned"}, {"roles", QJsonArray {"moderator"}}};
    snapshot["members"] = members;
    EXPECT_TRUE(CircleModel::effectivePermissions(snapshot, "member", "channel").isEmpty());
}

TEST(CircleModel, LocalWorkflowAndAccountIsolation)
{
    auto& accounts = globalEnv.lrcInstance->accountModel();
    const auto accountId = accounts.createNewAccount(lrc::api::profile::Type::JAMI,
                                                     {{"alias", "Circle workspace test"}});
    const auto cleanup = qScopeGuard([&] {
        QSettings().remove("circles/" + accountId);
        accounts.removeAccount(accountId);
        EXPECT_TRUE(QTest::qWaitFor([&] { return !accounts.hasAccount(accountId); }));
    });
    auto& backend = ConfigurationManager::instance();
    QString uri;
    ASSERT_TRUE(QTest::qWaitFor(
        [&] {
            const MapStringString details = backend.getAccountDetails(accountId);
            uri = details.value("Account.username");
            return uri.size() == 40;
        },
        15000));

    CircleModel model;
    model.setAccountId(accountId);
    model.setMemberUri(uri);
    const auto circleId = model.createCircle(
        {{"allow", QStringList {"read-channel", "text"}}, {"deny", QStringList {}}});
    ASSERT_FALSE(circleId.isEmpty()) << model.error().toStdString();
    ASSERT_EQ(model.channels().size(), 1);
    EXPECT_EQ(model.channels().front().toMap().value("name"), "general");
    EXPECT_TRUE(model.administrator());
    ASSERT_TRUE(QTest::qWaitFor([&] { return !model.loading(); }));

    model.setDisplayName(circleId, "Design studio");
    model.setDisplayName(model.channelId(), "ideas", true);
    CircleModel restored;
    restored.setAccountId(accountId);
    EXPECT_EQ(restored.displayName(circleId), "Design studio");
    EXPECT_EQ(restored.displayName(model.channelId(), true), "ideas");
    restored.setAccountId("another-account");
    EXPECT_NE(restored.displayName(circleId), "Design studio");

    ASSERT_TRUE(model.sendMessage("Hello circle")) << model.error().toStdString();
    ASSERT_TRUE(QTest::qWaitFor([&] { return model.messages().size() == 1; }));
    EXPECT_EQ(model.messages().front().toMap().value("body"), "Hello circle");
    auto* chatMessages = model.property("messageListModel").value<QAbstractItemModel*>();
    ASSERT_NE(chatMessages, nullptr);
    ASSERT_EQ(chatMessages->rowCount(), 1);
    const auto chatIndex = chatMessages->index(0, 0);
    EXPECT_EQ(chatMessages->data(chatIndex, lrc::api::MessageList::Body).toString(), "Hello circle");
    EXPECT_EQ(chatMessages->data(chatIndex, lrc::api::MessageList::Author).toString(), uri);
    EXPECT_EQ(chatMessages->data(chatIndex, lrc::api::MessageList::Type).toInt(),
              static_cast<int>(lrc::api::interaction::Type::TEXT));
    const QString invitee(40, 'a');
    ASSERT_TRUE(model.inviteMember(invitee));
    ASSERT_TRUE(model.banMember(invitee));
    ASSERT_TRUE(model.unbanMember(invitee));
    EXPECT_TRUE(model.updateDefaults({{"allow", QStringList {"read-channel"}}, {"deny", QStringList {"text"}}}));

    const auto channelId = model.createChannel();
    ASSERT_FALSE(channelId.isEmpty());
    model.selectCircle({});
    model.selectCircle(circleId);
    EXPECT_EQ(model.channelId(), channelId);
    ASSERT_TRUE(model.archiveChannel(channelId));
    EXPECT_FALSE(model.channelPermissions().contains("text"));
    EXPECT_FALSE(model.sendMessage("Must not be sent"));

    model.setAccountId({});
    EXPECT_TRUE(model.circles().isEmpty());
    EXPECT_TRUE(model.circleId().isEmpty());
    EXPECT_TRUE(model.channelId().isEmpty());
    EXPECT_TRUE(model.members().isEmpty());
    EXPECT_TRUE(model.messages().isEmpty());
    EXPECT_EQ(chatMessages->rowCount(), 0);
    EXPECT_TRUE(model.permissions().isEmpty());
    Q_EMIT backend.circleChannelMessageReceived(accountId,
                                                circleId,
                                                channelId,
                                                {{"id", "late-message"}, {"body", "Old account"}});
    Q_EMIT backend.circleChannelLoaded(42,
                                       accountId,
                                       circleId,
                                       channelId,
                                       {{{"id", "late-history"}, {"body", "Old history"}}});
    QCoreApplication::sendPostedEvents(nullptr, QEvent::MetaCall);
    EXPECT_TRUE(model.messages().isEmpty());
}