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

import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../commoncomponents"

ColumnLayout {
    id: root

    required property string registeredName

    signal finishRequested(string displayName, string avatar)

    spacing: JamiTheme.wizardViewPageLayoutSpacing

    function reset() {
        displayNameEdit.modifiedTextFieldContent = "";
    }

    function focusDisplayName() {
        displayNameEdit.forceTextFieldActiveFocus();
    }

    PhotoboothView {
        id: avatarEditor

        objectName: "identityAvatarEditor"

        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: JamiTheme.wizardViewDescriptionMarginSize

        avatarSize: 112
        width: avatarSize
        height: avatarSize
        newItem: true
        imageId: visible ? "temp" : ""

        editButton.Keys.onDownPressed: root.focusDisplayName()
    }

    NewMaterialTextField {
        id: displayNameEdit

        objectName: "displayNameEdit"

        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.width * 0.75

        leadingIconSource: JamiResources.account_24dp_svg
        placeholderText: root.registeredName || JamiStrings.displayName

        KeyNavigation.up: avatarEditor.editButton
        KeyNavigation.down: finishButton

        Accessible.role: Accessible.EditableText
        Accessible.name: JamiStrings.displayName
    }

    WelcomeButton {
        id: finishButton

        objectName: "finishIdentityButton"

        Layout.fillWidth: true
        Layout.leftMargin: JamiTheme.preferredMarginSize
        Layout.rightMargin: JamiTheme.preferredMarginSize
        Layout.topMargin: JamiTheme.wizardViewBlocMarginSize

        text: JamiStrings.finishIdentity
        Keys.onUpPressed: root.focusDisplayName()

        onClicked: root.finishRequested(displayNameEdit.modifiedTextFieldContent, UtilsAdapter.tempCreationImage())
    }
}
