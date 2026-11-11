import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import net.jami.Constants 1.1
import "../../commoncomponents"

Item {
    id: root

    property var circles: []
    property string currentCircleId: ""
    property int requestCount: 0
    property bool circlesEnabled: true
    property alias footer: footerLoader.sourceComponent
    readonly property alias footerItem: footerLoader.item
    signal circleActivated(string circleId)
    signal homeActivated
    signal createRequested
    signal requestsRequested
    signal settingsRequested

    implicitWidth: 72

    function circleColor(circleId) {
        const colors = ["#267D91", "#A24F6F", "#477B57", "#916B32", "#6558A0"];
        let hash = 0;
        for (let index = 0; index < circleId.length; ++index)
            hash = ((hash << 5) - hash + circleId.charCodeAt(index)) | 0;
        return colors[(hash >>> 0) % colors.length];
    }

    function initials(name) {
        const words = name.trim().split(/\s+/);
        return words.map(word => word.charAt(0)).slice(0, 2).join("").toUpperCase();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Qt.platform.os === "osx" ? 24 : 12
        anchors.bottomMargin: 0
        spacing: 12

        NewIconButton {
            objectName: "circleHomeButton"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            iconSize: 28
            iconSource: JamiResources.jami_logo_icon_24dp_svg
            toolTipText: qsTr("Conversations")
            checked: root.currentCircleId === ""
            onClicked: root.homeActivated()
            QWKSetParentHitTestVisible {}
        }

        Rectangle {
            visible: root.circlesEnabled
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 28
            Layout.preferredHeight: 1
            color: JamiTheme.tabbarBorderColor
        }

        ListView {
            id: circleList
            objectName: "circleRailList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: contentHeight
            Layout.maximumHeight: contentHeight
            Layout.minimumHeight: 0
            clip: true
            spacing: 10
            model: root.circles
            visible: root.circlesEnabled
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 3
            }

            delegate: Item {
                id: entry
                required property var modelData
                readonly property bool selected: root.currentCircleId === modelData.id
                width: circleList.width
                height: 50

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: entry.selected ? 28 : circleButton.hovered ? 12 : 0
                    radius: 1.5
                    color: JamiTheme.textColor
                    Behavior on height {
                        NumberAnimation {
                            duration: 140
                        }
                    }
                }

                NewIconButton {
                    id: circleButton
                    objectName: "circleButton_" + entry.modelData.id
                    anchors.centerIn: parent
                    width: 48
                    height: 48
                    iconSize: 28
                    leftPadding: 0
                    rightPadding: 0
                    topPadding: 0
                    bottomPadding: 0
                    toolTipText: entry.modelData.name
                    checked: entry.selected
                    layer.enabled: circleAvatar.status === Image.Ready
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            visible: false
                            width: circleButton.width
                            height: circleButton.height
                            radius: circleButton.background.radius
                        }
                    }
                    contentItem: Item {
                        Text {
                            anchors.fill: parent
                            visible: circleAvatar.status !== Image.Ready
                            text: root.initials(entry.modelData.name)
                            color: "white"
                            font.bold: true
                            font.pixelSize: 16
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        Image {
                            id: circleAvatar
                            objectName: "circleAvatar_" + entry.modelData.id
                            anchors.fill: parent
                            source: entry.modelData.avatar ? "data:image/png;base64," + entry.modelData.avatar : ""
                            sourceSize: Qt.size(48, 48)
                            fillMode: Image.PreserveAspectCrop
                            horizontalAlignment: Image.AlignHCenter
                            verticalAlignment: Image.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        color: root.circleColor(entry.modelData.id)
                        radius: entry.selected || circleButton.hovered ? 16 : 24
                        border.width: circleButton.activeFocus ? 2 : 0
                        border.color: JamiTheme.textColor
                        Behavior on radius {
                            NumberAnimation {
                                duration: 160
                            }
                        }
                    }
                    onClicked: root.circleActivated(entry.modelData.id)
                }
            }
        }

        NewIconButton {
            objectName: "createCircleButton"
            visible: root.circlesEnabled
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            iconSize: 28
            iconSource: JamiResources.add_24dp_svg
            iconColor: JamiTheme.buttonTintedBlue
            toolTipText: qsTr("Create a circle")
            onClicked: root.createRequested()
        }

        NewIconButton {
            objectName: "circleRequestsButton"
            Layout.alignment: Qt.AlignHCenter
            visible: root.circlesEnabled && root.requestCount > 0
            iconSize: 28
            iconSource: JamiResources.add_people_24dp_svg
            toolTipText: qsTr("Circle invitations (%1)").arg(root.requestCount)
            onClicked: root.requestsRequested()
            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                width: 10
                height: 10
                radius: 5
                color: JamiTheme.buttonTintedBlue
            }
        }

        Item {
            Layout.fillHeight: true
        }

        NewIconButton {
            objectName: "railSettingsButton"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            iconSize: 28
            iconSource: JamiResources.settings_24dp_svg
            toolTipText: JamiStrings.openSettings
            onClicked: root.settingsRequested()
        }

        Loader {
            id: footerLoader
            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.implicitHeight || item.height : 0
            visible: item !== null
        }
    }
}
