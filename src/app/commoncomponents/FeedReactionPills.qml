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
import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1

// A feed message's reactions as pills: each emoji with its count, checked when we reacted with it.
// Clicking a pill adds or removes our reaction; right-click or long-press shows who reacted.
Flow {
    id: root
    objectName: "feedReactions"

    // Author URI → list of reactions ({ body, … }).
    property var reactions
    property string msgId
    property bool showThumbsUp: false
    property Component leadingAction
    property ListView emojiPickerListView
    readonly property alias leadingItem: leadingActionLoader.item
    readonly property string thumbsUp: "\u{1F44D}"

    // Read by the message options menu.
    readonly property var ownEmojis: {
        const own = reactions ? reactions[CurrentAccount.uri] : undefined;
        return own ? Array.from(own, reaction => reaction.body) : [];
    }

    // Keep the post's thumbs-up first, followed by the other emojis in first-use order.
    readonly property var summary: {
        const byEmoji = new Map();
        if (showThumbsUp)
            byEmoji.set(thumbsUp, {"emoji": thumbsUp, "count": 0, "mine": false});
        for (const [author, list] of Object.entries(reactions ?? {})) {
            for (const reaction of list) {
                const entry = byEmoji.get(reaction.body) ?? {
                    "emoji": reaction.body,
                    "count": 0,
                    "mine": false
                };
                entry.count += 1;
                entry.mine = entry.mine || author === CurrentAccount.uri;
                byEmoji.set(reaction.body, entry);
            }
        }
        return Array.from(byEmoji.values());
    }

    function toggle(emoji, mine) {
        if (mine)
            MessagesAdapter.removeEmojiReaction(CurrentConversation.id, emoji, msgId);
        else
            MessagesAdapter.addEmojiReaction(CurrentConversation.id, emoji, msgId);
    }

    visible: leadingItem !== null || summary.length > 0
    spacing: 6

    component ReactionPill: AbstractButton {
        id: chip

        property alias toolTipText: toolTip.text

        hoverEnabled: true
        padding: 4
        leftPadding: 10
        rightPadding: 10

        // Flow top-aligns its items; offset only the chips beside the leading action.
        transform: Translate {
            y: root.leadingItem && chip.y === leadingActionLoader.y
               ? (leadingActionLoader.height - chip.height) / 2 : 0
        }

        background: Rectangle {
            radius: height / 2
            color: chip.checked ? Qt.rgba(JamiTheme.tintedBlue.r, JamiTheme.tintedBlue.g, JamiTheme.tintedBlue.b, 0.18) : chip.hovered ? JamiTheme.hoveredButtonColor : JamiTheme.emojiReactBubbleBgColor
            Behavior on color {
                ColorAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }
            border.width: 1
            border.color: chip.checked ? JamiTheme.tintedBlue : chip.visualFocus ? JamiTheme.chatviewSecondaryInformationColor : JamiTheme.feedPostBorderColor
            Behavior on border.color {
                ColorAnimation {
                    duration: JamiTheme.shortFadeDuration
                }
            }
        }

        MaterialToolTip {
            id: toolTip
            objectName: "feedReactionToolTip"

            parent: chip
            visible: chip.enabled && (chip.hovered || chip.visualFocus) && text.length > 0
            delay: 350
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Loader {
        id: leadingActionLoader

        sourceComponent: root.leadingAction
        visible: item !== null
        focus: true
    }

    Repeater {
        id: reactionPills

        property Item lastPill

        model: root.summary

        onItemAdded: (index, item) => {
            if (index === root.summary.length - 1)
                lastPill = item;
        }
        onItemRemoved: (index, item) => {
            if (lastPill === item)
                lastPill = null;
        }

        ReactionPill {
            id: pill
            objectName: "feedReactionPill"

            readonly property string emoji: modelData.emoji
            readonly property int count: modelData.count
            enabled: count > 0 || CurrentConversation.canReact
            opacity: count > 0 || hovered || visualFocus ? 1 : 0.8

            // Bound, not checkable: the reaction list is the source of truth.
            checked: modelData.mine
            toolTipText: root.showThumbsUp && emoji === root.thumbsUp
                         ? (checked ? JamiStrings.unlike : JamiStrings.like) : ""

            Accessible.role: Accessible.CheckBox
            Accessible.checkable: true
            Accessible.checked: checked
            Accessible.name: count > 0 ? emoji + " " + count : emoji

            contentItem: Row {
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.emoji
                    font.pointSize: JamiTheme.emojiReactSize
                }

                Text {
                    objectName: "feedReactionCount"
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.count > 0
                    text: visible ? pill.count.toString() : ""
                    font.pointSize: JamiTheme.smallFontSize
                    font.bold: pill.checked
                    color: pill.checked ? JamiTheme.tintedBlue : JamiTheme.textColor
                }
            }

            onClicked: root.toggle(emoji, checked)
            onPressAndHold: {
                if (count > 0)
                    reactionPopup.open();
            }

            TapHandler {
                enabled: pill.count > 0
                acceptedButtons: Qt.RightButton
                onTapped: reactionPopup.open()
            }
        }
    }

    ReactionPill {
        id: addEmojiButton
        objectName: "feedAddEmojiButton"

        visible: WITH_WEBENGINE && root.emojiPickerListView !== null
                 && CurrentConversation.canReact && reactionPills.lastPill !== null
        implicitWidth: reactionPills.lastPill?.implicitWidth ?? 0
        implicitHeight: reactionPills.lastPill?.implicitHeight ?? 0
        toolTipText: JamiStrings.addEmoji
        focusPolicy: Qt.TabFocus
        checked: pickerLoader.item?.visible ?? false
        Accessible.role: Accessible.Button
        Accessible.name: toolTipText

        contentItem: IconImage {
            source: JamiResources.add_reaction_24dp_svg
            fillMode: Image.PreserveAspectFit
            color: JamiTheme.iconButtonNeutralColor
        }

        onClicked: {
            if (pickerLoader.active) {
                if (pickerLoader.item?.opened)
                    pickerLoader.item.closeEmojiPicker();
                return;
            }
            const overlay = addEmojiButton.Overlay.overlay;
            const buttonBottom = addEmojiButton.mapToItem(overlay, 0, addEmojiButton.height).y;
            const opensBelow = buttonBottom + JamiTheme.emojiPickerHeight <= overlay.height;
            pickerLoader.setSource("qrc:/webengine/emojipicker/EmojiPicker.qml", {
                "objectName": "feedEmojiPicker",
                "listView": root.emojiPickerListView,
                "parent": addEmojiButton,
                "width": JamiTheme.emojiPickerWidth,
                "height": JamiTheme.emojiPickerHeight,
                "x": (addEmojiButton.width - JamiTheme.emojiPickerWidth) / 2,
                "y": opensBelow ? addEmojiButton.height : -JamiTheme.emojiPickerHeight,
                "margins": 0,
                "restoreComposerFocus": false
            });
            pickerLoader.active = true;
        }

        Loader {
            id: pickerLoader

            active: false
            onLoaded: item.openEmojiPicker()
        }

        Connections {
            target: pickerLoader.item

            function onEmojiIsPicked(emoji) {
                if (CurrentConversation.canReact)
                    root.toggle(emoji, root.ownEmojis.includes(emoji));
            }

            function onClosed() {
                pickerLoader.active = false;
            }
        }
    }

    EmojiReactionPopup {
        id: reactionPopup

        reactions: root.reactions
        msgId: root.msgId
    }
}
