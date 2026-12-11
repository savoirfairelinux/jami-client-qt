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
import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../commoncomponents"
import "../../commoncomponents/contextmenu"

ContextMenuAutoLoader {
    id: root
    required property string conversationId
    required property string participantUri
    required property string participantName
    required property string participantJamiId
    required property int memberRole

    readonly property bool isSelf: participantUri === CurrentAccount.uri
    readonly property bool isBanned: memberRole === Member.Role.BANNED
    property string dialogId
    property bool contactBlocked

    function showContactDetails() {
        const contactConversation = ConversationsAdapter.dialogId(participantUri);
        viewCoordinator.presentDialog(appWindow, "mainview/components/UserProfile.qml", {
            "peerUri": participantUri,
            "convId": contactConversation,
            "registeredNameText": participantJamiId,
            "allowStartConversation": !isSelf && contactConversation === ""
                && !ContactAdapter.isContactBlocked(participantUri)
                && !UtilsAdapter.isContact(CurrentAccount.id, participantUri)
        });
    }

    onOpenRequested: {
        dialogId = ConversationsAdapter.dialogId(participantUri);
        contactBlocked = ContactAdapter.isContactBlocked(participantUri);
    }

    property list<GeneralMenuItem> menuItems: [
        GeneralMenuItem {
            itemName: JamiStrings.goToConversation
            iconSource: JamiResources.gotoconversation_24dp_svg
            canTrigger: root.dialogId !== ""
            onClicked: ConversationsAdapter.openDialogConversationWith(root.participantUri)
        },
        GeneralMenuItem {
            itemName: JamiStrings.contactDetails
            iconSource: JamiResources.person_24dp_svg
            onClicked: root.showContactDetails()
        },
        GeneralMenuItem {
            itemName: root.contactBlocked ? JamiStrings.reinstateContact : JamiStrings.blockContact
            iconSource: root.contactBlocked ? JamiResources.round_remove_circle_24dp_svg : JamiResources.block_black_24dp_svg
            addMenuSeparatorBefore: true
            canTrigger: !root.isSelf
            dangerous: !root.contactBlocked
            onClicked: {
                const uri = root.participantUri;
                if (root.contactBlocked) {
                    ContactAdapter.unblockContact(uri);
                    return;
                }
                const accountId = CurrentAccount.id;
                const dialog = viewCoordinator.presentDialog(appWindow, "commoncomponents/ConfirmDialog.qml", {
                    "titleText": JamiStrings.confirmAction,
                    "textLabel": JamiStrings.confirmBlockContact,
                    "confirmLabel": JamiStrings.optionBlock
                });
                dialog.accepted.connect(() => {
                    if (CurrentAccount.id === accountId)
                        ContactAdapter.removeContact(uri, true);
                });
            }
        },
        GeneralMenuItem {
            itemName: root.isBanned ? JamiStrings.reinstateMember : JamiStrings.kickMember
            iconSource: JamiResources.kick_member_24dp_svg
            canTrigger: !root.isSelf && CurrentConversation.id === root.conversationId
                        && CurrentConversation.canBanUnbanMember && (!root.isBanned || CurrentConversation.canAddMember)
            dangerous: !root.isBanned

            onClicked: {
                const convId = root.conversationId;
                const uri = root.participantUri;
                if (root.isBanned) {
                    MessagesAdapter.addConversationMember(convId, uri);
                    return;
                }
                const accountId = CurrentAccount.id;
                const dialog = viewCoordinator.presentDialog(appWindow, "commoncomponents/ConfirmDialog.qml", {
                    "titleText": JamiStrings.kickMember,
                    "textLabel": JamiStrings.confirmKickMember.arg(root.participantName),
                    "confirmLabel": JamiStrings.kickMember
                });
                dialog.accepted.connect(() => {
                    if (CurrentAccount.id === accountId)
                        MessagesAdapter.removeConversationMember(convId, uri);
                });
            }
        }
    ]

    Component.onCompleted: menuItemsToLoad = menuItems
}
