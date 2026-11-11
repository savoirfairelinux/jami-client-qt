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
import QtQuick.Controls.Universal as UniversalStyle
import QtQuick.Layouts
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import net.jami.Enums 1.1
import net.jami.Models 1.1
import "../../commoncomponents"
import "../../settingsview/components"

SidePanelBase {
    id: root

    objectName: "SidePanel"

    readonly property var viewCoordinator: appContext ? appContext.viewCoordinator : null
    property var createConversationDialog: null
    property bool isEmptyAccount: conversationListView.model && conversationListView.count === 0
    readonly property alias circleModel: circles
    readonly property bool inCircle: circles.circleId !== ""
    property string channelFilter: ""

    readonly property real sidePanelIslandsMargin: viewCoordinator && viewCoordinator.isInSinglePaneMode ? JamiTheme.sidePanelIslandsSinglePaneModePadding : JamiTheme.sidePanelIslandsPadding

    color: JamiTheme.transparentColor
    UniversalStyle.Universal.theme: JamiTheme.darkTheme ? UniversalStyle.Universal.Dark : UniversalStyle.Universal.Light

    CircleModel {
        id: circles
        objectName: "sidePanelCircleModel"
        accountId: CurrentAccount.type === Profile.Type.SIP ? "" : LRCInstance.currentAccountId
        memberUri: CurrentAccount.uri
    }

    function openCircleWorkspace(circleId) {
        if (!viewCoordinator)
            return;
        circles.selectCircle(circleId);
        channelFilter = "";
        clearContactSearchBar();
        viewCoordinator.present("ConversationView");
    }

    function showConversations() {
        circles.selectCircle("");
        if (viewCoordinator)
            viewCoordinator.present(CurrentConversation.id ? "ConversationView" : "WelcomePage");
    }

    function showCircleDetails() {
        if (!viewCoordinator)
            return;
        viewCoordinator.present("ConversationView");
        viewCoordinator.getView("ConversationView").showCircleDetails();
    }

    function showChannelDetails() {
        if (!viewCoordinator)
            return;
        viewCoordinator.present("ConversationView");
        viewCoordinator.getView("ConversationView").showChannelDetails();
    }

    CircleDialog {
        id: circleDialog
        circleModel: circles
        onCircleActivated: circleId => root.openCircleWorkspace(circleId)
    }

    Connections {
        target: LRCInstance

        function onCurrentAccountIdChanged() {
            clearContactSearchBar();
        }
    }

    Connections {
        target: ConversationsAdapter

        function onConversationReady() {
            clearContactSearchBar();
        }
    }

    Connections {
        target: ConversationsAdapter

        function onShowSearchStatus(status) {
            searchStatusText.text = status;
        }

        function onTextFilterChanged(text) {
            // In the swarm details, "Go to conversation" can
            // change the search bar. Be sure to be synced
            contactSearchBar.textContent = text;
        }
    }

    function openCreateConversationDialog(isFeed) {
        if (createConversationDialog)
            return;
        createConversationDialog = viewCoordinator.presentDialog(appWindow.contentItem, "mainview/components/CreateConversationDialog.qml", {
                                                                     "viewCoordinator": viewCoordinator,
                                                                     "isFeed": isFeed
                                                                 }, true);
        if (!createConversationDialog)
            return;
        createConversationDialog.canceled.connect(() => newConversationTypeButton.forceActiveFocus());
        createConversationDialog.closed.connect(() => root.createConversationDialog = null);
    }

    function clearContactSearchBar() {
        contactSearchBar.clearText();
    }

    function selectCategory(category) {
        sidePanelTabBar.selectCategory(category);
    }

    Shortcut {
        sequence: "Ctrl+L"
        context: Qt.ApplicationShortcut
        enabled: root.visible && !root.createConversationDialog && !root.inCircle
        onActivated: {
            clearContactSearchBar();
            selectCategory(ConversationListProxyModel.All);
            conversationListView.forceActiveFocus();
        }
    }

    Item {
        anchors.fill: parent

        CircleRail {
            id: circleRail
            objectName: "mainCircleRail"
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: root.sidePanelIslandsMargin
            anchors.bottomMargin: root.sidePanelIslandsMargin
            width: 72
            circlesEnabled: circles.accountId !== ""
            circles: circles.circles
            currentCircleId: root.inCircle ? circles.circleId : ""
            requestCount: circles.requests.length
            onCircleActivated: circleId => root.openCircleWorkspace(circleId)
            onHomeActivated: root.showConversations()
            onCreateRequested: circleDialog.prepare("create", "")
            onRequestsRequested: circleDialog.prepare("requests", "")
            onSettingsRequested: {
                if (viewCoordinator)
                    viewCoordinator.present("SettingsView");
            }
            footer: Component {
                AccountComboBox {
                    objectName: "railAccountSelector"
                    appContext: root.appContext
                    compact: true

                    Shortcut {
                        sequence: "Ctrl+J"
                        context: Qt.ApplicationShortcut
                        onActivated: openAccountComboBox()
                    }
                }
            }
        }

        BackgroundGradient {
            id: chatViewGradientExtension

            anchors.top: parent.top
            anchors.left: circleRail.right
            anchors.right: parent.right

            height: JamiTheme.qwkTitleBarHeight + JamiTheme.sidePanelIslandsPadding * 2
        }

        ColumnLayout {
            anchors.fill: parent
            // Creates The floating rectangle itself
            anchors.margins: root.sidePanelIslandsMargin
            anchors.topMargin: JamiQmlUtils.isMacOS26OrLater ? JamiTheme.sidePanelIslandPaddingMac : root.sidePanelIslandsMargin
            anchors.leftMargin: (circleRail.visible ? circleRail.width : 0)
                                + (JamiQmlUtils.isMacOS26OrLater ? JamiTheme.sidePanelIslandPaddingMac : root.sidePanelIslandsMargin)
            anchors.rightMargin: {
                if (viewCoordinator && viewCoordinator.isInSinglePaneMode) {
                    return JamiTheme.sidePanelIslandsSinglePaneModePadding;
                }
                // This manual override for the right margin is necessary,
                // otherwise the shadow appears cut-off.
                return JamiTheme.sidePanelIslandRightPadding;
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    id: conversationListRect
                    objectName: "conversationListPanel"

                    anchors.fill: parent
                    color: JamiTheme.globalIslandColor
                    radius: JamiTheme.avatarBasedRadius
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        id: conversationListRectMultiEffect
                        anchors.fill: conversationListRect
                        shadowEnabled: true
                        shadowBlur: JamiTheme.shadowBlur
                        shadowColor: JamiTheme.shadowColor
                        shadowHorizontalOffset: JamiTheme.shadowHorizontalOffset
                        shadowVerticalOffset: JamiTheme.shadowVerticalOffset
                        shadowOpacity: JamiTheme.shadowOpacity
                    }
                }

                ColumnLayout {
                    id: conversationLayout

                    visible: !root.inCircle
                    anchors.fill: conversationListRect
                    spacing: 10

                    // We use this to update the donation banner visibility, instead of a timer.
                    onVisibleChanged: JamiQmlUtils.updateIsDonationBannerVisible()

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        anchors.fill: conversationListRect
                        maskEnabled: true
                        maskSource: ShaderEffectSource {
                            sourceItem: Rectangle {
                                width: conversationLayout.width
                                height: conversationLayout.height
                                radius: JamiTheme.avatarBasedRadius
                            }
                        }
                    }

                    RowLayout {
                        id: header

                        QWKSetParentHitTestVisible {}

                        width: parent.width
                        height: 40

                        Layout.topMargin: {
                            const basePadding = JamiTheme.sidePanelConversationsIslandTopPadding;
                            const macPadding = JamiTheme.sidePanelTopPaddingMac;
                            return JamiQmlUtils.isMacOS26OrLater ? basePadding + macPadding : basePadding;
                        }
                        Layout.leftMargin: Qt.platform.os === "osx" ? JamiTheme.itemMarginHorizontal
                                                                    : conversationListRect.radius - contactSearchBar.radius
                        Layout.rightMargin: Qt.platform.os === "osx" ? JamiTheme.itemMarginHorizontal : 15
                        Layout.alignment: Qt.AlignTop

                        Searchbar {
                            id: contactSearchBar

                            objectName: "contactSearchBar"

                            height: parent.height
                            Layout.fillWidth: true

                            placeHolderText: JamiStrings.searchOrAdd

                            Behavior on width {
                                NumberAnimation {
                                    duration: 1000
                                    easing.type: Easing.InOutQuad
                                }
                            }

                            onSearchBarTextChanged: function (text) {
                                // not calling positionViewAtBeginning will cause
                                // sort animation visual bugs
                                conversationListView.positionViewAtBeginning();
                                ConversationsAdapter.setFilter(text);
                            }

                            onAccepted: {
                                var listView = searchResultsListView.count ? searchResultsListView :
                                                                             conversationListView;
                                if (listView.count)
                                    listView.model.select(0);
                            }
                        }

                        PushButton {
                            id: sipPanelButton
                            radius: JamiTheme.primaryRadius

                            imageColor: JamiTheme.textColor
                            imagePadding: 8
                            normalColor: JamiTheme.newSwarmButtonColor

                            preferredSize: 40

                            visible: CurrentAccount.type === Profile.Type.SIP

                            source: sipInputPanelPopUp.shown ? JamiResources.round_close_24dp_svg : JamiResources.keypad_24dp_svg
                            toolTipText: sipInputPanelPopUp.shown ? JamiStrings.close : JamiStrings.sipInputPanel
                            onClicked: sipInputPanelPopUp.shown = !sipInputPanelPopUp.shown;
                        }

                        Button {
                            id: newConversationTypeButton

                            objectName: "newConversationTypeButton"

                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            padding: 0
                            visible: CurrentAccount.type !== Profile.Type.SIP

                            Accessible.name: JamiStrings.newGroup + " / " + JamiStrings.createNewFeed + " / " + JamiStrings.shareAMessage

                            onClicked: {
                                if (creationPopup.visible) {
                                    creationPopup.close();
                                } else {
                                    creationPopup.open();
                                }
                            }

                            contentItem: IconImage {
                                anchors.centerIn: parent

                                width: 24
                                height: 24

                                source: JamiResources.add_24dp_svg
                                sourceSize.width: 20
                                sourceSize.height: 20

                                color: JamiTheme.primaryTextColor
                            }

                            background: Rectangle {
                                radius: height / 2
                                color: {
                                    if (newConversationTypeButton.down)
                                        return JamiTheme.buttonTintedBluePressed;
                                    if (newConversationTypeButton.hovered)
                                        return JamiTheme.buttonTintedBlueHovered;
                                    return JamiTheme.buttonTintedBlue;
                                }
                                Behavior on color {
                                    ColorAnimation {
                                        duration: JamiTheme.shortFadeDuration
                                    }
                                }
                            }

                            Popup {
                                id: creationPopup

                                focus: true
                                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                                x: newConversationTypeButton.width - width
                                y: newConversationTypeButton.height + 4
                                width: Math.max(newConversationTypeButton.width,
                                                options.implicitWidth + leftPadding + rightPadding)
                                padding: 4

                                opacity: opened ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: JamiTheme.shortFadeDuration
                                    }
                                }

                                contentItem: ColumnLayout {
                                    id: options
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            {
                                                buttonLabel: JamiStrings.newGroup,
                                                buttonIcon: "qrc:/icons/create_swarm_24dp.svg",
                                                isFeed: false
                                            },
                                            {
                                                buttonLabel: JamiStrings.createNewFeed,
                                                buttonIcon: "qrc:/icons/create_feed_24dp.svg",
                                                isFeed: true
                                            }
                                        ]

                                        delegate: NewMaterialButton {
                                            Layout.fillWidth: true

                                            filledButton: true
                                            text: modelData.buttonLabel
                                            iconSource: modelData.buttonIcon

                                            onClicked: {
                                                creationPopup.close();
                                                openCreateConversationDialog(modelData.isFeed);
                                            }
                                        }
                                    }

                                    NewMaterialButton {
                                        objectName: "shareMessageButton"
                                        Layout.fillWidth: true

                                        filledButton: true
                                        text: JamiStrings.shareAMessage
                                        iconSource: JamiResources.bidirectional_send_black_24dp_svg

                                        onClicked: {
                                            creationPopup.close();
                                            viewCoordinator.presentDialog(appWindow.contentItem, "commoncomponents/ShareMessageMenu.qml", {
                                                "viewCoordinator": viewCoordinator
                                            });
                                        }
                                    }
                                }

                                background: Rectangle {
                                    color: JamiTheme.searchBarColor
                                    radius: 20 + creationPopup.padding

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
                        }
                    }

                    SidePanelTabBar {
                        id: sidePanelTabBar

                        showEmptyFeedHeading: root.isEmptyAccount

                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight
                        Layout.leftMargin: 15
                        Layout.rightMargin: 15
                        Layout.alignment: Qt.AlignTop

                        spacing: conversationLayout.spacing
                        visible: CurrentAccount.type !== Profile.Type.SIP &&
                                 !contactSearchBar.textContent
                    }

                    DonationBanner {
                        id: donationBanner

                        Layout.fillWidth: true
                        Layout.leftMargin: 15
                        Layout.rightMargin: 15

                        visible: JamiQmlUtils.isDonationBannerVisible
                    }

                    Timer {
                        id: locationIconTimer

                        property bool showIconArrow: true
                        property bool isSharingPosition:
                            PositionManager.positionShareConvIdsCount !== 0
                        property bool isReceivingPosition: PositionManager.sharingUrisCount
                                                           !== 0

                        interval: 750
                        running: isSharingPosition || isReceivingPosition
                        repeat: true
                        onTriggered: {
                            showIconArrow = !showIconArrow;
                        }
                    }

                    ConversationListView {
                        id: searchResultsListView

                        Layout.topMargin: 10
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredHeight: count * JamiTheme.smartListItemHeight + headerItem.height
                        Layout.maximumHeight: Math.max(0, (conversationLayout.height - header.height + 10 +
                                                           (donationBanner.visible ? donationBanner.height + conversationLayout.spacing : 0)) / 2)

                        visible: contactSearchBar.textContent
                        activeFocusOnTab: true

                        model: ConversationsAdapter.searchListProxyModel

                        delegate: SmartListItemDelegate {
                            showLocationIconArrow: locationIconTimer.showIconArrow

                            extraButtons.contentItem: NewIconButton {
                                id: sendContactRequestButton
                                QWKSetParentHitTestVisible {}

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter

                                iconSize: JamiTheme.iconButtonMedium
                                iconSource: JamiResources.add_people_24dp_svg
                                toolTipText: JamiStrings.addToConversations

                                // Disalbe due to fading issues
                                background.visible: false

                                visible: isTemporary || isBanned

                                onClicked: {
                                    console.log(isBanned);
                                    if (isBanned) {
                                        LRCInstance.selectConversation(UID);
                                        MessagesAdapter.unbanConversation(
                                                    CurrentConversation.id);
                                    } else {
                                        LRCInstance.selectConversation(UID);
                                        MessagesAdapter.sendConversationRequest();
                                    }
                                }
                            }

                            extraButtons.height: sendContactRequestButton.height
                            extraButtons.width: sendContactRequestButton.width
                        }
                        headerLabel: JamiStrings.searchResults
                        headerIconSource: JamiResources.person_outline_black_24dp_svg
                        headerVisible: true
                    }

                    Text {
                        id: searchStatusText

                        Layout.fillWidth: true
                        Layout.preferredHeight: sidePanelTabBar.height
                        Layout.leftMargin: 32
                        Layout.rightMargin: 32
                        Layout.alignment: Qt.AlignTop

                        visible: contactSearchBar.textContent && searchResultsListView.count === 0

                        color: JamiTheme.textColor
                        wrapMode: Text.WordWrap
                        font.pointSize: JamiTheme.filterItemFontSize
                        elide: Text.ElideRight

                        horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                    }

                    ConversationListView {
                        id: conversationListView

                        objectName: "sidebarConversationList"
                        readonly property bool feedSections: !contactSearchBar.textContent &&
                                                             ConversationsAdapter.category === ConversationListProxyModel.Feeds

                        activeFocusOnTab: true

                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        visible: !root.isEmptyAccount

                        model: ConversationsAdapter.convListProxyModel
                        headerLabel: JamiStrings.conversations
                        headerIconSource: JamiResources.chat_24dp_svg
                        headerVisible: contactSearchBar.textContent && model.count
                        section.property: feedSections ? "FeedSection" : ""
                        section.delegate: Rectangle {
                            required property string section
                            readonly property int feedSection: Number(section)

                            width: conversationListView.width
                            height: sectionTitle.implicitHeight + sectionTitle.anchors.topMargin + conversationLayout.spacing
                            color: JamiTheme.globalIslandColor

                            Text {
                                id: sectionTitle

                                readonly property rect glyphBounds: titleFontMetrics.tightBoundingRect(text)

                                anchors.left: parent.left
                                anchors.leftMargin: 16
                                anchors.top: parent.top
                                anchors.topMargin: parent.feedSection === ConversationList.OwnedFeeds ? 0 : conversationLayout.spacing

                                text: parent.feedSection === ConversationList.OwnedFeeds ? JamiStrings.myFeeds
                                    : parent.feedSection === ConversationList.AvailableFeeds ? JamiStrings.feedInvitations
                                    : JamiStrings.feeds
                                font.pointSize: JamiTheme.largeFontSize
                                font.weight: Font.Light
                                color: JamiTheme.textColor
                                Accessible.role: Accessible.Heading

                                FontMetrics {
                                    id: titleFontMetrics

                                    font: sectionTitle.font
                                }

                                transform: Translate {
                                    y: (sectionTitle.height - sectionTitle.glyphBounds.height) / 2 -
                                       sectionTitle.baselineOffset - sectionTitle.glyphBounds.y
                                }
                            }
                        }
                        delegate: SmartListItemDelegate {
                            showLocationIconArrow: locationIconTimer.showIconArrow

                            extraButtons.visible: conversationListView.feedSections && IsRequest
                            extraButtons.contentItem: NewIconButton {
                                id: acceptFeedInvitationButton
                                QWKSetParentHitTestVisible {}

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter

                                iconSize: JamiTheme.iconButtonMedium
                                iconSource: JamiResources.notification_add_24dp_svg
                                toolTipText: "Subscribe"

                                background.visible: false

                                onClicked: MessagesAdapter.acceptInvitation(UID)
                            }

                            extraButtons.height: acceptFeedInvitationButton.height
                            extraButtons.width: acceptFeedInvitationButton.width
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        visible: root.isEmptyAccount

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 16

                            // For empty accounts, we need the parent (Item) to act as spacer,
                            // Setting the visibiltiy will allow the search results to be forced at the top

                            visible: contactSearchBar.textContent === ""

                            Image {
                                readonly property bool monochromeIcon: ConversationsAdapter.category === ConversationListProxyModel.OneToOne ||
                                                                       ConversationsAdapter.category === ConversationListProxyModel.Feeds

                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: {
                                    if (ConversationsAdapter.category === ConversationListProxyModel.All)
                                        return Math.min(200, Math.max(0, conversationListRect.width - 32));
                                    return ConversationsAdapter.category === ConversationListProxyModel.OneToOne
                                           ? JamiTheme.iconButtonExtraLarge : 58;
                                }
                                Layout.preferredHeight: ConversationsAdapter.category === ConversationListProxyModel.All
                                                        ? Layout.preferredWidth * 156 / 554 : Layout.preferredWidth

                                source: switch (ConversationsAdapter.category) {
                                        case ConversationListProxyModel.All:
                                            return JamiResources.jami_tumbleweed_svg;
                                        case ConversationListProxyModel.OneToOne:
                                            return JamiResources.ghost_line_24dp_svg;
                                        case ConversationListProxyModel.Groups:
                                            return JamiResources.no_groups_svg;
                                        case ConversationListProxyModel.Feeds:
                                            return JamiResources.feed_24dp_svg;
                                        default:
                                            return "";
                                        }
                                fillMode: Image.PreserveAspectFit
                                sourceSize.width: Math.ceil(width)
                                sourceSize.height: Math.ceil(height)
                                opacity: 0.66

                                layer.enabled: monochromeIcon || JamiTheme.darkTheme
                                layer.effect: monochromeIcon ? iconTint : illustrationInversion

                                Component {
                                    id: iconTint

                                    ColorOverlay {
                                        color: JamiTheme.textColor
                                    }
                                }

                                Component {
                                    id: illustrationInversion

                                    LevelAdjust {
                                        minimumOutput: Qt.rgba(1, 1, 1, 0)
                                        maximumOutput: Qt.rgba(0, 0, 0, 1)
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter

                                Layout.maximumWidth: conversationListRect.width - 32
                                text: ConversationsAdapter.category === ConversationListProxyModel.Feeds ? JamiStrings.noFeeds :
                                                                                                           ConversationsAdapter.invitationsOnly ? JamiStrings.noInvitations :
                                                                                                                                                  ConversationsAdapter.category === ConversationListProxyModel.Groups ? JamiStrings.noGroupConversations :
                                                                                                                                                                                                                        JamiStrings.noConversations
                                color: JamiTheme.textColor
                                elide: Text.ElideRight
                                wrapMode: Text.WordWrap

                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }

                            NewMaterialButton {
                                objectName: "emptyConversationAction"

                                Layout.alignment: Qt.AlignHCenter

                                filledButton: true
                                color: JamiTheme.buttonTintedBlue
                                iconSource: switch (ConversationsAdapter.category) {
                                            case ConversationListProxyModel.All:
                                            case ConversationListProxyModel.OneToOne:
                                                return JamiResources.add_24dp_svg ;
                                            case ConversationListProxyModel.Groups:
                                                return JamiResources.add_people_24dp_svg;
                                            case ConversationListProxyModel.Feeds:
                                                return JamiResources.create_feed_24dp_svg;
                                            default:
                                                return "";
                                            }
                                text: switch (ConversationsAdapter.category) {
                                      case ConversationListProxyModel.All:
                                      case ConversationListProxyModel.OneToOne:
                                          return JamiStrings.addAContact;
                                      case ConversationListProxyModel.Groups:
                                          return JamiStrings.createAGroup;
                                      case ConversationListProxyModel.Feeds:
                                          return JamiStrings.createAFeed;
                                      default:
                                          return "";
                                      }
                                visible: !ConversationsAdapter.invitationsOnly

                                onClicked: {
                                    switch (ConversationsAdapter.category) {
                                    case ConversationListProxyModel.Groups:
                                        root.openCreateConversationDialog(false);
                                        break;
                                    case ConversationListProxyModel.Feeds:
                                        root.openCreateConversationDialog(true);
                                        break;
                                    default:
                                        contactSearchBar.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                Loader {
                    anchors.fill: conversationListRect
                    anchors.margins: 12
                    active: root.inCircle
                    visible: active
                    sourceComponent: ColumnLayout {
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Label {
                                    Layout.fillWidth: true
                                    text: (circles.circles.find(circle => circle.id === circles.circleId) || {}).name || ""
                                    color: JamiTheme.textColor
                                    font.bold: true
                                    font.pixelSize: 17
                                    elide: Text.ElideRight
                                }
                                Label {
                                    readonly property int memberCount: circles.members.filter(member => member.state === "active").length
                                    text: memberCount === 1 ? qsTr("1 member") : qsTr("%1 members").arg(memberCount)
                                    color: JamiTheme.buttonTintedGreyHovered
                                    font.pixelSize: 12
                                }
                            }
                            NewIconButton {
                                objectName: "circleDetailsButton"
                                iconSize: 24
                                iconSource: JamiResources.informations_black_24dp_svg
                                toolTipText: qsTr("Circle details")
                                onClicked: root.showCircleDetails()
                                QWKSetParentHitTestVisible {}
                            }
                            NewIconButton {
                                objectName: "createCircleChannelButton"
                                iconSize: 24
                                iconSource: JamiResources.add_24dp_svg
                                toolTipText: qsTr("Create a channel")
                                enabled: circles.permissions.includes("manage-channels")
                                onClicked: circleDialog.prepare("channel", "")
                                QWKSetParentHitTestVisible {}
                            }
                            NewIconButton {
                                iconSize: 24
                                iconSource: JamiResources.more_vert_24dp_svg
                                toolTipText: qsTr("Circle options")
                                onClicked: circleMenu.popup()
                                QWKSetParentHitTestVisible {}

                                Menu {
                                    id: circleMenu
                                    MenuItem {
                                        text: qsTr("Circle details")
                                        onTriggered: root.showCircleDetails()
                                    }
                                    MenuItem {
                                        text: qsTr("Members")
                                        onTriggered: circleDialog.prepare("members", "")
                                    }
                                    MenuItem {
                                        text: qsTr("Member permissions")
                                        enabled: circles.administrator
                                        onTriggered: circleDialog.prepare("defaults", "")
                                    }
                                    MenuItem {
                                        text: qsTr("Circle profile")
                                        enabled: circles.permissions.includes("update-profile")
                                        onTriggered: circleDialog.prepare("rename", "")
                                    }
                                    MenuSeparator {}
                                    MenuItem {
                                        text: qsTr("Refresh")
                                        onTriggered: circles.refresh()
                                    }
                                    MenuItem {
                                        text: qsTr("Leave circle")
                                        onTriggered: circleDialog.prepare("leave", "")
                                    }
                                }
                            }
                        }

                        Searchbar {
                            objectName: "circleChannelSearchBar"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            placeHolderText: qsTr("Find a channel")
                            textContent: root.channelFilter
                            onSearchBarTextChanged: text => root.channelFilter = text
                        }

                        JamiListView {
                            id: channelList
                            objectName: "circleChannelList"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: circles.channels.filter(channel => channel.archived !== "true"
                                   && channel.name.toLowerCase().includes(root.channelFilter.toLowerCase()))
                            delegate: ItemDelegate {
                                id: channelRow
                                required property var modelData
                                width: channelList.width
                                height: 44
                                topPadding: 0
                                bottomPadding: 0
                                leftPadding: JamiTheme.itemPadding
                                rightPadding: leftPadding
                                leftInset: 0
                                rightInset: 0
                                topInset: JamiTheme.itemMarginVertical
                                bottomInset: JamiTheme.itemMarginVertical
                                highlighted: circles.channelId === modelData.id
                                Accessible.name: modelData.name
                                contentItem: RowLayout {
                                    spacing: 10
                                    Label {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: "#"
                                        color: JamiTheme.buttonTintedGreyHovered
                                        font.pixelSize: 22
                                    }
                                    Label {
                                        objectName: "circleChannelName"
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        text: modelData.name
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        wrapMode: Text.NoWrap
                                        font.pointSize: JamiTheme.mediumFontSize
                                        color: JamiTheme.textColor
                                        opacity: modelData.archived === "true" ? 0.6 : 1
                                    }
                                }
                                background: Rectangle {
                                    radius: JamiTheme.avatarBasedRadius
                                    color: channelRow.highlighted ? JamiTheme.smartListSelectedColor
                                           : channelRow.hovered || channelRow.activeFocus ? JamiTheme.smartListHoveredColor
                                           : JamiTheme.globalIslandColor
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: JamiTheme.shortFadeDuration
                                        }
                                    }
                                }
                                onClicked: {
                                    circles.selectChannel(modelData.id);
                                    if (viewCoordinator)
                                        viewCoordinator.present("ConversationView");
                                }
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    onTapped: {
                                        circles.selectChannel(channelRow.modelData.id);
                                        channelMenu.popup();
                                    }
                                }
                                Menu {
                                    id: channelMenu
                                    objectName: "circleChannelContextMenu"
                                    MenuItem {
                                        text: qsTr("Channel details")
                                        onTriggered: root.showChannelDetails()
                                    }
                                    MenuItem {
                                        objectName: "editChannelProfileAction"
                                        text: qsTr("Channel profile")
                                        enabled: circles.channelPermissions.includes("manage-channels")
                                        onTriggered: circleDialog.prepare("renameChannel", channelRow.modelData.id)
                                    }
                                    MenuSeparator {}
                                    MenuItem {
                                        text: qsTr("Archive channel")
                                        enabled: circles.channelPermissions.includes("manage-channels")
                                        onTriggered: circleDialog.prepare("archive", channelRow.modelData.id)
                                    }
                                }
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.channelFilter ? qsTr("No matching channels") : qsTr("No accessible channels")
                            visible: channelList.count === 0
                            wrapMode: Text.Wrap
                            color: JamiTheme.textColor
                        }

                    }
                }

                ScrollFadeGradient {
                    id: gradientRectTop

                    flickable: conversationListView
                    atTop: true
                    visible: !root.inCircle && opacity > 0

                    anchors.top: conversationLayout.top
                    anchors.topMargin: header.height + JamiTheme.sidePanelConversationsIslandTopPadding + 10 + (sidePanelTabBar.visible ? sidePanelTabBar.height : 0)

                    width: conversationLayout.width
                    z: conversationLayout.z + 1
                }

                ScrollFadeGradient {
                    id: gradientRect

                    flickable: conversationListView
                    visible: !root.inCircle && opacity > 0

                    anchors.bottom: conversationLayout.bottom
                    anchors.bottomMargin: -1

                    width: conversationLayout.width

                    bottomRightRadius: JamiTheme.avatarBasedRadius
                    bottomLeftRadius: JamiTheme.avatarBasedRadius

                    z: conversationLayout.z + 1
                }
            }

        }

        SipInputPanel {
            id: sipInputPanelPopUp

            popupX: sipPanelButton.x - sipInputPanelPopUp.width / 2 - 10
            popupY: sipPanelButton.y + sipPanelButton.height + 24
            shown: false

            onDigitPressed: {
                contactSearchBar.textContent += digit;
            }
        }
    }
}
