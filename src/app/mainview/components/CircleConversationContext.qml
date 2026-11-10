import QtQuick
import net.jami.Models 1.1
import net.jami.Constants 1.1

QtObject {
    id: root

    required property CircleModel circleModel
    readonly property string id: circleModel.channelId
    readonly property string title: (circleModel.channels.find(channel => channel.id === id) || {}).name || ""
    readonly property string description: (circleModel.circles.find(circle => circle.id === circleModel.circleId) || {}).name || ""
    readonly property color color: JamiTheme.buttonTintedBlue
    readonly property bool isCircleChannel: true
    readonly property bool isFeedMode: false
    readonly property bool readOnly: circleModel.loading || !circleModel.channelPermissions.includes("text")
    readonly property bool canSendText: !readOnly
    readonly property bool canSendFile: false
    readonly property bool canReplyText: false
    readonly property bool canReplyFile: false
    readonly property bool isSwarm: true
    readonly property bool isLegacy: false
    readonly property bool isCoreDialog: false
    readonly property bool isRequest: false
    readonly property bool needsSyncing: false
    readonly property bool isSip: false
    readonly property bool isBanned: false
    readonly property bool isTemporary: false
    readonly property bool isContact: false
    readonly property bool ignoreNotifications: false
    readonly property bool hasCall: false
    readonly property bool inCall: false
    readonly property string botOwner: ""
    readonly property string callId: ""
    readonly property string rdvAccount: ""
    readonly property string rdvDevice: ""
    readonly property string modeString: "circle"
    readonly property int callState: 0
    readonly property double joinedTimestamp: 0
    readonly property var activeCalls: []
    readonly property var errors: circleModel.error ? [circleModel.error] : []
    readonly property var backendErrors: errors
    readonly property bool allMessagesLoaded: !circleModel.hasMore
    readonly property var messageListModel: circleModel.messageListModel
    readonly property string lastSelfMessageId: (circleModel.messages.slice().reverse().find(message => message.author === circleModel.memberUri) || {}).id || ""
    readonly property QtObject members: QtObject {
        readonly property int count: root.circleModel.members.filter(member => member.state === "active").length
    }

    signal scrollTo(string messageId)
    signal newInteraction()
    signal moreMessagesLoaded(int requestId)
    signal fileCopied(string destination)
    signal needsHost()
    signal showSwarmDetails()

    function loadMoreMessages() {
        circleModel.loadMore();
    }

    function scrollToMsg(messageId) {
        scrollTo(messageId);
    }

    function sendMessage(body) {
        return circleModel.sendMessage(body);
    }

    function parseMessage(messageId, body, preview, linkColor, backgroundColor) {
        circleModel.parseMessage(messageId, body, preview, linkColor, backgroundColor);
    }

    readonly property Connections modelConnections: Connections {
        target: root.circleModel
        function onNewInteraction() { root.newInteraction(); }
        function onMoreMessagesLoaded(requestId) { root.moreMessagesLoaded(requestId); }
    }
}