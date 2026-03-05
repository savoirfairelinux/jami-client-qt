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
import net.jami.Enums 1.1

import "../../../src/app/"
import "../../../src/app/mainview"
import "../../../src/app/mainview/components"
import "../../../src/app/commoncomponents"

ListView {
    id: uut

    width: 400
    height: 400

    model: ListModel {
        id: messageModel
    }

    delegate: TextMessageDelegate {}

    TestCase {
        name: "TextMessageDelegate"
        when: windowShown

        function cleanup() {
            uut.width = 400
            messageModel.clear()
        }

        function addMessage(body, isEmojiOnly, linkPreviewInfo = { title: "" }) {
            messageModel.append({
                ActionUri: "",
                Author: "",
                Body: body,
                ConfId: "",
                ContactAction: "",
                DeviceId: "",
                Duration: 0,
                FileExtension: "",
                Id: "text-message-delegate-test",
                Index: 0,
                OriginalBody: "",
                ParsedOriginalBody: "",
                IsEmojiOnly: isEmojiOnly,
                IsLastSent: false,
                IsRead: true,
                LinkPreviewInfo: linkPreviewInfo,
                ParsedBody: body,
                PreviousBodies: [],
                Reactions: {},
                Readers: [],
                ReplyTo: "",
                ReplyToAuthor: "",
                ReplyToBody: "",
                Status: 4,
                Timestamp: 0,
                TotalSize: 0,
                TransferName: "",
                Type: Interaction.Type.TEXT
            })
            uut.currentIndex = uut.count - 1
            tryVerify(function () {
                return uut.currentItem !== null
            })
            return uut.currentItem
        }

        function addMessageWithPreview(linkPreviewInfo) {
            const delegate = addMessage(linkPreviewInfo.url, false, linkPreviewInfo)
            let image = null
            tryVerify(function () {
                image = findChild(delegate, "linkPreviewImage")
                return image !== null
            }, 5000, "The link preview image is created")
            return image
        }

        // Remote images are read from sequential network devices that QMovie
        // cannot rewind, so their frames must be cached to loop safely.
        function test_remoteImageLinkIsCached() {
            const image = addMessageWithPreview({
                url: "https://jami.invalid/animated.gif",
                title: "",
                description: "",
                image: null,
                domain: "jami.invalid"
            })
            verify(image.cache)
        }

        function test_pagePreviewImageIsCached() {
            const image = addMessageWithPreview({
                url: "https://jami.invalid/page",
                title: "title",
                description: "description",
                image: "https://jami.invalid/preview.gif",
                domain: "jami.invalid"
            })
            compare(image.source.toString(), "https://jami.invalid/preview.gif")
            verify(image.cache)
        }

        function test_longMessageToggle() {
            const delegate = addMessage("Line of the long message.<br/>".repeat(50), false)
            const footer = findChild(delegate, "longMsgFooter")
            const button = findChild(delegate, "collapseButton")
            verify(footer !== null)
            verify(button !== null)
            tryCompare(footer, "visible", true)
            tryCompare(delegate, "longMsgCollapsed", true)
            compare(button.text, JamiStrings.showMore)

            mouseClick(button)
            compare(delegate.longMsgCollapsed, false)
            compare(button.text, JamiStrings.showLess)

            uut.positionViewAtIndex(0, ListView.End)
            mouseClick(button)
            compare(delegate.longMsgCollapsed, true)
            compare(button.text, JamiStrings.showMore)
        }

        function test_expandedStateSurvivesResize() {
            const delegate = addMessage("Long message word ".repeat(50), false)
            const button = findChild(delegate, "collapseButton")
            tryCompare(delegate, "longMsgCollapsed", true)

            mouseClick(button)
            compare(delegate.longMsgCollapsed, false)

            uut.width = 1200
            tryCompare(delegate, "isLongMessage", false)
            compare(delegate.longMsgCollapsed, false)

            uut.width = 400
            tryCompare(delegate, "isLongMessage", true)
            compare(delegate.longMsgCollapsed, false)
        }

        function test_longMessageCanToggleWithPreview() {
            const url = "https://jami.invalid/page"
            const delegate = addMessage("Line of the long message.<br/>".repeat(50) + url, false)
            const footer = findChild(delegate, "longMsgFooter")
            const button = findChild(delegate, "collapseButton")
            const preview = findChild(delegate, "extraContent")
            tryCompare(footer, "visible", true)
            tryCompare(delegate, "textContentHeight", delegate.longMsgCollapsedHeight)

            messageModel.setProperty(0, "LinkPreviewInfo", {
                url: url,
                title: "title",
                description: "",
                image: null,
                domain: "jami.invalid"
            })

            tryCompare(preview, "status", Loader.Ready)
            compare(delegate.textContentHeight, delegate.longMsgCollapsedHeight)
            verify(footer.visible)
            tryVerify(function () {
                return preview.y > footer.y
            })
            compare(button.text, JamiStrings.showMore)

            mouseClick(button)
            verify(delegate.textContentHeight > delegate.longMsgCollapsedHeight)
            compare(button.text, JamiStrings.showLess)
            compare(preview.status, Loader.Ready)

            uut.positionViewAtIndex(0, ListView.End)
            mouseClick(button)
            compare(delegate.textContentHeight, delegate.longMsgCollapsedHeight)
            compare(button.text, JamiStrings.showMore)
            compare(preview.status, Loader.Ready)
        }

        function test_messageWithoutCollapse_data() {
            return [
                { tag: "short", body: "This is a short message.", isEmojiOnly: false },
                { tag: "emoji-only", body: "😀<br/>".repeat(50), isEmojiOnly: true }
            ]
        }

        function test_messageWithoutCollapse(data) {
            const delegate = addMessage(data.body, data.isEmojiOnly)
            const footer = findChild(delegate, "longMsgFooter")
            verify(footer !== null)
            compare(footer.visible, false)
            compare(delegate.longMsgCollapsed, false)
        }
    }
}
