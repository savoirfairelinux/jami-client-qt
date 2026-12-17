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
import QtTest

import net.jami.Adapters 1.1
import net.jami.Models 1.1
import net.jami.Constants 1.1

import "../../../src/app/mainview/components"

TestWrapper {
    id: root

    width: 600
    height: 640

    Component {
        id: dialogComponent

        CreateConversationDialog {
            viewCoordinator: root.viewCoordinator
        }
    }

    TestCase {
        name: "CreateConversationDialog"
        when: windowShown

        function openDialog(isFeed) {
            const dialog = createTemporaryObject(dialogComponent, root, {isFeed: isFeed});
            verify(dialog);
            dialog.open();
            tryCompare(dialog, "opened", true);
            return dialog;
        }

        function field(dialog, name) {
            const editor = findChild(dialog.contentItem, name);
            verify(editor);
            return editor;
        }

        function setTitle(dialog, text) {
            findChild(field(dialog, "titleLineEdit"), "textField").text = text;
        }

        function test_feedRequiresTitle() {
            const dialog = openDialog(true);
            verify(!dialog.button3.enabled);
            setTitle(dialog, "   ");
            verify(!dialog.button3.enabled);
            setTitle(dialog, "Announcements");
            verify(dialog.button3.enabled);
        }

        function test_groupDoesNotRequireTitle() {
            const dialog = openDialog(false);
            verify(dialog.button3.enabled);
        }

        function test_detailsFocusAndDraft() {
            const dialog = openDialog(false);
            const title = field(dialog, "titleLineEdit");
            const description = field(dialog, "descriptionLineEdit");
            tryCompare(title, "textFieldActiveFocus", true);
            findChild(title, "textField").text = "Group draft";
            keyClick(Qt.Key_Return);
            tryCompare(description, "textFieldActiveFocus", true);
            findChild(description, "textField").text = "Draft description";

            mouseClick(dialog.button3);
            const search = field(dialog, "creationConversationSearch");
            tryCompare(search.textField, "activeFocus", true);

            // The footer resizes for the new button labels; click Back once it has settled.
            waitForRendering(dialog.contentItem);
            mouseClick(dialog.button1);
            tryCompare(title, "textFieldActiveFocus", true);
            compare(title.modifiedTextFieldContent, "Group draft");
            compare(description.modifiedTextFieldContent, "Draft description");

            keyClick(Qt.Key_Escape);
            tryCompare(dialog, "visible", false);

            const freshDialog = openDialog(false);
            compare(findChild(field(freshDialog, "titleLineEdit"), "textField").text, "");
            compare(findChild(field(freshDialog, "descriptionLineEdit"), "textField").text, "");
        }

        function test_allContactsAvailability_data() {
            return [
                {tag: "group", isFeed: false},
                {tag: "feed", isFeed: true}
            ];
        }

        function test_allContactsAvailability(data) {
            const dialog = openDialog(data.isFeed);
            setTitle(dialog, "Title");
            mouseClick(dialog.button3);
            compare(field(dialog, "feedAudienceComboBox").visible, data.isFeed);
            compare(field(dialog, "notifyInviteRecipients").visible, data.isFeed);
        }

        function chooseAudience(dialog, index) {
            const audience = field(dialog, "feedAudienceComboBox");
            audience.currentIndex = index;
            audience.activated(index);
        }

        function test_allContactsHidesSelection() {
            const dialog = openDialog(true);
            setTitle(dialog, "Title");
            mouseClick(dialog.button3);
            const picker = field(dialog, "conversationPicker");
            const list = field(dialog, "creationConversationList");
            const search = field(dialog, "creationConversationSearch");

            verify(picker.allContacts);
            verify(!list.visible);
            verify(!search.visible);

            chooseAudience(dialog, 1);
            verify(!picker.allContacts);
            verify(list.visible);
            verify(search.visible);

            picker.selectedConversations = [{"id": "conversation", "name": "Conversation"}];
            chooseAudience(dialog, 0);
            verify(picker.allContacts);
            compare(picker.selectedConversations.length, 0);
            verify(!list.visible);
            verify(!search.visible);
        }

        function test_feedNotificationToggle() {
            const dialog = openDialog(true);
            setTitle(dialog, "Announcements");
            const toggle = field(dialog, "notifyInviteRecipients");
            verify(!toggle.visible);
            mouseClick(dialog.button3);
            verify(toggle.visible && toggle.checked);
            const audience = field(dialog, "feedAudienceComboBox");
            tryVerify(() => audience.mapToItem(toggle, 0, audience.height).y <= 0);

            mouseClick(toggle.toggleSwitch);
            verify(!toggle.checked);
            chooseAudience(dialog, 1);
            verify(toggle.visible && !toggle.checked);
            chooseAudience(dialog, 0);
            verify(toggle.visible && !toggle.checked);
        }

        function test_createsAndSelectsConversation_data() {
            return [
                {tag: "group", isFeed: false, title: "Test group"},
                {tag: "feed", isFeed: true, allContacts: false, title: "Announcements"},
                {tag: "feed with all contacts", isFeed: true, allContacts: true, title: "Everyone"}
            ];
        }

        function test_createsAndSelectsConversation(data) {
            const previousId = LRCInstance.selectedConvUid;
            const dialog = openDialog(data.isFeed);
            const description = "Team updates";

            try {
                setTitle(dialog, data.title);
                findChild(field(dialog, "descriptionLineEdit"), "textField").text = description;
                mouseClick(dialog.button3);
                if (data.isFeed && !data.allContacts)
                    chooseAudience(dialog, 1);
                mouseClick(dialog.button3);

                tryVerify(() => !!LRCInstance.selectedConvUid && LRCInstance.selectedConvUid !== previousId);
                tryCompare(dialog, "visible", false);
                tryCompare(CurrentConversation, "title", data.title);
                tryCompare(CurrentConversation, "description", description);
                tryCompare(CurrentConversation, "isFeedMode", data.isFeed);
            } finally {
                const createdId = LRCInstance.selectedConvUid;
                if (dialog.created && createdId && createdId !== previousId) {
                    LRCInstance.selectConversation(previousId);
                    MessagesAdapter.removeConversation(createdId);
                }
            }
        }

        function test_feedAudienceOptions() {
            const dialog = openDialog(true);
            setTitle(dialog, "Title");
            mouseClick(dialog.button3);
            const picker = field(dialog, "conversationPicker");
            const audience = field(dialog, "feedAudienceComboBox");
            const title = field(dialog, "feedAudienceTitle");
            const description = field(dialog, "feedAudienceDescription");
            const lists = field(dialog, "conversationPickerLists");
            picker.contactLists = ["Family", "Work"];

            compare(audience.count, 2);
            compare(audience.textAt(0), JamiStrings.allContacts);
            compare(audience.textAt(1), JamiStrings.selectContacts);
            verify(picker.allContacts);
            verify(title.visible && description.visible);
            tryVerify(() => description.mapToItem(audience, 0, description.height).y <= 0);
            verify(!lists.visible);

            chooseAudience(dialog, 1);
            verify(!picker.allContacts);
            verify(title.visible && !description.visible);
            verify(lists.visible);
            compare(lists.count, 2);
        }

        function test_listChipsScrollWithMouseWheel() {
            const dialog = openDialog(false);
            mouseClick(dialog.button3);
            const lists = field(dialog, "conversationPickerLists");
            lists.parent.contactLists = Array.from({length: 20}, (_, i) => "Long list name " + i);
            lists.forceLayout();
            tryVerify(() => lists.visible && lists.contentWidth > lists.width);
            verify(waitForRendering(lists));

            const x = lists.width / 2;
            const y = lists.height / 2;
            mouseMove(lists, x, y);
            const startX = lists.contentX;
            mouseWheel(lists, x, y, 0, -120);
            tryVerify(() => lists.contentX > startX);
            const scrolledX = lists.contentX;
            mouseWheel(lists, x, y, 0, 120);
            tryVerify(() => lists.contentX < scrolledX);
        }
    }
}
