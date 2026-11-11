import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../commoncomponents"

Item {
    id: root
    objectName: "circleDetailsPanel"

    required property var circleModel
    property bool channelDetails: false
    readonly property var channel: circleModel.channels.find(entry => entry.id === circleModel.channelId) || ({})
    readonly property var profile: channelDetails ? channel : circleModel.profile
    readonly property var activeMembers: circleModel.members.filter(member => member.state === "active")
    readonly property var permissions: channelDetails ? circleModel.channelPermissions : circleModel.permissions
    readonly property string displayName: channelDetails ? "#" + (channel.name || "")
                                                        : (circleModel.circles.find(circle => circle.id === circleModel.circleId) || {}).name || ""
    signal closeRequested
    signal channelActivated(string channelId)

    CircleDialog {
        id: dialog
        circleModel: root.circleModel
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: viewCoordinator.isInSinglePaneMode ? JamiTheme.sidePanelIslandsSinglePaneModePadding : JamiTheme.sidePanelIslandsPadding
        anchors.topMargin: JamiTheme.qwkTitleBarHeight + JamiTheme.sidePanelIslandsPadding * 2
        color: JamiTheme.globalIslandColor
        radius: JamiTheme.avatarBasedRadius

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    text: root.channelDetails ? qsTr("Channel details") : qsTr("Circle details")
                    font.bold: true
                    color: JamiTheme.textColor
                    elide: Text.ElideRight
                }
                NewIconButton {
                    objectName: "circleDetailsCloseButton"
                    iconSize: JamiTheme.iconButtonMedium
                    iconSource: JamiResources.round_close_24dp_svg
                    toolTipText: JamiStrings.close
                    onClicked: root.closeRequested()
                }
            }

            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true

                ColumnLayout {
                    width: scroll.availableWidth
                    spacing: 16

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 120
                        Layout.preferredHeight: 120
                        Rectangle {
                            anchors.fill: parent
                            radius: JamiTheme.avatarBasedRadius
                            color: JamiTheme.smartListSelectedColor
                            Label {
                                anchors.fill: parent
                                visible: avatar.status !== Image.Ready
                                text: root.channelDetails ? "#" : root.displayName.split(/\s+/).map(word => word.charAt(0)).slice(0, 2).join("").toUpperCase()
                                font.pixelSize: 36
                                font.bold: true
                                color: JamiTheme.textColor
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                        Image {
                            id: avatar
                            objectName: "circleDetailsAvatar"
                            anchors.fill: parent
                            source: root.profile.avatar ? "data:image/png;base64," + root.profile.avatar : ""
                            sourceSize: Qt.size(120, 120)
                            fillMode: Image.PreserveAspectCrop
                            layer.enabled: status === Image.Ready
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: ShaderEffectSource {
                                    sourceItem: Rectangle {
                                        width: avatar.width
                                        height: avatar.height
                                        radius: JamiTheme.avatarBasedRadius
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            objectName: "circleDetailsTitle"
                            Layout.fillWidth: true
                            text: root.displayName
                            textFormat: Text.PlainText
                            font.bold: true
                            font.pointSize: JamiTheme.mediumFontSize
                            color: JamiTheme.textColor
                            wrapMode: Text.WrapAnywhere
                        }
                        NewIconButton {
                            objectName: "editCircleProfileButton"
                            visible: !root.channelDetails
                            enabled: root.permissions.includes("update-profile")
                            iconSize: JamiTheme.iconButtonMedium
                            iconSource: JamiResources.edit_24dp_svg
                            toolTipText: qsTr("Circle profile")
                            onClicked: dialog.prepare("rename", "")
                        }
                    }

                    Label {
                        objectName: "circleDetailsDescription"
                        Layout.fillWidth: true
                        text: root.profile.description || JamiStrings.noDescription
                        color: JamiTheme.textColor
                        wrapMode: Text.WrapAnywhere
                        textFormat: Text.PlainText
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.channelDetails ? qsTr("In %1").arg((root.circleModel.circles.find(circle => circle.id === root.circleModel.circleId) || {}).name || "")
                                                  : root.activeMembers.length === 1 ? qsTr("1 member") : qsTr("%1 members").arg(root.activeMembers.length)
                        color: JamiTheme.buttonTintedGreyHovered
                        wrapMode: Text.WrapAnywhere
                    }

                    TabBar {
                        id: tabs
                        objectName: "circleDetailsTabs"
                        Layout.fillWidth: true
                        Layout.preferredHeight: JamiTheme.tabBarHeight
                        spacing: JamiTheme.tabBarSpacing
                        currentIndex: 0
                        Repeater {
                            model: root.channelDetails ? [JamiStrings.details, qsTr("Permissions")]
                                                       : [qsTr("Members"), qsTr("Channels"), JamiStrings.details]
                            FilterTabButton {
                                required property int index
                                required property string modelData
                                objectName: "circleDetailsTab_" + index
                                labelText: modelData
                                down: tabs.currentIndex === index
                                onSelected: tabs.currentIndex = index
                            }
                        }
                        background: Item {}
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: !root.channelDetails && tabs.currentIndex === 0
                        RowLayout {
                            Layout.fillWidth: true
                            NewIconButton {
                                iconSize: JamiTheme.iconButtonMedium
                                iconSource: JamiResources.add_people_24dp_svg
                                toolTipText: qsTr("Manage members")
                                onClicked: dialog.prepare("members", "")
                            }
                            Label {
                                Layout.fillWidth: true
                                text: qsTr("Members (%1)").arg(root.activeMembers.length)
                                color: JamiTheme.textColor
                                wrapMode: Text.Wrap
                            }
                        }
                        Repeater {
                            id: members
                            objectName: "circleDetailsMembers"
                            model: root.circleModel.members
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label {
                                        Layout.fillWidth: true
                                        text: UtilsAdapter.getContactDisplayNameWithoutOverride(root.circleModel.accountId, modelData.uri) || modelData.uri
                                        color: JamiTheme.textColor
                                        elide: Text.ElideMiddle
                                        textFormat: Text.PlainText
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.admin === "true" ? qsTr("Administrator")
                                              : ({active: qsTr("Member"), invited: qsTr("Invited"), left: qsTr("Left"), banned: qsTr("Banned")})[modelData.state] || ""
                                        color: JamiTheme.buttonTintedGreyHovered
                                        elide: Text.ElideRight
                                    }
                                }
                                NewIconButton {
                                    visible: modelData.canBan || modelData.canUnban
                                    iconSize: JamiTheme.iconButtonMedium
                                    iconSource: modelData.canUnban ? JamiResources.add_people_24dp_svg : JamiResources.round_close_24dp_svg
                                    toolTipText: modelData.canUnban ? qsTr("Unban member") : qsTr("Ban member")
                                    onClicked: dialog.prepare(modelData.canUnban ? "unban" : "ban", modelData.uri)
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: !root.channelDetails && tabs.currentIndex === 1
                        Repeater {
                            model: root.circleModel.channels.filter(channel => channel.archived !== "true")
                            delegate: ItemDelegate {
                                required property var modelData
                                objectName: "circleDetailsChannel_" + modelData.id
                                Layout.fillWidth: true
                                text: "#" + modelData.name
                                highlighted: root.circleModel.channelId === modelData.id
                                onClicked: root.channelActivated(modelData.id)
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.channelDetails ? tabs.currentIndex === 0 : tabs.currentIndex === 2
                        spacing: 12
                        Label {
                            Layout.fillWidth: true
                            visible: root.channelDetails
                            text: root.channel.archived === "true" ? qsTr("Archived") : qsTr("Active")
                            color: JamiTheme.textColor
                        }
                        Label {
                            text: root.channelDetails ? qsTr("Channel ID") : qsTr("Circle ID")
                            color: JamiTheme.buttonTintedGreyHovered
                        }
                        TextEdit {
                            Layout.fillWidth: true
                            text: root.channelDetails ? root.circleModel.channelId : root.circleModel.circleId
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.WrapAnywhere
                            color: JamiTheme.textColor
                            font.family: JamiTheme.ubuntuMonoFontFamily
                        }
                        NewMaterialButton {
                            Layout.fillWidth: true
                            visible: !root.channelDetails
                            text: qsTr("Member permissions")
                            enabled: root.circleModel.administrator
                            iconSource: JamiResources.edit_24dp_svg
                            onClicked: dialog.prepare("defaults", "")
                        }
                        NewMaterialButton {
                            Layout.fillWidth: true
                            visible: !root.channelDetails
                            text: qsTr("Leave circle")
                            iconSource: JamiResources.round_close_24dp_svg
                            onClicked: dialog.prepare("leave", "")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.channelDetails ? tabs.currentIndex === 1 : tabs.currentIndex === 2
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Your permissions")
                            font.bold: true
                            color: JamiTheme.textColor
                            wrapMode: Text.Wrap
                        }
                        Repeater {
                            model: root.circleModel.permissionOptions()
                            delegate: CheckBox {
                                required property var modelData
                                objectName: "circlePermission_" + modelData.id
                                Layout.fillWidth: true
                                text: modelData.label
                                checked: root.permissions.includes(modelData.id)
                                enabled: false
                            }
                        }
                    }
                }
            }
        }
    }
}