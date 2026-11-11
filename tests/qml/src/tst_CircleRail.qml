import QtQuick
import QtTest
import "../../../src/app/mainview/components"

TestWrapper {
    CircleRail {
        id: rail
        width: 72
        height: 480
        circles: [
            {
                id: "studio",
                name: "Design studio"
            },
            {
                id: "friends",
                name: "Friends"
            }
        ]
    }

    SignalSpy {
        id: circleSpy
        target: rail
        signalName: "circleActivated"
    }

    SignalSpy {
        id: homeSpy
        target: rail
        signalName: "homeActivated"
    }

    SignalSpy {
        id: createSpy
        target: rail
        signalName: "createRequested"
    }

    SignalSpy {
        id: settingsSpy
        target: rail
        signalName: "settingsRequested"
    }

    TestCase {
        name: "CircleRail"
        when: windowShown

        function init() {
            circleSpy.clear();
            homeSpy.clear();
            createSpy.clear();
            settingsSpy.clear();
            rail.height = 480;
            rail.currentCircleId = "";
            rail.requestCount = 0;
            rail.circles = [
                        {
                            id: "studio",
                            name: "Design studio"
                        },
                        {
                            id: "friends",
                            name: "Friends"
                        }
                    ];
        }

        function test_navigation() {
            const circle = findChild(rail, "circleButton_studio");
            verify(circle);
            mouseClick(circle);
            compare(circleSpy.count, 1);
            compare(circleSpy.signalArguments[0][0], "studio");
            compare(circle.toolTipText, "Design studio");
            mouseClick(findChild(rail, "circleHomeButton"));
            compare(homeSpy.count, 1);
            mouseClick(findChild(rail, "createCircleButton"));
            compare(createSpy.count, 1);
            mouseClick(findChild(rail, "railSettingsButton"));
            compare(settingsSpy.count, 1);
        }

        function test_homeTopMargin() {
            const home = findChild(rail, "circleHomeButton");
            verify(home);
            tryCompare(home.parent, "y", Qt.platform.os === "osx" ? 24 : 12);
            compare(home.mapToItem(rail, 0, 0).y, Qt.platform.os === "osx" ? 24 : 12);
        }

        function test_sharedAvatarKeepsButtonGeometry() {
            rail.circles = [{
                    id: "studio",
                    name: "Design studio",
                    avatar: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
                }];
            const avatar = findChild(rail, "circleAvatar_studio");
            verify(avatar);
            tryCompare(avatar, "status", Image.Ready);
            const button = findChild(rail, "circleButton_studio");
            compare(button.width, 48);
            compare(button.height, 48);
            const snapshot = grabImage(rail);
            compare(snapshot.width, rail.width);
        }

        function test_compactHeight() {
            rail.height = 220;
            const home = findChild(rail, "circleHomeButton");
            const create = findChild(rail, "createCircleButton");
            verify(home.y >= 0);
            verify(create.mapToItem(rail, 0, create.height).y <= rail.height);
            verify(waitForRendering(rail));
            rail.height = 480;
        }

        function test_createFollowsCircleList() {
            const list = findChild(rail, "circleRailList");
            const create = findChild(rail, "createCircleButton");
            verify(waitForRendering(rail));
            const createTop = create.mapToItem(rail, 0, 0).y;
            const listBottom = list.mapToItem(rail, 0, list.contentHeight).y;
            verify(createTop >= listBottom);
            verify(createTop <= listBottom + 16);
        }

        function test_selectionAndKeyboard() {
            const circle = findChild(rail, "circleButton_studio");
            verify(circle);
            const originalWidth = circle.width;
            rail.currentCircleId = "studio";
            tryCompare(circle, "checked", true);
            compare(circle.width, originalWidth);
            circle.forceActiveFocus();
            keyClick(Qt.Key_Space);
            compare(circleSpy.count, 1);
            compare(circleSpy.signalArguments[0][0], "studio");
        }

        function test_createPrecedesInvitations() {
            rail.requestCount = 3;
            verify(waitForRendering(rail));
            const create = findChild(rail, "createCircleButton");
            const requests = findChild(rail, "circleRequestsButton");
            verify(create.mapToItem(rail, 0, create.height).y <= requests.mapToItem(rail, 0, 0).y);
        }

        function test_overflow() {
            rail.height = 220;
            rail.circles = Array.from({
                                          length: 30
                                      }, (_, index) => ({
                                          id: "circle-" + index,
                                          name: "Circle " + index
                                      }));
            const list = findChild(rail, "circleRailList");
            tryCompare(list, "count", 30);
            verify(waitForRendering(rail));
            list.positionViewAtEnd();
            tryVerify(() => findChild(rail, "circleButton_circle-29") !== null);
            const create = findChild(rail, "createCircleButton");
            verify(create.mapToItem(rail, 0, create.height).y <= rail.height);
            verify(create.mapToItem(rail, 0, 0).y >= list.y + list.height);
        }
    }
}
