/*
 * Copyright (C) 2022-2026 Savoir-faire Linux Inc.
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
import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1

Control {
    id: rootDelegate

    property bool showTime: false
    property bool showDay: false
    property bool webStyleTimeline: false
    property int timestamp: Timestamp
    property string formattedTime: MessagesAdapter.getFormattedTime(Timestamp)
    property string formattedDay: MessagesAdapter.getFormattedDay(Timestamp)
    property int seq: MsgSeq.single
    property alias messageToSend: textLabel.text
    readonly property real noticeVerticalMargin: webStyleTimeline ? 8 : 0
    readonly property string actionIconSource: {
        switch (ContactAction) {
        case "add": return JamiResources.member_outgoing_mail_24dp_svg;
        case "join": return JamiResources.member_waving_hand_24dp_svg;
        case "remove": return JamiResources.member_door_open_24dp_svg;
        case "ban": return JamiResources.member_block_24dp_svg;
        case "unban": return JamiResources.member_person_add_24dp_svg;
        default: return "";
        }
    }

    width: ListView.view ? ListView.view.width : 0
    height: timestampItem.height + notice.height + 2 * noticeVerticalMargin
    spacing: 0

    Accessible.name: {
        let name = UtilsAdapter.getBestNameForUri(CurrentAccount.id, Author);
        return name + ": " + Body + " " + formattedTime + " " + formattedDay;
    }
    Accessible.description: {
        let status = "";
        if (IsLastSent)
            status += JamiStrings.sent + " ";
        return status;
    }

    background: Rectangle {
        id: focusIndicator
        visible: rootDelegate.activeFocus
        border.color: JamiTheme.tintedBlue
        border.width: 2
        radius: 10
        color: "transparent"
        z: 1
    }

    contentItem: Item {
        anchors.horizontalCenter: parent.horizontalCenter
        height: timestampItem.height + notice.height + 2 * rootDelegate.noticeVerticalMargin

        TimestampInfo {
            id: timestampItem
            webStyleTimeline: rootDelegate.webStyleTimeline

            showDay: rootDelegate.showDay
            showTime: rootDelegate.showTime
            formattedTime: rootDelegate.formattedTime
            formattedDay: rootDelegate.formattedDay

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
        }

        Rectangle {
            id: notice
            objectName: "memberNotice"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: timestampItem.bottom
            anchors.topMargin: rootDelegate.noticeVerticalMargin
            width: rootDelegate.webStyleTimeline
                   ? Math.max(0, Math.min(rootDelegate.width - 32, noticeContent.implicitWidth + 24))
                   : textLabel.implicitWidth
            height: rootDelegate.webStyleTimeline ? Math.max(32, noticeContent.implicitHeight + 4) : textLabel.implicitHeight
            radius: height / 2
            color: rootDelegate.webStyleTimeline ? JamiTheme.timelineChipColor : "transparent"

            RowLayout {
                id: noticeContent
                anchors.centerIn: parent
                width: rootDelegate.webStyleTimeline ? Math.max(0, parent.width - 24) : parent.width
                spacing: rootDelegate.webStyleTimeline && actionIcon.visible ? 6 : 0

                IconImage {
                    id: actionIcon
                    objectName: "memberNoticeIcon"
                    visible: rootDelegate.webStyleTimeline && rootDelegate.actionIconSource !== ""
                    Layout.preferredWidth: visible ? 18 : 0
                    Layout.preferredHeight: visible ? 18 : 0
                    source: rootDelegate.actionIconSource
                    rotation: ContactAction === "join" ? -20 : 0
                    color: JamiTheme.timelineSecondaryColor
                }

                Label {
                    id: textLabel
                    objectName: "memberNoticeText"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: Body
                    elide: rootDelegate.webStyleTimeline ? Text.ElideRight : Text.ElideNone
                    horizontalAlignment: Qt.AlignHCenter
                    font.pointSize: rootDelegate.webStyleTimeline ? JamiTheme.pixelToPoint(JamiTheme.calcSize(13)) : JamiTheme.smallFontSize
                    color: rootDelegate.webStyleTimeline ? JamiTheme.timelineForegroundColor : JamiTheme.chatviewSecondaryInformationColor
                    textFormat: TextEdit.PlainText
                }
            }
        }
    }
    opacity: 0
    Behavior on opacity {
        NumberAnimation {
            duration: 100
        }
    }
    Component.onCompleted: opacity = 1
}
