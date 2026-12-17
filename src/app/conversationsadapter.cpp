/*
 * Copyright (C) 2020-2026 Savoir-faire Linux Inc.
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
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#include "conversationsadapter.h"

#include "conversationsadapterutils.h"
#include "qtutils.h"
#include "systemtray.h"

#ifdef Q_OS_LINUX
#include <namedirectory.h>
#endif
#include <api/contact.h>
#include <api/contactmodel.h>

#include <QApplication>
#include <QJsonObject>
#include <QSet>
#include <QTimer>

using namespace lrc::api;

namespace {
bool
isActiveMember(member::Role role)
{
    return role == member::Role::ADMIN || role == member::Role::MEMBER || role == member::Role::INVITED;
}
} // namespace

ConversationsAdapter::ConversationsAdapter(SystemTray* systemTray,
                                           LRCInstance* instance,
                                           ConversationListProxyModel* convProxyModel,
                                           SelectableListProxyModel* searchProxyModel,
                                           QObject* parent)
    : QmlAdapterBase(instance, parent)
    , systemTray_(systemTray)
    , convModel_(convProxyModel)
    , searchSrcModel_(new SearchResultsListModel(lrcInstance_))
    , searchModel_(searchProxyModel)
{
    // Bind ConversationModel directly as the source for the proxy
    if (auto* model = lrcInstance_->getCurrentConversationModel()) {
        model->setDraftProvider([this](const QString& convUid, const QString& accountId) -> QString {
            return lrcInstance_->getContentDraft(convUid, accountId)["text"].toString();
        });
        convModel_->bindSourceModel(model);
    }
    searchModel_->bindSourceModel(searchSrcModel_.get());

    set_convListProxyModel(QVariant::fromValue(convModel_));
    set_searchListProxyModel(QVariant::fromValue(searchModel_));

    connect(this, &ConversationsAdapter::categoryChanged, [this]() {
        set_invitationsOnly(false);
        convModel_->setCategory(category_);
    });
    connect(this, &ConversationsAdapter::invitationsOnlyChanged, [this]() {
        convModel_->setInvitationsOnly(invitationsOnly_);
    });

    connect(lrcInstance_, &LRCInstance::selectedConvUidChanged, this, [this]() {
        auto convId = lrcInstance_->get_selectedConvUid();
        if (convId.isEmpty()) {
            // deselected
            convModel_->deselect();
            searchModel_->deselect();
            Q_EMIT navigateToWelcomePageRequested();
        } else {
            // selected
            const auto& convInfo = lrcInstance_->getConversationFromConvUid(convId);
            if (convInfo.uid.isEmpty() || convInfo.accountId != lrcInstance_->get_currentAccountId())
                return;

            auto& accInfo = lrcInstance_->getAccountInfo(convInfo.accountId);
            accInfo.conversationModel->selectConversation(convInfo.uid);
            accInfo.conversationModel->clearUnreadInteractions(convInfo.uid);

            convModel_->deselect();
            // Stay on All unless the invitation is hidden by its current filter.
            if (category_ != ConversationListProxyModel::All
                || (convInfo.isRequest && (!invitationsOnly_ || convInfo.mode == conversation::Mode::FEED)))
                set_category(ConversationListProxyModel::categoryForMode(convInfo.mode));
            set_invitationsOnly(convInfo.isRequest);

            // reposition index in case of programmatic selection
            // currently, this may only occur for the conversation list
            // and not the search list
            convModel_->selectSourceRow(lrcInstance_->indexOf(convId));
        }
    });

    connect(lrcInstance_, &LRCInstance::draftSaved, this, [this](const QString& convId) {
        auto row = lrcInstance_->indexOf(convId);
        const auto index = lrcInstance_->getCurrentConversationModel()->index(row, 0);
        Q_EMIT lrcInstance_->getCurrentConversationModel()->dataChanged(index, index);
    });

#ifdef Q_OS_LINUX
    // notification responses
    connect(systemTray_,
            &SystemTray::openConversationActivated,
            this,
            [this](const QString& accountId, const QString& convUid) {
                Q_EMIT lrcInstance_->notificationClicked();
                lrcInstance_->selectConversation(convUid, accountId);
            });
    connect(systemTray_,
            &SystemTray::acceptPendingActivated,
            this,
            [this](const QString& accountId, const QString& convUid) {
                auto& accInfo = lrcInstance_->getAccountInfo(accountId);
                accInfo.conversationModel->acceptConversationRequest(convUid);
            });
    connect(systemTray_,
            &SystemTray::declinePendingActivated,
            this,
            [this](const QString& accountId, const QString& convUid) {
                auto& accInfo = lrcInstance_->getAccountInfo(accountId);
                accInfo.conversationModel->removeConversation(convUid);
            });
#endif

    connect(&lrcInstance_->behaviorController(),
            &BehaviorController::newUnreadInteraction,
            this,
            &ConversationsAdapter::onNewUnreadInteraction);

    connect(&lrcInstance_->behaviorController(),
            &BehaviorController::newReadInteraction,
            this,
            &ConversationsAdapter::onNewReadInteraction);

    connect(&lrcInstance_->behaviorController(),
            &BehaviorController::newTrustRequest,
            this,
            &ConversationsAdapter::onNewTrustRequest);

    connect(&lrcInstance_->behaviorController(),
            &BehaviorController::trustRequestTreated,
            this,
            &ConversationsAdapter::onTrustRequestTreated);

    connect(lrcInstance_, &LRCInstance::currentAccountIdChanged, this, &ConversationsAdapter::onCurrentAccountIdChanged);

    connect(lrcInstance_,
            &LRCInstance::currentAccountRemoved,
            this,
            &ConversationsAdapter::onCurrentAccountRemoved,
            Qt::DirectConnection);

    connectConversationModel();
}

void
ConversationsAdapter::onCurrentAccountIdChanged()
{
    lrcInstance_->deselectConversation();

    set_invitationsOnly(false);
    set_category(ConversationListProxyModel::All);
    connectConversationModel();
}

void
ConversationsAdapter::onNewUnreadInteraction(const QString& accountId,
                                             const QString& convUid,
                                             const QString& interactionId,
                                             const interaction::Info& interaction)
{
    if (!QApplication::focusWindow() || accountId != lrcInstance_->get_currentAccountId()
        || convUid != lrcInstance_->get_selectedConvUid()) {
        auto& accountInfo = lrcInstance_->getAccountInfo(accountId);
        if (interaction.authorUri == accountInfo.profileInfo.uri)
            return;
        auto from = accountInfo.contactModel->bestNameForContact(interaction.authorUri);
        QString displayedString;

        // Add special handling for member events
        if (interaction.type == interaction::Type::CONTACT) {
            auto action = interaction.commit.value("action");
            if (action == "join") {
                displayedString = tr("%1 has joined the conversation.").arg(from);
            } else if (action == "remove") {
                displayedString = tr("%1 has left the conversation.").arg(from);
            }
        } else if (interaction.type == interaction::Type::DATA_TRANSFER) {
            displayedString = from + ": " + interaction.commit.value("displayName");
        } else {
            displayedString = from + ": " + interaction.body;
        }

        auto preferences = accountInfo.conversationModel->getConversationPreferences(convUid);
        // Ignore notifications for this conversation
        if (preferences["ignoreNotifications"] == "true")
            return;
#ifdef Q_OS_LINUX
        auto to = lrcInstance_->accountModel().bestNameForAccount(accountId);
        auto contactPhoto = Utils::contactPhoto(lrcInstance_, interaction.authorUri, QSize(50, 50), accountId);
        auto notifId = QString("%1;%2;%3").arg(accountId, convUid, interactionId);
        systemTray_->showNotification(notifId,
                                      tr("%1 received a new message").arg(to),
                                      displayedString,
                                      SystemTray::NotificationType::CHAT,
                                      Utils::QImageToByteArray(contactPhoto));

#else
        Q_UNUSED(interactionId)
        auto onClicked = [this, accountId, convUid, uri = interaction.authorUri] {
            Q_EMIT lrcInstance_->notificationClicked();
            const auto& convInfo = lrcInstance_->getConversationFromConvUid(convUid, accountId);
            if (convInfo.uid.isEmpty())
                return;
            lrcInstance_->selectConversation(convInfo.uid, accountId);
        };
        systemTray_->showNotification(interaction.body, from, onClicked);
#endif
        updateConversationFilterData();
    }
}

void
ConversationsAdapter::onNewReadInteraction(const QString& accountId,
                                           const QString& convUid,
                                           const QString& interactionId)
{
#ifdef Q_OS_LINUX
    // hide notification
    auto notifId = QString("%1;%2;%3").arg(accountId, convUid, interactionId);
    systemTray_->hideNotification(notifId);
#else
    Q_UNUSED(accountId)
    Q_UNUSED(convUid)
    Q_UNUSED(interactionId)
#endif
}

void
ConversationsAdapter::onNewTrustRequest(const QString& accountId,
                                        const QString& convId,
                                        const QString& peerUri,
                                        bool silent)
{
#ifdef Q_OS_LINUX
    if (!silent && (!QApplication::focusWindow() || accountId != lrcInstance_->get_currentAccountId())) {
        auto conv = convId;
        if (conv.isEmpty()) {
            auto& convInfo = lrcInstance_->getConversationFromPeerUri(peerUri);
            if (convInfo.uid.isEmpty())
                return;
        }
        auto to = lrcInstance_->accountModel().bestNameForAccount(accountId);

        auto cb = [this, to, accountId, conv, peerUri](QString peerBestName) {
            auto contactPhoto = Utils::contactPhoto(lrcInstance_, peerUri, QSize(50, 50), accountId);
            auto notifId = QString("%1;%2").arg(accountId, conv);
            systemTray_->showNotification(notifId,
                                          tr("%1 received a new invitation").arg(to),
                                          "New invitation from " + peerBestName,
                                          SystemTray::NotificationType::REQUEST,
                                          Utils::QImageToByteArray(contactPhoto));
        };

        // This peer is not yet a contact, so we don't have a name for it,
        // but we can attempt to look it up using the name service before
        // falling back to the bestNameForContact.
        Utils::oneShotConnect(&NameDirectory::instance(),
                              &NameDirectory::registeredNameFound,
                              this,
                              [this, accountId, peerUri, cb](NameDirectory::LookupStatus status,
                                                             const QString& address,
                                                             const QString& registeredName,
                                                             const QString& requestedName) {
                                  if (requestedName == peerUri) {
                                      if (status == NameDirectory::LookupStatus::SUCCESS)
                                          cb(registeredName);
                                      else {
                                          auto& accInfo = lrcInstance_->getAccountInfo(accountId);
                                          cb(accInfo.contactModel->bestNameForContact(peerUri));
                                      }
                                  }
                              });
        std::ignore = NameDirectory::instance().lookupAddress(accountId, peerUri);
    }
#else
    Q_UNUSED(accountId)
    Q_UNUSED(convId)
    Q_UNUSED(peerUri)
    Q_UNUSED(silent)
#endif
    updateConversationFilterData();
}

void
ConversationsAdapter::onTrustRequestTreated(const QString& accountId, const QString& peerUri)
{
#ifdef Q_OS_LINUX
    // hide notification
    auto notifId = QString("%1;%2").arg(accountId, peerUri);
    systemTray_->hideNotification(notifId);
#else
    Q_UNUSED(accountId)
    Q_UNUSED(peerUri)
#endif
}

void
ConversationsAdapter::onModelChanged()
{
    updateConversationFilterData();
}

void
ConversationsAdapter::onProfileUpdated(const QString& contactUri)
{
    auto& convInfo = lrcInstance_->getConversationFromPeerUri(contactUri);
    if (convInfo.uid.isEmpty())
        return;

    // notify UI elements
    auto row = lrcInstance_->indexOf(convInfo.uid);
    const auto index = lrcInstance_->getCurrentConversationModel()->index(row, 0);
    Q_EMIT lrcInstance_->getCurrentConversationModel()->dataChanged(index, index);
}

void
ConversationsAdapter::onConversationUpdated(const QString& convId)
{
    updateConversationFilterData();
}

void
ConversationsAdapter::onConversationRemoved(const QString& convId)
{
    updateConversationFilterData();
}

void
ConversationsAdapter::onFilterChanged()
{
    updateConversationFilterData();
}

void
ConversationsAdapter::onConversationCleared(const QString& convUid)
{
    // If currently selected, switch to welcome screen (deselecting
    // current smartlist item).
    if (convUid == lrcInstance_->get_selectedConvUid()) {
        lrcInstance_->deselectConversation();
    }
}

void
ConversationsAdapter::onSearchStatusChanged(const QString& status)
{
    Q_EMIT showSearchStatus(status);
}

void
ConversationsAdapter::onSearchResultUpdated()
{
    // smartlist search results
    searchSrcModel_->onSearchResultsUpdated();
}

void
ConversationsAdapter::onSearchResultEnded()
{
    if (selectFirst_.exchange(false)) {
        convModel_->select(0);
        searchModel_->select(0);
        // Clear the filter once the selection has been processed, so the search
        // bar doesn't remain populated after a URI-initiated conversation open.
        QTimer::singleShot(0, this, [this]() { setFilter({}); });
    }
}

QVariantList
ConversationsAdapter::quickSwitcherItems() const
{
    QVariantList items;
    auto* model = lrcInstance_->getCurrentConversationModel();
    if (!model)
        return items;

    const auto accountId = lrcInstance_->get_currentAccountId();
    const auto accountType = lrcInstance_->getCurrentAccountInfo().profileInfo.type;
    auto* contactModel = lrcInstance_->getCurrentContactModel();

    QSet<QString> addedConvUids;
    QSet<QString> addedPeerUris;

    for (const auto& conversationRef : model->getFilteredConversations(accountType).get()) {
        const auto& conversation = conversationRef.get();
        if (conversation.uid.isEmpty() || conversation.isRequest)
            continue;

        const auto title = model->dataForItem(conversation, ConversationList::Role::Title).toString();
        const auto uris = model->dataForItem(conversation, ConversationList::Role::Uris).toStringList();
        const auto monikers = model->dataForItem(conversation, ConversationList::Role::Monikers).toStringList();
        const auto bestId = model->dataForItem(conversation, ConversationList::Role::BestId).toString();
        const auto isContact = conversation.isCoreDialog();

        addedConvUids.insert(conversation.uid);
        for (const auto& uri : uris)
            addedPeerUris.insert(uri);

        QString subtitle;
        QStringList memberNames;
        if (isContact) {
            subtitle = bestId;
        } else {
            const auto peers = model->peersForConversation(conversation.uid);
            for (const auto& peerUri : peers) {
                QString name;
                if (contactModel) {
                    name = contactModel->bestNameForContact(peerUri).trimmed();
                }
                if (name.isEmpty()) {
                    name = peerUri.trimmed();
                }
                if (!name.isEmpty() && !memberNames.contains(name)) {
                    memberNames.append(name);
                }
            }
            if (memberNames.isEmpty()) {
                for (const auto& m : monikers) {
                    const auto trimmed = m.trimmed();
                    if (!trimmed.isEmpty() && !memberNames.contains(trimmed))
                        memberNames.append(trimmed);
                }
            }
            const auto count = memberNames.size();
            if (count <= 3) {
                subtitle = memberNames.join(", ");
            } else {
                subtitle = memberNames.mid(0, 3).join(", ") + ", ...";
            }
        }

        QStringList searchTerms {bestId};
        searchTerms.append(uris);
        for (const auto& m : monikers) {
            const auto trimmed = m.trimmed();
            if (!trimmed.isEmpty())
                searchTerms.append(trimmed);
        }
        searchTerms.append(memberNames);
        searchTerms.removeAll({});
        searchTerms.removeDuplicates();

        const auto peerUri = isContact && !uris.isEmpty() ? uris.front() : QString {};

        items.append(QVariantMap {
            {"accountId", accountId},
            {"isContact", isContact},
            {"peerUri", peerUri},
            {"searchTerms", searchTerms},
            {"subtitle", subtitle},
            {"timestamp", model->dataForItem(conversation, ConversationList::Role::LastInteractionTimeStamp)},
            {"title", title},
            {"uid", conversation.uid},
        });
    }

    if (contactModel) {
        for (const auto& contact : contactModel->getAllContacts()) {
            if (contact.isBanned)
                continue;
            const auto& peerUri = contact.profileInfo.uri;
            if (peerUri.isEmpty() || addedPeerUris.contains(peerUri))
                continue;

            auto convOpt = model->getConversationForPeerUri(peerUri);
            QString convUid;
            if (convOpt.has_value() && !convOpt->get().uid.isEmpty()) {
                convUid = convOpt->get().uid;
                if (addedConvUids.contains(convUid))
                    continue;
                addedConvUids.insert(convUid);
            }

            addedPeerUris.insert(peerUri);

            const auto bestName = contactModel->bestNameForContact(peerUri).trimmed();
            const auto bestId = contact.registeredName.isEmpty() ? peerUri : contact.registeredName;

            QStringList searchTerms {bestId,
                                     peerUri,
                                     contact.profileInfo.alias.trimmed(),
                                     contact.registeredName.trimmed()};
            searchTerms.removeAll({});
            searchTerms.removeDuplicates();

            items.append(QVariantMap {
                {"accountId", accountId},
                {"isContact", true},
                {"peerUri", peerUri},
                {"searchTerms", searchTerms},
                {"subtitle", bestId},
                {"timestamp", static_cast<qint64>(contactModel->getAddedTs(peerUri))},
                {"title", bestName.isEmpty() ? bestId : bestName},
                {"uid", convUid},
            });
        }
    }

    return items;
}

void
ConversationsAdapter::onConversationAdded(const QString& convId)
{
    if (invitationsOnly_ && convId == lrcInstance_->get_selectedConvUid()) {
        set_invitationsOnly(false);
        convModel_->selectSourceRow(lrcInstance_->indexOf(convId));
    }
}

void
ConversationsAdapter::onConversationReady(const QString& convId)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    auto& convInfo = lrcInstance_->getConversationFromConvUid(convId);
    auto selectedConvId = lrcInstance_->get_selectedConvUid();

    // for one to one conversations including legacy mode, we can prevent
    // undesired selection by filtering for a conversation peer match,
    // and for all other swarm convs, we can match the conv's id
    if (convInfo.isCoreDialog()) {
        auto peers = convModel->peersForConversation(convId);
        auto selectedPeers = convModel->peersForConversation(selectedConvId);
        if (peers != selectedPeers)
            return;
    } else if (convId != selectedConvId)
        return;

    updateConversation(convId);
}

void
ConversationsAdapter::onBannedStatusChanged(const QString& uri, bool banned)
{
    Q_UNUSED(banned)
    auto& convInfo = lrcInstance_->getConversationFromPeerUri(uri);
    if (convInfo.uid.isEmpty())
        return;
    auto row = lrcInstance_->indexOf(convInfo.uid);
    const auto index = lrcInstance_->getCurrentConversationModel()->index(row, 0);
    Q_EMIT lrcInstance_->getCurrentConversationModel()->dataChanged(index, index);
    updateConversationFilterData();
    lrcInstance_->set_selectedConvUid();
}

void
ConversationsAdapter::updateConversation(const QString& convId)
{
    // Keep the category when an invitation becomes an accepted conversation.
    set_invitationsOnly(false);
    Q_EMIT conversationReady(convId);
    lrcInstance_->selectConversation(convId);
}

void
ConversationsAdapter::updateConversationFilterData()
{
    const auto model = lrcInstance_->getCurrentConversationModel();
    using Role = ConversationList::Role;
    int badges[4] {};
    int invitations[4] {};
    for (int row = 0; model && row < model->rowCount(); ++row) {
        const auto index = model->index(row, 0);
        if (index.data(Role::IsBanned).toBool() || index.data(Role::Uris).toStringList().isEmpty())
            continue;
        const auto category = ConversationListProxyModel::categoryForMode(
            static_cast<conversation::Mode>(index.data(Role::Mode).toInt()));
        if (index.data(Role::IsRequest).toBool()) {
            badges[category]++;
            invitations[category]++;
            if (category != ConversationListProxyModel::Feeds)
                invitations[ConversationListProxyModel::All]++;
        } else {
            const auto unread = index.data(Role::UnreadMessagesCount).toInt();
            badges[category] += unread;
            badges[ConversationListProxyModel::All] += unread;
        }
    }
    set_categoryBadgeCounts({badges[0], badges[1], badges[2], badges[3]});
    set_categoryInvitationCounts({invitations[0], invitations[1], invitations[2], invitations[3]});
    if (!model) {
        set_totalUnreadMessageCount(0);
        set_pendingRequestCount(0);
        return;
    }

    auto& accountInfo = lrcInstance_->getCurrentAccountInfo();
    int totalUnreadMessages {0};
    if (accountInfo.profileInfo.type != profile::Type::SIP) {
        auto& convModel = accountInfo.conversationModel;
        auto conversations = convModel->getFilteredConversations(FilterType::JAMI, false);
        conversations.for_each([&totalUnreadMessages](const conversation::Info& conversation) {
            totalUnreadMessages += conversation.unreadMessages;
        });
    }
    set_totalUnreadMessageCount(totalUnreadMessages);
    set_pendingRequestCount(accountInfo.conversationModel->pendingRequestCount());
    systemTray_->onNotificationCountChanged(lrcInstance_->notificationsCount());
}

void
ConversationsAdapter::setFilterAndSelect(const QString& filterString)
{
    selectFirst_ = true;
    setFilter(filterString);
}

void
ConversationsAdapter::setFilter(const QString& filterString)
{
    convModel_->setFilter(filterString);
    searchSrcModel_->setFilter(filterString);
    Q_EMIT textFilterChanged(filterString);
}

void
ConversationsAdapter::ignoreFiltering(const QVariant& hightlighted)
{
    convModel_->ignoreFiltering(hightlighted.toStringList());
}

QVariantMap
ConversationsAdapter::getConvInfoMap(const QString& convId)
{
    const auto& convInfo = lrcInstance_->getConversationFromConvUid(convId);
    if (convInfo.participants.empty())
        return {};
    QString peerUri {};
    QString bestId {};
    const auto& accountInfo = lrcInstance_->getAccountInfo(convInfo.accountId);
    if (convInfo.isCoreDialog()) {
        try {
            peerUri = accountInfo.conversationModel->peersForConversation(convId).at(0);
            bestId = accountInfo.contactModel->bestIdForContact(peerUri);
        } catch (...) {
        }
    }

    bool isAudioOnly {false};
    if (!convInfo.uid.isEmpty()) {
        auto* call = lrcInstance_->getCallInfoForConversation(convInfo);
        if (call) {
            isAudioOnly = call->isAudioOnly;
        }
    }
    bool callStackViewShouldShow {false};
    call::Status callState {};
    if (!convInfo.callId.isEmpty()) {
        const auto callDisplayInfo = ConversationsAdapterUtils::getCallDisplayInfo(
            lrcInstance_->getCallInfo(convInfo.callId, convInfo.accountId));
        callStackViewShouldShow = callDisplayInfo.callStackViewShouldShow;
        callState = callDisplayInfo.callState;
    }
    return {{"convId", convId},
            {"bestId", bestId},
            {"title", lrcInstance_->getCurrentConversationModel()->title(convId)},
            {"description", lrcInstance_->getCurrentConversationModel()->description(convId)},
            {"uri", peerUri},
            {"uris", accountInfo.conversationModel->peersForConversation(convId)},
            {"isSwarm", convInfo.isSwarm()},
            {"isRequest", convInfo.isRequest},
            {"needsSyncing", convInfo.needsSyncing},
            {"isAudioOnly", isAudioOnly},
            {"callState", static_cast<int>(callState)},
            {"callStackViewShouldShow", callStackViewShouldShow}};
}

ConversationModel*
ConversationsAdapter::conversationModelForAccount(const QString& accountId) const
{
    const auto& accounts = lrcInstance_->accountModel();
    if (!accounts.getAccountList().contains(accountId))
        return nullptr;
    return accounts.getAccountInfo(accountId).conversationModel.get();
}

QVariantMap
ConversationsAdapter::conversationMenuState(const QString& accountId, const QString& convId) const
{
    auto* model = conversationModelForAccount(accountId);
    const auto conversation = model ? model->getConversationForUid(convId) : std::nullopt;
    if (!conversation || conversation->get().isRequest)
        return {};

    const auto& info = conversation->get();
    const bool canMute = info.isSwarm() && !info.needsSyncing;
    return {{"canMute", canMute},
            {"muted", canMute && model->getConversationPreferences(convId).value("ignoreNotifications") == "true"},
            {"hasUnreadMessages", info.unreadMessages > 0}};
}

void
ConversationsAdapter::setConversationMuted(const QString& accountId, const QString& convId, bool muted)
{
    auto* model = conversationModelForAccount(accountId);
    const auto conversation = model ? model->getConversationForUid(convId) : std::nullopt;
    if (!conversation || conversation->get().isRequest || !conversation->get().isSwarm()
        || conversation->get().needsSyncing)
        return;

    auto preferences = model->getConversationPreferences(convId);
    preferences["ignoreNotifications"] = muted ? "true" : "false";
    model->setConversationPreferences(convId, preferences);
}

void
ConversationsAdapter::markConversationRead(const QString& accountId, const QString& convId)
{
    auto* model = conversationModelForAccount(accountId);
    const auto conversation = model ? model->getConversationForUid(convId) : std::nullopt;
    if (conversation && !conversation->get().isRequest && conversation->get().unreadMessages > 0)
        model->clearUnreadInteractions(convId);
}

void
ConversationsAdapter::restartConversation(const QString& convId)
{
    auto& accInfo = lrcInstance_->getCurrentAccountInfo();
    const auto& convInfo = lrcInstance_->getConversationFromConvUid(convId);
    if (convInfo.uid.isEmpty() || !convInfo.isCoreDialog()) {
        return;
    }

    // get the ONE_TO_ONE conv's peer uri
    auto peerUri = accInfo.conversationModel->peersForConversation(convId).at(0);

    // store a copy of the original contact so we can re-add them
    // Note: we set the profile::Type to TEMPORARY to invoke a full add
    // when calling ContactModel::addContact
    auto contactInfo = accInfo.contactModel->getContact(peerUri);
    contactInfo.profileInfo.type = profile::Type::TEMPORARY;

    Utils::oneShotConnect(accInfo.contactModel.get(),
                          &ContactModel::contactRemoved,
                          [this, &accInfo, contactInfo](const QString& peerUri) {
                              // setup a callback to select another ONE_TO_ONE conversation for this peer
                              // once the new conversation becomes ready
                              Utils::oneShotConnect(
                                  accInfo.conversationModel.get(),
                                  &ConversationModel::conversationReady,
                                  [this, peerUri, &accInfo](const QString& convId) {
                                      const auto& convInfo = lrcInstance_->getConversationFromConvUid(convId);
                                      // 3. filter for the correct contact-conversation and select it
                                      if (!convInfo.uid.isEmpty() && convInfo.isCoreDialog()
                                          && peerUri == accInfo.conversationModel->peersForConversation(convId).at(0)) {
                                          lrcInstance_->selectConversation(convId);
                                      }
                                  });

                              // 2. add the contact and await the conversationReady signal
                              accInfo.contactModel->addContact(contactInfo);
                          });

    // 1. remove the contact and await the contactRemoved signal
    accInfo.contactModel->removeContact(peerUri);
}

void
ConversationsAdapter::updateConversationTitle(const QString& convId, const QString& newTitle)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    if (!convModel)
        return;
    if (!convModel->isProfileUpdatePermitted(convId)) {
        qWarning() << "Not permitted to change the title of conversation" << convId;
        return;
    }
    QMap<QString, QString> details;
    details["title"] = newTitle;
    convModel->updateConversationInfos(convId, details);
}

void
ConversationsAdapter::popFrontError(const QString& convId)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    convModel->popFrontError(convId);
}

void
ConversationsAdapter::ignoreActiveCall(const QString& convId,
                                       const QString& id,
                                       const QString& uri,
                                       const QString& device)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    convModel->ignoreActiveCall(convId, id, uri, device);
}

void
ConversationsAdapter::updateConversationDescription(const QString& convId, const QString& newDescription)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    if (!convModel)
        return;
    if (!convModel->isProfileUpdatePermitted(convId)) {
        qWarning() << "Not permitted to change the description of conversation" << convId;
        return;
    }
    QMap<QString, QString> details;
    details["description"] = newDescription;
    convModel->updateConversationInfos(convId, details);
}

bool
ConversationsAdapter::canCall(const QString& convId) const
{
    auto* convModel = lrcInstance_->getCurrentConversationModel();
    return convModel && convModel->isCallPermitted(convId);
}

QString
ConversationsAdapter::dialogId(const QString& peerUri)
{
    auto& convInfo = lrcInstance_->getConversationFromPeerUri(peerUri);
    if (!convInfo.uid.isEmpty() && convInfo.isCoreDialog())
        return convInfo.uid;
    return {};
}

void
ConversationsAdapter::openDialogConversationWith(const QString& peerUri)
{
    auto& convInfo = lrcInstance_->getConversationFromPeerUri(peerUri);
    if (convInfo.uid.isEmpty() || !convInfo.isCoreDialog())
        return;
    lrcInstance_->selectConversation(convInfo.uid);
}

void
ConversationsAdapter::onCurrentAccountRemoved()
{
    // Unbind proxy model source models if there is no current account
    if (lrcInstance_->get_currentAccountId().isEmpty()) {
        convModel_->bindSourceModel(nullptr);
        searchModel_->bindSourceModel(nullptr);
        set_invitationsOnly(false);
        set_category(ConversationListProxyModel::All);
        updateConversationFilterData();
    }
}

void
ConversationsAdapter::connectConversationModel()
{
    // Signal connections
    auto model = lrcInstance_->getCurrentConversationModel();
    if (!model) {
        updateConversationFilterData();
        return;
    }

    auto connectObjectSignal = [this](auto obj, auto signal, auto slot) {
        connect(obj, signal, this, slot, Qt::UniqueConnection);
    };

    connectObjectSignal(model, &ConversationModel::modelChanged, &ConversationsAdapter::onModelChanged);
    connectObjectSignal(model, &ConversationModel::profileUpdated, &ConversationsAdapter::onProfileUpdated);
    connectObjectSignal(model, &ConversationModel::conversationUpdated, &ConversationsAdapter::onConversationUpdated);
    connectObjectSignal(model, &ConversationModel::conversationRemoved, &ConversationsAdapter::onConversationRemoved);
    connectObjectSignal(model, &ConversationModel::filterChanged, &ConversationsAdapter::onFilterChanged);
    connectObjectSignal(model, &ConversationModel::conversationCleared, &ConversationsAdapter::onConversationCleared);
    connectObjectSignal(model, &ConversationModel::searchStatusChanged, &ConversationsAdapter::onSearchStatusChanged);
    connectObjectSignal(model, &ConversationModel::searchResultUpdated, &ConversationsAdapter::onSearchResultUpdated);
    connectObjectSignal(model, &ConversationModel::searchResultEnded, &ConversationsAdapter::onSearchResultEnded);
    connectObjectSignal(model, &ConversationModel::conversationAdded, &ConversationsAdapter::onConversationAdded);
    connectObjectSignal(model, &ConversationModel::conversationReady, &ConversationsAdapter::onConversationReady);

    connectObjectSignal(lrcInstance_->getCurrentContactModel(),
                        &ContactModel::bannedStatusChanged,
                        &ConversationsAdapter::onBannedStatusChanged);

    model->setDraftProvider([this](const QString& convUid, const QString& accountId) -> QString {
        return lrcInstance_->getContentDraft(convUid, accountId)["text"].toString();
    });
    convModel_->bindSourceModel(model);
    searchSrcModel_.reset(new SearchResultsListModel(lrcInstance_));
    searchModel_->bindSourceModel(searchSrcModel_.get());

    updateConversationFilterData();
}

QString
ConversationsAdapter::createSwarm(const QString& title,
                                  const QString& description,
                                  const QString& avatar,
                                  const VectorString& participants)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    if (!convModel)
        return {};
    MapStringString details;
    if (!title.isEmpty())
        details["title"] = title;
    if (!description.isEmpty())
        details["description"] = description;
    if (!avatar.isEmpty())
        details["avatar"] = avatar;
    return convModel->createConversation(participants, details);
}

QString
ConversationsAdapter::createConversationFromConversations(const QString& title,
                                                          const QString& description,
                                                          const QString& avatar,
                                                          const QStringList& conversationIds,
                                                          bool isFeed,
                                                          bool inviteAllContacts,
                                                          bool silent)
{
    if (isFeed && inviteAllContacts)
        return createFeed(title, description, avatar, {}, true, silent);
    const auto participants = participantsFromConversations(conversationIds);
    if (!participants)
        return {};
    return isFeed ? createFeed(title, description, avatar, *participants, false, silent)
                  : createSwarm(title, description, avatar, *participants);
}

int
ConversationsAdapter::participantCountFromConversations(const QStringList& conversationIds) const
{
    const auto participants = participantsFromConversations(conversationIds);
    return participants ? static_cast<int>(participants->size()) : 0;
}

std::optional<VectorString>
ConversationsAdapter::participantsFromConversations(const QStringList& conversationIds) const
{
    const auto* model = lrcInstance_->getCurrentConversationModel();
    if (!model)
        return {};

    VectorString participants;
    QSet<QString> seen;
    for (const auto& id : conversationIds) {
        const auto conversation = model->getConversationForUid(id);
        if (!conversation)
            return {};
        const auto& info = conversation->get();
        if (info.isRequest || info.needsSyncing || info.mode == conversation::Mode::FEED || info.participants.isEmpty()
            || model->dataForItem(info, ConversationList::Role::IsBanned).toBool())
            return {};

        for (const auto& participant : info.participants) {
            if (!isActiveMember(participant.role))
                continue;
            if (participant.uri.isEmpty() || participant.uri == model->owner.profileInfo.uri
                || seen.contains(participant.uri))
                continue;
            seen.insert(participant.uri);
            participants.push_back(participant.uri);
        }
    }
    return participants;
}

QVariantMap
ConversationsAdapter::invitationCandidates(const QString& conversationId, const QStringList& sourceConversationIds) const
{
    const auto* model = lrcInstance_->getCurrentConversationModel();
    if (!model)
        return {};
    const auto conversation = model->getConversationForUid(conversationId);
    if (!conversation)
        return {};
    const auto& info = conversation->get();
    if (info.isCoreDialog() || info.isRequest || info.needsSyncing
        || !model->isActionPermitted(conversationId, permissions::Permission::AddMember))
        return {};

    QStringList lockedUris {model->owner.profileInfo.uri};
    for (const auto& participant : info.participants) {
        if (isActiveMember(participant.role) && !lockedUris.contains(participant.uri))
            lockedUris.push_back(participant.uri);
    }

    QStringList uris;
    const auto participants = participantsFromConversations(sourceConversationIds);
    if (participants) {
        for (const auto& uri : *participants) {
            if (!lockedUris.contains(uri))
                uris.push_back(uri);
        }
    }
    return {{"lockedUris", lockedUris}, {"uris", uris}};
}

bool
ConversationsAdapter::inviteToConversation(const QString& conversationId,
                                           const QStringList& sourceConversationIds,
                                           bool silent)
{
    auto* model = lrcInstance_->getCurrentConversationModel();
    if (!model)
        return false;
    const auto uris = invitationCandidates(conversationId, sourceConversationIds).value("uris").toStringList();
    if (uris.isEmpty())
        return false;
    for (const auto& uri : uris)
        model->addConversationMember(conversationId, uri, silent);
    return true;
}

QString
ConversationsAdapter::createFeed(const QString& title,
                                 const QString& description,
                                 const QString& avatar,
                                 const VectorString& participants,
                                 bool inviteAllContacts,
                                 bool silent)
{
    auto convModel = lrcInstance_->getCurrentConversationModel();
    if (!convModel) {
        qWarning() << Q_FUNC_INFO << "Cannot create feed without a conversation model";
        return {};
    }
    MapStringString details;
    if (!title.isEmpty())
        details["title"] = title;
    if (!description.isEmpty())
        details["description"] = description;
    if (!avatar.isEmpty())
        details["avatar"] = avatar;
    return convModel->createFeedConversation(participants, details, inviteAllContacts, silent);
}
