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
import net.jami.Models 1.1
import "../../commoncomponents"

Rectangle {
    id: root

    property bool helpOpened: false
    property string submittedUsername
    readonly property bool isRendezVous: WizardViewStepModel.accountCreationOption === WizardViewStepModel.AccountCreationOption.CreateRendezVous
    readonly property bool profileStep: WizardViewStepModel.mainStep === WizardViewStepModel.MainSteps.ProfileCustomization
    readonly property bool usernameRegistrationFailed: WizardViewStepModel.accountWithFailedUsername.length > 0
    property int preferredHeight: panel.implicitHeight + 2 * JamiTheme.wizardViewPageBackButtonMargins
                                  + JamiTheme.wizardViewPageBackButtonSize

    signal showThisPage

    function errorOccurred(message) {
        registrationForm.reportError(message);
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
            const step = WizardViewStepModel.mainStep;
            if (step === WizardViewStepModel.MainSteps.NameRegistration) {
                root.submittedUsername = "";
                registrationForm.reset();
                profileForm.reset();
                UtilsAdapter.setTempCreationImageFromString("");
                root.showThisPage();
                registrationForm.focusFirstField();
                return;
            }

            registrationForm.clearEncryption();
            if (step === WizardViewStepModel.MainSteps.ProfileCustomization) {
                registrationForm.creatingIdentity = false;
                root.showThisPage();
                profileForm.focusDisplayName();
            }
        }

        function onCloseWizardView() {
            if (root.profileStep || registrationForm.creatingIdentity)
                UtilsAdapter.setTempCreationImageFromString("");
        }
    }

    MouseArea {
        anchors.fill: parent

        onClicked: {
            adviceBox.checked = false;
        }
    }

    Pane {
        id: panel

        objectName: "identityCreationCard"

        anchors.centerIn: parent
        width: Math.min(480, root.width - JamiTheme.preferredMarginSize * 2)
        height: implicitHeight
        padding: 20

        background: Rectangle {
            radius: 28
            color: JamiTheme.primaryBackgroundColor
        }

        contentItem: ColumnLayout {
            spacing: JamiTheme.wizardViewPageLayoutSpacing

            Label {
                objectName: "identityStepTitle"

                Layout.fillWidth: true

                text: root.profileStep
                      ? (root.isRendezVous ? JamiStrings.rendezvousProfileTitle : JamiStrings.identityProfileTitle)
                      : (root.isRendezVous ? JamiStrings.rendezvousRegistrationTitle : JamiStrings.identityRegistrationTitle)
                horizontalAlignment: Text.AlignHCenter
                color: JamiTheme.textColor
                font.pixelSize: JamiTheme.wizardViewTitleFontPixelSize

                font.weight: Font.Medium
                wrapMode: Text.WordWrap

                Accessible.role: Accessible.Heading
                Accessible.name: text
                Accessible.focusable: true
            }

            Label {
                objectName: "identitySubtitle"
                Layout.fillWidth: true

                text: root.profileStep
                      ? (root.isRendezVous ? JamiStrings.rendezvousProfileSubtitle : JamiStrings.identityProfileSubtitle)
                      : (root.isRendezVous ? JamiStrings.rendezvousRegistrationSubtitle : JamiStrings.identityRegistrationSubtitle)
                horizontalAlignment: Text.AlignHCenter
                color: JamiTheme.textColor
                font.pixelSize: JamiTheme.wizardViewOnbardingDescriptionFontPixelSize
                wrapMode: Text.WordWrap
                lineHeight: JamiTheme.wizardViewTextLineHeight

                Accessible.role: Accessible.StaticText
                Accessible.name: text
                Accessible.focusable: true
            }

            IdentityRegistrationForm {
                id: registrationForm

                objectName: "identityRegistrationForm"
                Layout.fillWidth: true
                visible: !root.profileStep
                isRendezVous: root.isRendezVous
                usernameRegistrationFailed: root.usernameRegistrationFailed
                backButton: pageBackButton

                onCreationRequested: (registeredName, password) => {
                    root.submittedUsername = registeredName;
                    WizardViewStepModel.accountCreationInfo = {
                        "registeredName": registeredName,
                        "password": password,
                        "isRendezVous": root.isRendezVous
                    };
                    WizardViewStepModel.nextStep();
                    WizardViewStepModel.accountCreationInfo = {};
                }

                onContinueWithoutUsernameRequested: WizardViewStepModel.nextStep()
            }

            IdentityProfileForm {
                id: profileForm

                objectName: "identityProfileForm"
                Layout.fillWidth: true
                visible: root.profileStep
                registeredName: root.usernameRegistrationFailed ? "" : root.submittedUsername

                onFinishRequested: (displayName, avatar) => WizardViewStepModel.finishProfileSetup(displayName, avatar)
            }

            PageIndicator {
                id: stepIndicator

                objectName: "identityStepIndicator"

                Layout.alignment: Qt.AlignHCenter
                count: 2
                currentIndex: root.profileStep ? 1 : 0

                Accessible.role: Accessible.StaticText
                Accessible.name: JamiStrings.identityStepProgress.arg(currentIndex + 1).arg(count)

                delegate: Rectangle {
                    required property int index

                    width: 8
                    height: width
                    radius: width / 2
                    color: index === stepIndicator.currentIndex ? JamiTheme.textColor : JamiTheme.textColorHoveredHighContrast
                    Behavior on color {
                        ColorAnimation {
                            duration: JamiTheme.shortFadeDuration
                        }
                    }
                }
            }
        }
    }

    NewIconButton {
        id: pageBackButton
        QWKSetParentHitTestVisible {}

        objectName: "createAccountPageBackButton"

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: JamiTheme.wizardViewPageBackButtonMargins

        iconSize: JamiTheme.iconButtonMedium
        iconSource: JamiResources.bidirectional_arrow_back_24dp_svg
        toolTipText: JamiStrings.back
        enabled: !registrationForm.creatingIdentity
        visible: !root.profileStep

        onClicked: {
            adviceBox.checked = false;
            helpOpened = false;
            UtilsAdapter.setTempCreationImageFromString("");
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

    Component.onDestruction: UtilsAdapter.setTempCreationImageFromString("")
}
