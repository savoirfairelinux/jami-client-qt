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

// Yellow call to action for onboarding, or an outlined secondary action.
Button {
    id: root

    property bool secondary: false
    property string toolTipText: ""

    implicitHeight: JamiTheme.newMaterialButtonSetupHeight
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    leftPadding: 18
    rightPadding: 18
    font.pixelSize: JamiTheme.buttontextFontPixelSize
    hoverEnabled: true
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: toolTipText

    background: Rectangle {
        radius: height / 2
        color: root.secondary ? JamiTheme.welcomeClaimBackground : JamiTheme.welcomeCtaBackground
        border.width: root.visualFocus ? 1.5 : root.secondary ? 1 : 0
        border.color: root.secondary && !root.visualFocus ? JamiTheme.welcomeInk : JamiTheme.welcomeAccent
        opacity: root.enabled ? 1 : 0.5

        Behavior on color {
            ColorAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: JamiTheme.welcomeInk
            opacity: root.pressed ? 0.12 : root.hovered ? 0.07 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }
        }
    }

    contentItem: Text {
        text: root.text
        font: root.font
        color: root.secondary ? JamiTheme.welcomeInk : JamiTheme.welcomeCtaInk
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        opacity: root.enabled ? 1 : 0.5

        Behavior on color {
            ColorAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: JamiTheme.shortFadeDuration
            }
        }
    }

    MaterialToolTip {
        visible: root.hovered && root.toolTipText.length > 0
        text: root.toolTipText
        delay: Qt.styleHints.mousePressAndHoldInterval
    }
}
