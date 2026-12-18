/*
 * Copyright (C) 2022-2026 Savoir-faire Linux Inc.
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
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import net.jami.Enums 1.1
import net.jami.Models 1.1
import "../../commoncomponents"
import "../../mainview/components"
import "../../settingsview/components"

Rectangle {
    id: root

    property int itemWidth: 188
    readonly property real actionExtentAbovePrimary: newAccountButton.y + newAccountButton.height / 2
    readonly property real actionExtentBelowPrimary: welcomePageColumnLayout.implicitHeight - actionExtentAbovePrimary
    property int preferredHeight: Math.ceil(2 * Math.max(
                                                  64 + welcomeLogo.height
                                                  + JamiTheme.preferredMarginSize
                                                  + actionExtentAbovePrimary,
                                                  welcomeUtilityLayout.implicitHeight
                                                  + JamiTheme.preferredMarginSize
                                                  + actionExtentBelowPrimary))

    signal showThisPage

    color: JamiTheme.welcomeBackground

    Connections {
        target: WizardViewStepModel

        function onMainStepChanged() {
            if (WizardViewStepModel.mainStep === WizardViewStepModel.MainSteps.Initial)
                root.showThisPage();
        }
    }

    // Make sure that welcomePage grab activeFocus initially (when there is no account)
    onVisibleChanged: {
        if (visible)
            forceActiveFocus();
    }
    Accessible.role: Accessible.Pane
    Accessible.name: introduction.text

    Image {
        id: painting

        objectName: "welcomePainting"

        anchors.fill: parent
        z: 0

        source: JamiTheme.welcomePaintingHome
        opacity: 0.5
        fillMode: Image.PreserveAspectCrop
        verticalAlignment: Image.AlignVCenter
        asynchronous: true
        cache: true

        Accessible.ignored: true
    }

    Rectangle {
        id: welcomeImageScrim

        objectName: "welcomeImageScrim"

        anchors.fill: parent
        z: 1
        enabled: false
        Accessible.ignored: true

        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(JamiTheme.welcomeBackground.r, JamiTheme.welcomeBackground.g, JamiTheme.welcomeBackground.b, 0.12)
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(JamiTheme.welcomeBackground.r, JamiTheme.welcomeBackground.g, JamiTheme.welcomeBackground.b, 0.22)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(JamiTheme.welcomeBackground.r, JamiTheme.welcomeBackground.g, JamiTheme.welcomeBackground.b, 0.38)
            }
        }
    }

    Item {
        id: contentArea

        objectName: "welcomeContentArea"

        x: 0
        width: root.width
        height: root.height
        z: 2

        ColumnLayout {
            spacing: 0

            x: (parent.width - width) / 2
            y: 64
            width: Math.min(480, parent.width - JamiTheme.preferredMarginSize * 2)

            Image {
                id: welcomeLogo

                objectName: "welcomeLogo"

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 234
                Layout.preferredHeight: 234 * implicitHeight / Math.max(implicitWidth, 1)

                source: JamiTheme.welcomeLogo
                sourceSize.width: 468
                fillMode: Image.PreserveAspectFit
                Accessible.ignored: true
            }
        }

        ColumnLayout {
            id: welcomePageColumnLayout

            objectName: "welcomeActionsArea"

            spacing: 0

            x: (parent.width - width) / 2
            y: root.height / 2 - newAccountButton.y - newAccountButton.height / 2
            width: Math.min(480, parent.width - JamiTheme.preferredMarginSize * 2)

            Text {
                id: introduction

                objectName: "welcomeIntroduction"

                Layout.fillWidth: true
                Layout.bottomMargin: 68

                text: JamiStrings.welcomeTitle
                color: JamiTheme.welcomeInk
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.pixelSize: 34
                font.bold: false
                font.letterSpacing: -0.3

                Accessible.role: Accessible.Heading
                Accessible.name: text
            }

            WelcomeButton {
                id: newAccountButton

                objectName: "newAccountButton"

                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 360
                Layout.maximumWidth: 360
                Layout.topMargin: 12

                largeText: true
                text: JamiStrings.getStarted
                toolTipText: JamiStrings.createNewJamiAccount

                onClicked: WizardViewStepModel.startAccountCreationFlow(WizardViewStepModel.AccountCreationOption.CreateJamiAccount)
            }

            NewMaterialButton {
                id: alreadyHaveAccount

                objectName: "alreadyHaveAccountButton"

                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 7

                textButton: true
                textColor: JamiTheme.welcomeInk
                font.pixelSize: 17
                text: JamiStrings.alreadyOnJami
                toolTipText: JamiStrings.useExistingAccount

                onClicked: alreadyHaveDialog.open()
            }

            NewMaterialButton {
                id: showAdvancedButton

                objectName: "showAdvancedButton"

                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 7

                textButton: true
                textColor: JamiTheme.welcomeInk
                font.pixelSize: 17
                text: JamiStrings.advancedShort
                toolTipText: JamiStrings.showAdvancedFeatures

                onClicked: advancedDialog.open()
            }

            Column {
                id: claims

                objectName: "welcomeClaims"

                Layout.fillWidth: true
                Layout.topMargin: 60

                spacing: 5

                Repeater {
                    model: [
                        [JamiStrings.welcomeClaimNoPhone, JamiStrings.welcomeClaimNoEmail, JamiStrings.welcomeClaimNoAds],
                        [JamiStrings.welcomeClaimNoStolenData, JamiStrings.welcomeClaimNoAlgorithm],
                        [JamiStrings.welcomeClaimNoServer, JamiStrings.welcomeClaimTotallyFree]
                    ]

                    Row {
                        id: claimRow

                        required property var modelData

                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: claims.spacing

                        Repeater {
                            model: claimRow.modelData

                            JamiChip {
                                required property string modelData

                                text: modelData
                                chipSize: JamiChip.Size.Dense
                                variant: JamiChip.Variant.Outlined
                                color: JamiTheme.welcomeInk
                                outlineColor: JamiTheme.welcomeClaimStroke
                                outlinedBackgroundColor: JamiTheme.welcomeClaimBackground
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                activeFocusOnTab: false
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            id: welcomeUtilityLayout

            spacing: 0

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: Math.min(480, parent.width - JamiTheme.preferredMarginSize * 2)

            NewMaterialButton {
                id: btnAboutPopUp

                objectName: "aboutJamiButton"

                Layout.alignment: Qt.AlignHCenter

                textButton: true
                text: JamiStrings.aboutJami

                onClicked: viewCoordinator.presentDialog(Overlay.overlay, "mainview/components/AboutPopUp.qml")
            }

            SettingsComboBox {
                id: langComboBoxSetting

                objectName: "welcomeLanguageControl"

                // This component is not yet accessible via keyboard navigation because our comboboxes
                // are currently broken from an accessibility standpoint. The fix would be to
                // refactor to use the base Qt ComboBox.

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: JamiTheme.preferredFieldHeight + 20
                Layout.preferredWidth: root.itemWidth

                Accessible.role: Accessible.ComboBox
                Accessible.name: JamiStrings.userInterfaceLanguage
                Accessible.description: JamiStrings.languageComboBoxExplanation

                labelText: JamiStrings.userInterfaceLanguage
                tipText: JamiStrings.userInterfaceLanguage
                comboModel: ListModel {
                    id: langModel
                    Component.onCompleted: {
                        var supported = UtilsAdapter.supportedLang();
                        var keys = Object.keys(supported);
                        var currentKey = UtilsAdapter.getAppValue(Settings.Key.LANG);
                        for (var i = 0; i < keys.length; ++i) {
                            append({
                                       "textDisplay": supported[keys[i]],
                                       "id": keys[i]
                                   });
                            if (keys[i] === currentKey)
                                langComboBoxSetting.modelIndex = i;
                        }
                    }
                }

                widthOfComboBox: itemWidth
                role: "textDisplay"

                onActivated: {
                    UtilsAdapter.setAppValue(Settings.Key.LANG, comboModel.get(modelIndex).id);
                }
            }
        }
    }

    WelcomeChoiceDialog {
        id: alreadyHaveDialog

        titleText: JamiStrings.alreadyOnJami
        choices: [
            {
                "text": JamiStrings.linkFromOtherDevice,
                "objectName": "fromDeviceButton",
                "option": WizardViewStepModel.AccountCreationOption.ImportFromDevice
            },
            {
                "text": JamiStrings.linkFromBackup,
                "objectName": "fromBackupButton",
                "option": WizardViewStepModel.AccountCreationOption.ImportFromBackup
            },
            {
                "text": JamiStrings.linkFromOrganization,
                "objectName": "connectAccountManagerButton",
                "option": WizardViewStepModel.AccountCreationOption.ConnectToAccountManager
            }
        ]

        onChosen: option => WizardViewStepModel.startAccountCreationFlow(option)
    }

    WelcomeChoiceDialog {
        id: advancedDialog

        titleText: JamiStrings.advancedFeatures
        choices: [
            {
                "text": JamiStrings.connectPhoneLineSip,
                "objectName": "newSIPAccountButton",
                "option": WizardViewStepModel.AccountCreationOption.CreateSipAccount
            },
            {
                "text": JamiStrings.createNewRV,
                "objectName": "newRdvButton",
                "option": WizardViewStepModel.AccountCreationOption.CreateRendezVous
            }
        ]

        onChosen: option => WizardViewStepModel.startAccountCreationFlow(option)
    }

    NewIconButton {
        id: backButton
        QWKSetParentHitTestVisible {}

        objectName: "welcomePageBackButton"

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: JamiTheme.wizardViewPageBackButtonMargins

        z: 3
        iconSize: JamiTheme.iconButtonMedium
        iconSource: JamiResources.bidirectional_arrow_back_24dp_svg
        iconColor: JamiTheme.welcomeInk
        toolTipText: JamiStrings.back

        onClicked: WizardViewStepModel.previousStep()

        visible: UtilsAdapter.getAccountListSize()

        Connections {
            target: LRCInstance

            function onAccountListChanged() {
                backButton.visible = UtilsAdapter.getAccountListSize();
            }
        }

        Accessible.role: Accessible.Button
        Accessible.name: JamiStrings.backButton
        Accessible.description: JamiStrings.backButtonExplanation
    }
}
