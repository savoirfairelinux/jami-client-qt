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
import QtQuick.Layouts
import QtQuick.Controls

import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import net.jami.Enums 1.1
import net.jami.Models 1.1
import "../"
import "../../commoncomponents"
import "../../settingsview/components"
import "../../mainview/components"
import "../../commoncomponents/contextmenu"

// Single identity creation panel: photo, display name and username, all optional
// except the username of a rendezvous point.
Rectangle {
    id: root

    property bool isRendezVous: false
    property bool helpOpened: false
    property bool creatingIdentity: false
    property string creationErrorMessage
    readonly property bool usernameRegistrationFailed: WizardViewStepModel.accountWithFailedUsername.length > 0
    property int preferredHeight: panel.implicitHeight + 2 * JamiTheme.wizardViewPageBackButtonMargins
                                  + JamiTheme.wizardViewPageBackButtonSize

    signal showThisPage

    function initializeOnShowUp(isRdv) {
        root.isRendezVous = isRdv;
        clearAllTextFields();
        UtilsAdapter.setTempCreationImageFromString("", "temp");
        displayNameEdit.forceActiveFocus();
    }

    function clearAllTextFields() {
        creatingIdentity = false;
        creationErrorMessage = "";
        displayNameEdit.modifiedTextFieldContent = "";
        usernameEdit.modifiedTextFieldContent = "";
        encryptIdentitySwitch.checked = false;
        clearPasswordFields();
    }

    function clearPasswordFields() {
        passwordEdit.modifiedTextFieldContent = "";
        passwordConfirmation.modifiedTextFieldContent = "";
        passwordEdit.showPassword = false;
        passwordConfirmation.showPassword = false;
    }

    function errorOccurred(message) {
        creatingIdentity = false;
        creationErrorMessage = message;
    }

    color: JamiTheme.secondaryBackgroundColor

    Image {
        objectName: "identityCreationBackground"

        anchors.fill: parent
        source: JamiTheme.welcomeBg
        opacity: 0.5
        fillMode: Image.PreserveAspectCrop
        asynchronous: true

        Accessible.ignored: true
    }

    Connections {
        target: WizardViewStepModel

        function onMainStepChanged() {
            if (WizardViewStepModel.mainStep === WizardViewStepModel.MainSteps.NameRegistration) {
                initializeOnShowUp(WizardViewStepModel.accountCreationOption
                                   === WizardViewStepModel.AccountCreationOption.CreateRendezVous);
                root.showThisPage();
            } else {
                encryptIdentitySwitch.checked = false;
                root.clearPasswordFields();
            }
        }

        function onCloseWizardView() {
            if (root.creatingIdentity)
                UtilsAdapter.setTempCreationImageFromString("", "temp");
        }
    }

    MouseArea {
        anchors.fill: parent

        onClicked: {
            adviceBox.checked = false;
        }
    }

    Rectangle {
        id: panel

        objectName: "nameRegistrationPage"

        property real implicitHeight: panelLayout.implicitHeight + 2 * JamiTheme.preferredMarginSize

        anchors.centerIn: parent
        width: Math.min(480, root.width - JamiTheme.preferredMarginSize * 2)
        height: implicitHeight

        radius: 28
        color: JamiTheme.primaryBackgroundColor
        border.width: 1
        border.color: JamiTheme.welcomeCardStroke

        ColumnLayout {
            id: panelLayout

            anchors.fill: parent
            anchors.margins: JamiTheme.preferredMarginSize
            spacing: JamiTheme.wizardViewPageLayoutSpacing

            Label {
                Layout.fillWidth: true

                text: root.isRendezVous ? JamiStrings.createNewRV : JamiStrings.createYourIdentity
                horizontalAlignment: Text.AlignHCenter
                color: JamiTheme.textColor
                font.pixelSize: JamiTheme.wizardViewTitleFontPixelSize
                font.bold: true
                wrapMode: Text.WordWrap

                Accessible.role: Accessible.Heading
                Accessible.name: text
                Accessible.focusable: true
            }

            Label {
                Layout.fillWidth: true

                text: root.isRendezVous ? JamiStrings.chooseUsernameForRV : JamiStrings.identityOptionalSubtitle
                horizontalAlignment: Text.AlignHCenter
                color: JamiTheme.textColor
                font.pixelSize: JamiTheme.wizardViewDescriptionFontPixelSize
                wrapMode: Text.WordWrap
                lineHeight: JamiTheme.wizardViewTextLineHeight

                Accessible.role: Accessible.StaticText
                Accessible.name: text
                Accessible.focusable: true
            }

            PhotoboothView {
                objectName: "identityAvatarEditor"

                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: JamiTheme.wizardViewDescriptionMarginSize

                avatarSize: 112
                width: avatarSize
                height: avatarSize

                newItem: true
                imageId: root.visible ? "temp" : ""
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                NewMaterialTextField {
                    id: displayNameEdit

                    objectName: "displayNameEdit"

                    Layout.fillWidth: true
                    enabled: !root.usernameRegistrationFailed

                    leadingIconSource: JamiResources.account_24dp_svg
                    placeholderText: JamiStrings.displayName
                    Accessible.description: JamiStrings.identityDisplayNameHelper

                    KeyNavigation.up: backButton
                    KeyNavigation.down: usernameEdit
                }

                Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: displayNameEdit.leftPadding
                    text: JamiStrings.identityDisplayNameHelper
                    color: JamiTheme.textColor
                    font.pointSize: JamiTheme.smallFontSize
                    wrapMode: Text.WordWrap
                }
            }

            UsernameTextEdit {
                id: usernameEdit

                objectName: "usernameEdit"

                accountId: ""
                isRendezVous: root.isRendezVous

                Layout.fillWidth: true
                enabled: !root.usernameRegistrationFailed

                textFieldContent: ""

                KeyNavigation.up: displayNameEdit
                KeyNavigation.down: joinJamiButton.enabled ? joinJamiButton : encryptIdentitySwitch.toggleSwitch

                Accessible.role: Accessible.EditableText
                Accessible.name: JamiStrings.chooseAUsername
            }

            WelcomeButton {
                id: joinJamiButton

                objectName: "joinJamiButton"

                Layout.fillWidth: true
                Layout.topMargin: JamiTheme.wizardViewBlocMarginSize + (usernameEdit.supportingText.length ? JamiTheme.newMaterialTextFieldSupportingTextTopPadding * 3 : 0)

                KeyNavigation.up: usernameEdit
                KeyNavigation.down: encryptIdentitySwitch.toggleSwitch

                text: root.usernameRegistrationFailed ? JamiStrings.continueWithoutUsername : root.creatingIdentity ? JamiStrings.creatingIdentity : root.isRendezVous ? JamiStrings.chooseName : JamiStrings.createMyIdentity
                toolTipText: usernameEdit.supportingText
                enabled: root.usernameRegistrationFailed || (!root.creatingIdentity
                         && (!encryptIdentitySwitch.checked
                             || (passwordEdit.modifiedTextFieldContent.length > 0
                                 && passwordEdit.modifiedTextFieldContent === passwordConfirmation.modifiedTextFieldContent))
                         && (usernameEdit.nameRegistrationState === UsernameTextEdit.NameRegistrationState.FREE
                             || (!root.isRendezVous
                                 && usernameEdit.nameRegistrationState === UsernameTextEdit.NameRegistrationState.BLANK)))

                onClicked: {
                    if (!enabled)
                        return;
                    if (root.usernameRegistrationFailed) {
                        WizardViewStepModel.nextStep();
                        return;
                    }
                    root.creationErrorMessage = "";
                    root.creatingIdentity = true;
                    WizardViewStepModel.accountCreationInfo = {
                        "registeredName": usernameEdit.modifiedTextFieldContent,
                        "alias": displayNameEdit.modifiedTextFieldContent,
                        "password": encryptIdentitySwitch.checked ? passwordEdit.modifiedTextFieldContent : "",
                        "avatar": UtilsAdapter.tempCreationImage(),
                        "isRendezVous": root.isRendezVous
                    };
                    WizardViewStepModel.nextStep();
                    WizardViewStepModel.accountCreationInfo = {};
                }
                Accessible.description: usernameEdit.supportingText
            }

            ToggleSwitch {
                id: encryptIdentitySwitch

                objectName: "encryptIdentitySwitch"
                Layout.fillWidth: true

                labelText: JamiStrings.encryptMyIdentity
                visible: !root.usernameRegistrationFailed
                enabled: !root.creatingIdentity
                toggleSwitch.KeyNavigation.up: joinJamiButton.enabled ? joinJamiButton : usernameEdit
                toggleSwitch.KeyNavigation.down: checked ? passwordEdit : null

                onCheckedChanged: {
                    if (!checked)
                        root.clearPasswordFields();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: encryptIdentitySwitch.visible && encryptIdentitySwitch.checked
                enabled: !root.creatingIdentity

                PasswordTextEdit {
                    id: passwordEdit

                    objectName: "identityPasswordEdit"
                    Layout.fillWidth: true

                    firstEntry: true
                    KeyNavigation.up: encryptIdentitySwitch.toggleSwitch
                    KeyNavigation.down: passwordConfirmation
                }

                PasswordTextEdit {
                    id: passwordConfirmation

                    objectName: "identityPasswordConfirmation"
                    Layout.fillWidth: true

                    placeholderText: JamiStrings.confirmPassword
                    KeyNavigation.up: passwordEdit
                }

                Label {
                    Layout.fillWidth: true
                    text: JamiStrings.encryptWarning
                    color: JamiTheme.textColor
                    font.pointSize: JamiTheme.smallFontSize
                    wrapMode: Text.WordWrap
                }
            }

            Label {
                Layout.fillWidth: true
                text: root.usernameRegistrationFailed ? JamiStrings.identityUsernameRegistrationFailed : root.creationErrorMessage
                visible: text.length > 0
                wrapMode: Text.WordWrap
                color: JamiTheme.textColor
            }
        }
    }

    NewIconButton {
        id: backButton
        QWKSetParentHitTestVisible {}

        objectName: "createAccountPageBackButton"

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: JamiTheme.wizardViewPageBackButtonMargins

        iconSize: JamiTheme.iconButtonMedium
        iconSource: JamiResources.bidirectional_arrow_back_24dp_svg
        toolTipText: JamiStrings.back
        enabled: !root.creatingIdentity

        onClicked: {
            adviceBox.checked = false;
            helpOpened = false;
            UtilsAdapter.setTempCreationImageFromString("", "temp");
            WizardViewStepModel.previousStep();
        }

        Accessible.role: Accessible.Button
        Accessible.name: JamiStrings.backButton
        Accessible.description: JamiStrings.backButtonExplanation
    }

    NewIconButton {
        id: adviceBox

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: JamiTheme.wizardViewPageBackButtonMargins
        anchors.topMargin: appWindow.useFrameless ? JamiTheme.qwkTitleBarHeight : JamiTheme.wizardViewPageBackButtonMargins

        z: 1

        iconSource: JamiResources.bidirectional_help_outline_24dp_svg
        iconSize: JamiTheme.iconButtonMedium
        toolTipText: JamiStrings.adviceBoxExplanation

        checkable: true

        onClicked: {
            if (!helpOpened) {
                checked = true;
                helpOpened = true;
                var dlg = viewCoordinator.presentDialog(appWindow,
                                                        "wizardview/components/GoodToKnowPopup.qml");
                dlg.accepted.connect(function () {
                    checked = false;
                    helpOpened = false;
                });
            }
        }

        Accessible.role: Accessible.Button
        Accessible.name: JamiStrings.adviceBox
        Accessible.description: JamiStrings.adviceBoxExplanation
    }

    Component.onDestruction: UtilsAdapter.setTempCreationImageFromString("", "temp")
}
