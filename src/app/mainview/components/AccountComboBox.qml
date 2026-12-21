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
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts
import QtQuick.Effects
import QtQml.Models

import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import net.jami.Helpers 1.1

import "../../commoncomponents"
import "../../commoncomponents/contextmenu"

/* Why is ComboBox not the root item?
* To address accessibility, we separate the three main components:
* account selection, QR code, and settings to allow focusability on
* each individual element.
*/

Item {
    id: root

    width: parent.width
    height: JamiTheme.accountListItemHeight

    property var appContext: null
    readonly property var viewCoordinator: appContext ? appContext.viewCoordinator : null
    property bool inSettings: viewCoordinator && viewCoordinator.currentViewName === "SettingsView"

    readonly property real popupTopPadding: JamiQmlUtils.isMacOS26OrLater
                                            ? JamiTheme.accountPopupTopPaddingMac : 0

    // Align popup left edge with side panel on macOS 26
    readonly property real popupLeftOffset: JamiQmlUtils.isMacOS26OrLater
                                            ? JamiTheme.sidePanelIslandPaddingMac - (viewCoordinator && viewCoordinator.isInSinglePaneMode
                                                                                     ? JamiTheme.sidePanelIslandsSinglePaneModePadding
                                                                                     : JamiTheme.sidePanelIslandsPadding)
                                            : 0

    function openAccountComboBox() {
        if (accountComboBoxPopup.opened)
            accountComboBoxPopup.close();
        else
            accountComboBoxPopup.open();
    }

    Rectangle {
        id: contentRect

        anchors.fill: root
        color: JamiTheme.globalIslandColor
        radius: JamiTheme.avatarBasedRadius
        layer.enabled: true
        layer.effect: MultiEffect {
            anchors.fill: root
            shadowEnabled: true
            shadowBlur: JamiTheme.shadowBlur
            shadowColor: JamiTheme.shadowColor
            shadowHorizontalOffset: JamiTheme.shadowHorizontalOffset
            shadowVerticalOffset: JamiTheme.shadowVerticalOffset
            shadowOpacity: JamiTheme.shadowOpacity
        }

        RowLayout {
            id: rowLayout

            anchors.fill: contentRect
            anchors.margins: JamiTheme.accountComboBoxPadding
            spacing: JamiTheme.accountComboBoxItemSpacing
            ComboBox {
                id: accountComboBox
                objectName: "accountComboBox"

                Layout.fillWidth: true
                Layout.fillHeight: true

                valueRole: "ID"

                model: SortFilterProxyModel {
                    sourceModel: AccountListModel
                    filters: ValueFilter {
                        roleName: "ID"
                        value: LRCInstance.currentAccountId
                        inverted: true
                    }
                }

                delegate: AccountItemDelegate {
                    height: JamiTheme.accountListItemHeight
                    width: root.width

                    background: Rectangle {
                        anchors.fill: parent
                        anchors.margins: JamiTheme.itemMarginVertical
                        radius: height / 2
                        color: (hovered || highlighted) && !listView.headerHovered
                               ? JamiTheme.hoverColor : JamiTheme.backgroundColor

                        Behavior on color {
                            ColorAnimation {
                                duration: JamiTheme.shortFadeDuration
                            }
                        }
                    }

                    highlighted: accountComboBox.highlightedIndex === index

                    Accessible.role: Accessible.ListItem
                    Accessible.name: Alias || Username
                    Accessible.description: JamiStrings.switchToAccount
                    Accessible.focusable: true
                    Accessible.focused: accountComboBox.highlightedIndex === index
                }

                indicator: Item {}

                contentItem: RowLayout {
                    width: accountComboBox ? accountComboBox.width : undefined
                    height: JamiTheme.accountListItemHeight

                    spacing: 10

                    Avatar {
                        Layout.preferredWidth: JamiTheme.accountListAvatarSize
                        Layout.preferredHeight: JamiTheme.accountListAvatarSize
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: 10
                        mode: Avatar.Mode.Account
                        imageId: CurrentAccount.id
                        presenceStatus: CurrentAccount.status
                    }

                    ColumnLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            IconImage {
                                Layout.alignment: Qt.AlignVCenter

                                source: JamiResources.robot_2_24dp_svg

                                sourceSize.width: JamiTheme.iconButtonSmall
                                sourceSize.height: JamiTheme.iconButtonSmall

                                color: JamiTheme.textColor

                                visible: UtilsAdapter.getBotOwner(CurrentAccount.id).length > 0
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: CurrentAccount.bestName
                                textFormat: TextEdit.PlainText
                                font.pointSize: JamiTheme.textFontSize
                                elide: Text.ElideRight
                                color: JamiTheme.textColor
                                horizontalAlignment: Text.AlignLeft
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: CurrentAccount.bestId
                            textFormat: TextEdit.PlainText
                            font.family: text === CurrentAccount.uri ? JamiTheme.ubuntuMonoFontFamily : JamiTheme.ubuntuFontFamily
                            font.pointSize: JamiTheme.tinyFontSize
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignLeft
                            color: JamiTheme.faddedLastInteractionFontColor
                            visible: text.length && text !== CurrentAccount.bestName
                        }
                    }
                }

                popup: Popup {
                    id: accountComboBoxPopup

                    y: contentRect.height - 1
                    x: (UtilsAdapter.isRTL ? -(contentRect.width - accountComboBox.width) : 0)
                       + root.popupLeftOffset
                    width: contentRect.width
                    // Constrain popup height to the available space within the
                    // side panel
                    height: Math.min(contentItem.implicitHeight,
                                     root.y + accountComboBox.y
                                     - root.popupTopPadding)

                    padding: 0
                    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                    contentItem: ListView {
                        id: listView
                        objectName: "accountList"
                        clip: true
                        implicitHeight: contentHeight

                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: ShaderEffectSource {
                                sourceItem: Rectangle {
                                    width: listView.width
                                    height: listView.height
                                    radius: JamiTheme.avatarBasedRadius
                                }
                            }
                        }
                        currentIndex: accountComboBox.highlightedIndex
                        model: visible ? accountComboBox.delegateModel : null

                        property bool headerHovered: false

                        header: ItemDelegate {
                            id: addAccountItem

                            height: JamiTheme.accountListItemHeight
                            width: root.width

                            background: ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Rectangle {
                                    id: addAccountItemRect
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.margins: JamiTheme.itemMarginVertical

                                    color: (addAccountItem.hovered || addAccountItem.highlighted
                                            || addAccountItem.activeFocus) ? JamiTheme.hoverColor :
                                                                             JamiTheme.backgroundColor
                                    radius: height / 2

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: JamiTheme.shortFadeDuration
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent

                                        NewIconButton {
                                            id: addAccountIcon

                                            Layout.alignment: Qt.AlignVCenter
                                            Layout.leftMargin: 16

                                            iconSize: JamiTheme.iconButtonSmall
                                            iconSource: JamiResources.person_add_24dp_svg

                                            enabled: false
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter | Qt.AlignLeft

                                            text: JamiStrings.addAccount
                                            verticalAlignment: Text.AlignVCenter

                                            font.pointSize: JamiTheme.textFontSize
                                            color: JamiTheme.textColor
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            onClicked: viewCoordinator.present("WizardView")

                            onHoveredChanged: listView.headerHovered = hovered
                        }
                    }

                    background: Rectangle {
                        color: JamiTheme.backgroundColor
                        radius: JamiTheme.avatarBasedRadius
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            anchors.fill: parent
                            shadowEnabled: true
                            shadowBlur: JamiTheme.shadowBlur
                            shadowColor: JamiTheme.shadowColor
                            shadowHorizontalOffset: JamiTheme.shadowHorizontalOffset
                            shadowVerticalOffset: JamiTheme.shadowVerticalOffset
                            shadowOpacity: JamiTheme.shadowOpacity
                        }
                    }
                }

                background: Rectangle {
                    id: background

                    anchors.fill: accountComboBox
                    color: accountComboBox.hovered || accountComboBoxPopup.visible
                           ? JamiTheme.hoverColor : JamiTheme.globalIslandColor
                    radius: JamiTheme.avatarBasedRadius
                    Behavior on color {
                        ColorAnimation {
                            duration: JamiTheme.shortFadeDuration
                        }
                    }
                }

                onActivated: {
                    // This is a workaround for the synchronicity issue
                    // in AvatarRegistry::connectAccount()
                    AvatarRegistry.clearCache();
                    LRCInstance.currentAccountId = currentValue;
                }

                Accessible.role: Accessible.ComboBox
                Accessible.name: JamiStrings.accountList
                Accessible.description: JamiStrings.accountListDescription
            }

            NewIconButton {
                id: multimediaButton
                objectName: "multimediaButton"

                Layout.alignment: Qt.AlignVCenter

                iconSize: JamiTheme.iconButtonMedium
                iconSource: JamiResources.perm_media_24dp_svg
                toolTipText: "Multimedia"

                visible: LRCInstance.currentAccountType === Profile.Type.JAMI

                onClicked: {
                    if (multimediaMenu.opened)
                        multimediaMenu.close()
                    else
                        multimediaMenu.popup(multimediaButton, 0, -multimediaMenu.height)
                }
            }

            NewIconButton {
                id: shareButton

                Layout.alignment: Qt.AlignVCenter

                iconSize: JamiTheme.iconButtonMedium
                iconSource: JamiResources.share_24dp_svg
                toolTipText: JamiStrings.displayQRCode

                visible: LRCInstance.currentAccountType === Profile.Type.JAMI

                onClicked: viewCoordinator.presentDialog(appWindow,
                                                         "mainview/components/WelcomePageQrDialog.qml")
            }

            NewIconButton {
                id: settingsButton

                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: contentRect.radius - settingsButton.background.radius  -  rowLayout.anchors.rightMargin

                iconSize: JamiTheme.iconButtonMedium
                iconSource: !inSettings ? JamiResources.settings_24dp_svg :
                                          JamiResources.round_close_24dp_svg
                toolTipText: !inSettings ? JamiStrings.openSettings : JamiStrings.closeSettings

                onClicked: {
                    !inSettings ? viewCoordinator.present("SettingsView") : viewCoordinator.dismiss(
                                      "SettingsView");
                    background.state = "normal";
                }
            }
        }
    }

    BaseContextMenu {
        id: multimediaMenu

        GeneralMenuItem {
            parentMenu: multimediaMenu
            text: JamiStrings.documents
            itemName: text
            iconSource: hovered ? JamiResources.folder_open_24dp_svg : JamiResources.round_folder_24dp_svg

            onClicked: viewCoordinator.presentDialog(appWindow,
                                                     "mainview/components/AllDocumentDialog.qml")
        }

        GeneralMenuItem {
            objectName: "mediaLibraryMenuItem"
            parentMenu: multimediaMenu
            text: JamiStrings.mediaLibrary
            itemName: text
            iconSource: hovered ? JamiResources.photo_library_24dp_svg : JamiResources.photo_library_2_24dp_svg

            onClicked: viewCoordinator.presentDialog(appWindow,
                                                     "mainview/components/MediaLibraryDialog.qml",
                                                     { viewCoordinator: root.viewCoordinator }, true)
        }

        GeneralMenuItem {
            objectName: "sharedServicesMenuItem"
            parentMenu: multimediaMenu
            text: JamiStrings.sharedServicesSectionTitle
            itemName: text
            iconSource: JamiResources.planet_24dp_svg
            hoverEnabled: true
            iconRotation: hovered ? -90 : 0

            onClicked: viewCoordinator.presentDialog(appWindow,
                                                     "mainview/components/AllSharedServicesDialog.qml",
                                                     { viewCoordinator: root.viewCoordinator }, true)
        }
    }
}
