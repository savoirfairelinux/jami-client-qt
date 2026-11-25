#include "circlemodel.h"

#include "dbus/configurationmanager.h"
#include "lrcinstance.h"

#include <QApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSet>

namespace {
const QStringList permissionNames {"read-channel",
                                   "text",
                                   "text-reply",
                                   "reaction",
                                   "edit",
                                   "delete",
                                   "file",
                                   "file-reply",
                                   "delete-file",
                                   "call",
                                   "host-conference",
                                   "create-document",
                                   "update-document",
                                   "delete-document",
                                   "add-document-attachment",
                                   "join",
                                   "leave",
                                   "add-member",
                                   "ban-unban-member",
                                   "update-profile",
                                   "manage-channels",
                                   "manage-roles",
                                   "assign-roles",
                                   "moderate-conference"};
const QStringList governance {"add-member",
                              "ban-unban-member",
                              "manage-channels",
                              "manage-roles",
                              "assign-roles",
                              "moderate-conference"};

QJsonObject
defaultRule(const QJsonObject& policy, const QJsonObject& channel)
{
    const auto rule = channel["defaults"];
    return rule.isObject() ? rule.toObject() : policy["defaults"].toObject();
}

QString
json(const QJsonObject& object)
{
    return QString::fromUtf8(QJsonDocument(object).toJson(QJsonDocument::Compact));
}

QVariantList
records(const VectorMapStringString& entries)
{
    QVariantList result;
    for (const auto& entry : entries) {
        QVariantMap record;
        for (auto iter = entry.cbegin(); iter != entry.cend(); ++iter)
            record.insert(iter.key(), iter.value());
        result.append(record);
    }
    return result;
}
} // namespace

CircleModel::CircleModel(QObject* parent)
    : QObject(parent)
    , lrc_(qApp->property("LRCInstance").value<LRCInstance*>())
{
    auto& backend = ConfigurationManager::instance();
    const auto refreshAccount = [this](const QString& accountId, const QString&) {
        if (accountId == accountId_)
            refresh();
    };
    connect(&backend, &ConfigurationManagerInterface::circleReady, this, refreshAccount, Qt::QueuedConnection);
    connect(&backend, &ConfigurationManagerInterface::circleUpdated, this, refreshAccount, Qt::QueuedConnection);
    connect(&backend, &ConfigurationManagerInterface::circleRemoved, this, refreshAccount, Qt::QueuedConnection);
    connect(
        &backend,
        &ConfigurationManagerInterface::circleRequestReceived,
        this,
        [this](const QString& accountId, const QString&, const MapStringString&) {
            if (accountId == accountId_)
                refresh();
        },
        Qt::QueuedConnection);
    connect(
        &backend,
        &ConfigurationManagerInterface::circleChannelReady,
        this,
        [this](const QString& accountId, const QString& circleId, const QString& channelId) {
            if (accountId != accountId_)
                return;
            const bool joined = loading_ && circleId == circleId_ && channelId == channelId_;
            if (joined) {
                joinTimeout_.stop();
                loading_ = false;
            }
            refresh();
            // The chat view asked for messages before the channel had any.
            if (joined && lrc_ && lrc_->accountModel().hasAccount(accountId_))
                lrc_->getAccountInfo(accountId_).conversationModel->loadConversationMessages(channelId_, 20);
        },
        Qt::QueuedConnection);
    joinTimeout_.setSingleShot(true);
    joinTimeout_.setInterval(30000);
    connect(&joinTimeout_, &QTimer::timeout, this, [this] {
        loading_ = false;
        result(false, tr("Unable to join the channel. A member may need to be online."));
    });
    requestTimeout_.setSingleShot(true);
    requestTimeout_.setInterval(30000);
    connect(&requestTimeout_, &QTimer::timeout, this, [this] {
        pendingRequestId_.clear();
        result(false, tr("Unable to join the circle. The inviting member may need to be online."));
    });
}

QStringList
CircleModel::effectivePermissions(const QJsonObject& policy, const QString& uri, const QString& channelId)
{
    const auto members = policy["members"].toObject();
    const auto admin = policy["admin"].toString();
    const auto member = members[uri].toObject();
    if (uri.isEmpty() || admin.isEmpty() || member["state"] != "active"
        || members[admin].toObject()["state"] != "active")
        return {};
    const auto channels = policy["channels"].toObject();
    if (!channelId.isEmpty() && !channels.contains(channelId))
        return {};
    const auto channel = channels[channelId].toObject();
    QSet<QString> allowed;
    QSet<QString> denied;
    const auto apply = [&](const QJsonObject& rule) {
        for (const auto& permission : rule["allow"].toArray())
            allowed.insert(permission.toString());
        for (const auto& permission : rule["deny"].toArray())
            denied.insert(permission.toString());
    };
    if (uri == admin) {
        allowed = QSet<QString>(permissionNames.cbegin(), permissionNames.cend());
    } else {
        apply(defaultRule(policy, channel));
        const auto roles = policy["roles"].toObject();
        const auto overrides = channel["roles"].toObject();
        for (const auto& role : member["roles"].toArray()) {
            if (!roles.contains(role.toString()))
                return {};
            apply(overrides.contains(role.toString()) ? overrides[role.toString()].toObject()
                                                      : roles[role.toString()].toObject());
        }
        allowed.subtract(denied);
        if (!channelId.isEmpty() && !allowed.contains("read-channel"))
            return {};
    }
    QStringList result;
    for (const auto& permission : permissionNames) {
        if (!allowed.contains(permission))
            continue;
        if (policy["ended"].toBool() && permission != "read-channel")
            continue;
        if (channel["archived"].toBool() && permission != "read-channel" && !governance.contains(permission))
            continue;
        result.append(permission);
    }
    return result;
}

QStringList
CircleModel::channelPermissions() const
{
    return channelId_.isEmpty() ? QStringList {} : effectivePermissions(policy_, memberUri_, channelId_);
}

bool
CircleModel::administrator() const
{
    return !memberUri_.isEmpty() && policy_["admin"] == memberUri_ && permissions().contains("manage-roles");
}

void
CircleModel::resetChannel()
{
    joinTimeout_.stop();
    channelId_.clear();
    loading_ = false;
}

bool
CircleModel::channelDisplayed() const
{
    return lrc_ && !shownChannel_.isEmpty() && lrc_->get_selectedConvUid() == shownChannel_;
}

void
CircleModel::updateChannel()
{
    if (!lrc_ || channelId_.isEmpty() || !lrc_->accountModel().hasAccount(accountId_))
        return;
    QStringList members;
    for (const auto& member : members_) {
        if (member.toMap()["state"] == "active")
            members.append(member.toMap()["uri"].toString());
    }
    QString topic;
    bool joined = false;
    for (const auto& entry : channels_) {
        const auto channel = entry.toMap();
        if (channel["id"] == channelId_) {
            topic = channel["description"].toString();
            joined = channel["joined"] == "true";
            break;
        }
    }
    // Use the shared member rule, not viewing permissions that depend on roles or archival.
    const auto rule = defaultRule(policy_, policy_["channels"].toObject()[channelId_].toObject());
    const auto allow = rule["allow"].toArray();
    const auto deny = rule["deny"].toArray();
    const auto grants = [&](const QString& permission) {
        return allow.contains(permission) && !deny.contains(permission);
    };
    const bool feedLayout = grants("read-channel") && !grants("text");
    lrc_->getAccountInfo(accountId_)
        .conversationModel->setChannel(channelId_,
                                       displayName(channelId_, true),
                                       topic.isEmpty() ? displayName(circleId_) : topic,
                                       members,
                                       joined,
                                       feedLayout);
}

void
CircleModel::showChannel()
{
    if (!lrc_ || accountId_ != lrc_->get_currentAccountId())
        return;
    const auto selected = lrc_->get_selectedConvUid();
    if (!channelId_.isEmpty()) {
        if (shownChannel_.isEmpty())
            homeConversation_ = selected;
        shownChannel_ = channelId_;
        if (selected != channelId_)
            lrc_->selectConversation(channelId_);
    } else if (!shownChannel_.isEmpty()) {
        // Not when another conversation was selected since.
        if (selected == shownChannel_) {
            if (lrc_->getConversationFromConvUid(homeConversation_).uid.isEmpty())
                lrc_->deselectConversation();
            else
                lrc_->selectConversation(homeConversation_);
        }
        shownChannel_.clear();
    }
}

void
CircleModel::setAccountId(const QString& accountId)
{
    if (accountId_ == accountId)
        return;
    accountId_ = accountId;
    selectedChannels_.clear();
    circleId_.clear();
    // Changing account deselects its conversation.
    shownChannel_.clear();
    homeConversation_.clear();
    pendingRequestId_.clear();
    requestTimeout_.stop();
    error_.clear();
    resetChannel();
    refresh();
}

void
CircleModel::setMemberUri(const QString& memberUri)
{
    if (memberUri_ == memberUri)
        return;
    memberUri_ = memberUri;
    refresh();
}

void
CircleModel::refresh()
{
    // A displayed channel is followed to the one replacing it.
    const bool displayed = channelDisplayed();
    circles_.clear();
    requests_.clear();
    members_.clear();
    channels_.clear();
    profile_.clear();
    policy_ = {};
    auto& backend = ConfigurationManager::instance();
    if (!accountId_.isEmpty()) {
        const QStringList ids = backend.getCircles(accountId_);
        for (const auto& id : ids) {
            const MapStringString profile = backend.getCircleProfile(accountId_, id, {});
            circles_.append(QVariantMap {{"id", id},
                                         {"name",
                                          profile.value("title").isEmpty() ? tr("Circle %1").arg(id.left(6))
                                                                           : profile.value("title")},
                                         {"avatar", profile.value("avatar")},
                                         {"description", profile.value("description")}});
        }
        requests_ = records(backend.getCircleRequests(accountId_));
        if (!pendingRequestId_.isEmpty() && ids.contains(pendingRequestId_)) {
            circleId_ = pendingRequestId_;
            pendingRequestId_.clear();
            requestTimeout_.stop();
            error_.clear();
            resetChannel();
        }
        if (!ids.contains(circleId_)) {
            circleId_.clear();
            resetChannel();
        }
        if (!circleId_.isEmpty()) {
            const MapStringString profile = backend.getCircleProfile(accountId_, circleId_, {});
            for (auto iter = profile.cbegin(); iter != profile.cend(); ++iter)
                profile_.insert(iter.key(), iter.value());
            policy_ = QJsonDocument::fromJson(QString(backend.getCirclePolicy(accountId_, circleId_)).toUtf8()).object();
            members_ = records(backend.getCircleMembers(accountId_, circleId_));
            for (auto& entry : members_) {
                auto member = entry.toMap();
                const auto uri = member["uri"].toString();
                bool protectedMember = false;
                auto scopes = policy_["channels"].toObject().keys();
                scopes.append(QString {});
                for (const auto& scope : scopes) {
                    const auto rights = effectivePermissions(policy_, uri, scope);
                    for (const auto& permission : governance)
                        protectedMember |= rights.contains(permission);
                }
                const bool canModerate = permissions().contains("ban-unban-member") && uri != memberUri_
                                         && uri != policy_["admin"].toString() && (administrator() || !protectedMember);
                member["canBan"] = canModerate && (member["state"] == "active" || member["state"] == "invited");
                member["canUnban"] = canModerate && member["state"] == "banned";
                entry = member;
            }
            bool selectedExists = false;
            for (const auto& entry : records(backend.getCircleChannels(accountId_, circleId_))) {
                auto channel = entry.toMap();
                const auto id = channel["id"].toString();
                if (!effectivePermissions(policy_, memberUri_, id).contains("read-channel"))
                    continue;
                channel["name"] = channel["title"].toString().isEmpty() ? tr("channel-%1").arg(id.left(6))
                                                                        : channel["title"];
                channels_.append(channel);
                selectedExists |= id == channelId_;
            }
            if (!channelId_.isEmpty() && !selectedExists)
                resetChannel();
        }
    }
    if (channelId_.isEmpty() && !channels_.isEmpty() && !pickChannel(selectedChannels_.value(circleId_)))
        pickChannel(channels_.front().toMap()["id"].toString());
    updateChannel();
    if (displayed)
        showChannel();
    Q_EMIT changed();
}

void
CircleModel::selectCircle(const QString& circleId)
{
    if (circleId_ != circleId) {
        circleId_ = circleId;
        error_.clear();
        resetChannel();
    }
    refresh();
    showChannel();
}

void
CircleModel::selectChannel(const QString& channelId)
{
    if (channelId_ != channelId && !pickChannel(channelId))
        return;
    updateChannel();
    showChannel();
    Q_EMIT changed();
}

bool
CircleModel::pickChannel(const QString& channelId)
{
    for (const auto& entry : channels_) {
        const auto channel = entry.toMap();
        if (channel["id"] != channelId)
            continue;
        resetChannel();
        channelId_ = channelId;
        selectedChannels_[circleId_] = channelId;
        error_.clear();
        if (channel["joined"] != "true") {
            loading_ = true;
            joinTimeout_.start();
            ConfigurationManager::instance().joinCircleChannel(accountId_, circleId_, channelId_);
        }
        return true;
    }
    return false;
}

QString
CircleModel::createCircle(const QVariantMap& defaults, const QString& name)
{
    if (accountId_.isEmpty()) {
        result(false, tr("Select a Jami account first."));
        return {};
    }
    auto& backend = ConfigurationManager::instance();
    const QString circle = backend.createCircle(accountId_, json(QJsonObject::fromVariantMap(defaults)));
    if (circle.isEmpty()) {
        result(false, tr("Unable to create the circle."));
        return {};
    }
    const QString channel = backend.createCircleChannel(accountId_, circle, QString {});
    if (channel.isEmpty() || !backend.updateCircleProfile(accountId_, circle, {{"title", tr("general")}}, channel)
        || (!name.trimmed().isEmpty()
            && !backend.updateCircleProfile(accountId_, circle, {{"title", name.trimmed()}}, {}))) {
        const bool removed = backend.removeCircle(accountId_, circle, QString {});
        refresh();
        result(false,
               removed ? tr("Unable to create the default channel. The circle was not kept.")
                       : tr("The circle was created, but its default channel could not be created."));
        return {};
    }
    selectCircle(circle);
    selectChannel(channel);
    result(true, {});
    return circle;
}

QString
CircleModel::createChannel(const QVariantMap& access, const QString& name)
{
    if (accountId_.isEmpty() || circleId_.isEmpty())
        return {};
    const QString channel = ConfigurationManager::instance().createCircleChannel(accountId_,
                                                                                 circleId_,
                                                                                 access.isEmpty()
                                                                                     ? QString {}
                                                                                     : json(QJsonObject::fromVariantMap(
                                                                                           access)));
    if (!result(!channel.isEmpty(), tr("Unable to create the channel. Check your permissions.")))
        return {};
    refresh();
    selectChannel(channel);
    if (!name.trimmed().isEmpty() && !setDisplayName(channel, name, true))
        return {};
    return channel;
}

bool
CircleModel::updateDefaults(const QVariantMap& rule)
{
    const auto change = QJsonObject {{"type", "set-defaults"}, {"rule", QJsonObject::fromVariantMap(rule)}};
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().updateCirclePolicy(accountId_, circleId_, json(change));
    refresh();
    return result(success, tr("Unable to update the default permissions."));
}

bool
CircleModel::inviteMember(const QString& uri)
{
    const bool success = !circleId_.isEmpty() && !uri.trimmed().isEmpty()
                         && ConfigurationManager::instance().inviteCircleMember(accountId_, circleId_, uri.trimmed());
    refresh();
    return result(success, tr("Unable to invite this member. Check the Jami ID and your permissions."));
}

bool
CircleModel::banMember(const QString& uri)
{
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().banCircleMember(accountId_, circleId_, uri);
    refresh();
    return result(success, tr("Unable to ban this member. They may hold protected permissions."));
}

bool
CircleModel::unbanMember(const QString& uri)
{
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().unbanCircleMember(accountId_, circleId_, uri);
    refresh();
    return result(success, tr("Unable to unban this member."));
}

bool
CircleModel::archiveChannel(const QString& channelId)
{
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().archiveCircleChannel(accountId_, circleId_, channelId);
    refresh();
    return result(success, tr("Unable to archive the channel."));
}

bool
CircleModel::leaveCircle(const QString& successor)
{
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().removeCircle(accountId_, circleId_, successor.trimmed());
    refresh();
    return result(success, tr("Unable to leave the circle. Check the successor's Jami ID."));
}

void
CircleModel::acceptRequest(const QString& circleId)
{
    if (accountId_.isEmpty() || !pendingRequestId_.isEmpty())
        return;
    pendingRequestId_ = circleId;
    error_.clear();
    requestTimeout_.start();
    ConfigurationManager::instance().acceptCircleRequest(accountId_, circleId);
    Q_EMIT changed();
}

void
CircleModel::declineRequest(const QString& circleId)
{
    if (!accountId_.isEmpty())
        ConfigurationManager::instance().declineCircleRequest(accountId_, circleId);
    refresh();
}

QVariantList
CircleModel::permissionOptions() const
{
    const QStringList labels {tr("Read channels"),
                              tr("Send messages"),
                              tr("Reply to messages"),
                              tr("React to messages"),
                              tr("Edit own messages"),
                              tr("Delete own messages"),
                              tr("Send files"),
                              tr("Reply with files"),
                              tr("Delete files"),
                              tr("Make calls"),
                              tr("Host conferences"),
                              tr("Create documents"),
                              tr("Update documents"),
                              tr("Delete documents"),
                              tr("Add document attachments"),
                              tr("Join"),
                              tr("Leave"),
                              tr("Invite members"),
                              tr("Ban and unban members"),
                              tr("Update profile"),
                              tr("Manage channels"),
                              tr("Manage roles"),
                              tr("Assign roles"),
                              tr("Moderate conferences")};
    QVariantList options;
    for (qsizetype index = 0; index < permissionNames.size(); ++index)
        options.append(QVariantMap {{"id", permissionNames[index]}, {"label", labels[index]}});
    return options;
}

QString
CircleModel::displayName(const QString& id, bool channel) const
{
    if (id.isEmpty())
        return {};
    const MapStringString profile = ConfigurationManager::instance().getCircleProfile(accountId_,
                                                                                      channel ? circleId_ : id,
                                                                                      channel ? id : QString {});
    const auto title = profile.value("title");
    return title.isEmpty() ? (channel ? tr("channel-%1").arg(id.left(6)) : tr("Circle %1").arg(id.left(6))) : title;
}

bool
CircleModel::setDisplayName(const QString& id, const QString& name, bool channel)
{
    if (accountId_.isEmpty() || id.isEmpty() || name.trimmed().isEmpty())
        return false;
    const bool success = ConfigurationManager::instance().updateCircleProfile(accountId_,
                                                                              channel ? circleId_ : id,
                                                                              {{"title", name.trimmed()}},
                                                                              channel ? id : QString {});
    refresh();
    return result(success, tr("Unable to update the profile. Check your permissions."));
}

bool
CircleModel::updateProfile(const QVariantMap& fields, const QString& channel)
{
    MapStringString profile;
    for (auto iter = fields.cbegin(); iter != fields.cend(); ++iter)
        profile.insert(iter.key(), iter.value().toString());
    const bool success = !circleId_.isEmpty()
                         && ConfigurationManager::instance().updateCircleProfile(accountId_,
                                                                                 circleId_,
                                                                                 profile,
                                                                                 channel);
    refresh();
    return result(success, tr("Unable to update the profile. Check your permissions."));
}

bool
CircleModel::result(bool success, const QString& message)
{
    error_ = success ? QString {} : message;
    Q_EMIT changed();
    return success;
}

void
CircleModel::clearError()
{
    error_.clear();
    Q_EMIT changed();
}
