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
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts

import net.jami.Constants 1.1
import net.jami.Adapters 1.1
import net.jami.Models 1.1
import "../../commoncomponents"

BaseModalDialog {
    id: root

    property string convId
    property bool allowStartConversation: false
    property string peerUri: convId && CurrentAccount.id ? UtilsAdapter.getPeerUri(CurrentAccount.id, convId) : ""
    property string aliasText: peerUri && CurrentAccount.id ? UtilsAdapter.getBestNameForUri(CurrentAccount.id, peerUri) : ""
    property string registeredNameText: {
        if (!peerUri || !CurrentAccount.id)
            return "";
        return peerUri === CurrentAccount.uri ? CurrentAccount.registeredName : UtilsAdapter.getBestIdForUri(CurrentAccount.id, peerUri);
    }

    readonly property string registeredName: registeredNameText === peerUri ? "" : registeredNameText
    readonly property bool isSip: CurrentAccount.type === Profile.Type.SIP
    readonly property bool isContact: peerUri !== "" && UtilsAdapter.isContact(CurrentAccount.id, peerUri)
    readonly property var addedTs: isContact ? UtilsAdapter.getContactAddedTime(CurrentAccount.id, peerUri) : 0
    property bool canEditLists: false
    property var contactTags: []
    property string listError: ""

    titleText: JamiStrings.contactDetails
    title: titleText
    maximumPopupWidth: 420
    width: Math.min(maximumPopupWidth, parent ? parent.width : maximumPopupWidth)
    height: Math.min(implicitHeight, parent ? parent.height : implicitHeight)

    function refreshContactLists() {
        canEditLists = isContact && convId !== "" && ContactAdapter.canTagContact(convId);
        contactTags = canEditLists ? ContactAdapter.getContactTags(convId) : [];
    }

    onAboutToShow: refreshContactLists()

    Connections {
        target: LRCInstance

        function onCurrentAccountIdChanged() {
            root.close();
        }
    }

    component IdentityRow: ColumnLayout {
        id: identity

        required property string label
        required property string value
        required property string leadingIcon
        required property string copyLabel
        property alias valueObjectName: valueText.objectName
        property bool monospace: false

        spacing: 2

        Label {
            text: identity.label
            color: JamiTheme.faddedFontColor
            font.pointSize: JamiTheme.smallFontSize
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            IconImage {
                Layout.preferredWidth: JamiTheme.iconButtonSmall
                Layout.preferredHeight: JamiTheme.iconButtonSmall
                source: identity.leadingIcon
                color: JamiTheme.iconButtonNeutralColor
            }

            TextEdit {
                id: valueText

                Layout.fillWidth: true
                text: identity.value
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.WrapAnywhere
                color: JamiTheme.textColor
                font.family: identity.monospace ? JamiTheme.ubuntuMonoFontFamily : JamiTheme.ubuntuFontFamily
                font.pointSize: JamiTheme.textFontSize
                readOnly: true
                selectByMouse: true
                Accessible.name: identity.label

                LineEditContextMenu {
                    id: contextMenu
                    lineEditObj: valueText
                    selectOnly: true
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => contextMenu.openMenuAt(mouse)
                }
            }

            NewIconButton {
                objectName: valueText.objectName + "Copy"
                iconSize: JamiTheme.iconButtonSmall
                iconSource: JamiResources.content_copy_24dp_svg
                toolTipText: identity.copyLabel
                Accessible.name: toolTipText
                onClicked: UtilsAdapter.setClipboardText(identity.value)
            }
        }
    }

    component ListChip: JamiChip {
        chipSize: JamiChip.Size.Small
    }

    popupContent: ColumnLayout {
        id: profileContent

        width: root.availableWidth
        spacing: 12

        Binding {
            target: root.contentItem
            property: "contentHeight"
            value: profileContent.implicitHeight
        }

        RowLayout {
            id: images

            readonly property real imageSize: Math.max(0, Math.min(120, (root.availableWidth - spacing) / 2))
            Layout.alignment: Qt.AlignHCenter
            spacing: 16

            Avatar {
                Layout.preferredWidth: images.imageSize
                Layout.preferredHeight: images.imageSize
                imageId: root.convId || root.peerUri
                mode: root.convId ? Avatar.Mode.Conversation : Avatar.Mode.Contact
                showPresenceIndicator: false
            }

            Rectangle {
                Layout.preferredWidth: images.imageSize
                Layout.preferredHeight: images.imageSize
                visible: root.peerUri !== ""
                color: JamiTheme.whiteColor
                radius: 5

                Image {
                    objectName: "contactQrImage"
                    anchors.fill: parent
                    anchors.margins: 6
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                    source: root.peerUri ? "image://qrImage/raw_" + root.peerUri : ""
                    sourceSize.width: Math.max(1, width)
                    sourceSize.height: Math.max(1, height)
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: text !== "" && text !== root.peerUri && text !== root.registeredName
            text: root.aliasText
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            color: JamiTheme.textColor
            font.pointSize: JamiTheme.settingsFontSize
            font.bold: true
        }

        IdentityRow {
            Layout.fillWidth: true
            visible: value !== ""
            label: root.isSip ? JamiStrings.identifier : JamiStrings.jamiId
            value: root.isSip ? root.peerUri : root.registeredName || root.peerUri
            valueObjectName: "contactJamiId"
            leadingIcon: root.isSip ? JamiResources.person_24dp_svg : JamiResources.jami_id_logo_new_24dp_svg
            copyLabel: !root.isSip && root.registeredName ? JamiStrings.copyUsername : JamiStrings.copy
            monospace: root.isSip || root.registeredName === ""
        }

        IdentityRow {
            Layout.fillWidth: true
            visible: !root.isSip && root.registeredName !== "" && value !== ""
            label: JamiStrings.fingerprint
            value: root.peerUri
            valueObjectName: "contactFingerprint"
            leadingIcon: JamiResources.fingerprint_24dp_svg
            copyLabel: JamiStrings.copyFingerprint
            monospace: true
        }

        RowLayout {
            objectName: "contactDatesControl"
            Layout.fillWidth: true
            visible: root.addedTs > 0

            Label {
                Layout.fillWidth: true
                text: JamiStrings.contactAddedOn
                color: JamiTheme.faddedFontColor
                font.pointSize: JamiTheme.smallFontSize
            }

            Label {
                text: root.addedTs > 0 ? UtilsAdapter.formatTimestamp(root.addedTs) : ""
                color: JamiTheme.textColor
                font.pointSize: JamiTheme.smallFontSize
            }
        }

        Flow {
            id: contactListsFlow

            Layout.fillWidth: true
            visible: root.canEditLists && root.contactTags.length > 0
            spacing: 4

            onPositioningComplete: {
                // Offset each wrapped row without changing Flow's layout coordinates.
                const chips = children.filter(child => child instanceof ListChip);
                let first = 0;
                while (first < chips.length) {
                    const start = chips[first];
                    let left = start.x;
                    let right = start.x + start.width;
                    let end = first + 1;
                    while (end < chips.length) {
                        const chip = chips[end];
                        if (chip.y !== start.y)
                            break;
                        left = Math.min(left, chip.x);
                        right = Math.max(right, chip.x + chip.width);
                        end++;
                    }
                    for (let i = first; i < end; i++)
                        chips[i].centerOffset = (width - left - right) / 2;
                    first = end;
                }
            }

            Repeater {
                model: root.contactTags

                delegate: ListChip {
                    property real centerOffset: 0

                    objectName: "contactListChip_" + modelData
                    text: modelData
                    width: Math.min(implicitWidth, contactListsFlow.width)
                    toolTipText: text
                    iconSource: JamiResources.cancel_24dp_svg
                    iconButtonToolTipText: JamiStrings.removeFromList.arg(modelData)
                    transform: Translate { x: centerOffset }
                    onIconClicked: {
                        const tags = root.contactTags.filter(tag => tag !== modelData);
                        root.listError = ContactAdapter.setContactTags(root.convId, tags) ? "" : JamiStrings.listsSaveFailed;
                        root.refreshContactLists();
                    }
                }
            }
        }

        ListChip {
            objectName: "addToListChip"
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: profileContent.width
            visible: root.canEditLists
            text: JamiStrings.addToList
            leadingIconSource: JamiResources.add_24dp_svg
            clickable: true
            variant: JamiChip.Variant.NeutralOutlined
            onClicked: {
                root.listError = "";
                const picker = viewCoordinator.presentDialog(appWindow, "mainview/components/ContactListsDialog.qml", {
                    "conversationId": root.convId
                });
                picker.closed.connect(root.refreshContactLists);
            }
        }

        NewMaterialButton {
            Layout.alignment: Qt.AlignHCenter
            visible: root.allowStartConversation
            text: JamiStrings.startConversation
            filledButton: true
            onClicked: {
                root.close();
                ConversationsAdapter.setFilterAndSelect(root.peerUri);
            }
        }

        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.listError
            wrapMode: Text.Wrap
            color: JamiTheme.textColor
        }
    }
}
