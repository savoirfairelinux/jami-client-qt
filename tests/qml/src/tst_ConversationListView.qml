/*
 * Copyright (C) 2024-2026 Savoir-faire Linux Inc.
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
import QtTest

import net.jami.Adapters 1.1
import net.jami.Models 1.1
import net.jami.Constants 1.1
import net.jami.Enums 1.1

import "../../../src/app/"
import "../../../src/app/mainview"
import "../../../src/app/mainview/components"
import "../../../src/app/commoncomponents"

ColumnLayout {
    id: root

    spacing: 0

    width: 300
    height: 300

    readonly property var appWindow: root.Window.window

    ViewCoordinator {
        id: viewCoordinator
        viewManager: ViewManager {}
    }

    ConversationListView {
        id: uut

        Layout.fillWidth: true
        Layout.fillHeight: true

        headerVisible: false
        headerLabel: ""

        model: ListModel {
            ListElement {
                ActiveCallsCount: 0
                BotOwner: ""
                CallStackViewShouldShow: false
                ContactTags: ""
                Draft: ""
                InCall: false
                IsAudioOnly: false
                IsBanned: false
                IsCoreDialog: false
                IsRequest: false
                IsSwarm: true
                LastInteraction: "Outgoing call - 00:32"
                LastInteractionTimeStamp: 1702479346
                MemberCount: 1
                Mode: 2
                Presence: 2
                Title: "Test2 (you)"
                UID: "48f500d116c0ec9ee16991ee55e9740defbf3601"
                UnreadMessagesCount: 0
            }
            ListElement {
                ActiveCallsCount: 0
                Alias: "Alice"
                BestId: "581accfc568aeb20c49ed5f1fe7e78806f9c6186"
                CallStackViewShouldShow: false
                ContactType: 1
                Draft: ""
                InCall: false
                IsAudioOnly: false
                IsBanned: false
                IsCoreDialog: true
                IsRequest: false
                IsSwarm: true
                LastInteraction: "Incoming call - 26:17"
                LastInteractionTimeStamp: 1689259642
                Mode: 0
                Presence: 0
                RegisteredName: ""
                Title: "Alice"
                UID: "68fda54c89c56dc9e92073f0e6a3f36f438eb639"
                URI: "581accfc568aeb20c49ed5f1fe7e78806f9c6186"
                UnreadMessagesCount: 4
            }
            ListElement {
                ActiveCallsCount: 0
                Alias: ""
                BestId: "test"
                CallStackViewShouldShow: false
                ContactType: 1
                Draft: ""
                InCall: false
                IsAudioOnly: false
                IsBanned: false
                IsCoreDialog: true
                IsRequest: false
                IsSwarm: true
                LastInteraction: "3"
                LastInteractionTimeStamp: 1688407560
                Mode: 0
                Presence: 0
                RegisteredName: "test"
                Title: "test"
                UID: "f25910613c7d9029188231f3b09d6cdb1c90bdf0"
                URI: "8de0bbe6be0fd5d49dc5648f7a680ada1af68bd7"
                UnreadMessagesCount: 0
            }
        }

        TestCase {
            name: "Check fake conversation list"

            function test_checkFakeConversationList() {
                compare(uut.model.count, 3);
            }
        }

        TestCase {
            name: "ConversationListView"
            when: windowShown

            function test_publicDirectoryResultShowsName() {
                const row = uut.model.count;
                uut.model.append({
                    ContactType: Profile.Type.TEMPORARY,
                    IsCoreDialog: true,
                    LastInteractionTimeStamp: 0,
                    Mode: Conversation.Mode.NON_SWARM,
                    RegisteredName: "directory-user",
                    Title: "directory-user",
                    UID: "a12f549027556f6d15f351d46e68bb7593d10169"
                });
                try {
                    uut.forceLayout();
                    uut.positionViewAtIndex(row, ListView.Contain);
                    tryVerify(() => uut.itemAtIndex(row) !== null);
                    const title = findChild(uut.itemAtIndex(row), "smartlistItemDelegateTitle");
                    verify(title);
                    compare(title.text, "directory-user");
                    verify(title.visible);
                    tryVerify(() => title.width >= title.implicitWidth,
                              1000, "Expected room for the full directory name");
                } finally {
                    uut.model.remove(row);
                }
            }
        }
    }
    ConversationSmartListContextMenu {
        id: leaveContextMenuUut
    }

    TestCase {
        name: "Feed leave context menu"
        when: windowShown

        function test_leaveLabelTracksFeedMode() {
            const previousMode = leaveContextMenuUut.mode;
            try {
                leaveContextMenuUut.mode = Conversation.Mode.INVITES_ONLY;
                leaveContextMenuUut.openMenu();
                tryVerify(() => leaveContextMenuUut.item !== null, 2000);

                const menu = leaveContextMenuUut.item;
                const leaveItem = Array.from({length: menu.count}, (_, i) => menu.itemAt(i))
                                       .find(item => item.objectName === "removeConversation");
                verify(leaveItem);
                compare(leaveItem.itemName, JamiStrings.leaveGroup);

                leaveContextMenuUut.mode = Conversation.Mode.FEED;
                tryCompare(leaveItem, "itemName", JamiStrings.unsubscribeFeed);
            } finally {
                if (leaveContextMenuUut.item)
                    leaveContextMenuUut.item.close();
                leaveContextMenuUut.active = false;
                leaveContextMenuUut.mode = previousMode;
            }
        }
    }

    ConversationSmartListContextMenu {
        id: feedRequestContextMenuUut

        mode: Conversation.Mode.FEED
        isRequest: true
    }

    TestCase {
        name: "Feed request context menu"
        when: windowShown

        function test_feedRequestShowsOnlySubscribeAndIgnore() {
            try {
                feedRequestContextMenuUut.openMenu();
                tryVerify(() => feedRequestContextMenuUut.item !== null, 2000);

                const menu = feedRequestContextMenuUut.item;
                compare(menu.count, 2, "Related actions should not have a divider between them");
                const itemNames = [];
                for (let i = 0; i < menu.count; ++i) {
                    const menuItem = menu.itemAt(i);
                    if (menuItem.itemName !== undefined)
                        itemNames.push(menuItem.itemName);
                }
                compare(itemNames, [JamiStrings.subscribe, JamiStrings.ignore]);
            } finally {
                if (feedRequestContextMenuUut.item)
                    feedRequestContextMenuUut.item.close();
                feedRequestContextMenuUut.active = false;
            }
        }
    }

    ConversationSmartListContextMenu {
        id: contextMenuUut
        contactType: Profile.Type.JAMI
    }

    Component {
        id: contactProfileComponent

        UserProfile {}
    }

    Component {
        id: contactListChipsComponent

        ContactListChips {}
    }

    TestCase {
        name: "ConversationListChips"
        when: windowShown

        function test_showsShorterListsWhenEarlierChipsDoNotFit() {
            const lists = ["A long contact list name", "Work", "Another long contact list name"];
            const chips = createTemporaryObject(contactListChipsComponent, root.Window.window.contentItem, {lists: lists, width: 88});
            verify(chips);
            tryCompare(chips, "hiddenCount", 2);
            const overflow = findChild(chips, "contactListOverflowChip");
            verify(overflow && overflow.visible);
            compare(overflow.text, "+2");
            compare(overflow.toolTipText, lists[0] + ", " + lists[2]);

            chips.width = 300;
            tryCompare(chips, "hiddenCount", 0);
            verify(!overflow.visible);
        }
    }

    Component {
        id: clipboardReader

        TextEdit {
            visible: false
        }
    }

    TestCase {
        name: "ContactDetails"
        when: windowShown

        function test_editsListsFromContactDetails() {
            const convId = LRCInstance.selectedConvUid;
            const originalTags = Array.from(ContactAdapter.getContactTags(convId));
            const tag = "Contact details test";
            const secondTag = "Another contact list";
            verify(ContactAdapter.canTagContact(convId));

            const profile = createTemporaryObject(contactProfileComponent, root, {convId: convId});
            verify(profile);
            profile.open();
            tryCompare(profile, "opened", true);
            const addChip = findChild(profile.contentItem, "addToListChip");
            verify(addChip && addChip.visible);
            const addedDate = findChild(profile.contentItem, "contactDatesControl");
            verify(addedDate && addedDate.visible);
            verify(addedDate.y + addedDate.height <= addChip.y);
            fuzzyCompare(addChip.x + addChip.width / 2, addChip.parent.width / 2, 1);

            try {
                addChip.clicked();
                const picker = viewCoordinator.viewManager.getView("ContactListsDialog");
                verify(picker);
                tryCompare(picker, "opened", true);
                picker.submitted([...originalTags, tag, secondTag]);
                tryVerify(() => !viewCoordinator.viewManager.getView("ContactListsDialog"));

                const chip = findChild(profile.contentItem, "contactListChip_" + tag);
                const secondChip = findChild(profile.contentItem, "contactListChip_" + secondTag);
                verify(chip && chip.visible && secondChip && secondChip.visible);
                fuzzyCompare(addChip.x + addChip.width / 2, addChip.parent.width / 2, 1);
                profile.width = 180;
                tryCompare(chip.parent, "width", profile.availableWidth);
                tryVerify(() => chip.y !== secondChip.y);
                for (const listChip of [chip, secondChip]) {
                    tryVerify(() => {
                        const center = listChip.mapToItem(listChip.parent, listChip.width / 2, 0).x;
                        return Math.abs(center - listChip.parent.width / 2) <= 1;
                    }, 2000, "Expected the wrapped list chip to be centered");
                }
                chip.iconClicked();
                findChild(profile.contentItem, "contactListChip_" + secondTag).iconClicked();
                compare(Array.from(ContactAdapter.getContactTags(convId)), originalTags);
            } finally {
                ContactAdapter.setContactTags(convId, originalTags);
            }
        }

        function test_usesPeerFingerprintForConversation() {
            const convId = LRCInstance.selectedConvUid;
            const peerUri = UtilsAdapter.getPeerUri(CurrentAccount.id, convId);
            verify(peerUri !== "" && peerUri !== convId);

            const profile = createTemporaryObject(contactProfileComponent, root, {
                convId: convId,
                registeredNameText: "test-peer"
            });
            verify(profile);
            profile.open();
            tryCompare(profile, "opened", true);
            compare(findChild(profile.contentItem, "contactJamiId").text, "test-peer");
            compare(findChild(profile.contentItem, "contactFingerprint").text, peerUri);
            const qr = findChild(profile.contentItem, "contactQrImage");
            compare(qr.source.toString(), "image://qrimage/raw_" + peerUri);
            tryCompare(qr, "status", Image.Ready);

            findChild(profile.contentItem, "contactFingerprintCopy").clicked();
            const clipboard = createTemporaryObject(clipboardReader, root);
            clipboard.paste();
            TestClipboard.clearTestClipboard();
            compare(clipboard.text, peerUri);
        }

        function test_unnamedContactShowsFingerprintOnlyOnce() {
            const peerUri = "581accfc568aeb20c49ed5f1fe7e78806f9c6186";
            const profile = createTemporaryObject(contactProfileComponent, root, {
                peerUri: peerUri,
                registeredNameText: peerUri
            });
            verify(profile);
            profile.open();
            tryCompare(profile, "opened", true);
            compare(findChild(profile.contentItem, "contactJamiId").text, peerUri);
            verify(!findChild(profile.contentItem, "contactFingerprint").visible);
            verify(!findChild(profile.contentItem, "addToListChip").visible);
        }
    }

    ConversationSmartListContextMenu {
        id: notificationMenu
        mode: Conversation.Mode.INVITES_ONLY
        contactType: Profile.Type.JAMI
    }

    TestCase {
        name: "Conversation notification menu"
        when: windowShown

        function openMenu() {
            notificationMenu.openMenu();
            tryVerify(() => notificationMenu.item && notificationMenu.item.opened);
        }

        function findAction(name) {
            const menu = notificationMenu.item;
            return Array.from({length: menu.count}, (_, i) => menu.itemAt(i))
                        .find(item => item.objectName === name);
        }

        function activateAction(item) {
            item.forceActiveFocus(Qt.TabFocusReason);
            tryVerify(() => item.activeFocus);
            keyClick(Qt.Key_Return);
            tryVerify(() => !notificationMenu.active);
        }

        function test_actionsApplyWithoutOpeningTheConversation() {
            const selected = LRCInstance.selectedConvUid;
            const accountId = CurrentAccount.id;
            const convId = ConversationsAdapter.createSwarm("Context menu actions", "", "", []);
            verify(convId && convId !== selected);
            notificationMenu.responsibleAccountId = accountId;
            notificationMenu.responsibleConvUid = convId;

            try {
                const state = () => ConversationsAdapter.conversationMenuState(accountId, convId);
                tryVerify(() => state().canMute === true);
                verify(TestInput.seedConversationUnreadCount(accountId, convId));

                openMenu();
                const markRead = findAction("markConversationRead");
                verify(markRead);
                activateAction(markRead);
                compare(state().hasUnreadMessages, false);

                notificationMenu.isInCall = true;
                openMenu();
                verify(!findAction("markConversationRead"));
                const mute = findAction("toggleNotifications");
                verify(mute);
                compare(notificationMenu.item.itemAt(0).itemName, JamiStrings.endCall);
                compare(notificationMenu.item.itemAt(1).itemName, undefined, "Call actions should be separated");
                compare(notificationMenu.item.itemAt(2), mute);
                compare(mute.itemName, JamiStrings.muteConversation);
                activateAction(mute);
                tryVerify(() => state().muted);

                openMenu();
                const unmute = findAction("toggleNotifications");
                verify(unmute);
                compare(unmute.itemName, JamiStrings.unmuteConversation);
                activateAction(unmute);
                tryVerify(() => !state().muted);
                compare(LRCInstance.selectedConvUid, selected);
            } finally {
                if (notificationMenu.item)
                    notificationMenu.item.close();
                notificationMenu.active = false;
                notificationMenu.isInCall = false;
                MessagesAdapter.removeConversation(convId, true);
            }
        }
    }

    TestCase {
        name: "Smartlist context menu"
        when: windowShown

        function test_detailsLabelTracksFeedMode() {
            const previousMode = contextMenuUut.mode;
            try {
                contextMenuUut.mode = Conversation.Mode.INVITES_ONLY;
                contextMenuUut.openMenu();
                tryVerify(() => contextMenuUut.item !== null, 2000);

                const menu = contextMenuUut.item;
                const detailsItem = Array.from({length: menu.count}, (_, i) => menu.itemAt(i))
                                         .find(item => item.objectName === "contactDetails");
                verify(detailsItem);
                compare(detailsItem.itemName, JamiStrings.convDetails);

                const items = Array.from({length: menu.count}, (_, i) => menu.itemAt(i));
                const removeIndex = items.findIndex(item => item.objectName === "removeConversation");
                verify(removeIndex > 0);
                compare(items[removeIndex - 2], detailsItem);
                compare(items[removeIndex - 1].itemName, undefined, "Destructive actions should follow a divider");

                contextMenuUut.mode = Conversation.Mode.FEED;
                tryCompare(detailsItem, "itemName", JamiStrings.feedDetails);
            } finally {
                if (contextMenuUut.item)
                    contextMenuUut.item.close();
                contextMenuUut.active = false;
                contextMenuUut.mode = previousMode;
            }
        }
    }
}
