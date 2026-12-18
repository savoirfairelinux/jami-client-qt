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
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */
import QtQuick
import QtQuick.Layouts
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../commoncomponents"

ColumnLayout {
    id: root

    property bool inManageIdentity: false

    spacing: JamiTheme.settingsBlockSpacing

    RowLayout {
        spacing: 40
        Layout.fillWidth: true

        PhotoboothView {
            objectName: "profileAvatarEditor"

            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: avatarSize
            Layout.preferredHeight: avatarSize

            imageId: CurrentAccount.id
            avatarSize: 150

            Accessible.role: Accessible.Button
            Accessible.name: JamiStrings.chooseProfilePicture
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            spacing: JamiTheme.settingsCategorySpacing

            Text {
                objectName: "profileDisplayNameLabel"

                Layout.fillWidth: true
                visible: root.inManageIdentity

                text: JamiStrings.displayName
                color: JamiTheme.textColor
                font.pixelSize: JamiTheme.settingsTitlePixelSize
                wrapMode: Text.WordWrap
            }

            Text {
                objectName: "profileDisplayNameSubtitle"

                Layout.fillWidth: true
                visible: root.inManageIdentity

                text: JamiStrings.customizeAccountDescription
                color: JamiTheme.textColor
                wrapMode: Text.WordWrap
                font.pixelSize: JamiTheme.settingsDescriptionPixelSize
                font.kerning: true
                lineHeight: JamiTheme.wizardViewTextLineHeight
            }

            NewMaterialTextField {
                objectName: "profileDisplayNameEditor"

                Layout.fillWidth: true

                isTall: true
                leadingIconSource: JamiResources.account_24dp_svg

                placeholderText: JamiStrings.displayName
                maxCharacters: JamiTheme.maximumCharacters
                textFieldContent: CurrentAccount.alias

                onEditingFinished: AccountAdapter.setCurrAccDisplayName(modifiedTextFieldContent)
            }
        }
    }

    Text {
        objectName: "profileSharingDescription"

        Layout.alignment: Qt.AlignLeft
        Layout.fillWidth: true
        Layout.bottomMargin: JamiTheme.preferredSettingsBottomMarginSize
        visible: !root.inManageIdentity

        text: JamiStrings.customizeAccountDescription
        color: JamiTheme.textColor
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap

        font.pixelSize: JamiTheme.settingsDescriptionPixelSize
        font.kerning: true
        lineHeight: JamiTheme.wizardViewTextLineHeight
    }
}
