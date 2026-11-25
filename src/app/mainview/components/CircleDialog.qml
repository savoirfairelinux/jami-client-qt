import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Jami as JamiStyle
import net.jami.Constants 1.1
import net.jami.Adapters 1.1
import "../../commoncomponents"

JamiStyle.Dialog {
    id: root
    objectName: "circleDialog"

    property var circleModel
    property string mode: "create"
    property string targetId: ""
    property string accountId: ""
    property string circleId: ""
    property var rule: ({
                            allow: [],
                            deny: []
                        })
    readonly property var groupPermissions: ["read-channel", "text", "text-reply", "reaction", "edit", "delete"]
    property string joiningId: ""
    property string initialAvatar: ""
    signal circleActivated(string circleId)

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(520, parent ? parent.width - 24 : 520)
    height: Math.min(implicitHeight, parent ? parent.height - 24 : implicitHeight)
    modal: true
    focus: true
    title: ({
                create: qsTr("Create a circle"),
                channel: qsTr("Create a channel"),
                rename: qsTr("Circle profile"),
                renameChannel: qsTr("Channel profile"),
                defaults: qsTr("Member permissions"),
                members: qsTr("Members"),
                requests: qsTr("Circle invitations"),
                archive: qsTr("Archive channel"),
                leave: qsTr("Leave circle"),
                ban: qsTr("Ban member"),
                unban: qsTr("Unban member")
            })[mode] || ""

    function prepare(nextMode, target) {
        mode = nextMode;
        targetId = target || "";
        accountId = circleModel.accountId;
        circleId = circleModel.circleId;
        joiningId = "";
        circleModel.clearError();
        nameInput.text = mode === "rename" ? circleModel.displayName(circleId, false) : mode
                                             === "renameChannel" ? circleModel.displayName(targetId,
                                                                                           true) : "";
        descriptionInput.text = mode === "rename" ? (circleModel.profile.description || "") : mode === "renameChannel"
                                ? ((circleModel.channels.find(channel => channel.id === targetId) || {}).description || "") : "";
        if (mode === "rename" || mode === "create") {
            UtilsAdapter.setTempCreationImageFromString(mode === "rename" ? (circleModel.profile.avatar || "") : "");
            initialAvatar = UtilsAdapter.tempCreationImage();
        }
        inviteInput.text = "";
        successorInput.text = "";
        customPermissions.checked = false;
        channelPreset.currentIndex = 0;
        rule = mode === "defaults" ? circleModel.defaults : {
                                         allow: groupPermissions,
                                         deny: []
                                     };
        open();
    }

    function setPermission(permission, choice) {
        const allow = (rule.allow || []).filter(value => value !== permission);
        const deny = (rule.deny || []).filter(value => value !== permission);
        if (choice === 1)
            allow.push(permission);
        else if (choice === 2)
            deny.push(permission);
        rule = {
            allow: allow,
            deny: deny
        };
    }

    function channelAccess() {
        switch (channelPreset.currentValue) {
        case "group":
            return {defaults: {allow: groupPermissions, deny: []}, roles: {}};
        case "feed":
            return {defaults: {allow: groupPermissions.filter(permission => permission !== "text"), deny: ["text"]}, roles: {}};
        case "custom":
            return {defaults: rule, roles: {}};
        default:
            return {};
        }
    }

    function submit() {
        let success = false;
        if (mode === "create") {
            const id = circleModel.createCircle(rule, nameInput.text);
            if (id) {
                const avatar = UtilsAdapter.tempCreationImage();
                if (!circleModel.updateProfile({description: descriptionInput.text, avatar: avatar}))
                    return;
                circleActivated(id);
                success = true;
            }
        } else if (mode === "channel") {
            const id = circleModel.createChannel(channelAccess(), nameInput.text);
            if (id) {
                success = circleModel.updateProfile({description: descriptionInput.text}, id);
            }
        } else if (mode === "rename") {
            const fields = {title: nameInput.text.trim(), description: descriptionInput.text};
            const avatar = UtilsAdapter.tempCreationImage();
            if (avatar !== initialAvatar)
                fields.avatar = avatar;
            success = circleModel.updateProfile(fields);
        } else if (mode === "renameChannel") {
            success = circleModel.updateProfile({title: nameInput.text.trim(), description: descriptionInput.text}, targetId);
        } else if (mode === "defaults") {
            success = circleModel.updateDefaults(rule);
        } else if (mode === "archive") {
            success = circleModel.archiveChannel(targetId);
        } else if (mode === "leave") {
            success = circleModel.leaveCircle(successorInput.text);
        } else if (mode === "ban") {
            success = circleModel.banMember(targetId);
        } else if (mode === "unban") {
            success = circleModel.unbanMember(targetId);
        }
        if (success)
            close();
    }

    Connections {
        target: root.circleModel
        function onChanged() {
            if (!root.opened)
                return;
            if (root.accountId !== root.circleModel.accountId) {
                root.close();
            } else if (root.mode === "requests" && root.joiningId && root.circleModel.circles.some(
                           circle => circle.id === root.joiningId)) {
                // Activating refreshes the model, which re-enters this handler.
                const joined = root.joiningId;
                root.joiningId = "";
                root.close();
                root.circleActivated(joined);
            } else if (root.mode !== "create" && root.mode !== "requests" && root.circleId
                       !== root.circleModel.circleId) {
                root.close();
            }
        }
    }

    contentItem: ScrollView {
        implicitHeight: contents.implicitHeight
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            id: contents
            width: root.availableWidth
            spacing: 14

            Label {
                Layout.fillWidth: true
                visible: nameInput.visible
                text: root.mode === "channel" || root.mode === "renameChannel" ? qsTr(
                                                                                     "Channel name") :
                                                                                 qsTr("Circle name")
                color: JamiTheme.textColor
                wrapMode: Text.Wrap
            }

            TextField {
                id: nameInput
                objectName: "circleNameInput"
                Layout.fillWidth: true
                visible: ["create", "channel", "rename", "renameChannel"].includes(root.mode)
                placeholderText: root.mode === "channel" ? qsTr("new-channel") : qsTr("My circle")
                Accessible.name: root.mode === "channel" || root.mode === "renameChannel" ? qsTr(
                                                                                                "Channel name") :
                                                                                            qsTr("Circle name")
                onAccepted: if (saveButton.enabled)
                                root.submit()
            }

            TextField {
                id: descriptionInput
                objectName: "circleDescriptionInput"
                Layout.fillWidth: true
                visible: nameInput.visible
                placeholderText: root.mode === "channel" || root.mode === "renameChannel" ? qsTr("Topic") : qsTr("Description")
                Accessible.name: placeholderText
            }

            PhotoboothView {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 96
                Layout.preferredHeight: 96
                visible: root.mode === "rename" || root.mode === "create"
                avatarSize: 96
                newItem: true
                imageId: "temp"
            }

            CheckBox {
                id: customPermissions
                visible: root.mode === "create"
                text: qsTr("Custom member permissions")
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.mode === "channel"

                Label {
                    id: channelPresetLabel
                    Layout.fillWidth: true
                    text: qsTr("Channel permissions")
                    color: JamiTheme.textColor
                }

                ComboBox {
                    id: channelPreset
                    objectName: "circleChannelPreset"
                    Accessible.name: channelPresetLabel.text
                    textRole: "label"
                    valueRole: "id"
                    model: [
                        {id: "inherit", label: qsTr("Inherit from circle")},
                        {id: "group", label: qsTr("Group")},
                        {id: "feed", label: qsTr("Feed")},
                        {id: "custom", label: qsTr("Custom")}
                    ]
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.mode === "defaults" || (root.mode === "create" && customPermissions.checked)
                         || (root.mode === "channel" && channelPreset.currentValue === "custom")
                spacing: 6
                Repeater {
                    model: root.circleModel ? root.circleModel.permissionOptions() : []
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: modelData.label
                            wrapMode: Text.Wrap
                            color: JamiTheme.textColor
                        }
                        ComboBox {
                            objectName: "circlePermissionChoice_" + modelData.id
                            Layout.preferredWidth: 130
                            model: [qsTr("Not granted"), qsTr("Allow"), qsTr("Deny")]
                            currentIndex: (root.rule.deny || []).includes(modelData.id) ? 2 : (
                                                                                              root.rule.allow
                                                                                              || []).includes(
                                                                                              modelData.id)
                                                                                          ? 1 : 0
                            Accessible.name: modelData.label
                            onActivated: index => root.setPermission(modelData.id, index)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.mode === "members" && root.circleModel
                         && root.circleModel.permissions.includes("add-member")
                TextField {
                    id: inviteInput
                    objectName: "circleInviteInput"
                    Layout.fillWidth: true
                    placeholderText: qsTr("Jami ID")
                    Accessible.name: qsTr("Member Jami ID")
                    onAccepted: if (text.trim() && root.circleModel.inviteMember(text))
                                    clear()
                }
                NewIconButton {
                    iconSize: 24
                    iconSource: JamiResources.add_people_24dp_svg
                    toolTipText: qsTr("Invite member")
                    enabled: inviteInput.text.trim().length > 0
                    onClicked: if (root.circleModel.inviteMember(inviteInput.text))
                                   inviteInput.clear()
                }
            }

            Repeater {
                model: root.mode === "members" && root.circleModel ? root.circleModel.members : []
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Label {
                            Layout.fillWidth: true
                            text: modelData.uri
                            elide: Text.ElideMiddle
                            color: JamiTheme.textColor
                            font.pixelSize: 13
                        }
                        Label {
                            text: modelData.admin === "true" ? qsTr("Administrator") : ({
                                                                                            active: qsTr(
                                                                                                        "Member"),
                                                                                            invited: qsTr(
                                                                                                         "Invited"),
                                                                                            left: qsTr(
                                                                                                      "Left"),
                                                                                            banned: qsTr(
                                                                                                        "Banned")
                                                                                        })[modelData.state]
                                                               || ""
                            color: JamiTheme.buttonTintedGreyHovered
                            font.pixelSize: 12
                        }
                    }
                    NewIconButton {
                        visible: modelData.canBan || modelData.canUnban
                        iconSize: 24
                        iconSource: modelData.canUnban ? JamiResources.add_people_24dp_svg :
                                                         JamiResources.round_close_24dp_svg
                        toolTipText: modelData.canUnban ? qsTr("Unban member") : qsTr("Ban member")
                        onClicked: root.prepare(modelData.canUnban ? "unban" : "ban", modelData.uri)
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                visible: root.mode === "requests" && root.circleModel &&
                         !root.circleModel.requests.length

                text: qsTr("No pending invitations")
                color: JamiTheme.textColor
            }

            Repeater {
                model: root.mode === "requests" && root.circleModel ? root.circleModel.requests : []
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: modelData.name || root.circleModel.displayName(modelData.id, false)
                        elide: Text.ElideRight
                        color: JamiTheme.textColor
                        font.bold: true
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("From %1").arg(modelData.from)
                        elide: Text.ElideMiddle
                        color: JamiTheme.textColor
                    }
                    RowLayout {
                        NewMaterialButton {
                            objectName: "joinCircleRequestButton"
                            text: qsTr("Join")
                            iconSource: JamiResources.add_24dp_svg
                            enabled: !root.circleModel.pendingRequestId
                            onClicked: {
                                root.joiningId = modelData.id;
                                root.circleModel.acceptRequest(modelData.id);
                            }
                        }
                        NewMaterialButton {
                            text: qsTr("Decline")
                            enabled: !root.circleModel.pendingRequestId
                            onClicked: root.circleModel.declineRequest(modelData.id)
                        }
                        BusyIndicator {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            running: root.circleModel.pendingRequestId === modelData.id
                            visible: running
                        }
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                visible: ["archive", "leave", "ban", "unban"].includes(root.mode)
                text: root.mode === "archive" ? qsTr("Archive #%1? This cannot be undone.").arg(
                                                    root.circleModel.displayName(root.targetId,
                                                                                 true)) : root.mode
                                                === "leave" ? (root.circleModel
                                                               && root.circleModel.administrator
                                                               ? qsTr("Choose a successor's Jami ID, or leave it empty to end this circle for everyone.") :
                                                                 qsTr("Leave this circle?")) :
                                                              root.mode === "ban" ? qsTr(
                                                                                        "Ban %1?").arg(
                                                                                        root.targetId) :
                                                                                    qsTr("Unban %1?").arg(
                                                                                        root.targetId)
                wrapMode: Text.Wrap
                color: JamiTheme.textColor
            }

            TextField {
                id: successorInput
                Layout.fillWidth: true
                visible: root.mode === "leave" && root.circleModel && root.circleModel.administrator
                placeholderText: qsTr("Successor's Jami ID (optional)")
                Accessible.name: placeholderText
            }

            Label {
                Layout.fillWidth: true
                text: root.circleModel ? root.circleModel.error : ""
                visible: text.length > 0
                wrapMode: Text.Wrap
                color: JamiTheme.textColor
            }
        }
    }

    footer: RowLayout {
        spacing: 8
        NewMaterialButton {
            Layout.fillWidth: true
            Layout.leftMargin: root.dialogPadding
            Layout.bottomMargin: root.dialogPadding
            text: ["members", "requests"].includes(root.mode) ? qsTr("Close") : qsTr("Cancel")
            onClicked: root.close()
        }
        NewMaterialButton {
            id: saveButton
            objectName: "saveCircleButton"
            Layout.fillWidth: true
            Layout.rightMargin: root.dialogPadding
            Layout.bottomMargin: root.dialogPadding
            visible: !["members", "requests"].includes(root.mode)
            text: root.mode === "create" || root.mode === "channel" ? qsTr("Create") : root.mode === "archive" ? qsTr(
                                                                                                                     "Archive") :
                                                                                                                 root.mode
                                                                                                                 === "leave"
                                                                                                                 ? (root.circleModel
                                                                                                                    && root.circleModel.administrator
                                                                                                                    && !successorInput.text.trim(
                                                                                                                        ) ? qsTr("End circle") :
                                                                                                                            qsTr("Leave")) :
                                                                                                                   root.mode
                                                                                                                   === "ban"
                                                                                                                   ? qsTr("Ban") :
                                                                                                                     root.mode
                                                                                                                     === "unban"
                                                                                                                     ? qsTr("Unban") :
                                                                                                                       qsTr("Save")
            filledButton: true
            enabled: root.circleModel && root.circleModel.accountId !== "" && (!["create", "channel",
                                                                                 "rename", "renameChannel"].includes(
                                                                                   root.mode)
                                                                               || nameInput.text.trim(
                                                                                   ).length > 0)
            onClicked: root.submit()
        }
    }
}
