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
import QtQuick.Layouts
import QtQuick.Controls
import net.jami.Constants 1.1
import "../../commoncomponents"

// Sheet listing the ways to continue from the welcome screen.
// choices: [{"text": string, "objectName": string, "option": int}]
BaseModalDialog {
    id: root

    property var choices: []

    signal chosen(int option)

    modal: true
    visible: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    popupContent: ColumnLayout {
        width: 400
        spacing: 10

        Repeater {
            model: root.choices

            NewMaterialButton {
                required property var modelData

                Layout.fillWidth: true
                Layout.leftMargin: root.popupMargins
                Layout.rightMargin: root.popupMargins

                outlinedButton: true
                objectName: modelData.objectName
                text: modelData.text

                onClicked: {
                    root.close();
                    root.chosen(modelData.option);
                }
            }
        }
    }
}
