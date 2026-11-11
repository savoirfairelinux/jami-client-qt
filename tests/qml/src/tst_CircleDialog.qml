import QtQuick
import QtTest
import "../../../src/app/mainview/components"

TestWrapper {
    width: 640
    height: 480

    // Stands in for CircleModel: selecting a circle refreshes it, which emits changed().
    QtObject {
        id: fakeModel

        signal changed
        property string accountId: "account"
        property string circleId: ""
        property var circles: []
        property var requests: []
        property string pendingRequestId: ""
        property string error: ""
        property var members: []
        property var permissions: []
        property bool administrator: false
        property var defaults: ({})
        property var profile: ({})
        property var channels: []
        property var lastProfile: ({})
        property string lastChannel: ""
        property bool updateAllowed: true

        function updateProfile(fields, channel) {
            lastProfile = fields;
            lastChannel = channel || "";
            return updateAllowed;
        }

        function clearError() {
            error = "";
        }
        function displayName(id, channel) {
            return id;
        }
        function permissionOptions() {
            return [];
        }
        function acceptRequest(id) {
            pendingRequestId = id;
            changed();
        }
        function declineRequest(id) {}
        function selectCircle(id) {
            circleId = id;
            changed();
        }
        // The daemon reports the accepted circle as ready.
        function circleReady(id) {
            circles = [{
                    id: id,
                    name: id
                }];
            requests = [];
            pendingRequestId = "";
            circleId = id;
            changed();
        }
    }

    CircleDialog {
        id: dialog
        circleModel: fakeModel
        onCircleActivated: circleId => fakeModel.selectCircle(circleId)
    }

    SignalSpy {
        id: activatedSpy
        target: dialog
        signalName: "circleActivated"
    }

    TestCase {
        name: "CircleDialog"
        when: windowShown

        function test_profileSaveReportsPermissionFailure() {
            fakeModel.circleId = "studio";
            fakeModel.profile = {title: "Studio", description: "Design"};
            fakeModel.updateAllowed = false;
            dialog.prepare("rename", "");
            tryCompare(dialog, "opened", true);
            const description = findChild(dialog.contentItem, "circleDescriptionInput");
            compare(description.text, "Design");
            description.text = "Shared design";
            dialog.submit();
            compare(fakeModel.lastProfile.title, "studio");
            compare(fakeModel.lastProfile.description, "Shared design");
            compare(dialog.opened, true);
            fakeModel.updateAllowed = true;
            dialog.submit();
            tryCompare(dialog, "visible", false);
        }

        function test_acceptingInvitationActivatesCircleOnce() {
            fakeModel.requests = [{
                    id: "studio",
                    from: "inviter"
                }];
            dialog.prepare("requests", "");
            tryCompare(dialog, "opened", true);
            const join = findChild(dialog.contentItem, "joinCircleRequestButton");
            verify(join);
            mouseClick(join);
            compare(fakeModel.pendingRequestId, "studio");
            compare(activatedSpy.count, 0);

            fakeModel.circleReady("studio");
            compare(activatedSpy.count, 1);
            compare(activatedSpy.signalArguments[0][0], "studio");
            tryCompare(dialog, "visible", false);
            compare(fakeModel.circleId, "studio");
        }
    }
}
