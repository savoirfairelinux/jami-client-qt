/*
 * Copyright (C) 2026 Savoir-faire Linux Inc.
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
import net.jami.Models 1.1
import net.jami.Constants 1.1
import net.jami.Adapters 1.1

// Chat bubble announcing a shared editable document. Clicking it opens the
// collaborative editor for everyone in the conversation.
Item {
    id: root

    property var convContext: CurrentConversation
    property bool webStyleTimeline: false
    property string author: Author
    property string documentId: DocumentId
    // Displayed name: starts from the announcing commit (Body) but follows live
    // renames (CRDT name field) broadcast through CollaborativeAdapter.
    property string docName: Body
    // The announcement of a document can only ever be edited to retire it, so an
    // edited announcement means the document is gone. Read from the message
    // itself rather than asked of the daemon: this delegate is built for every
    // row that scrolls by, and answering would walk the whole conversation log.
    property bool removed: PreviousBodies !== undefined && PreviousBodies.length > 0

    function conversationIdOf() {
        return root.convContext ? root.convContext.id : CurrentConversation.id;
    }

    Component.onCompleted: {
        var current = CollaborativeAdapter.documentName(CurrentAccount.id, conversationIdOf(), root.documentId);
        if (current !== "")
            root.docName = current;
    }

    Connections {
        target: CollaborativeAdapter
        function onDocumentRenamed(accId, convId, docId, name) {
            if (accId === CurrentAccount.id && docId === root.documentId && convId === root.conversationIdOf())
                root.docName = name;
        }
        function onDocumentRemoved(accId, convId, docId, everywhere) {
            // Only a removal for every member retires the announcement. One that
            // took the document off this device alone leaves it announced and
            // leaves this message live: clicking it is what fetches it back.
            if (everywhere && accId === CurrentAccount.id && docId === root.documentId
                && convId === root.conversationIdOf())
                root.removed = true;
        }
    }

    // Properties assigned by MessageListView.computeChatview().
    property bool showTime: false
    property bool showDay: false
    property bool isReply: false
    property int seq: MsgSeq.single
    property int timestamp: Timestamp
    property string formattedDay: MessagesAdapter.getFormattedDay(timestamp)

    width: ListView.view ? ListView.view.width : 0
    height: bubble.height + 2 * JamiTheme.preferredMarginSize

    Accessible.role: Accessible.Button
    Accessible.name: JamiStrings.editableDocument + ": " + root.docName

    Rectangle {
        id: bubble
        objectName: "collabDocumentNotice"

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: JamiTheme.preferredMarginSize
        width: root.webStyleTimeline
               ? Math.max(0, Math.min(root.width - 32, content.implicitWidth + 24))
               : Math.min(root.width - 4 * JamiTheme.preferredMarginSize, content.implicitWidth + 2 * JamiTheme.preferredMarginSize)
        height: root.webStyleTimeline ? Math.max(32, content.implicitHeight + 8) : content.implicitHeight + 2 * JamiTheme.preferredMarginSize
        radius: root.webStyleTimeline ? height / 2 : JamiTheme.messageBubbleRadius
        color: root.webStyleTimeline ? JamiTheme.timelineChipColor : JamiTheme.messageInBgColor
        border.width: root.webStyleTimeline ? 0 : 1
        border.color: JamiTheme.primaryBackgroundColor
        scale: root.webStyleTimeline && !root.removed && documentMouse.containsMouse
               ? Math.min(1.05, Math.max(1, (root.width - 8) / Math.max(1, width)))
               : 1

        Behavior on scale {
            NumberAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }

        RowLayout {
            id: content

            anchors.centerIn: parent
            width: root.webStyleTimeline ? Math.max(0, parent.width - 24) : parent.width - 2 * JamiTheme.preferredMarginSize
            spacing: root.webStyleTimeline ? 6 : JamiTheme.preferredMarginSize

            ResponsiveImage {
                Layout.alignment: Qt.AlignVCenter
                source: root.webStyleTimeline ? JamiResources.description_24dp_svg : JamiResources.round_edit_24dp_svg
                width: root.webStyleTimeline ? 20 : 28
                height: root.webStyleTimeline ? 20 : 28
                color: root.removed ? JamiTheme.faddedFontColor
                                    : root.webStyleTimeline ? JamiTheme.timelineSecondaryColor : JamiTheme.textColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: root.webStyleTimeline ? 0 : -1
                spacing: 2

                Text {
                    id: documentTitle

                    Layout.fillWidth: true
                    Layout.minimumWidth: root.webStyleTimeline ? 0 : -1
                    text: root.docName !== "" ? root.docName : JamiStrings.untitledDocument
                    // The name is set by whoever created or renamed the document:
                    // it must never be interpreted as markup.
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pointSize: root.webStyleTimeline ? JamiTheme.pixelToPoint(JamiTheme.calcSize(13)) : JamiTheme.textFontSize
                    font.weight: root.webStyleTimeline ? Font.Medium : Font.Bold
                    font.strikeout: root.removed
                    color: root.removed ? JamiTheme.faddedFontColor
                                        : root.webStyleTimeline ? JamiTheme.timelineForegroundColor : JamiTheme.textColor
                }
                Text {
                    id: documentSubtitle

                    Layout.fillWidth: root.webStyleTimeline
                    Layout.minimumWidth: root.webStyleTimeline ? 0 : -1
                    text: root.removed ? JamiStrings.documentRemoved : JamiStrings.editableDocument
                    elide: root.webStyleTimeline ? Text.ElideRight : Text.ElideNone
                    font.pointSize: root.webStyleTimeline ? JamiTheme.pixelToPoint(JamiTheme.calcSize(11)) : JamiTheme.tinyFontSize
                    color: root.webStyleTimeline ? JamiTheme.timelineSecondaryColor : JamiTheme.faddedFontColor
                }

                Binding {
                    target: documentTitle
                    property: "horizontalAlignment"
                    value: Text.AlignHCenter
                    when: root.webStyleTimeline
                }

                Binding {
                    target: documentSubtitle
                    property: "horizontalAlignment"
                    value: Text.AlignHCenter
                    when: root.webStyleTimeline
                }
            }
        }

        MouseArea {
            id: documentMouse

            // Nothing to open any more, and the daemon would refuse: a card that
            // still invites a click would only promise what cannot happen.
            enabled: !root.removed
            anchors.fill: parent
            hoverEnabled: root.webStyleTimeline
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                appWindow.openCollabEditor(root.conversationIdOf(), root.documentId, root.docName,
                                           root.convContext ? root.convContext.title : CurrentConversation.title,
                                           root.author);
            }
        }
    }
}
