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
import "../../settingsview/components"

BaseModalDialog {
    id: root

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

    property var activeTunnels: ({})
    property string failedServiceKey: ""

    titleText: JamiStrings.sharedServicesSectionTitle
    title: titleText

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
            device: service.device || "",
            preferredPort: Number(service.preferredPort) || 0,
            scheme: service.scheme || (service.type === "embedded" ? "http" : ""),
            localHost: service.localHost || "127.0.0.1",
            localPort: service.localPort
        }));
    }

    function loadLocalServices() {
        const peer = peers.get(CurrentAccount.uri);
        localServices = peer ? serviceEntries(SharedServicesAdapter.getSharedServices(CurrentAccount.id)
            .filter(service => ["true", "1"].includes(String(service.enabled ?? true).toLowerCase())), peer, true) : [];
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
        openWebService.close();
        requests.clear();
        peers.clear();
        pendingCount = 0;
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

        ToggleSwitch {
            id: showUnavailable
            objectName: "showUnavailableServices"

            labelText: JamiStrings.sharedServicesShowUnavailable
            checked: true
        }

        GridView {
            id: servicesGrid
            objectName: "sharedServicesGrid"

            Layout.fillWidth: true
            Layout.fillHeight: true

            readonly property int columns: width >= 2 * 154 ? 2 : 1
            readonly property real tileGap: JamiTheme.preferredMarginSize / 2
            readonly property real tilePadding: Math.min(Math.max(0, cellWidth - tileGap) / 4, JamiTheme.calcSize(10))
            readonly property real lineGap: JamiTheme.preferredMarginSize / 4

            implicitHeight: Math.ceil(count / columns) * cellHeight + (headerItem?.implicitHeight ?? 0)
            cellWidth: width / columns
            cellHeight: Math.max(JamiTheme.iconButtonMedium,
                Math.ceil(titleMetrics.height) + lineGap + Math.ceil(detailMetrics.height))
                + Math.max(JamiTheme.iconButtonSmall, Math.ceil(detailMetrics.height))
                + 2 * tilePadding + lineGap + tileGap

            clip: true
            boundsBehavior: Flickable.StopAtBounds
            maximumFlickVelocity: 1024

            activeFocusOnTab: true
            keyNavigationEnabled: true
            keyNavigationWraps: false

            model: {
                const query = searchBar.text.trim().toLocaleLowerCase();
                const includeUnavailable = showUnavailable.checked;
                return root.services.filter(service => (includeUnavailable || service.available)
                    && (!query || [service.name, service.description, service.ownerName, service.conversationTitle]
                        .some(value => value.toLocaleLowerCase().includes(query))));
            }

            header: root.loading || count === 0 ? statusState : null

            FontMetrics {
                id: titleMetrics

                font.pixelSize: JamiTheme.sharedServicesDelegateTitlePixelSize
            }

            FontMetrics {
                id: detailMetrics

                font.pixelSize: JamiTheme.sharedServicesDelegateDescriptionPixelSize
            }

            ScrollBar.vertical: JamiScrollBar {
                attachedFlickableMoving: servicesGrid.moving
                z: 2
            }

            ScrollFadeGradient {
                parent: servicesGrid
                flickable: servicesGrid
                atTop: true
            }

            ScrollFadeGradient {
                parent: servicesGrid
                flickable: servicesGrid
            }

            Component {
                id: statusState

                ColumnLayout {
                    width: servicesGrid.width

                    BusyIndicator {
                        Layout.alignment: Qt.AlignHCenter

                        visible: root.loading
                        running: visible
                    }

                    Label {
                        Layout.fillWidth: true

                        text: root.loading ? JamiStrings.sharedServicesLoading
                            : root.services.length ? JamiStrings.sharedServicesNoMatches : JamiStrings.sharedServicesNoResults
                        color: JamiTheme.textColor
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                    }
                }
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

                readonly property bool ownService: modelData.ownerUri === CurrentAccount.uri
                readonly property string sourceName: modelData.conversationTitle
                    && modelData.conversationTitle !== modelData.ownerName
                    ? modelData.ownerName + " · " + modelData.conversationTitle : modelData.ownerName

                readonly property string details: connectionFailed ? JamiStrings.sharedServicesConnectFailed
                    : tunnel ? JamiStrings.sharedServicesTunnelOpened.arg("127.0.0.1:" + tunnel.localPort)
                    : modelData.available ? modelData.description : JamiStrings.sharedServicesUnavailable

                text: modelData.name

                focusPolicy: Qt.NoFocus
                enabled: modelData.available || !!tunnel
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

                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: JamiTheme.iconButtonMedium
                            Layout.preferredHeight: JamiTheme.iconButtonMedium

                            source: tile.connectionFailed ? JamiResources.error_outline_black_24dp_svg
                                : tile.modelData.isLocal ? JamiResources.location_home_24dp_svg
                                : tile.modelData.available ? JamiResources.language_24dp_svg : JamiResources.globe_2_cancel_24dp_svg
                            sourceSize.width: JamiTheme.iconButtonMedium
                            sourceSize.height: JamiTheme.iconButtonMedium
                            color: tile.connectionFailed ? JamiTheme.red_ : JamiTheme.textColor

                            visible: !tile.tunnel
                        }

                        NewIconButton {
                            objectName: "disconnectSharedService"

                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: background.implicitWidth
                            Layout.preferredHeight: background.implicitHeight

                            iconSize: JamiTheme.iconButtonMedium
                            iconSource: JamiResources.stop_circle_24dp_svg
                            iconColor: JamiTheme.red_
                            toolTipText: JamiStrings.sharedServicesDisconnect

                            visible: !!tile.tunnel
                            background: null

                            onClicked: SharedServicesAdapter.closeServiceTunnel(CurrentAccount.id, tile.tunnel.id)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter

                            spacing: servicesGrid.lineGap

                            Text {
                                objectName: "sharedServiceTitle"

                                Layout.fillWidth: true

                                text: tile.modelData.name
                                textFormat: Text.PlainText
                                font: titleMetrics.font
                                elide: Text.ElideRight
                                color: JamiTheme.textColor
                            }

                            Text {
                                Layout.fillWidth: true

                                text: tile.details
                                textFormat: Text.PlainText
                                font: detailMetrics.font
                                elide: Text.ElideRight
                                color: JamiTheme.textColor

                                visible: text.length > 0
                            }
                        }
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
                        if (tile.connectionFailed)
                            return Qt.tint(base, Qt.alpha(JamiTheme.red_, 0.08));
                        return tile.tunnel ? Qt.tint(base, Qt.alpha(JamiTheme.sharedServicesConnectColor, 0.08)) : base;
                    }

                    border.width: tile.tunnel && !tile.connectionFailed ? 2 : 1
                    border.color: tile.connectionFailed ? JamiTheme.red_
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
                    root.activateService(modelData);
                }

                Accessible.description: details ? sourceName + ". " + details : sourceName
            }

            onModelChanged: {
                currentIndex = -1;
                positionViewAtBeginning();
            }

            Keys.onReturnPressed: if (currentItem?.enabled) root.activateService(currentItem.modelData)
            Keys.onEnterPressed: if (currentItem?.enabled) root.activateService(currentItem.modelData)
            Keys.onPressed: event => {
                if (currentIndex < 0 && count > 0
                        && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                    currentIndex = 0;
                    event.accepted = true;
                }
            }

            Accessible.name: JamiStrings.sharedServicesSectionTitle
        }
    }
}
