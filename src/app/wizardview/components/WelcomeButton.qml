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
import net.jami.Constants 1.1
import "../../commoncomponents"

// Button of the Cubist welcome screen: "primary" (yellow call to action),
// "outlined" (choice in a sheet) or plain link.
Button {
    id: root

    property bool primary: false
    property bool outlined: false
    property bool largeText: false
    property string toolTipText: ""

    implicitHeight: primary || outlined ? 54 : 42
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    leftPadding: 18
    rightPadding: 18
    hoverEnabled: true
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: toolTipText

    background: Rectangle {
        radius: height / 2
        color: root.primary ? JamiTheme.welcomeCtaBackground : "transparent"
        border.width: root.outlined || root.visualFocus ? 1.5 : 0
        border.color: root.visualFocus ? JamiTheme.welcomeAccent : JamiTheme.welcomeCardStroke
        opacity: root.enabled ? 1 : 0.5

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: JamiTheme.welcomeInk
            opacity: root.pressed ? 0.12 : root.hovered ? 0.07 : 0
        }
    }

    contentItem: Text {
        text: root.text
        font.pixelSize: root.largeText ? (root.primary ? 19 : 17) : (root.primary ? 17 : 15)
        font.bold: root.primary
        font.weight: root.primary ? Font.Bold : Font.Medium
        color: root.primary ? JamiTheme.welcomeCtaInk : JamiTheme.welcomeInk
        horizontalAlignment: root.outlined ? Text.AlignLeft : Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        opacity: root.enabled ? 1 : 0.5
    }

    MaterialToolTip {
        visible: root.hovered && root.toolTipText.length > 0
        text: root.toolTipText
        delay: Qt.styleHints.mousePressAndHoldInterval
    }
}
