import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts

import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../commoncomponents"

ItemDelegate {
    id: root

    required property var model
    required property string conversationId

    readonly property string memberUri: model.MemberUri
    readonly property int memberRole: model.MemberRole
    readonly property bool isSelf: memberUri === CurrentAccount.uri
    readonly property string knownId: isSelf ? CurrentAccount.registeredName
        : CurrentAccount.id ? UtilsAdapter.getBestIdForUri(CurrentAccount.id, memberUri) : ""
    property string lookedUpName
    readonly property string jamiId: knownId && knownId !== memberUri ? knownId : lookedUpName || memberUri
    readonly property string primaryName: (isSelf ? CurrentAccount.bestName : UtilsAdapter.getContactDisplayName(CurrentAccount.id, memberUri)) || jamiId
    readonly property string secondaryName: primaryName !== jamiId ? jamiId : ""
    readonly property string roleLabel: {
        switch (memberRole) {
        case Member.Role.ADMIN:
            return JamiStrings.administrator;
        case Member.Role.INVITED:
            return JamiStrings.invited;
        case Member.Role.BANNED:
            return JamiStrings.blocked;
        default:
            return "";
        }
    }

    objectName: "swarmMemberRow"
    padding: 6
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.name: primaryName
    Accessible.description: roleLabel

    onClicked: contextMenu.showContactDetails()
    Keys.onReturnPressed: contextMenu.showContactDetails()
    Keys.onEnterPressed: contextMenu.showContactDetails()

    Component.onCompleted: {
        if (!isSelf && jamiId === memberUri && CurrentAccount.id)
            NameDirectory.lookupAddress(CurrentAccount.id, memberUri);
    }

    Connections {
        target: NameDirectory
        enabled: !root.isSelf
        function onRegisteredNameFound(status, address, registeredName) {
            if (address === root.memberUri && status === NameDirectory.LookupStatus.SUCCESS)
                root.lookedUpName = registeredName;
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (eventPoint) => {
            contextMenu.x = eventPoint.position.x;
            contextMenu.y = eventPoint.position.y;
            contextMenu.openMenu();
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier)) {
            contextMenu.x = width / 2;
            contextMenu.y = height / 2;
            contextMenu.openMenu();
            event.accepted = true;
        }
    }

    background: Rectangle {
        radius: height / 2
        color: root.hovered || root.visualFocus || root.down ? JamiTheme.swarmMemberHighlightColor : JamiTheme.transparentColor
    }

    contentItem: RowLayout {
        spacing: 8

        Avatar {
            Layout.preferredWidth: JamiTheme.smartListAvatarSize
            Layout.preferredHeight: JamiTheme.smartListAvatarSize
            imageId: root.isSelf ? CurrentAccount.id : root.memberUri
            mode: root.isSelf ? Avatar.Mode.Account : Avatar.Mode.Contact
            presenceStatus: UtilsAdapter.getContactPresence(CurrentAccount.id, root.memberUri)
            showPresenceIndicator: presenceStatus > 0
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            IdentityLine {
                objectName: "primaryMemberIdentity"
                text: root.primaryName
                showJamiIdIcon: root.secondaryName === ""
                textColor: JamiTheme.primaryForegroundColor
            }

            IdentityLine {
                objectName: "secondaryMemberIdentity"
                visible: root.secondaryName !== ""
                text: root.secondaryName
                showJamiIdIcon: true
                textColor: JamiTheme.swarmMemberSecondaryTextColor
                fontSize: JamiTheme.smallFontSize
            }
        }

        JamiChip {
            Layout.maximumWidth: root.availableWidth / 2
            visible: root.roleLabel !== ""
            activeFocusOnTab: false
            chipSize: JamiChip.Size.Small
            text: root.roleLabel
            toolTipText: text
            leadingIconSource: root.memberRole === Member.Role.ADMIN ? JamiResources.member_crown_24dp_svg
                             : root.memberRole === Member.Role.INVITED ? JamiResources.mail_24dp_svg
                             : JamiResources.block_black_24dp_svg
            color: root.memberRole === Member.Role.ADMIN ? JamiTheme.swarmAdminBadgeColor
                 : root.memberRole === Member.Role.BANNED ? JamiTheme.buttonTintedRedPressed
                 : JamiTheme.tintedBlue
            filledTextColor: root.memberRole === Member.Role.ADMIN ? Qt.rgba(0, 0, 0, 0.87)
                           : root.memberRole === Member.Role.BANNED ? JamiTheme.whiteColor
                           : JamiTheme.primaryTextColor
        }
    }

    SwarmParticipantContextMenu {
        id: contextMenu
        conversationId: root.conversationId
        participantUri: root.memberUri
        memberRole: root.memberRole
        participantName: root.primaryName
        participantJamiId: root.jamiId
    }

    component IdentityLine: RowLayout {
        id: line

        required property string text
        required property bool showJamiIdIcon
        required property color textColor
        property real fontSize: JamiTheme.textFontSize

        Layout.fillWidth: true
        spacing: 4

        IconImage {
            visible: line.showJamiIdIcon
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            source: JamiResources.jami_id_logo_new_24dp_svg
            color: line.textColor
        }

        Label {
            Layout.fillWidth: true
            text: line.text
            textFormat: Text.PlainText
            color: line.textColor
            font.pointSize: line.fontSize
            elide: Text.ElideRight

            HoverHandler {
                id: labelHover
            }

            ToolTip.visible: truncated && labelHover.hovered
            ToolTip.text: text
            ToolTip.delay: Qt.styleHints.mousePressAndHoldInterval
        }
    }
}
