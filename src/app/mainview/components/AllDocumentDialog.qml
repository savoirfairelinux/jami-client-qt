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

BaseModalDialog {
    id: root

    property bool loading: true
    property var documents: []
    property int documentsRequestId: 0
    // Preview text by document, kept while the dialog is open so tiles the grid
    // recycles while scrolling do not rebuild their document again. null while
    // a request is in flight.
    property var previews: ({})
    property int previewsRevision: 0

    titleText: JamiStrings.documents
    title: titleText
    implicitWidth: parent ? Math.min(720, Math.max(0, parent.width - 64)) : 720
    height: parent ? Math.min(implicitHeight, parent.height * 0.7, Math.max(0, parent.height - 64))
                   : implicitHeight

    onAboutToShow: {
        loading = true;
        searchBar.text = "";
        documents = [];
        previews = {};
    }
    onOpened: documentsRequestId = CollaborativeAdapter.requestAllDocuments()
    onAboutToHide: documentsRequestId = 0

    Connections {
        target: CurrentAccount
        function onIdChanged() {
            root.close();
        }
    }

    Connections {
        target: CollaborativeAdapter
        enabled: root.visible
        function onAllDocumentsLoaded(requestId, documents) {
            if (requestId !== root.documentsRequestId)
                return;
            root.documents = documents;
            root.loading = false;
        }
        function onDocumentPreviewLoaded(accountId, convId, documentId, preview) {
            if (accountId !== CurrentAccount.id)
                return;
            root.previews[convId + "/" + documentId] = preview;
            root.previewsRevision++;
        }
        function onDocumentUpdateIndicatorChanged() {
            documentsGrid.updateRevision++;
        }
    }

    function openDocument(document) {
        close();
        appWindow.openCollabEditor(document.conversationId, document.documentId,
                                   document.name || JamiStrings.untitledDocument,
                                   document.conversationTitle || document.conversationId, document.author);
    }

    function goToConversation(conversationId) {
        close();
        appWindow.viewCoordinator?.dismiss("SettingsView");
        LRCInstance.selectConversation(conversationId, CurrentAccount.id);
    }

    BaseContextMenu {
        id: documentMenu
        objectName: "documentMenu"

        property var document: null

        // The menu's parent is the whole grid, so outside-parent presses would never close it.
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        GeneralMenuItem {
            objectName: "documentGoToConversation"
            parentMenu: documentMenu
            text: JamiStrings.goToConversation
            itemName: text
            iconSource: JamiResources.chat_24dp_svg
            onTriggered: root.goToConversation(documentMenu.document.conversationId)
        }

        GeneralMenuItem {
            objectName: "documentRemoveFromDevice"
            parentMenu: documentMenu
            visible: documentMenu.document !== null && documentMenu.document.storedLocally
            height: visible ? JamiTheme.generalMenuItemHeight : 0
            text: JamiStrings.removeDocumentFromDevice
            itemName: text
            iconSource: JamiResources.delete_24dp_svg
            onTriggered: removeDialog.ask(documentMenu.document, false)
        }

        GeneralMenuItem {
            objectName: "documentRemove"
            parentMenu: documentMenu
            visible: documentMenu.document !== null && documentMenu.document.author === CurrentAccount.uri
            height: visible ? JamiTheme.generalMenuItemHeight : 0
            text: JamiStrings.removeDocument
            itemName: text
            iconSource: JamiResources.delete_forever_24dp_svg
            onTriggered: removeDialog.ask(documentMenu.document, true)
        }
    }

    ConfirmDialog {
        id: removeDialog
        objectName: "documentRemoveDialog"

        readonly property string documentName: document ? document.name || JamiStrings.untitledDocument : ""

        property var document: null
        property bool forEveryone: false

        function ask(document, forEveryone) {
            documentMenu.close();
            removeDialog.document = document;
            removeDialog.forEveryone = forEveryone;
            open();
        }

        titleText: forEveryone ? JamiStrings.removeDocument : JamiStrings.removeDocumentFromDevice
        textLabel: (forEveryone ? JamiStrings.confirmRemoveDocument : JamiStrings.confirmRemoveDocumentFromDevice).arg(documentName)
        confirmLabel: JamiStrings.optionRemove

        onAccepted: {
            const doc = document;
            const key = doc.conversationId + "/" + doc.documentId;
            const same = other => other.conversationId === doc.conversationId && other.documentId === doc.documentId;

            if (forEveryone) {
                if (CollaborativeAdapter.removeDocument(CurrentAccount.id, doc.conversationId, doc.documentId))
                    root.documents = root.documents.filter(other => !same(other));
            } else if (CollaborativeAdapter.removeDocumentLocally(CurrentAccount.id, doc.conversationId, doc.documentId)) {
                root.documents = root.documents.map(other => same(other) ? Object.assign({}, other, { "storedLocally": false }) : other);
            }

            delete root.previews[key];
            root.previewsRevision++;
        }
    }

    contentItem: ColumnLayout {
        spacing: 8

        Searchbar {
            id: searchBar
            objectName: "documentsSearch"

            Layout.fillWidth: true
            Layout.preferredHeight: JamiTheme.searchBarPreferredHeight

            placeHolderText: JamiStrings.searchDocuments
            textField.Accessible.name: placeHolderText
            textField.Accessible.description: ""
        }

        GridView {
            id: documentsGrid
            objectName: "documentsGrid"

            property int updateRevision: 0
            readonly property int columns: Math.max(1, Math.floor(width / 154))

            Layout.fillWidth: true
            Layout.fillHeight: true

            model: {
                const query = searchBar.text.trim().toLocaleLowerCase();
                return query ? root.documents.filter(document =>
                    (document.name || JamiStrings.untitledDocument).toLocaleLowerCase().includes(query)
                    || (document.conversationTitle || document.conversationId).toLocaleLowerCase().includes(query)) : root.documents;
            }
            onModelChanged: {
                currentIndex = -1;
                positionViewAtBeginning();
            }

            cellWidth: width / columns
            cellHeight: cellWidth
            implicitHeight: count ? Math.ceil(count / columns) * cellHeight : (headerItem?.implicitHeight ?? 0)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            maximumFlickVelocity: 1024
            activeFocusOnTab: true
            keyNavigationWraps: false
            keyNavigationEnabled: true

            Accessible.name: JamiStrings.documents

            Keys.onReturnPressed: if (currentItem) root.openDocument(model[currentIndex])
            Keys.onEnterPressed: if (currentItem) root.openDocument(model[currentIndex])
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier)) {
                    if (currentItem)
                        currentItem.openMenu(currentItem.width / 2, currentItem.height / 2);
                    event.accepted = true;
                    return;
                }
                if (currentIndex < 0 && count > 0
                        && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) {
                    currentIndex = 0;
                    event.accepted = true;
                }
            }

            ScrollBar.vertical: JamiScrollBar {
                attachedFlickableMoving: documentsGrid.moving
                z: 2
            }

            ScrollFadeGradient {
                parent: documentsGrid
                flickable: documentsGrid
                atTop: true
            }

            ScrollFadeGradient {
                parent: documentsGrid
                flickable: documentsGrid
            }

            header: root.loading || count === 0 ? statusState : null

            Component {
                id: statusState

                ColumnLayout {
                    width: documentsGrid.width

                    BusyIndicator {
                        Layout.alignment: Qt.AlignHCenter

                        visible: root.loading
                        running: visible
                    }

                    Label {
                        Layout.fillWidth: true

                        horizontalAlignment: Text.AlignHCenter
                        text: root.loading ? JamiStrings.loadingDocuments
                            : root.documents.length ? JamiStrings.noMatchingDocuments : JamiStrings.noEditableDocuments
                        color: JamiTheme.textColor
                        wrapMode: Text.WordWrap
                    }
                }
            }

            delegate: ItemDelegate {
                id: tile

                required property int index
                required property var modelData
                readonly property string conversationTitle: modelData.conversationTitle || modelData.conversationId
                readonly property string authorUri: modelData.author
                readonly property bool isOwnDocument: authorUri === CurrentAccount.uri
                readonly property string authorName: isOwnDocument ? CurrentAccount.bestName
                                                                    : (authorUri ? UtilsAdapter.getBestNameForUri(CurrentAccount.id, authorUri) || authorUri : "")
                readonly property bool hasUpdate: {
                    documentsGrid.updateRevision;
                    return CollaborativeAdapter.hasUnreadDocumentUpdateForDocument(modelData.conversationId, modelData.documentId);
                }
                readonly property real radius: JamiTheme.messageBubbleRadius
                readonly property string previewKey: modelData.conversationId + "/" + modelData.documentId
                readonly property string preview: {
                    root.previewsRevision;
                    return root.previews[previewKey] || "";
                }

                Component.onCompleted: {
                    if (root.previews[previewKey] === undefined) {
                        root.previews[previewKey] = null;
                        CollaborativeAdapter.requestDocumentPreview(modelData.conversationId, modelData.documentId);
                    }
                }

                width: Math.max(0, documentsGrid.cellWidth - 8)
                height: Math.max(0, documentsGrid.cellHeight - 8)

                padding: 0

                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                highlighted: GridView.isCurrentItem
                text: modelData.name || JamiStrings.untitledDocument


                function openMenu(x, y) {
                    documentMenu.document = modelData;
                    const point = mapToItem(documentsGrid, x, y);
                    documentMenu.popup(documentsGrid, point.x, point.y);
                }

                contentItem: Item {
                    // The page seen from afar: laid out at reading size, then
                    // scaled down, so it wraps like the document itself.
                    Item {
                        id: previewArea
                        objectName: "documentPreview"

                        readonly property real zoom: 0.4

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: banner.top
                        anchors.margins: 12

                        visible: tile.preview.length > 0

                        clip: true

                        Text {
                            width: previewArea.width / previewArea.zoom
                            transformOrigin: Item.TopLeft
                            scale: previewArea.zoom

                            text: tile.preview
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            renderType: Text.QtRendering
                            color: JamiTheme.textColor
                            font.pointSize: JamiTheme.textFontSize
                        }
                    }

                    Rectangle {
                        id: banner

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom

                        height: bannerContent.implicitHeight + 16

                        bottomLeftRadius: tile.radius
                        bottomRightRadius: tile.radius

                        color: JamiTheme.transparentColor

                        Column {
                            id: bannerContent

                            anchors.left: parent.left
                            anchors.right: moreButton.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 10

                            spacing: 2

                            RowLayout {
                                width: parent.width

                                spacing: 4

                                IconImage {
                                    Layout.preferredWidth: JamiTheme.iconButtonSmall
                                    Layout.preferredHeight: JamiTheme.iconButtonSmall

                                    source: JamiResources.description_24dp_svg
                                    sourceSize.width: JamiTheme.iconButtonSmall
                                    sourceSize.height: JamiTheme.iconButtonSmall
                                    color: JamiTheme.textColor
                                }

                                Rectangle {
                                    Layout.preferredWidth: JamiTheme.redDotIndicatorSize
                                    Layout.preferredHeight: JamiTheme.redDotIndicatorSize

                                    radius: width / 2
                                    color: JamiTheme.redDotIndicatorColor
                                    visible: tile.hasUpdate
                                }

                                Text {
                                    Layout.fillWidth: true

                                    text: tile.modelData.storedLocally ? tile.text
                                                                       : JamiStrings.documentNotOnThisDevice.arg(tile.text)
                                    textFormat: Text.PlainText
                                    color: JamiTheme.textColor
                                    elide: Text.ElideRight

                                    font.pixelSize: JamiTheme.sharedServicesDelegateTitlePixelSize
                                }
                            }

                            RowLayout {
                                width: parent.width

                                spacing: 4

                                visible: tile.authorName.length > 0

                                Avatar {
                                    Layout.preferredWidth: JamiTheme.iconButtonSmall
                                    Layout.preferredHeight: JamiTheme.iconButtonSmall

                                    mode: tile.isOwnDocument ? Avatar.Mode.Account : Avatar.Mode.Contact
                                    imageId: tile.isOwnDocument ? CurrentAccount.id : tile.authorUri
                                    showPresenceIndicator: false
                                }

                                Text {
                                    Layout.fillWidth: true

                                    text: tile.authorName
                                    textFormat: Text.PlainText
                                    color: JamiTheme.textColor
                                    elide: Text.ElideRight

                                    font.pixelSize: JamiTheme.sharedServicesDelegateDescriptionPixelSize
                                }
                            }
                        }

                        NewIconButton {
                            id: moreButton
                            objectName: "documentMoreButton"

                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 4

                            iconSize: JamiTheme.iconButtonSmall
                            iconSource: JamiResources.more_vert_24dp_svg
                            toolTipText: JamiStrings.moreOptions
                            background: null

                            onClicked: {
                                const point = mapToItem(tile, width / 2, height);
                                tile.openMenu(point.x, point.y);
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right

                            height: 1

                            color: JamiTheme.grey_
                        }
                    }
                }

                background: Rectangle {
                    radius: tile.radius
                    color: JamiTheme.globalBackgroundColor

                    border.width: 1
                    border.color: tile.hovered ? JamiTheme.tintedBlue : JamiTheme.grey_

                    Behavior on border.color {
                        ColorAnimation {
                            duration: JamiTheme.shortFadeDuration
                        }
                    }
                }

                onClicked: {
                    documentsGrid.currentIndex = index;
                    root.openDocument(modelData);
                }

                Accessible.description: {
                    const details = authorName ? authorName + ", " + conversationTitle : conversationTitle;
                    return hasUpdate ? details + ". " + JamiStrings.unreadDocumentUpdate : details;
                }


                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: point => tile.openMenu(point.position.x, point.position.y)
                }
            }
        }
    }
}
