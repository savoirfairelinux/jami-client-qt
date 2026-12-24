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

import net.jami.Constants 1.1
import "../../commoncomponents"
import "../../settingsview/components"

ColumnLayout {
    id: root

    required property bool isRendezVous
    required property bool usernameRegistrationFailed
    required property Item backButton
    property bool creatingIdentity: false
    property string creationError
    readonly property real fieldWidth: width * 0.75
    readonly property bool canCreateIdentity: !creatingIdentity && (!encryptIdentitySwitch.checked
                                              || (passwordEdit.modifiedTextFieldContent.length > 0
                                                  && passwordEdit.modifiedTextFieldContent === passwordConfirmation.modifiedTextFieldContent))

    signal creationRequested(string registeredName, string password)
    signal continueWithoutUsernameRequested

    spacing: JamiTheme.wizardViewPageLayoutSpacing

    function reset() {
        creatingIdentity = false;
        creationError = "";
        usernameEdit.modifiedTextFieldContent = "";
        clearEncryption();
    }

    function focusFirstField() {
        usernameEdit.forceTextFieldActiveFocus();
    }

    function reportError(message) {
        creatingIdentity = false;
        creationError = message;
    }

    function clearEncryption() {
        encryptIdentitySwitch.checked = false;
        clearPasswordFields();
    }

    function clearPasswordFields() {
        passwordEdit.modifiedTextFieldContent = "";
        passwordConfirmation.modifiedTextFieldContent = "";
        passwordEdit.showPassword = false;
        passwordConfirmation.showPassword = false;
    }

    function submit(registeredName) {
        creationError = "";
        creatingIdentity = true;
        creationRequested(registeredName, encryptIdentitySwitch.checked ? passwordEdit.modifiedTextFieldContent : "");
    }

    onUsernameRegistrationFailedChanged: {
        if (usernameRegistrationFailed)
            clearEncryption();
    }

    ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.fieldWidth
        spacing: 4

        UsernameTextEdit {
            id: usernameEdit

            objectName: "usernameEdit"

            accountId: ""
            isRendezVous: root.isRendezVous

            Layout.fillWidth: true
            Layout.bottomMargin: supportingText.length ? JamiTheme.newMaterialTextFieldSupportingTextTopPadding * 3 : 0
            enabled: !root.creatingIdentity && !root.usernameRegistrationFailed

            textFieldContent: ""
            KeyNavigation.up: root.backButton
            KeyNavigation.down: encryptIdentitySwitch.checked ? passwordEdit : joinJamiButton

            Accessible.role: Accessible.EditableText
            Accessible.name: JamiStrings.chooseAUsername
            Accessible.description: JamiStrings.registerUsernameHelper
        }

        // The username error message is drawn in place of this helper.
        Label {
            Layout.fillWidth: true
            visible: usernameEdit.supportingText.length === 0
            text: JamiStrings.registerUsernameHelper
            horizontalAlignment: Text.AlignHCenter
            color: JamiTheme.textColor
            font.pointSize: JamiTheme.smallFontSize
            wrapMode: Text.WordWrap
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: JamiTheme.preferredMarginSize
        Layout.rightMargin: JamiTheme.preferredMarginSize
        spacing: 0

        Item {
            id: passwordReveal

            Layout.fillWidth: true
            Layout.maximumHeight: implicitHeight
            implicitHeight: encryptIdentitySwitch.checked
                            ? passwordFields.implicitHeight + root.spacing : 0
            visible: !root.usernameRegistrationFailed
            clip: true

            Behavior on implicitHeight {
                enabled: root.visible && !root.usernameRegistrationFailed
                NumberAnimation {
                    duration: JamiTheme.shortFadeDuration
                    easing.type: Easing.InOutCubic
                }
            }

            ColumnLayout {
                id: passwordFields

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(root.fieldWidth, parent.width)
                visible: encryptIdentitySwitch.checked || passwordReveal.implicitHeight > 0
                enabled: encryptIdentitySwitch.checked && !root.creatingIdentity

                Control {
                    objectName: "identityPasswordWarning"

                    Layout.fillWidth: true
                    padding: 14

                    contentItem: RowLayout {
                        spacing: 10

                        ResponsiveImage {
                            Layout.preferredWidth: width
                            Layout.preferredHeight: height
                            Layout.alignment: Qt.AlignVCenter

                            source: JamiResources.outline_info_24dp_svg
                            color: JamiTheme.darkTheme ? JamiTheme.editLineColor : JamiTheme.darkTintedBlue
                            Accessible.ignored: true
                        }

                        Label {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0

                            text: JamiStrings.encryptWarning
                            color: JamiTheme.textColor
                            font.pixelSize: JamiTheme.menuFontSize
                            wrapMode: Text.Wrap
                        }
                    }

                    background: Rectangle {
                        radius: 20
                        color: JamiTheme.infoRectangleColor
                    }
                }

                PasswordTextEdit {
                    id: passwordEdit

                    objectName: "identityPasswordEdit"
                    Layout.fillWidth: true

                    firstEntry: true
                    KeyNavigation.up: usernameEdit
                    KeyNavigation.down: passwordConfirmation
                }

                PasswordTextEdit {
                    id: passwordConfirmation

                    objectName: "identityPasswordConfirmation"
                    Layout.fillWidth: true

                    placeholderText: JamiStrings.confirmPassword
                    KeyNavigation.up: passwordEdit
                    KeyNavigation.down: joinJamiButton
                }
            }
        }

        WelcomeButton {
            id: joinJamiButton

            objectName: "joinJamiButton"

            Layout.fillWidth: true

            KeyNavigation.up: encryptIdentitySwitch.checked ? passwordConfirmation : usernameEdit
            KeyNavigation.down: root.usernameRegistrationFailed ? null : root.isRendezVous ? encryptIdentitySwitch.toggleSwitch : anonymousButton

            text: {
                if (root.usernameRegistrationFailed)
                    return root.isRendezVous ? JamiStrings.continueWithoutPublicName : JamiStrings.continueWithoutUsername;
                if (root.creatingIdentity)
                    return root.isRendezVous ? JamiStrings.creatingRendezvousPoint : JamiStrings.creatingIdentity;
                return root.isRendezVous ? JamiStrings.createNewRV : JamiStrings.createMyIdentity;
            }
            toolTipText: usernameEdit.supportingText
            enabled: root.usernameRegistrationFailed || (root.canCreateIdentity
                     && usernameEdit.modifiedTextFieldContent.length > 0 && usernameEdit.inputIsValid)

            onClicked: {
                if (!enabled)
                    return;
                if (root.usernameRegistrationFailed) {
                    root.continueWithoutUsernameRequested();
                    return;
                }
                root.submit(usernameEdit.modifiedTextFieldContent);
            }

            Accessible.description: usernameEdit.supportingText
        }
    }

    WelcomeButton {
        id: anonymousButton

        objectName: "stayAnonymousButton"

        Layout.fillWidth: true
        Layout.leftMargin: JamiTheme.preferredMarginSize
        Layout.rightMargin: JamiTheme.preferredMarginSize

        implicitHeight: 36
        secondary: true
        text: JamiStrings.stayAnonymous
        enabled: root.canCreateIdentity
        visible: !root.isRendezVous && !root.usernameRegistrationFailed

        KeyNavigation.up: joinJamiButton
        KeyNavigation.down: encryptIdentitySwitch.toggleSwitch

        onClicked: {
            if (!enabled)
                return;
            usernameEdit.modifiedTextFieldContent = "";
            root.submit("");
        }
    }

    ToggleSwitch {
        id: encryptIdentitySwitch

        objectName: "encryptIdentitySwitch"
        Layout.fillWidth: true
        Layout.leftMargin: JamiTheme.preferredMarginSize
        Layout.rightMargin: JamiTheme.preferredMarginSize
        visible: !root.usernameRegistrationFailed

        leadingIconSource: JamiResources.lock_24dp_svg
        labelText: root.isRendezVous ? JamiStrings.encryptRendezvousPoint : JamiStrings.encryptMyIdentity
        enabled: !root.creatingIdentity
        toggleSwitch.KeyNavigation.up: root.isRendezVous ? joinJamiButton : anonymousButton

        onCheckedChanged: {
            if (!checked)
                root.clearPasswordFields();
        }
    }

    Label {
        Layout.fillWidth: true
        text: root.usernameRegistrationFailed
              ? (root.isRendezVous ? JamiStrings.rendezvousNameRegistrationFailed : JamiStrings.identityUsernameRegistrationFailed)
              : root.creationError
        visible: text.length > 0
        wrapMode: Text.WordWrap
        color: JamiTheme.textColor
    }
}
