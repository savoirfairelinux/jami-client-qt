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

#pragma once

#include "qmladapterbase.h"
#include "conversationlistproxymodel.h"
#include "searchresultslistmodel.h"

#include <QObject>
#include <QString>
#include <QQmlEngine>   // QML registration
#include <QApplication> // QML registration
#include <optional>

class SystemTray;

namespace lrc::api {
class ConversationModel;
}

class ConversationsAdapter final : public QmlAdapterBase
{
    Q_OBJECT
    QML_SINGLETON

    QML_PROPERTY(ConversationListProxyModel::Category, category)
    QML_PROPERTY(bool, invitationsOnly)
    QML_RO_PROPERTY(QVariantList, categoryBadgeCounts)
    QML_RO_PROPERTY(QVariantList, categoryInvitationCounts)
    QML_PROPERTY(int, totalUnreadMessageCount)
    QML_PROPERTY(int, pendingRequestCount)
    QML_RO_PROPERTY(QVariant, convListProxyModel)
    QML_RO_PROPERTY(QVariant, searchListProxyModel)

public:
    static ConversationsAdapter* create(QQmlEngine*, QJSEngine*)
    {
        return new ConversationsAdapter(qApp->property("SystemTray").value<SystemTray*>(),
                                        qApp->property("LRCInstance").value<LRCInstance*>(),
                                        qApp->property("ConvListProxyModel").value<ConversationListProxyModel*>(),
                                        qApp->property("ConvSearchListProxyModel").value<SelectableListProxyModel*>());
    }

    explicit ConversationsAdapter(SystemTray* systemTray,
                                  LRCInstance* instance,
                                  ConversationListProxyModel* convProxyModel,
                                  SelectableListProxyModel* searchProxyModel,
                                  QObject* parent = nullptr);
    ~ConversationsAdapter() = default;

public:
    void connectConversationModel();

    Q_INVOKABLE QString createSwarm(const QString& title,
                                    const QString& description,
                                    const QString& avatar,
                                    const VectorString& participants);
    Q_INVOKABLE QString createConversationFromConversations(const QString& title,
                                                            const QString& description,
                                                            const QString& avatar,
                                                            const QStringList& conversationIds,
                                                            bool isFeed,
                                                            bool inviteAllContacts = false,
                                                            bool silent = false);
    Q_INVOKABLE int participantCountFromConversations(const QStringList& conversationIds) const;
    Q_INVOKABLE QString createFeed(const QString& title,
                                   const QString& description,
                                   const QString& avatar,
                                   const VectorString& participants,
                                   bool inviteAllContacts = false,
                                   bool silent = false);
    Q_INVOKABLE QVariantMap invitationCandidates(const QString& conversationId,
                                                 const QStringList& sourceConversationIds) const;
    Q_INVOKABLE bool inviteToConversation(const QString& conversationId,
                                          const QStringList& sourceConversationIds,
                                          bool silent = false);
    Q_INVOKABLE void setFilter(const QString& filterString);
    Q_INVOKABLE void setFilterAndSelect(const QString& filterString);
    Q_INVOKABLE void ignoreFiltering(const QVariant& hightlighted);
    Q_INVOKABLE QVariantList quickSwitcherItems() const;
    Q_INVOKABLE QVariantMap getConvInfoMap(const QString& convId);
    Q_INVOKABLE QVariantMap conversationMenuState(const QString& accountId, const QString& convId) const;
    Q_INVOKABLE void setConversationMuted(const QString& accountId, const QString& convId, bool muted);
    Q_INVOKABLE void markConversationRead(const QString& accountId, const QString& convId);
    Q_INVOKABLE void restartConversation(const QString& convId);
    Q_INVOKABLE void updateConversationTitle(const QString& convId, const QString& newTitle);
    Q_INVOKABLE void popFrontError(const QString& convId);
    Q_INVOKABLE void ignoreActiveCall(const QString& convId,
                                      const QString& id,
                                      const QString& uri,
                                      const QString& device);
    Q_INVOKABLE void updateConversationDescription(const QString& convId, const QString& newDescription);

    Q_INVOKABLE QString dialogId(const QString& peerUri);
    // Whether the local account may start a call in the conversation.
    Q_INVOKABLE bool canCall(const QString& convId) const;
    Q_INVOKABLE void openDialogConversationWith(const QString& peerUri);
Q_SIGNALS:
    void showConversation(const QString& accountId, const QString& convUid);
    void showSearchStatus(const QString& status);
    void textFilterChanged(const QString& text);

    void navigateToWelcomePageRequested();
    void conversationReady(const QString& convId);

private Q_SLOTS:
    void onCurrentAccountRemoved();
    void onCurrentAccountIdChanged();

    // cross-account slots
    void onNewUnreadInteraction(const QString& accountId,
                                const QString& convUid,
                                const QString& interactionId,
                                const interaction::Info& interaction);
    void onNewReadInteraction(const QString& accountId, const QString& convUid, const QString& interactionId);
    void onNewTrustRequest(const QString& accountId, const QString& convId, const QString& peerUri, bool silent);
    void onTrustRequestTreated(const QString& accountId, const QString& peerUri);

    // per-account slots
    void onModelChanged();
    void onProfileUpdated(const QString&);
    void onConversationUpdated(const QString&);
    void onConversationRemoved(const QString&);
    void onFilterChanged();
    void onConversationCleared(const QString&);
    void onSearchStatusChanged(const QString&);
    void onSearchResultUpdated();
    void onSearchResultEnded();
    void onConversationAdded(const QString&);
    void onConversationReady(const QString&);
    void onBannedStatusChanged(const QString&, bool);

private:
    lrc::api::ConversationModel* conversationModelForAccount(const QString& accountId) const;
    std::optional<VectorString> participantsFromConversations(const QStringList& conversationIds) const;
    void updateConversation(const QString&);
    void updateConversationFilterData();

    SystemTray* systemTray_;

    ConversationListProxyModel* convModel_;
    QScopedPointer<SearchResultsListModel> searchSrcModel_;
    SelectableListProxyModel* searchModel_;

    std::atomic_bool selectFirst_ {false};
};
