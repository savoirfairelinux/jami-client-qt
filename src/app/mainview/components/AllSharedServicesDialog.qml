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
import QtQuick.Controls.impl
import QtQuick.Layouts
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import net.jami.Models 1.1
import "../../commoncomponents"
import "../../commoncomponents/contextmenu"
import "../../settingsview/components"

BaseModalDialog {
    id: root

    required property var viewCoordinator

    implicitWidth: parent ? Math.min(720, Math.max(0, parent.width - 64)) : 720
    height: parent
        ? Math.min(implicitHeight, parent.height * 0.7, Math.max(0, parent.height - 64))
        : implicitHeight

    property var peers: new Map()
    property var requests: new Map()
    property int pendingCount: 0
    readonly property bool loading: pendingCount > 0

    property var remoteServices: ({})
    property var localServices: []

    readonly property var services: {
        const all = localServices.concat(...Object.values(remoteServices));
        return all.sort((a, b) => a.name.localeCompare(b.name) || a.ownerName.localeCompare(b.ownerName));
    }

    readonly property var filteredServices: {
        const query = searchBar.text.trim().toLocaleLowerCase();
        return services.filter(service => (service.isLocal || showUnavailable.checked || service.available)
            && (!query || [service.name, service.description, service.ownerName, service.conversationTitle]
                .some(value => value.toLocaleLowerCase().includes(query))));
    }

    property var activeTunnels: ({})
    property string failedServiceKey: ""

    titleText: JamiStrings.sharedServicesSectionTitle
    title: titleText

    headerLeadingButton: Component {
        NewIconButton {
            id: moreButton
            objectName: "sharedServicesMoreButton"

            iconSize: JamiTheme.iconButtonMedium
            iconSource: JamiResources.more_vert_24dp_svg
            toolTipText: JamiStrings.moreOptions

            onClicked: optionsMenu.popup(moreButton, 0, moreButton.height)
        }
    }

    function serviceEntries(services, peer, isLocal) {
        return services.map(service => ({
            id: service.id,
            name: service.name || service.id,
            description: service.description || "",
            available: service.available !== false,
            ownerUri: peer.uri,
            ownerName: peer.uri === CurrentAccount.uri ? CurrentAccount.bestName || peer.name : peer.name,
            conversationId: peer.conversationId,
            conversationTitle: peer.conversationTitle,
            isLocal: isLocal,
            serviceEnabled: !isLocal || ["true", "1"].includes(String(service.enabled ?? true).toLowerCase()),
            policy: isLocal ? service.policy || "contacts" : "",
            device: service.device || "",
            preferredPort: Number(service.preferredPort) || 0,
            scheme: service.scheme || (service.type === "embedded" ? "http" : ""),
            localHost: service.localHost || "127.0.0.1",
            localPort: service.localPort
        }));
    }

    function loadLocalServices() {
        const peer = peers.get(CurrentAccount.uri);
        localServices = peer ? serviceEntries(SharedServicesAdapter.getSharedServices(CurrentAccount.id), peer, true) : [];
    }

    function serviceKey(peerUri, device, serviceId) {
        return JSON.stringify([peerUri, device, serviceId]);
    }

    function refreshTunnels() {
        const tunnels = {};
        for (const tunnel of SharedServicesAdapter.getActiveTunnels(CurrentAccount.id))
            tunnels[serviceKey(tunnel.peerUri, tunnel.deviceId, tunnel.serviceId)] = tunnel;
        activeTunnels = tunnels;
    }

    function activateService(service) {
        if (service.isLocal && !service.serviceEnabled)
            return;

        const key = serviceKey(service.ownerUri, service.device, service.id);
        const accountId = CurrentAccount.id;
        let host = service.localHost;
        let port = service.localPort;
        if (!service.isLocal) {
            host = "127.0.0.1";
            let tunnel = activeTunnels[key];
            if (!tunnel) {
                if (!service.available)
                    return;

                const id = SharedServicesAdapter.openServiceTunnel(accountId, service.ownerUri,
                    service.device, service.id, service.name, service.preferredPort);
                if (!id && service.preferredPort)
                    SharedServicesAdapter.openServiceTunnel(accountId, service.ownerUri,
                        service.device, service.id, service.name, 0);

                refreshTunnels();
                tunnel = activeTunnels[key];
                if (!tunnel) {
                    failedServiceKey = key;
                    return;
                }
            }
            port = tunnel.localPort;
        }

        failedServiceKey = "";
        if (host.includes(":") && !host.startsWith("["))
            host = "[" + host + "]";
        const endpoint = host + ":" + port;
        if (service.scheme === "http" || service.scheme === "https") {
            openWebService.url = service.scheme + "://" + endpoint;
            openWebService.open();
        } else {
            UtilsAdapter.setClipboardText(endpoint);
        }
    }

    onAboutToShow: {
        searchBar.text = "";
        failedServiceKey = "";
        refreshTunnels();
        remoteServices = ({});
        peers = new Map(SharedServicesAdapter.servicePeers(CurrentAccount.id).map(peer => [peer.uri, peer]));
        loadLocalServices();
        for (const uri of peers.keys()) {
            const requestId = SharedServicesAdapter.queryPeerServices(CurrentAccount.id, uri);
            if (requestId)
                requests.set(uri, requestId);
        }
        pendingCount = requests.size;
    }

    onAboutToHide: {
        optionsMenu.close();
        openWebService.close();
        requests.clear();
        peers.clear();
        pendingCount = 0;
    }

    BaseContextMenu {
        id: optionsMenu
        objectName: "sharedServicesOptionsMenu"

        GeneralMenuItem {
            id: showUnavailable
            objectName: "showUnavailableServices"

            parentMenu: optionsMenu
            itemName: JamiStrings.sharedServicesShowUnavailable
            checkable: true
            checked: true
        }
    }

    ConfirmDialog {
        id: openWebService
        objectName: "openWebService"

        property string url

        titleText: JamiStrings.openExternalLink
        textLabel: JamiStrings.confirmNavigationDescription
        confirmLabel: JamiStrings.open

        onAccepted: Qt.openUrlExternally(url)
    }

    Connections {
        target: CurrentAccount

        function onIdChanged() {
            root.close();
        }
    }

    Connections {
        target: SharedServicesAdapter
        enabled: root.visible

        function onRefreshSharedServices() {
            root.loadLocalServices();
        }

        function onTunnelOpened(accountId, tunnelId, localPort) {
            if (accountId === CurrentAccount.id)
                root.refreshTunnels();
        }

        function onTunnelClosed(accountId, tunnelId, reason) {
            if (accountId !== CurrentAccount.id)
                return;
            if (reason !== "closed") {
                const key = Object.keys(root.activeTunnels).find(key => root.activeTunnels[key].id === tunnelId);
                if (key)
                    root.failedServiceKey = key;
            }
            root.refreshTunnels();
        }

        function onPeerServicesReceived(requestId, accountId, peerUri, status, services) {
            if (accountId !== CurrentAccount.id || !root.peers.has(peerUri))
                return;
            if (requestId !== 0) {
                if (requestId !== root.requests.get(peerUri))
                    return;
                root.requests.delete(peerUri);
                root.pendingCount = root.requests.size;
            }
            if (status === SharedServicesAdapter.PeerServicesStatus.OK) {
                root.remoteServices = Object.assign({}, root.remoteServices, {
                    [peerUri]: root.serviceEntries(services, root.peers.get(peerUri), false)
                });
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: 8

        Searchbar {
            id: searchBar
            objectName: "sharedServicesSearch"

            Layout.fillWidth: true
            Layout.preferredHeight: JamiTheme.searchBarPreferredHeight

            placeHolderText: JamiStrings.sharedServicesSearch

            textField.Accessible.name: placeHolderText
            textField.Accessible.description: ""
        }

        Flickable {
            id: servicesScroll
            Layout.fillWidth: true
            Layout.fillHeight: true

            implicitHeight: contentHeight
            contentWidth: width
            contentHeight: sectionsColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            maximumFlickVelocity: 1024

            function reveal(item) {
                if (!item)
                    return;
                const top = item.mapToItem(sectionsColumn, 0, 0).y;
                if (top < contentY)
                    contentY = top;
                else if (top + item.height > contentY + height)
                    contentY = Math.min(contentHeight - height, top + item.height - height);
            }

            function moveToSection(grid, direction) {
                const other = sections.itemAt(grid.sectionIndex + direction)?.grid;
                if (!other || !other.count)
                    return false;
                const column = grid.currentIndex % grid.columns;
                other.currentIndex = direction > 0 ? Math.min(column, other.count - 1)
                    : Math.min(Math.floor((other.count - 1) / other.columns) * other.columns + column, other.count - 1);
                other.forceActiveFocus();
                reveal(other.currentItem);
                return true;
            }

            ScrollBar.vertical: JamiScrollBar {
                attachedFlickableMoving: servicesScroll.moving
                z: 2
            }

            ScrollFadeGradient {
                parent: servicesScroll
                flickable: servicesScroll
                atTop: true
            }

            ScrollFadeGradient {
                parent: servicesScroll
                flickable: servicesScroll
            }

            Column {
                id: sectionsColumn
                width: servicesScroll.width
                spacing: 8

                Repeater {
                    id: sections
                    model: [true, false]

                    delegate: Column {
                        id: section
                        required property bool modelData
                        required property int index
                        property alias grid: servicesGrid

                        width: sectionsColumn.width
                        spacing: 8

                        RowLayout {
                            width: parent.width
                            spacing: 8

                            IconImage {
                                objectName: section.modelData ? "myServicesHeadingIcon" : "sharedServicesHeadingIcon"
                                Layout.preferredWidth: JamiTheme.iconButtonMedium
                                Layout.preferredHeight: JamiTheme.iconButtonMedium
                                source: section.modelData ? JamiResources.location_home_24dp_svg : JamiResources.planet_24dp_svg
                                sourceSize.width: JamiTheme.iconButtonMedium
                                sourceSize.height: JamiTheme.iconButtonMedium
                                color: JamiTheme.textColor
                            }

                            Text {
                                objectName: section.modelData ? "myServicesHeading" : "sharedServicesHeading"
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: section.modelData ? JamiStrings.myServicesHeading : JamiStrings.sharedServicesHeading
                                color: JamiTheme.textColor
                                font.pointSize: JamiTheme.largeFontSize
                                font.weight: Font.Light
                                elide: Text.ElideRight
                                Accessible.role: Accessible.Heading
                            }

                            NewMaterialButton {
                                objectName: "manageSharedServices"
                                Layout.maximumWidth: Math.max(0, parent.width - JamiTheme.iconButtonMedium - 2 * parent.spacing)
                                visible: section.modelData
                                filledButton: true
                                text: JamiStrings.sharedServicesManage
                                iconSource: JamiResources.settings_24dp_svg

                                onClicked: {
                                    const coordinator = root.viewCoordinator;
                                    root.close();
                                    coordinator.present("SettingsView");
                                    Qt.callLater(() => coordinator.getView("SettingsView")?.leftPaneItem.open(6));
                                }
                            }
                        }

                        ColumnLayout {
                            width: parent.width
                            visible: servicesGrid.count === 0 || (!section.modelData && root.loading)

                            BusyIndicator {
                                objectName: section.modelData ? "" : "sharedServicesLoading"
                                Layout.alignment: Qt.AlignHCenter
                                visible: !section.modelData && root.loading
                                running: visible
                            }

                            IconImage {
                                objectName: section.modelData ? "myServicesEmptyIcon" : "sharedServicesEmptyIcon"
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: JamiTheme.iconButtonExtraLarge * 1.25
                                Layout.preferredHeight: Layout.preferredWidth
                                visible: section.modelData || !root.loading
                                source: section.modelData ? JamiResources.no_local_services_svg : JamiResources.no_shared_services_svg
                                sourceSize.width: Math.ceil(Layout.preferredWidth)
                                sourceSize.height: Math.ceil(Layout.preferredWidth)
                                color: JamiTheme.textColor
                                opacity: 0.66
                            }

                            Label {
                                objectName: section.modelData ? "myServicesEmpty" : "sharedServicesEmpty"
                                Layout.fillWidth: true
                                text: !section.modelData && root.loading ? JamiStrings.sharedServicesLoading
                                    : searchBar.text.trim() ? JamiStrings.servicesNoMatches
                                    : section.modelData ? JamiStrings.myServicesNoResults
                                    : root.services.some(service => !service.isLocal) ? JamiStrings.sharedServicesNoAvailable
                                    : JamiStrings.sharedServicesNoResults
                                color: JamiTheme.textColor
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                            }
                        }

                        GridView {
                            id: servicesGrid
                            objectName: section.modelData ? "myServicesGrid" : "sharedServicesGrid"

                            readonly property int sectionIndex: section.index
                            readonly property int columns: width >= 2 * 154 ? 2 : 1
                            readonly property real tileGap: JamiTheme.preferredMarginSize / 2
                            readonly property real tilePadding: Math.min(Math.max(0, cellWidth - tileGap) / 4, JamiTheme.calcSize(10))
                            readonly property real lineGap: JamiTheme.preferredMarginSize / 4

                            width: parent.width
                            height: Math.ceil(count / columns) * cellHeight
                            cellWidth: width / columns
                            cellHeight: Math.max(JamiTheme.iconButtonMedium,
                                Math.ceil(titleMetrics.height), Math.ceil(detailMetrics.height) + 4)
                                + lineGap + Math.ceil(detailMetrics.height)
                                + Math.max(JamiTheme.iconButtonSmall, Math.ceil(detailMetrics.height))
                                + 2 * tilePadding + lineGap + tileGap

                            interactive: false

                            activeFocusOnTab: true
                            keyNavigationEnabled: true
                            keyNavigationWraps: false

                            model: root.filteredServices.filter(service => service.isLocal === section.modelData)

                            FontMetrics {
                                id: titleMetrics

                                font.pixelSize: JamiTheme.sharedServicesDelegateTitlePixelSize
                            }

                            FontMetrics {
                                id: detailMetrics

                                font.pixelSize: JamiTheme.sharedServicesDelegateDescriptionPixelSize
                            }

                            delegate: ItemDelegate {
                                id: tile

                                required property int index
                                required property var modelData

                                width: Math.max(0, servicesGrid.cellWidth - servicesGrid.tileGap)
                                height: servicesGrid.cellHeight - servicesGrid.tileGap
                                padding: servicesGrid.tilePadding

                                readonly property string serviceKey: root.serviceKey(modelData.ownerUri, modelData.device, modelData.id)
                                readonly property var tunnel: modelData.isLocal ? undefined : root.activeTunnels[serviceKey]
                                readonly property bool connectionFailed: root.failedServiceKey === serviceKey
                                readonly property bool errorAppearance: connectionFailed
                                    || (modelData.isLocal && !modelData.serviceEnabled)

                                readonly property bool ownService: modelData.ownerUri === CurrentAccount.uri
                                readonly property string sourceName: modelData.conversationTitle
                                    && modelData.conversationTitle !== modelData.ownerName
                                    ? modelData.ownerName + " · " + modelData.conversationTitle : modelData.ownerName

                                readonly property string details: connectionFailed ? JamiStrings.sharedServicesConnectFailed
                                    : !modelData.serviceEnabled ? JamiStrings.sharedServicesDisabled
                                    : tunnel ? JamiStrings.sharedServicesTunnelOpened.arg("127.0.0.1:" + tunnel.localPort)
                                    : modelData.available ? modelData.description : JamiStrings.sharedServicesUnavailable
                                readonly property bool missingDescription: !details.trim()
                                readonly property string displayDetails: missingDescription ? JamiStrings.noDescription : details

                                text: modelData.name

                                focusPolicy: Qt.NoFocus
                                enabled: modelData.serviceEnabled && (modelData.available || !!tunnel)
                                hoverEnabled: true
                                highlighted: GridView.isCurrentItem

                                contentItem: ColumnLayout {
                                    spacing: servicesGrid.lineGap

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.maximumHeight: Infinity

                                        spacing: servicesGrid.tileGap

                                        IconImage {
                                            objectName: "sharedServiceIcon"

                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: Math.max(0, (titleRow.height - JamiTheme.iconButtonMedium) / 2)
                                            Layout.preferredWidth: JamiTheme.iconButtonMedium
                                            Layout.preferredHeight: JamiTheme.iconButtonMedium

                                            source: tile.connectionFailed ? JamiResources.error_outline_black_24dp_svg
                                                : !tile.modelData.available ? JamiResources.globe_2_cancel_24dp_svg
                                                : tile.modelData.scheme === "http" ? JamiResources.language_24dp_svg
                                                : tile.modelData.scheme === "https" ? JamiResources.vpn_lock_2_24dp_svg
                                                : JamiResources.build_circle_24dp_svg
                                            sourceSize.width: JamiTheme.iconButtonMedium
                                            sourceSize.height: JamiTheme.iconButtonMedium
                                            color: tile.connectionFailed ? JamiTheme.red_ : JamiTheme.textColor

                                            visible: !tile.tunnel
                                        }

                                        Item {
                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: Math.max(0, (titleRow.height - JamiTheme.iconButtonMedium) / 2)
                                            Layout.preferredWidth: disconnectButton.implicitWidth
                                            Layout.preferredHeight: JamiTheme.iconButtonMedium
                                            visible: !!tile.tunnel

                                            NewIconButton {
                                                id: disconnectButton
                                                objectName: "disconnectSharedService"

                                                anchors.centerIn: parent
                                                iconSize: JamiTheme.iconButtonMedium
                                                iconSource: JamiResources.stop_circle_24dp_svg
                                                iconColor: JamiTheme.red_
                                                toolTipText: JamiStrings.sharedServicesDisconnect
                                                background: null

                                                onClicked: SharedServicesAdapter.closeServiceTunnel(CurrentAccount.id, tile.tunnel.id)
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignTop

                                            spacing: servicesGrid.lineGap

                                            Row {
                                                id: titleRow
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Math.max(JamiTheme.iconButtonMedium,
                                                    Math.ceil(titleMetrics.height), Math.ceil(detailMetrics.height) + 4)
                                                spacing: servicesGrid.lineGap
                                                clip: true

                                                Text {
                                                    objectName: "sharedServiceTitle"

                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: Math.min(implicitWidth, Math.max(0, parent.width
                                                        - (tile.modelData.isLocal ? policyLabel.width + parent.spacing : 0)))

                                                    text: tile.modelData.name
                                                    textFormat: Text.PlainText
                                                    font: titleMetrics.font
                                                    elide: Text.ElideRight
                                                    color: JamiTheme.textColor
                                                }

                                                Label {
                                                    id: policyLabel
                                                    objectName: "sharedServicePolicy"

                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: tile.modelData.isLocal
                                                    padding: 2
                                                    leftPadding: background.radius
                                                    rightPadding: background.radius
                                                    text: tile.modelData.policy === "public" ? JamiStrings.sharedServicesPolicyTagPublic
                                                        : tile.modelData.policy === "specific" ? JamiStrings.sharedServicesPolicyTagSpecific
                                                        : JamiStrings.sharedServicesPolicyTagContacts
                                                    elide: Text.ElideRight
                                                    font.pixelSize: JamiTheme.sharedServicesDelegateDescriptionPixelSize
                                                    color: JamiTheme.textColor

                                                    background: Rectangle {
                                                        radius: height / 2
                                                        border.color: JamiTheme.tintedBlue
                                                        color: JamiTheme.transparentColor
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        objectName: "sharedServiceDetails"

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: Math.ceil(detailMetrics.height)

                                        text: tile.displayDetails
                                        textFormat: Text.PlainText
                                        font.pixelSize: detailMetrics.font.pixelSize
                                        font.italic: tile.missingDescription
                                        elide: Text.ElideRight
                                        color: JamiTheme.textColor
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true

                                        spacing: 4

                                        Avatar {
                                            Layout.preferredWidth: JamiTheme.iconButtonSmall
                                            Layout.preferredHeight: JamiTheme.iconButtonSmall

                                            mode: tile.ownService ? Avatar.Mode.Account : Avatar.Mode.Contact
                                            imageId: tile.ownService ? CurrentAccount.id : tile.modelData.ownerUri
                                            showPresenceIndicator: false
                                        }

                                        Text {
                                            Layout.fillWidth: true

                                            text: tile.sourceName
                                            textFormat: Text.PlainText
                                            font: detailMetrics.font
                                            elide: Text.ElideRight
                                            color: JamiTheme.textColor
                                        }
                                    }
                                }

                                background: Rectangle {
                                    radius: JamiTheme.messageBubbleRadius
                                    color: {
                                        const base = JamiTheme.globalBackgroundColor;
                                        if (tile.errorAppearance)
                                            return Qt.tint(base, Qt.alpha(JamiTheme.red_, 0.08));
                                        return tile.tunnel ? Qt.tint(base, Qt.alpha(JamiTheme.sharedServicesConnectColor, 0.08)) : base;
                                    }

                                    border.width: tile.tunnel && !tile.errorAppearance ? 2 : 1
                                    border.color: tile.errorAppearance ? JamiTheme.red_
                                        : tile.tunnel ? JamiTheme.sharedServicesConnectColor
                                        : tile.highlighted || tile.hovered ? JamiTheme.tintedBlue : JamiTheme.grey_

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: JamiTheme.shortFadeDuration
                                        }
                                    }
                                }

                                onClicked: {
                                    servicesGrid.currentIndex = index;
                                    servicesGrid.forceActiveFocus();
                                    root.activateService(modelData);
                                }

                                Accessible.description: sourceName + ". " + displayDetails
                                    + (modelData.isLocal ? ". " + policyLabel.text : "")
                            }

                            onModelChanged: {
                                currentIndex = -1;
                                servicesScroll.contentY = 0;
                            }

                            onCurrentItemChanged: if (activeFocus) servicesScroll.reveal(currentItem)

                            onActiveFocusChanged: {
                                if (activeFocus) {
                                    const other = sections.itemAt(1 - sectionIndex)?.grid;
                                    if (other)
                                        other.currentIndex = -1;
                                    servicesScroll.reveal(currentItem);
                                }
                            }

                            Keys.onReturnPressed: if (currentItem?.enabled) root.activateService(currentItem.modelData)
                            Keys.onEnterPressed: if (currentItem?.enabled) root.activateService(currentItem.modelData)
                            Keys.onPressed: event => {
                                if (currentIndex < 0 && count > 0
                                        && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                                    currentIndex = 0;
                                    event.accepted = true;
                                } else if (currentIndex >= 0 && event.key === Qt.Key_Up && currentIndex < columns) {
                                    event.accepted = servicesScroll.moveToSection(servicesGrid, -1);
                                } else if (currentIndex >= 0 && event.key === Qt.Key_Down && currentIndex + columns >= count) {
                                    event.accepted = servicesScroll.moveToSection(servicesGrid, 1);
                                }
                            }

                            Accessible.name: section.modelData ? JamiStrings.myServicesHeading : JamiStrings.sharedServicesHeading
                        }
                    }
                }
            }
        }
    }
}
