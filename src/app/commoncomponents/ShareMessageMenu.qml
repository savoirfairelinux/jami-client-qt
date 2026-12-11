/*
 * Copyright (C) 2024-2026 Savoir-faire Linux Inc.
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
import QtQuick.Layouts
import net.jami.Constants 1.1
import net.jami.Adapters 1.1
import net.jami.Models 1.1
import "../mainview/components"

BaseModalDialog {
    id: mainMenu

    titleText: JamiStrings.share
    title: titleText
    implicitWidth: parent ? Math.min(400, Math.max(0, parent.width - 32)) : 400
    height: Math.min(parent.height * 0.7, Math.max(0, parent.height - 64))

    required property var viewCoordinator
    property string msgBody: ""
    property int type: Interaction.Type.INVALID
    property string transferName: ""
    property color messageColor: JamiTheme.messageInBgColor
    readonly property bool composing: type === Interaction.Type.INVALID

    onOpened: picker.focusSearch()

    readonly property Component attachmentPicker: Component {
        JamiFileDialog {
            id: fileDialog
            mode: JamiFileDialog.Mode.OpenFiles
            nameFilters: [JamiStrings.allFiles]

            onFilesAccepted: function (files) {
                for (const file of files)
                    attachments.filesToSendListModel.addToPending(UtilsAdapter.getAbsPath(decodeURIComponent(file)));
                fileDialog.destroy();
            }
            onRejected: fileDialog.destroy()
        }
    }

    Connections {
        target: LRCInstance

        function onCurrentAccountIdChanged() {
            mainMenu.close();
        }

        function onCurrentAccountRemoved() {
            mainMenu.close();
        }
    }

    Connections {
        target: CurrentConversation

        function onIdChanged() {
            mainMenu.close();
        }
    }

    contentItem: GridLayout {
        id: shareContent
        columns: 3

        ConversationPicker {
            id: picker
            objectName: "conversationPicker"

            Layout.columnSpan: 3
            Layout.fillWidth: true
            Layout.fillHeight: true

            viewCoordinator: mainMenu.viewCoordinator
            forSharing: true
        }

        Rectangle {
            visible: !mainMenu.composing
            Layout.columnSpan: 3
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: JamiTheme.menuSeparatorColor
        }

        Label {
            objectName: "sharedMessagePreview"
            visible: !mainMenu.composing

            Layout.columnSpan: 3
            Layout.alignment: Qt.AlignLeft
            Layout.maximumWidth: shareContent.width

            leftPadding: 12
            rightPadding: 12
            topPadding: 8
            bottomPadding: 8
            font.pointSize: JamiTheme.mediumFontSize
            text: {
                if (mainMenu.composing)
                    return "";
                return mainMenu.type === Interaction.Type.TEXT ? mainMenu.msgBody
                                                               : mainMenu.transferName || UtilsAdapter.fileName(mainMenu.msgBody);
            }
            textFormat: Text.PlainText
            maximumLineCount: 1
            elide: Text.ElideRight
            color: UtilsAdapter.luma(mainMenu.messageColor) ? JamiTheme.chatviewTextColorLight
                                                           : JamiTheme.chatviewTextColorDark

            background: MessageBubble {
                color: mainMenu.messageColor
                radius: JamiTheme.messageBubbleRadius
            }
        }

        FilesToSendContainer {
            id: attachments
            objectName: "shareMessageAttachments"
            visible: mainMenu.composing && filesToSendCount > 0
            color: JamiTheme.transparentColor

            Layout.columnSpan: 3
            Layout.fillWidth: true
            Layout.preferredHeight: JamiTheme.layoutWidthFileTransfer
        }

        NewIconButton {
            objectName: "shareMessageAttachButton"
            visible: mainMenu.composing
            Layout.alignment: Qt.AlignVCenter

            iconSource: JamiResources.attached_file_24dp_svg
            iconSize: JamiTheme.iconButtonMedium
            toolTipText: JamiStrings.addAttachments
            Accessible.name: toolTipText

            onClicked: attachmentPicker.createObject(mainMenu.contentItem).open()
        }

        Flickable {
            id: commentField
            objectName: "shareMessageCommentField"

            Layout.columnSpan: mainMenu.composing ? 1 : 2
            Layout.fillWidth: true
            Layout.minimumHeight: JamiTheme.chatViewFooterButtonSize
            Layout.preferredHeight: Math.ceil(messageInput.contentHeight) + messageInput.topPadding + messageInput.bottomPadding
            Layout.maximumHeight: Math.max(JamiTheme.chatViewFooterButtonSize,
                                           Math.ceil(commentFont.lineSpacing * 4) + messageInput.topPadding + messageInput.bottomPadding)

            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ScrollBar.vertical: JamiScrollBar {
                attachedFlickableMoving: commentField.moving
                topPadding: 14
                bottomPadding: topPadding
                rightPadding: 12
            }

            FontMetrics {
                id: commentFont
                font: messageInput.font
            }

            TextArea.flickable: TextArea {
                id: messageInput
                objectName: "shareMessageComment"

                leftPadding: 20
                rightPadding: leftPadding
                topPadding: 6
                bottomPadding: 6
                verticalAlignment: Text.AlignVCenter

                placeholderText: mainMenu.composing ? JamiStrings.writeSomething : JamiStrings.addAComment
                placeholderTextColor: JamiTheme.messageBarPlaceholderTextColor
                Accessible.name: placeholderText

                font.pointSize: JamiTheme.textFontSize + 2
                color: JamiTheme.textColor
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere

                background: Rectangle {
                    color: JamiTheme.globalBackgroundColor
                    radius: 18
                    border.color: messageInput.activeFocus ? JamiTheme.tintedBlue : JamiTheme.chatViewFooterRectangleBorderColor
                }
            }
        }

        PushButton {
            objectName: "shareMessageButton"

            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            Layout.preferredWidth: JamiTheme.chatViewFooterButtonSize
            Layout.preferredHeight: JamiTheme.chatViewFooterButtonSize

            enabled: picker.selectedIds.length > 0
                     && (!mainMenu.composing || messageInput.text.trim().length > 0 || attachments.filesToSendCount > 0)
            hoverEnabled: enabled
            radius: JamiTheme.chatViewFooterButtonRadius
            preferredSize: JamiTheme.chatViewFooterButtonIconSize - 6
            imageContainerWidth: 25
            imageContainerHeight: 25
            source: JamiResources.bidirectional_send_black_24dp_svg
            mirror: UtilsAdapter.isRTL
            toolTipText: JamiStrings.share
            Accessible.name: toolTipText

            normalColor: enabled ? JamiTheme.chatViewFooterSendButtonColor :
                                   JamiTheme.chatViewFooterSendButtonDisableColor
            imageColor: enabled ? JamiTheme.chatViewFooterSendButtonImgColor :
                                  JamiTheme.chatViewFooterSendButtonImgColorDisable
            hoveredColor: JamiTheme.buttonTintedBlueHovered
            pressedColor: hoveredColor

            onClicked: {
                const text = messageInput.text;
                const sendText = mainMenu.composing ? text.trim().length > 0 : text.length > 0;
                const files = [];
                if (mainMenu.composing) {
                    const model = attachments.filesToSendListModel;
                    for (let i = 0; i < attachments.filesToSendCount; ++i)
                        files.push(model.data(model.index(i, 0), FilesToSend.FilePath));
                }
                for (const uid of picker.selectedIds) {
                    if (!mainMenu.composing) {
                        if (mainMenu.type === Interaction.Type.TEXT)
                            MessagesAdapter.sendMessageToUid(mainMenu.msgBody, uid);
                        else
                            MessagesAdapter.sendFileToUid(mainMenu.msgBody, uid);
                    }
                    for (const file of files)
                        MessagesAdapter.sendFileToUid(file, uid);
                    if (sendText)
                        MessagesAdapter.sendMessageToUid(text, uid);
                }
                mainMenu.close();
            }
        }
    }
}
