/*
 * Copyright (C) 2021-2026 Savoir-faire Linux Inc.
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
import QtTest

import net.jami.Adapters 1.1
import net.jami.Models 1.1
import net.jami.Constants 1.1
import net.jami.Enums 1.1

import "../../../src/app/"
import "../../../src/app/mainview"
import "../../../src/app/mainview/components"
import "../../../src/app/commoncomponents"

TestWrapper {
    id: wrapper

    ListSelectionView {
        id: viewNode
        objectName: "ConversationView"
        managed: false

        leftPaneItem: Rectangle {}

        rightPaneItem: ChatView {
            id: uut

            inCallView: false

            TestCase {
                name: "Check basic visibility for header buttons"
                function test_checkBasicVisibility() {
                    const chatviewHeader = findChild(uut, "chatViewHeader")
                    const detailsButton = findChild(uut, "detailsButton")
                    CurrentConversation.isRequest = false
                    compare(detailsButton.visible, true)

                    const chatViewFooter = findChild(uut, "chatViewFooter")
                    CurrentConversation.isTemporary = true
                    compare(chatViewFooter.visible, true)
                    CurrentConversation.isTemporary = false
                    CurrentConversation.isRequest = true
                    compare(chatViewFooter.visible, false)
                    CurrentConversation.isRequest = false
                    CurrentConversation.needsSyncing = true
                    compare(chatViewFooter.visible, false)
                }

                function test_headerTitleUpdatesOnConversationTitleChange() {
                    const chatviewHeader = findChild(uut, "chatViewHeader")
                    const titleLabel = findChild(chatviewHeader, "chatViewHeaderTitle")

                    verify(titleLabel !== null)

                    CurrentConversation.title = "Name A"
                    tryCompare(titleLabel, "eText", "Name A", 1000)

                    CurrentConversation.title = "Name B"
                    tryCompare(titleLabel, "eText", "Name B", 1000)
                }

                function test_documentButtonFollowsPermission() {
                    const header = findChild(uut, "chatViewHeader")
                    const button = findChild(header, "collaborativeDocumentsButton")
                    verify(button !== null)

                    const wasRequest = CurrentConversation.isRequest
                    const neededSyncing = CurrentConversation.needsSyncing
                    const couldCreateDocument = CurrentConversation.canCreateDocument
                    try {
                        CurrentConversation.isRequest = false
                        CurrentConversation.needsSyncing = false
                        CurrentConversation.canCreateDocument = true
                        compare(button.visible, true)

                        CurrentConversation.canCreateDocument = false
                        compare(button.visible, false)

                        CurrentConversation.canCreateDocument = true
                        compare(button.visible, true)

                        CurrentConversation.isRequest = true
                        compare(button.visible, false)

                        CurrentConversation.isRequest = false
                        CurrentConversation.needsSyncing = true
                        compare(button.visible, false)
                    } finally {
                        CurrentConversation.isRequest = wasRequest
                        CurrentConversation.needsSyncing = neededSyncing
                        CurrentConversation.canCreateDocument = couldCreateDocument
                    }
                }
            }

            TestCase {
                name: "PeerServicesButton"
                when: windowShown

                function test_emptyMenuOpensFolderDialog() {
                    const component = Qt.createComponent("../../../src/app/mainview/components/PeerServicesButton.qml")
                    compare(component.status, Component.Ready, component.errorString())
                    const peer = UtilsAdapter.getPeerUri(CurrentAccount.id, CurrentConversation.id)
                    verify(peer.length > 0)
                    const button = component.createObject(wrapper, {active: true, peerUri: peer, x: 100, y: 100})
                    verify(button !== null)
                    const accountId = CurrentAccount.id
                    const existingIds = SharedServicesAdapter.getSharedServices(accountId).map(service => service.id)
                    const serviceName = "Header folder sharing test"
                    try {
                        compare(button.visible, true)

                        button.popup.open()
                        tryCompare(button.popup, "opened", true)
                        const list = button.popup.contentItem
                        tryCompare(list, "count", 1)
                        tryVerify(() => list.itemAtIndex(0) !== null)
                        const creation = list.itemAtIndex(0)
                        compare(creation.Accessible.name, JamiStrings.sharedServicesShareFolder)
                        mouseClick(creation)

                        tryVerify(() => wrapper.viewManager.getView("SharedServiceDialog") !== null)
                        const dialog = wrapper.viewManager.getView("SharedServiceDialog")
                        compare(dialog.serviceType, "embedded")
                        compare(dialog.button2.text, JamiStrings.share)
                        compare(dialog.servicePolicy, "specific")
                        compare(dialog.selectedContacts.length, 1)
                        compare(dialog.selectedContacts[0], peer)
                        const policy = findChild(dialog.contentItem, "servicePolicyComboBox")
                        verify(policy !== null)
                        compare(policy.currentValue, "specific")

                        dialog.serviceName = serviceName
                        dialog.serviceDirectory = UtilsAdapter.getAbsPath(Qt.resolvedUrl(".").toString())
                        verify(dialog.button2.enabled)
                        dialog.button2.clicked()
                        const saved = SharedServicesAdapter.getSharedServices(accountId)
                            .find(service => service.name === serviceName && !existingIds.includes(service.id))
                        verify(saved !== undefined)
                        compare(saved.policy, "specific")
                        compare(saved.allowedContacts, peer)

                        button.services = [{id: "test", name: "Test service", available: false}]
                        button.popup.open()
                        tryCompare(list, "count", 2)
                        tryVerify(() => list.itemAtIndex(1) !== null)
                        compare(list.itemAtIndex(1).Accessible.name, "Test service")
                        compare(list.itemAtIndex(1).enabled, false)

                        button.active = false
                        compare(button.visible, false)
                    } finally {
                        for (const service of SharedServicesAdapter.getSharedServices(accountId)) {
                            if (service.name === serviceName && !existingIds.includes(service.id))
                                SharedServicesAdapter.removeSharedService(accountId, service.id)
                        }
                        const dialog = wrapper.viewManager.getView("SharedServiceDialog")
                        if (dialog)
                            dialog.close()
                        tryVerify(() => wrapper.viewManager.getView("SharedServiceDialog") === null)
                        button.destroy()
                    }
                }

                function test_settingsDialogDefaultsUnchanged() {
                    const dialog = wrapper.viewCoordinator.presentDialog(wrapper.appWindow,
                        "settingsview/components/SharedServiceDialog.qml", {serviceType: "embedded"})
                    verify(dialog !== null)
                    try {
                        compare(dialog.button2.text, JamiStrings.sharedServicesSave)
                        compare(dialog.servicePolicy, "contacts")
                        compare(dialog.selectedContacts.length, 0)
                    } finally {
                        dialog.close()
                        tryVerify(() => wrapper.viewManager.getView("SharedServiceDialog") === null)
                    }
                }

                function test_sharedServiceHelp_data() {
                    return [
                        {tag: "conversation", serviceType: "embedded", shareMode: true},
                        {tag: "settings", serviceType: "custom", shareMode: false}
                    ]
                }

                function test_sharedServiceHelp(data) {
                    const dialog = wrapper.viewCoordinator.presentDialog(wrapper.appWindow,
                        "settingsview/components/SharedServiceDialog.qml",
                        {serviceType: data.serviceType, shareMode: data.shareMode})
                    verify(dialog !== null)
                    try {
                        const button = findChild(dialog.header, "sharedServiceHelpButton")
                        verify(button !== null)
                        mouseClick(button)
                        tryVerify(() => wrapper.viewManager.getView("AboutSharedServicesPopup") !== null)
                        const help = wrapper.viewManager.getView("AboutSharedServicesPopup")
                        tryCompare(help, "opened", true)
                        verify(dialog.visible)
                        keyClick(Qt.Key_Escape)
                        tryVerify(() => wrapper.viewManager.getView("AboutSharedServicesPopup") === null)
                        verify(dialog.visible)
                    } finally {
                        const help = wrapper.viewManager.getView("AboutSharedServicesPopup")
                        if (help)
                            help.close()
                        dialog.close()
                        tryVerify(() => wrapper.viewManager.getView("SharedServiceDialog") === null)
                    }
                }
            }
        }
    }
}
