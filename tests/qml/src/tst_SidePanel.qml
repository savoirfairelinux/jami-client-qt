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
import QtTest

import net.jami.Adapters 1.1
import net.jami.Models 1.1
import net.jami.Constants 1.1

import "../../../src/app/mainview/components"

TestWrapper {
    id: wrapper

    width: 400
    height: 640

    SidePanel {
        id: uut

        appContext: wrapper.appContext

        TestCase {
            name: "SidePanel"
            when: windowShown

            function test_emptyCategoryActionOpensCreationDialog_data() {
                return [
                    {tag: "group", category: ConversationListProxyModel.Groups, isFeed: false, text: JamiStrings.createAGroup},
                    {tag: "feed", category: ConversationListProxyModel.Feeds, isFeed: true, text: JamiStrings.createAFeed}
                ];
            }

            function test_emptyCategoryActionOpensCreationDialog(data) {
                const previousCategory = ConversationsAdapter.category;
                const previousInvitationsOnly = ConversationsAdapter.invitationsOnly;
                const action = findChild(uut, "emptyConversationAction");
                verify(action);

                try {
                    uut.selectCategory(data.category);
                    tryCompare(action, "visible", true);
                    compare(action.text, data.text);
                    verify(waitForRendering(action));
                    mouseClick(action);

                    const dialog = uut.createConversationDialog;
                    verify(dialog, "The empty-state action should open the creation dialog");
                    tryCompare(dialog, "opened", true);
                    compare(dialog.isFeed, data.isFeed);
                } finally {
                    if (uut.createConversationDialog) {
                        uut.createConversationDialog.close();
                        tryCompare(uut, "createConversationDialog", null);
                    }
                    ConversationsAdapter.category = previousCategory;
                    ConversationsAdapter.invitationsOnly = previousInvitationsOnly;
                }
            }

            function test_feedSectionsOnlyApplyOutsideSearch() {
                const previousCategory = ConversationsAdapter.category;
                let feedId;
                const list = findChild(uut, "sidebarConversationList");
                const categoryHeading = findChild(uut, "conversationSectionTitle");
                verify(list);
                verify(categoryHeading);
                try {
                    ConversationsAdapter.category = ConversationListProxyModel.Feeds;
                    compare(list.count, 0);
                    tryCompare(categoryHeading, "visible", true);
                    compare(categoryHeading.text, JamiStrings.myFeeds);

                    feedId = ConversationsAdapter.createConversationFromConversations("Owned feed", "", "", [], true, false);
                    verify(feedId);
                    tryCompare(list, "count", 1);
                    tryCompare(categoryHeading, "visible", false);
                    compare(list.model.get(0).FeedSection, ConversationList.OwnedFeeds);
                    compare(list.section.property, "FeedSection");
                    for (const [section, title] of [
                        [ConversationList.OwnedFeeds, JamiStrings.myFeeds],
                        [ConversationList.JoinedFeeds, JamiStrings.feeds],
                        [ConversationList.AvailableFeeds, JamiStrings.feedInvitations]
                    ]) {
                        const header = createTemporaryObject(list.section.delegate, uut, {section: String(section)});
                        verify(header && header.visible);
                        compare(header.children[0].text, title);
                    }
                    ConversationsAdapter.setFilter("feed");
                    compare(list.section.property, "");
                    ConversationsAdapter.setFilter("");
                    compare(list.section.property, "FeedSection");
                    ConversationsAdapter.category = ConversationListProxyModel.Groups;
                    compare(list.section.property, "");
                } finally {
                    if (feedId)
                        MessagesAdapter.removeConversation(feedId);
                    ConversationsAdapter.setFilter("");
                    ConversationsAdapter.category = previousCategory;
                }
            }

            function test_cancelingCreationDialog_data() {
                return [
                    {tag: "group", isFeed: false, category: ConversationListProxyModel.Groups},
                    {tag: "feed", isFeed: true, category: ConversationListProxyModel.Feeds}
                ];
            }

            function test_cancelingCreationDialog(data) {
                const previousCategory = ConversationsAdapter.category;
                const previousInvitationsOnly = ConversationsAdapter.invitationsOnly;

                try {
                    ConversationsAdapter.category = data.category;
                    ConversationsAdapter.invitationsOnly = true;

                    uut.openCreateConversationDialog(data.isFeed);
                    const dialog = uut.createConversationDialog;
                    verify(dialog);
                    tryCompare(dialog, "opened", true);
                    compare(dialog.isFeed, data.isFeed);

                    keyClick(Qt.Key_Escape);
                    tryVerify(() => uut.createConversationDialog === null);
                    compare(ConversationsAdapter.category, data.category);
                    compare(ConversationsAdapter.invitationsOnly, true);
                } finally {
                    if (uut.createConversationDialog)
                        uut.createConversationDialog.close();
                    ConversationsAdapter.category = previousCategory;
                    ConversationsAdapter.invitationsOnly = previousInvitationsOnly;
                }
            }

            function test_shareMessageOpensComposer() {
                const creationButton = findChild(uut, "newConversationTypeButton");
                verify(creationButton);
                creationButton.clicked();
                const shareButton = findChild(creationButton, "shareMessageButton");
                verify(shareButton);
                tryCompare(shareButton, "visible", true);
                let dialog;
                try {
                    verify(waitForRendering(shareButton));
                    mouseClick(shareButton);
                    tryCompare(shareButton, "visible", false);
                    tryVerify(() => !!wrapper.viewManager.getView("ShareMessageMenu"));
                    dialog = wrapper.viewManager.getView("ShareMessageMenu");
                    tryCompare(dialog, "opened", true);
                    verify(!findChild(dialog, "sharedMessagePreview").visible);
                    compare(findChild(dialog, "shareMessageComment").placeholderText, JamiStrings.writeSomething);
                } finally {
                    if (dialog)
                        dialog.close();
                    else if (shareButton.visible)
                        keyClick(Qt.Key_Escape);
                }
            }

            function test_feedInvitationNotificationToggle() {
                const dialog = createTemporaryObject(inviteDialogComponent, wrapper, {
                    conversationId: CurrentConversation.id,
                    isFeed: true
                });
                verify(dialog);
                dialog.open();
                tryCompare(dialog, "opened", true);
                const toggle = findChild(dialog.contentItem, "notifyInviteRecipients");
                verify(toggle && toggle.visible && toggle.checked);

                mouseClick(toggle);
                verify(!toggle.checked);
                dialog.close();
                tryCompare(dialog, "visible", false);
                dialog.open();
                tryCompare(dialog, "opened", true);
                verify(toggle.checked);

                dialog.isFeed = false;
                verify(!toggle.visible);
                dialog.close();
            }

            function test_membersStayInMembersTab_data() {
                return [
                    {tag: "group", isFeed: false},
                    {tag: "feed", isFeed: true}
                ];
            }

            function test_membersStayInMembersTab(data) {
                const previousId = LRCInstance.selectedConvUid;
                const convId = ConversationsAdapter.createConversationFromConversations("Member rows", "", "", [], data.isFeed, false);
                verify(convId);
                let panel;
                try {
                    LRCInstance.selectConversation(convId);
                    tryCompare(CurrentConversation, "id", convId);
                    panel = createTemporaryObject(detailsPanel, wrapper);
                    verify(panel);

                    const membersTab = findChild(panel, "swarmDetailsTab_members");
                    const detailsTab = findChild(panel, "swarmDetailsTab_details");
                    verify(membersTab);
                    verify(detailsTab);
                    verify(waitForRendering(detailsTab));
                    compare(membersTab.labelText, JamiStrings.groupMembers);

                    const list = findChild(panel, "swarmMembersList");
                    verify(list);
                    compare(list.visible, !data.isFeed);
                    mouseClick(detailsTab);
                    tryCompare(list, "visible", false);
                    mouseClick(membersTab);
                    tryCompare(list, "visible", true);
                    tryCompare(list, "count", 1);
                    tryVerify(() => !!list.itemAtIndex(0));
                    const row = list.itemAtIndex(0);
                    compare(row.width, list.width);
                    compare(row.memberUri, CurrentAccount.uri);
                    compare(row.roleLabel, JamiStrings.administrator);

                    list.positionViewAtIndex(0, ListView.Contain);
                    if (data.isFeed) {
                        row.forceActiveFocus();
                        keyClick(Qt.Key_Return);
                    } else {
                        mouseClick(row);
                    }
                    tryVerify(() => !!wrapper.viewManager.getView("UserProfile"));
                    const profile = wrapper.viewManager.getView("UserProfile");
                    compare(profile.peerUri, CurrentAccount.uri);
                    profile.close();

                    if (!data.isFeed) {
                        tryVerify(() => !wrapper.viewManager.getView("UserProfile"));
                        const menu = row.children.find(child => child instanceof SwarmParticipantContextMenu);
                        verify(menu);
                        mouseClick(row, row.width / 2, row.height / 2, Qt.RightButton);
                        tryVerify(() => menu.item && menu.item.opened);
                        const actions = Array.from({length: menu.item.count}, (_, i) => menu.item.itemAt(i).itemName);
                        verify(actions.includes(JamiStrings.contactDetails));
                        verify(!actions.includes(JamiStrings.blockContact));
                        verify(!actions.includes(JamiStrings.kickMember));
                        menu.item.close();
                    }
                } finally {
                    if (panel)
                        panel.destroy();
                    LRCInstance.selectConversation(previousId);
                    MessagesAdapter.removeConversation(convId);
                }
            }
        }
    }

    Component {
        id: inviteDialogComponent

        InviteMembersDialog {
            viewCoordinator: wrapper.viewCoordinator
        }
    }

    Component {
        id: detailsPanel

        SwarmDetailsPanel {
            width: wrapper.width
            height: wrapper.height
        }
    }
}
