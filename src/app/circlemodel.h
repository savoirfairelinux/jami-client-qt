#pragma once

#include <QAbstractItemModel>
#include <QColor>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

namespace lrc::api {
class MessageListModel;
}
class FilteredMsgListModel;
class MessageParser;

class CircleModel : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString accountId READ accountId WRITE setAccountId NOTIFY changed)
    Q_PROPERTY(QString memberUri READ memberUri WRITE setMemberUri NOTIFY changed)
    Q_PROPERTY(QString circleId READ circleId NOTIFY changed)
    Q_PROPERTY(QString channelId READ channelId NOTIFY changed)
    Q_PROPERTY(QVariantList circles READ circles NOTIFY changed)
    Q_PROPERTY(QVariantList requests READ requests NOTIFY changed)
    Q_PROPERTY(QVariantList members READ members NOTIFY changed)
    Q_PROPERTY(QVariantList channels READ channels NOTIFY changed)
    Q_PROPERTY(QVariantList messages READ messages NOTIFY changed)
    Q_PROPERTY(QAbstractItemModel* messageListModel READ messageListModel CONSTANT)
    Q_PROPERTY(QVariantMap defaults READ defaults NOTIFY changed)
    Q_PROPERTY(QStringList permissions READ permissions NOTIFY changed)
    Q_PROPERTY(QStringList channelPermissions READ channelPermissions NOTIFY changed)
    Q_PROPERTY(bool administrator READ administrator NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
    Q_PROPERTY(bool hasMore READ hasMore NOTIFY changed)
    Q_PROPERTY(QString pendingRequestId READ pendingRequestId NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit CircleModel(QObject* parent = nullptr);
    QString accountId() const
    {
        return accountId_;
    }
    QString memberUri() const
    {
        return memberUri_;
    }
    QString circleId() const
    {
        return circleId_;
    }
    QString channelId() const
    {
        return channelId_;
    }
    QVariantList circles() const
    {
        return circles_;
    }
    QVariantList requests() const
    {
        return requests_;
    }
    QVariantList members() const
    {
        return members_;
    }
    QVariantList channels() const
    {
        return channels_;
    }
    QVariantList messages() const
    {
        return messages_;
    }
    QVariantMap defaults() const
    {
        return policy_["defaults"].toObject().toVariantMap();
    }
    QStringList permissions() const
    {
        return effectivePermissions(policy_, memberUri_);
    }
    QStringList channelPermissions() const;
    QAbstractItemModel* messageListModel() const;
    bool administrator() const;
    bool loading() const
    {
        return loading_;
    }
    bool hasMore() const
    {
        return hasMore_;
    }
    QString pendingRequestId() const
    {
        return pendingRequestId_;
    }
    QString error() const
    {
        return error_;
    }
    void setAccountId(const QString& accountId);
    void setMemberUri(const QString& memberUri);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void selectCircle(const QString& circleId);
    Q_INVOKABLE void selectChannel(const QString& channelId);
    Q_INVOKABLE QString createCircle(const QVariantMap& defaults);
    Q_INVOKABLE QString createChannel(const QVariantMap& access = {});
    Q_INVOKABLE bool updateDefaults(const QVariantMap& rule);
    Q_INVOKABLE bool inviteMember(const QString& uri);
    Q_INVOKABLE bool banMember(const QString& uri);
    Q_INVOKABLE bool unbanMember(const QString& uri);
    Q_INVOKABLE bool archiveChannel(const QString& channelId);
    Q_INVOKABLE bool leaveCircle(const QString& successor = {});
    Q_INVOKABLE void acceptRequest(const QString& circleId);
    Q_INVOKABLE void declineRequest(const QString& circleId);
    Q_INVOKABLE void loadMore();
    Q_INVOKABLE bool sendMessage(const QString& body);
    Q_INVOKABLE void parseMessage(
        const QString& id, const QString& body, bool preview, const QColor& linkColor, const QColor& backgroundColor);
    Q_INVOKABLE QVariantList permissionOptions() const;
    Q_INVOKABLE void clearError();
    Q_INVOKABLE QString displayName(const QString& id, bool channel = false) const;
    Q_INVOKABLE void setDisplayName(const QString& id, const QString& name, bool channel = false);

    static QStringList effectivePermissions(const QJsonObject& policy,
                                            const QString& uri,
                                            const QString& channelId = {});

Q_SIGNALS:
    void changed();
    void newInteraction();
    void moreMessagesLoaded(quint32 requestId);

private:
    bool result(bool success, const QString& message);
    void resetChannel();
    void appendMessage(const QVariantMap& message);
    QString accountId_;
    QString memberUri_;
    QString circleId_;
    QString channelId_;
    QString error_;
    QString pendingRequestId_;
    QJsonObject policy_;
    QVariantList circles_;
    QVariantList requests_;
    QVariantList members_;
    QVariantList channels_;
    QVariantList messages_;
    QHash<QString, QString> selectedChannels_;
    lrc::api::MessageListModel* messageModel_;
    FilteredMsgListModel* filteredMessages_;
    MessageParser* messageParser_;
    quint32 loadRequest_ = 0;
    bool loading_ = false;
    bool hasMore_ = false;
    QTimer joinTimeout_;
    QTimer requestTimeout_;
};
