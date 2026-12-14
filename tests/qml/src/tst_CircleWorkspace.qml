import QtQuick
import QtQuick.Controls
import QtTest
import net.jami.Models 1.1
import net.jami.Adapters 1.1
import net.jami.Constants 1.1
import "../../../src/app/mainview/components"

TestWrapper {
    id: wrapper
    width: 1100
    height: 760

    Rectangle {
        anchors.fill: parent
        z: -1
        color: JamiTheme.globalBackgroundColor
    }

    CircleModel {
        id: backend
        accountId: LRCInstance.currentAccountId
        memberUri: CurrentAccount.uri
    }

    Component {
        id: sharedChatComponent
        ChatView {
            width: 700
            height: 600
            inCallView: false
        }
    }

    Component {
        id: sidePanelComponent
        SidePanel {
            anchors.fill: null
            width: 400
            height: 700
        }
    }

    TestCase {
        name: "CircleWorkspace"
        when: windowShown
        property bool originalThreadedView

        function initTestCase() {
            originalThreadedView = MessagesAdapter.threadedView;
            MessagesAdapter.threadedView = false;
        }

        function init() {
            wrapper.viewCoordinator.isTestContext = true;
        }

        function cleanupTestCase() {
            MessagesAdapter.threadedView = originalThreadedView;
            wrapper.viewCoordinator.deinit();
            wait(0);
        }

        function messageWithBody(body) {
            const messages = MessagesAdapter.messageListModel;
            for (let row = 0; row < messages.count; ++row) {
                const message = messages.get(row);
                if (message.Body === body)
                    return message;
            }
            return null;
        }

        function test_circleWorkflow() {
            wrapper.viewCoordinator.isTestContext = false;
            wrapper.viewCoordinator.present("WelcomePage");
            const sidebar = wrapper.viewCoordinator.getView("SidePanel");
            verify(sidebar);
            verify(waitForRendering(sidebar));
            mouseClick(findChild(sidebar, "createCircleButton"));
            const dialog = findChild(sidebar, "circleDialog");
            tryCompare(dialog, "opened", true);
            const name = findChild(dialog, "circleNameInput");
            verify(name);
            name.text = "Design studio";
            mouseClick(findChild(dialog, "saveCircleButton"));
            tryCompare(dialog, "visible", false);
            const model = sidebar.circleModel;
            const context = CurrentConversation;
            verify(model.circleId.length > 0, model.error);
            compare(model.circles[0].name, "Design studio");
            compare(model.channels.length, 1);
            compare(model.channels[0].name, "general");
            tryCompare(model, "loading", false);
            const conversation = wrapper.viewCoordinator.getView("ConversationView");
            verify(conversation);
            compare(conversation.leftPaneItem, sidebar);
            // The channel is the current conversation.
            tryCompare(context, "id", model.channelId);
            verify(context.isCircleChannel);
            compare(context.title, "general");
            tryCompare(context, "description", "Design studio");
            const footer = findChild(conversation, "chatViewFooter");
            verify(footer && footer.visible);
            const composer = footer.messageBar;
            composer.text = "A first circle message";
            composer.sendMessageButtonClicked();
            tryCompare(composer, "text", "");
            tryVerify(() => messageWithBody("A first circle message")?.ParsedBody.length > 0);
            // The message follows the creation of the channel.
            const list = findChild(conversation, "mainMessageList");
            tryCompare(list, "count", 2);

            composer.text = "Draft for general";
            const firstChannel = model.channelId;
            mouseClick(findChild(sidebar, "createCircleChannelButton"));
            tryCompare(dialog, "opened", true);
            findChild(dialog, "circleNameInput").text = "ideas";
            mouseClick(findChild(dialog, "saveCircleButton"));
            tryCompare(dialog, "visible", false);
            compare(model.channels.length, 2);
            tryCompare(composer, "text", "");
            model.selectChannel(firstChannel);
            tryCompare(composer, "text", "Draft for general");
            tryCompare(model, "loading", false);
            verify(waitForRendering(wrapper));
            const desktop = grabImage(wrapper);
            verify(desktop.pixel(36, 105).toString() !== desktop.pixel(350, 450).toString());
            const accountSelector = findChild(sidebar, "railAccountSelector");
            verify(accountSelector.height > 0);
            verify(accountSelector.visible);
            verify(accountSelector.mapToItem(sidebar, 0, accountSelector.height).y
                   <= sidebar.height);
            mouseClick(findChild(sidebar, "circleHomeButton"));
            tryCompare(model, "circleId", "");
            tryCompare(sidebar, "inCircle", false);
            verify(sidebar.visible);
            compare(sidebar.parent, wrapper.viewCoordinator.currentView.leftPane);
            sidebar.openCircleWorkspace(model.circles[0].id);
            tryCompare(model, "loading", false);
            compare(model.channelId, firstChannel);
            tryCompare(composer, "text", "Draft for general");
            compare(composer.text, "Draft for general");
            const previousTheme = JamiTheme.darkTheme;
            JamiTheme.darkTheme = !previousTheme;
            verify(waitForRendering(wrapper));
            wait(JamiTheme.longFadeDuration);
            verify(grabImage(wrapper).pixel(600, 400).toString() !== desktop.pixel(600, 400).toString(
                       ));
            JamiTheme.darkTheme = previousTheme;
            wait(JamiTheme.longFadeDuration);

            wrapper.width = 400;
            tryCompare(conversation, "isSinglePane", true);
            verify(waitForRendering(wrapper));
            verify(composer.width > 100);
            verify(composer.mapToItem(wrapper, composer.width, 0).x <= wrapper.width);
            conversation.dismiss();
            tryCompare(wrapper.viewCoordinator, "currentViewName", "WelcomePage");
            verify(findChild(sidebar, "circleChannelList").visible);
            sidebar.openCircleWorkspace(model.circleId);
            compare(wrapper.viewCoordinator.currentViewName, "ConversationView");
            wrapper.width = 1100;
            tryCompare(conversation, "isSinglePane", false);

            dialog.prepare("renameChannel", firstChannel);
            tryCompare(dialog, "opened", true);
            verify(waitForRendering(dialog.contentItem));
            findChild(dialog, "circleNameInput").text = "announcements";
            mouseClick(findChild(dialog, "saveCircleButton"));
            tryCompare(dialog, "visible", false);
            tryCompare(context, "title", "announcements");

            dialog.prepare("archive", firstChannel);
            tryCompare(dialog, "opened", true);
            verify(waitForRendering(dialog.contentItem));
            mouseClick(findChild(dialog, "saveCircleButton"));
            tryCompare(dialog, "visible", false);
            tryCompare(context, "readOnly", true);
            tryCompare(composer, "canComposeText", false);
            tryCompare(footer, "visible", false);
            composer.text = "Too late";
            composer.sendMessageButtonClicked();
            compare(composer.text, "Too late");
            verify(model.leaveCircle(), model.error);
            sidebar.showConversations();
        }

        function test_mainSidebar() {
            const circleId = backend.createCircle({
                                                      allow: ["read-channel", "text"],
                                                      deny: []
                                                  });
            verify(circleId.length > 0, backend.error);
            const cleanup = function () {
                backend.leaveCircle();
            };
            try {
                const sidebar = createTemporaryObject(sidePanelComponent, wrapper, {
                                                          appContext: wrapper.appContext
                                                      });
                verify(sidebar);
                const sidebarRail = findChild(sidebar, "mainCircleRail");
                verify(sidebarRail && sidebarRail.visible);
                verify(findChild(sidebarRail, "createCircleButton"));
                tryVerify(() => findChild(sidebarRail, "circleButton_" + circleId) !== null);
                const search = findChild(sidebar, "contactSearchBar");
                verify(search.mapToItem(sidebar, 0, 0).x >= sidebarRail.width);
                const selector = findChild(sidebarRail, "railAccountSelector");
                verify(selector && selector.compact);
                verify(selector.mapToItem(sidebarRail, 0, selector.height).y >= sidebarRail.height
                       - 16);
                const panel = findChild(sidebar, "conversationListPanel");
                verify(panel.mapToItem(sidebar, 0, panel.height).y >= sidebar.height - 24);
                const accountButton = findChild(selector, "railAccountButton");
                const settings = findChild(sidebarRail, "railSettingsButton");
                verify(settings && settings.visible);
                verify(settings.mapToItem(sidebar, 0, settings.height).y <= accountButton.mapToItem(
                           sidebar, 0, 0).y);
                compare(accountButton.mapToItem(sidebar, 0, accountButton.height).y, panel.mapToItem(
                            sidebar, 0, panel.height).y);
                sidebar.openCircleWorkspace(circleId);
                tryVerify(() => findChild(sidebar, "circleChannelList") !== null);
                const channels = findChild(sidebar, "circleChannelList");
                verify(channels && channels.visible);
                tryCompare(channels, "count", 1);
                compare(findChild(sidebar, "conversationListPanel"), panel);
                verify(waitForRendering(channels));
                const row = channels.itemAtIndex(0);
                verify(row);
                verify(row.height < JamiTheme.smartListItemHeight);
                compare(row.background.radius, JamiTheme.avatarBasedRadius);
                const channelSearch = findChild(sidebar, "circleChannelSearchBar");
                verify(channelSearch);
                compare(row.mapToItem(sidebar, 0, 0).x, channelSearch.mapToItem(sidebar, 0, 0).x);
                compare(row.width, channelSearch.width);
                compare(row.background.mapToItem(sidebar, 0, 0).x,
                    channelSearch.mapToItem(sidebar, 0, 0).x);
                compare(row.background.width, channelSearch.width);
                compare(row.background.y, JamiTheme.itemMarginVertical);
                compare(row.topPadding, row.bottomPadding);
                compare(row.contentItem.y + row.contentItem.height / 2, row.height / 2);
                tryCompare(row.background, "color", JamiTheme.smartListSelectedColor);
                const channelName = findChild(row, "circleChannelName");
                verify(channelName);
                const channelIcon = row.contentItem.children[0];
                fuzzyCompare(channelIcon.mapToItem(row, 0, channelIcon.height / 2).y,
                         row.height / 2, 1);
                fuzzyCompare(channelName.mapToItem(row, 0, channelName.height / 2).y,
                         row.height / 2, 1);
                compare(channelName.maximumLineCount, 1);
                compare(channelName.wrapMode, Text.NoWrap);
                compare(channelName.elide, Text.ElideRight);
                compare(sidebar.showArchivedChannels, undefined);
                mouseClick(row, row.width / 2, row.height / 2, Qt.RightButton);
                const menu = findChild(row, "circleChannelContextMenu");
                verify(menu);
                tryCompare(menu, "opened", true);
                const editProfile = findChild(menu.contentItem, "editChannelProfileAction");
                verify(editProfile && editProfile.enabled);
                mouseClick(editProfile);
                const profileDialog = findChild(sidebar, "circleDialog");
                tryCompare(profileDialog, "opened", true);
                compare(profileDialog.mode, "renameChannel");
                compare(profileDialog.targetId, sidebar.circleModel.channelId);
                profileDialog.close();
                tryCompare(profileDialog, "visible", false);
                const longName
                      = "A channel name that must stay on one line even in the narrow conversation list";
                sidebar.circleModel.setDisplayName(sidebar.circleModel.channelId, longName, true);
                tryVerify(() => channels.itemAtIndex(0) && findChild(channels.itemAtIndex(0),
                                                                     "circleChannelName").text
                                === longName);
                verify(waitForRendering(channels));
                const longLabel = findChild(channels.itemAtIndex(0), "circleChannelName");
                tryCompare(longLabel, "truncated", true, 1000, "Label width " + longLabel.width
                           + ", list width " + channels.width);
                verify(sidebar.circleModel.archiveChannel(sidebar.circleModel.channelId));
                tryCompare(channels, "count", 0);
            } finally {
                cleanup();
            }
        }

        function test_channelAttachment() {
            verify(backend.createCircle({allow: ["read-channel", "text", "file"], deny: []}), backend.error);
            tryCompare(backend, "loading", false);
            tryCompare(CurrentConversation, "id", backend.channelId);
            try {
                const chat = createTemporaryObject(sharedChatComponent, wrapper);
                verify(chat);
                const footer = findChild(chat, "chatViewFooter");
                verify(footer && footer.visible);
                const attachmentVisible = () => findChild(footer, "attachFileButton")?.visible === true;
                tryVerify(attachmentVisible);
                CurrentConversation.canSendFile = false;
                tryVerify(() => !attachmentVisible());
                CurrentConversation.canSendFile = true;
                tryVerify(attachmentVisible);
                footer.setFilePathsToSend([Qt.resolvedUrl("tst_CircleWorkspace.qml").toString()]);
                const composer = footer.messageBar;
                tryCompare(composer.fileContainer, "filesToSendCount", 1);
                composer.sendMessageButtonClicked();
                tryCompare(findChild(chat, "mainMessageList"), "count", 2);
                tryVerify(() => {
                    const messages = MessagesAdapter.messageListModel;
                    for (let row = 0; row < messages.count; ++row) {
                        const message = messages.get(row);
                        if (message.TransferName === "tst_CircleWorkspace.qml")
                            return message.Type === Interaction.Type.DATA_TRANSFER;
                    }
                    return false;
                });
            } finally {
                verify(backend.leaveCircle(), backend.error);
            }
        }

        function test_sharedConversationChat() {
            verify(backend.createCircle({
                                            allow: ["read-channel", "text"],
                                            deny: []
                                        }));
            tryCompare(backend, "loading", false);
            // A channel is sent to like any conversation, replies included.
            tryCompare(CurrentConversation, "id", backend.channelId);
            const chat = createTemporaryObject(sharedChatComponent, wrapper);
            verify(chat);
            const footer = findChild(chat, "chatViewFooter");
            verify(footer && footer.enabled);
            const rootText = "Sent from the existing conversation view";
            footer.messageBar.text = rootText;
            footer.messageBar.sendMessageButtonClicked();
            tryCompare(footer.messageBar, "text", "");
            tryVerify(() => messageWithBody(rootText) !== null);
            const rootId = messageWithBody(rootText).Id;
            MessagesAdapter.replyToId = rootId;
            compare(findChild(chat, "sendMessageButton").toolTipText, JamiStrings.reply);
            footer.messageBar.text = "A reply";
            footer.messageBar.sendMessageButtonClicked();
            compare(MessagesAdapter.replyToId, "");
            tryVerify(() => messageWithBody("A reply")?.ReplyTo === rootId);
            const list = findChild(chat, "mainMessageList");
            verify(list);
            tryCompare(list, "count", 3);
            tryVerify(() => messageWithBody("A reply")?.ParsedBody.length > 0);

            const previousThreadedView = MessagesAdapter.threadedView;
            const thread = MessagesAdapter.threadMessageListModel;
            try {
                MessagesAdapter.threadedView = true;
                thread.threadId = rootId;
                tryVerify(() => {
                    const panel = findChild(chat, "threadPanel");
                    return panel !== null && panel.visible;
                });
                tryCompare(thread, "count", 2);
                verify(thread.getDisplayIndex(rootId) >= 0);
                verify(thread.getDisplayIndex(messageWithBody("A reply").Id) >= 0);
            } finally {
                thread.threadId = "";
                MessagesAdapter.threadedView = previousThreadedView;
            }
            verify(backend.leaveCircle(), backend.error);
        }

        function test_circleFeedUsesSharedFeedView() {
            verify(backend.createCircle({allow: ["read-channel", "text", "text-reply"], deny: []}));
            const general = backend.channelId;
            const feed = backend.createChannel({
                defaults: {allow: ["read-channel", "text-reply"], deny: ["text"]},
                roles: {}
            }, "Announcements");
            try {
                verify(feed, backend.error);
                tryCompare(CurrentConversation, "id", feed);
                verify(CurrentConversation.isCircleChannel);
                verify(CurrentConversation.canSendText);
                tryCompare(CurrentConversation, "isFeedMode", true);

                const chat = createTemporaryObject(sharedChatComponent, wrapper);
                verify(chat);
                const list = findChild(chat, "feedMessageList");
                verify(list);
                const composer = findChild(chat, "chatViewFooter").messageBar;
                composer.text = "A circle feed post";
                composer.sendMessageButtonClicked();
                tryCompare(list, "count", 1);
                const post = messageWithBody("A circle feed post");
                verify(post);
                MessagesAdapter.replyToId = post.Id;
                composer.text = "A comment in the circle";
                composer.sendMessageButtonClicked();
                tryVerify(() => messageWithBody("A comment in the circle")?.ReplyTo === post.Id);
                compare(list.count, 1);

                verify(backend.archiveChannel(feed));
                tryCompare(CurrentConversation, "canSendText", false);
                verify(CurrentConversation.isFeedMode);
                backend.selectChannel(general);
                tryCompare(CurrentConversation, "id", general);
                tryCompare(CurrentConversation, "isFeedMode", false);
                verify(findChild(chat, "mainMessageList"));

                verify(backend.updateDefaults({allow: ["read-channel", "text-reply"], deny: []}));
                tryCompare(CurrentConversation, "isFeedMode", true);
            } finally {
                verify(backend.leaveCircle(), backend.error);
            }
        }

        function test_circleAndChannelDetails() {
            wrapper.viewCoordinator.isTestContext = false;
            wrapper.viewCoordinator.present("WelcomePage");
            const sidebar = wrapper.viewCoordinator.getView("SidePanel");
            const model = sidebar.circleModel;
            verify(model.createCircle({allow: ["read-channel", "text"], deny: []}, "Studio"));
            tryCompare(model, "loading", false);
            const general = model.channelId;
            const ideas = model.createChannel({}, "ideas");
            verify(ideas, model.error);
            tryCompare(model, "loading", false);
            model.selectChannel(general);
            sidebar.openCircleWorkspace(model.circleId);
            const conversation = wrapper.viewCoordinator.getView("ConversationView");
            try {
                const detailsButton = findChild(conversation, "detailsButton");
                verify(detailsButton && detailsButton.visible);
                verify(waitForRendering(detailsButton));
                mouseClick(detailsButton);
                tryCompare(detailsButton, "checked", true);
                tryVerify(() => findChild(conversation, "circleDetailsPanel") !== null);
                let panel = findChild(conversation, "circleDetailsPanel");
                compare(panel.channelDetails, true);
                compare(findChild(panel, "circleDetailsTitle").text, "#general");
                compare(findChild(panel, "circleDetailsDescription").text, JamiStrings.noDescription);
                verify(model.updateProfile({description: "Announcements"}, model.channelId));
                tryCompare(findChild(panel, "circleDetailsDescription"), "text", "Announcements");
                const permissionTab = findChild(panel, "circleDetailsTab_1");
                verify(waitForRendering(permissionTab));
                mouseClick(permissionTab);
                compare(findChild(panel, "circleDetailsTabs").currentIndex, 1);
                const manageChannels = findChild(panel, "circlePermission_manage-channels");
                verify(manageChannels.checked);
                compare(manageChannels.enabled, false);
                mouseClick(findChild(panel, "circleDetailsCloseButton"));
                tryVerify(() => findChild(conversation, "circleDetailsPanel") === null);

                mouseClick(findChild(sidebar, "circleDetailsButton"));
                tryVerify(() => findChild(conversation, "circleDetailsPanel") !== null);
                panel = findChild(conversation, "circleDetailsPanel");
                compare(panel.channelDetails, false);
                compare(findChild(panel, "circleDetailsTitle").text, "Studio");
                const members = findChild(panel, "circleDetailsMembers");
                tryCompare(members, "count", 1);
                verify(waitForRendering(panel));
                mouseClick(findChild(panel, "circleDetailsTab_1"));
                compare(findChild(panel, "circleDetailsTabs").currentIndex, 1);
                const ideasRow = findChild(panel, "circleDetailsChannel_" + ideas);
                verify(waitForRendering(ideasRow));
                mouseClick(ideasRow);
                tryCompare(model, "channelId", ideas);
                tryVerify(() => findChild(conversation, "circleDetailsPanel") !== null);
                panel = findChild(conversation, "circleDetailsPanel");
                compare(panel.channelDetails, true);
                compare(findChild(panel, "circleDetailsTitle").text, "#ideas");
                mouseClick(findChild(sidebar, "circleDetailsButton"));
                tryVerify(() => findChild(conversation, "circleDetailsPanel") !== null);
                panel = findChild(conversation, "circleDetailsPanel");
                compare(panel.channelDetails, false);
                const editCircleProfile = findChild(panel, "editCircleProfileButton");
                verify(waitForRendering(editCircleProfile));
                mouseClick(editCircleProfile);
                const dialog = findChild(panel, "circleDialog");
                tryCompare(dialog, "opened", true);
                compare(dialog.mode, "rename");
                dialog.close();
                tryCompare(dialog, "visible", false);
                wrapper.width = 400;
                tryCompare(conversation, "isSinglePane", true);
                panel = findChild(conversation, "circleDetailsPanel");
                verify(panel && panel.visible);
                tryVerify(() => panel.width > 0 && panel.width <= wrapper.width);
                const title = findChild(panel, "circleDetailsTitle");
                verify(title.mapToItem(wrapper, title.width, 0).x <= wrapper.width);
                verify(waitForRendering(panel));
                mouseClick(findChild(panel, "circleDetailsCloseButton"));
                tryVerify(() => findChild(conversation, "circleDetailsPanel") === null);
                wrapper.width = 1100;
                tryCompare(conversation, "isSinglePane", false);
                verify(waitForRendering(detailsButton));
                mouseClick(detailsButton);
                tryVerify(() => findChild(conversation, "circleDetailsPanel") !== null);
                sidebar.showConversations();
                tryVerify(() => findChild(conversation, "circleDetailsPanel") === null);
            } finally {
                wrapper.width = 1100;
                const studio = model.circles.find(circle => circle.name === "Studio");
                if (studio)
                    model.selectCircle(studio.id);
                verify(model.leaveCircle(), model.error);
                sidebar.showConversations();
            }
        }
    }
}
