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

// General menu item.
// Can control top, bottom, left, right border width.
// Use onClicked slot to simulate item click event.
// Can have image icon at the left of the text.
MenuItem {
    id: root

    property string itemName: ""
    property bool bold: false
    property string iconSource: ""
    property real iconRotation: 0
    property bool canTrigger: true
    property bool dangerous: false
    property bool addMenuSeparatorBefore: false
    property bool addMenuSeparatorAfter: false
    property string content: ""
    property var shortcutSequence: action ? action.shortcut : ""
    property BaseContextMenu parentMenu
    property int itemPreferredHeight: JamiTheme.generalMenuItemHeight
    property alias isActif: root.enabled

    readonly property bool emphasized: enabled && (hovered || activeFocus)
    readonly property color labelColor: dangerous && emphasized ? JamiTheme.generalMenuItemDangerColor : JamiTheme.generalMenuItemTextColor

    text: itemName
    implicitHeight: itemPreferredHeight
    horizontalPadding: JamiTheme.menuBorderPreferredHeight + JamiTheme.generalMenuItemPadding
    topPadding: 0
    bottomPadding: 0

    indicator: null
    arrow: null

    Shortcut {
        id: shortcutHint

        sequences: root.shortcutSequence ? [root.shortcutSequence] : []
        enabled: false
    }

    contentItem: RowLayout {
        spacing: 10
        opacity: root.enabled ? 1 : 0.55

        IconImage {
            objectName: "menuItemIcon"

            visible: root.iconSource.length > 0 || (root.parentMenu !== null && root.parentMenu.alignItemIcons)
            Layout.preferredWidth: JamiTheme.generalMenuItemIconSize
            Layout.preferredHeight: JamiTheme.generalMenuItemIconSize
            source: root.iconSource
            sourceSize.width: JamiTheme.generalMenuItemIconSize
            sourceSize.height: JamiTheme.generalMenuItemIconSize
            mirror: root.mirrored && JamiResources.mirroredIcons.includes(root.iconSource)
            color: root.labelColor
            rotation: root.iconRotation

            Behavior on rotation {
                NumberAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: root.text
            elide: Text.ElideRight
            font.pointSize: JamiTheme.textFontSize
            font.bold: root.bold
            color: root.labelColor
        }

        Text {
            visible: text.length > 0
            text: shortcutHint.nativeText
            elide: Text.ElideRight
            font.pointSize: JamiTheme.textFontSize
            color: JamiTheme.iconButtonNeutralColor
        }

        IconImage {
            visible: root.checkable
            opacity: root.checked ? 1 : 0
            Layout.preferredWidth: JamiTheme.generalMenuItemIconSize
            Layout.preferredHeight: JamiTheme.generalMenuItemIconSize
            source: root.checkable ? JamiResources.check_black_24dp_svg : ""
            color: root.labelColor
        }

        IconImage {
            visible: root.subMenu !== null
            Layout.preferredWidth: JamiTheme.generalMenuItemIconSize
            Layout.preferredHeight: JamiTheme.generalMenuItemIconSize
            source: root.subMenu ? JamiResources.bidirectional_chevron_right_black_24dp_svg : ""
            mirror: root.mirrored
            color: root.labelColor
        }
    }

    background: Rectangle {
        anchors.fill: root
        anchors.leftMargin: JamiTheme.menuBorderPreferredHeight
        anchors.rightMargin: JamiTheme.menuBorderPreferredHeight

        radius: JamiTheme.generalMenuItemRadius
        border.width: root.enabled && root.visualFocus ? 1 : 0
        border.color: root.dangerous ? JamiTheme.generalMenuItemDangerColor : JamiTheme.buttonTintedBlue
        color: {
            if (!root.emphasized)
                return "transparent";
            if (root.dangerous) {
                const danger = JamiTheme.generalMenuItemDangerColor;
                return Qt.rgba(danger.r, danger.g, danger.b, 0.08);
            }
            return JamiTheme.iconButtonHoverBackgroundColor;
        }

        Behavior on color {
            ColorAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }
    }

    onReleased: Qt.callLater(() => parentMenu && parentMenu.close())
}
