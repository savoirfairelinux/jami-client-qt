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
            verify(snapshot.width >= rail.width);
            compare(snapshot.width / rail.width, snapshot.height / rail.height);
        }

        function test_avatarFollowsAnimatedCorners() {
            if (rail.GraphicsInfo.api === GraphicsInfo.Software)
                skip("Rounded image masks require a shader-capable renderer");
            rail.circles = [{
                    id: "studio",
                    name: "Design studio",
                    avatar: Qt.btoa('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><rect width="48" height="48" fill="lime"/></svg>')
                }];
            const avatar = findChild(rail, "circleAvatar_studio");
            verify(avatar);
            tryCompare(avatar, "status", Image.Ready);
            const button = findChild(rail, "circleButton_studio");
            const home = findChild(rail, "circleHomeButton");
            mouseMove(home);
            for (let iteration = 0; iteration < 12; ++iteration) {
                rail.currentCircleId = "";
                mouseMove(home);
                tryCompare(button.background, "radius", 24);
                if (iteration % 2 === 0)
                    rail.currentCircleId = "studio";
                else
                    mouseMove(button);
                for (let frame = 0; frame < 10; ++frame) {
                    const animatedSnapshot = grabImage(rail);
                    const animatedScale = animatedSnapshot.width / rail.width;
                    for (let pixelY = 2; pixelY < 48; pixelY += 2) {
                        for (let pixelX = 2; pixelX < 48; pixelX += 2) {
                            const point = button.mapToItem(rail, pixelX, pixelY);
                            verify(animatedSnapshot.pixel(Math.floor(point.x * animatedScale), Math.floor(point.y * animatedScale)).toString()
                                   !== rail.circleColor("studio"), "Fallback color exposed during avatar animation " + iteration);
                        }
                    }
                    wait(16);
                }
                tryCompare(button.background, "radius", 16);
                const snapshot = grabImage(rail);
                const scale = snapshot.width / rail.width;
                for (const corner of [[6, 6], [41, 6], [6, 41], [41, 41]]) {
                    const position = button.mapToItem(rail, corner[0], corner[1]);
                    compare(snapshot.pixel(Math.floor(position.x * scale), Math.floor(position.y * scale)),
                            "#00ff00", "Avatar corner after animation " + iteration);
                }
            }
            mouseMove(home);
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
