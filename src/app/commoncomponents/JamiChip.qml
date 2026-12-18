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
import QtQuick.Controls.impl
import QtQuick.Layouts

import net.jami.Constants 1.1

Control {
    id: root

    enum Variant {
        Filled,
        Outlined,
        Neutral,
        NeutralOutlined
    }

    enum Size {
        Dense,
        Small,
        Medium
    }

    property int variant: JamiChip.Variant.Filled
    property int chipSize: JamiChip.Size.Medium
    property color color: JamiTheme.tintedBlue
    property color filledTextColor: JamiTheme.darkTheme ? JamiTheme.blackColor : JamiTheme.whiteColor
    property color outlineColor: withAlpha(contentColor, highlighted ? 1 : neutral ? 0.23 : 0.5)
    property color outlinedBackgroundColor: withAlpha(contentColor, highlighted ? 0.06 : 0)

    property alias text: chipText.text
    property string avatarId: ""
    property alias avatarMode: avatar.mode
    property string leadingIconSource: ""
    property string iconSource: ""
    property string toolTipText: ""
    property string iconButtonToolTipText: ""
    property bool clickable: false
    signal iconClicked
    signal clicked

    readonly property bool neutral: variant === JamiChip.Variant.Neutral || variant === JamiChip.Variant.NeutralOutlined
    readonly property bool outlined: variant === JamiChip.Variant.Outlined || variant === JamiChip.Variant.NeutralOutlined
    readonly property bool highlighted: activeFocus || (hovered && (clickable || iconSource !== ""))
    readonly property bool dense: chipSize === JamiChip.Size.Dense
    readonly property bool compact: chipSize !== JamiChip.Size.Medium
    readonly property int iconSize: dense ? 14 : compact ? 16 : 20
    readonly property int avatarSize: compact ? 18 : 24
    readonly property color contentColor: {
        if (neutral)
            return JamiTheme.textColor;
        if (outlined)
            return color;
        return filledTextColor;
    }

    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    implicitHeight: Math.max(dense ? 18 : compact ? 24 : 32,
                             implicitContentHeight + topPadding + bottomPadding,
                             implicitBackgroundHeight + topInset + bottomInset)
    leftPadding: avatar.visible || leadingIcon.visible ? 4 : dense ? 6 : compact ? 8 : 12
    rightPadding: trailingIconButton.visible ? 4 : dense ? 6 : compact ? 8 : 12
    verticalPadding: dense ? 1 : 2
    font.pointSize: compact ? JamiTheme.smallFontSize : JamiTheme.textFontSize

    activeFocusOnTab: true

    contentItem: RowLayout {
        spacing: 4

        Avatar {
            id: avatar

            mode: Avatar.Mode.Conversation

            Layout.preferredWidth: root.avatarSize
            Layout.preferredHeight: root.avatarSize

            visible: root.avatarId !== ""
            imageId: root.avatarId
            showPresenceIndicator: false
        }

        IconImage {
            id: leadingIcon

            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            visible: root.leadingIconSource !== ""
            source: root.leadingIconSource
            color: root.contentColor
        }

        Text {
            id: chipText

            Layout.fillWidth: true

            font: root.font
            color: root.contentColor
            elide: Text.ElideRight
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter

            Behavior on color {
                ColorAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }
        }

        Button {
            id: trailingIconButton

            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize

            visible: root.iconSource !== ""
            padding: 0
            background: null

            icon.source: root.iconSource
            icon.width: root.iconSize
            icon.height: root.iconSize
            icon.color: root.withAlpha(root.contentColor, hovered || activeFocus ? 1 : 0.7)
            Behavior on icon.color {
                ColorAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }

            onClicked: root.iconClicked()

            MaterialToolTip {
                parent: trailingIconButton
                text: root.iconButtonToolTipText
                visible: (trailingIconButton.hovered || trailingIconButton.activeFocus) && text.length > 0
                delay: Qt.styleHints.mousePressAndHoldInterval
            }

            Accessible.role: Accessible.Button
            Accessible.name: root.iconButtonToolTipText
        }
    }

    background: Rectangle {
        radius: height / 2

        color: {
            if (root.outlined)
                return root.outlinedBackgroundColor;
            if (root.neutral)
                return root.withAlpha(JamiTheme.textColor, (JamiTheme.darkTheme ? 0.16 : 0.08) + (root.highlighted ? 0.06 : 0));
            return Qt.tint(root.color, root.withAlpha(root.filledTextColor, root.highlighted ? 0.1 : 0));
        }

        border.color: root.outlineColor
        border.width: root.outlined ? 1 : 0

        Behavior on color {
            ColorAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }
    }

    MaterialToolTip {
        parent: root
        text: root.toolTipText
        visible: (root.hovered || root.activeFocus) && text.length > 0
        delay: Qt.styleHints.mousePressAndHoldInterval
    }

    TapHandler {
        enabled: root.clickable
        onTapped: root.clicked()
    }

    HoverHandler {
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
    }

    Keys.onPressed: function (event) {
        if (root.clickable && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            root.clicked();
            event.accepted = true;
        }
    }

    Accessible.role: root.clickable ? Accessible.Button : Accessible.StaticText
    Accessible.name: root.text
    Accessible.onPressAction: {
        if (root.clickable)
            root.clicked();
    }
}
