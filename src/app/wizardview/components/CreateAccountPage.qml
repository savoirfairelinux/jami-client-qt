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
        joinJamiButton.enabled = true;
        displayNameEdit.modifiedTextFieldContent = "";
        usernameEdit.modifiedTextFieldContent = "";
    }

    function errorOccurred() {
        joinJamiButton.enabled = true;
    }

    color: JamiTheme.welcomeBackground

    Connections {
        target: WizardViewStepModel

        function onMainStepChanged() {
            if (WizardViewStepModel.mainStep === WizardViewStepModel.MainSteps.NameRegistration) {
                initializeOnShowUp(WizardViewStepModel.accountCreationOption
                                   === WizardViewStepModel.AccountCreationOption.CreateRendezVous);
                root.showThisPage();
            }
        }
    }

    Image {
        anchors.fill: parent

        source: JamiTheme.welcomePaintingCalm
        fillMode: Image.PreserveAspectCrop
        verticalAlignment: Image.AlignTop
        asynchronous: true

        Accessible.ignored: true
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
        color: JamiTheme.welcomeCard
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
                color: JamiTheme.welcomeInk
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
                color: JamiTheme.welcomeBodyText
                font.pixelSize: JamiTheme.wizardViewDescriptionFontPixelSize
                wrapMode: Text.WordWrap
                lineHeight: JamiTheme.wizardViewTextLineHeight

                Accessible.role: Accessible.StaticText
                Accessible.name: text
                Accessible.focusable: true
            }

            PhotoboothView {
                id: photoBooth

                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: JamiTheme.wizardViewDescriptionMarginSize

                avatarSize: 112
                width: avatarSize
                height: avatarSize

                newItem: true
                imageId: root.visible ? "temp" : ""
            }

            NewMaterialTextField {
                id: displayNameEdit

                objectName: "displayNameEdit"

                Layout.fillWidth: true

                leadingIconSource: JamiResources.account_24dp_svg
                placeholderText: JamiStrings.identityDisplayNameHint
                supportingText: JamiStrings.identityDisplayNameHelper

                KeyNavigation.up: backButton
                KeyNavigation.down: usernameEdit
            }

            UsernameTextEdit {
                id: usernameEdit

                objectName: "usernameEdit"

                accountId: ""

                Layout.fillWidth: true
                Layout.topMargin: displayNameEdit.supportingText.length ? JamiTheme.newMaterialTextFieldSupportingTextTopPadding * 3 : 0

                textFieldContent: ""

                KeyNavigation.up: displayNameEdit
                KeyNavigation.down: joinJamiButton

                Accessible.role: Accessible.EditableText
                Accessible.name: JamiStrings.chooseAUsername
            }

            WelcomeButton {
                id: joinJamiButton

                objectName: "joinJamiButton"

                Layout.fillWidth: true
                Layout.topMargin: JamiTheme.wizardViewBlocMarginSize

                primary: true
                text: !enabled ? JamiStrings.creatingIdentity : root.isRendezVous ? JamiStrings.chooseName : JamiStrings.createMyIdentity
                toolTipText: usernameEdit.supportingText
                enabled: usernameEdit.nameRegistrationState === UsernameTextEdit.NameRegistrationState.FREE
                         || (!root.isRendezVous
                             && usernameEdit.nameRegistrationState === UsernameTextEdit.NameRegistrationState.BLANK)

                onClicked: {
                    WizardViewStepModel.accountCreationInfo = JamiQmlUtils.setUpAccountCreationInputPara({
                                                                                                             "registeredName": usernameEdit.modifiedTextFieldContent,
                                                                                                             "alias": displayNameEdit.modifiedTextFieldContent,
                                                                                                             "password": "",
                                                                                                             "avatar": UtilsAdapter.tempCreationImage(),
                                                                                                             "isRendezVous": root.isRendezVous
                                                                                                         });
                    enabled = false;
                    WizardViewStepModel.nextStep();
                    UtilsAdapter.setTempCreationImageFromString("", "temp");
                }
                Accessible.description: usernameEdit.supportingText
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

        onClicked: {
            adviceBox.checked = false;
            helpOpened = false;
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
