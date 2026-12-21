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

import "../../../src/app/"
import "../../../src/app/commoncomponents" as CommonComponents
import "../../../src/app/wizardview/components" as WizardComponents
import net.jami.Constants 1.1

TestWrapper {
    id: wrapper

    WizardComponents.WelcomePage {
        id: uut

        width: 900
        height: 700
    }

    Component {
        id: identityCreationPage

        WizardComponents.CreateAccountPage {
            visible: false
        }
    }

    TestCase {
        name: "WizardWelcomePageImmersiveLayout"
        when: windowShown

        function test_fullBleedPaintingAtNarrowAndWideWidths() {
            const painting = findChild(uut, "welcomePainting");
            const scrim = findChild(uut, "welcomeImageScrim");
            const contentArea = findChild(uut, "welcomeContentArea");
            const backButton = findChild(uut, "welcomePageBackButton");
            verify(painting);
            verify(scrim);
            verify(contentArea);
            verify(backButton);

            const originalWidth = uut.width;
            const widths = [600, 900, 1600];
            for (const testWidth of widths) {
                uut.width = testWidth;
                wait(0);
                compare(painting.width, testWidth);
                compare(scrim.width, testWidth);
                compare(contentArea.width, testWidth);
                verify(scrim.z > painting.z);
                verify(contentArea.z > scrim.z);
                verify(backButton.z > contentArea.z);
            }
            compare(painting.verticalAlignment, Image.AlignVCenter);
            uut.width = originalWidth;
        }

        function test_backgroundImageAndScrimTrackTheme() {
            const painting = findChild(uut, "welcomePainting");
            const scrim = findChild(uut, "welcomeImageScrim");
            const creationPage = createTemporaryObject(identityCreationPage, wrapper, {width: 900, height: 700});
            verify(creationPage);
            const creationBackground = findChild(creationPage, "identityCreationBackground");
            verify(painting);
            verify(scrim);
            verify(creationBackground);

            compare(painting.opacity, 0.5);

            const originalTheme = JamiTheme.darkTheme;
            try {
                JamiTheme.setTheme(false);
                compare(painting.source.toString(), JamiResources.welcome_bg_light_jpg);
                compare(creationBackground.source.toString(), JamiResources.welcome_bg_light_jpg);
                tryCompare(painting, "status", Image.Ready);
                const lightScrimColor = scrim.gradient.stops[1].color.toString();

                JamiTheme.setTheme(true);
                compare(painting.source.toString(), JamiResources.welcome_bg_dark_jpg);
                compare(creationBackground.source.toString(), JamiResources.welcome_bg_dark_jpg);
                verify(scrim.gradient.stops[1].color.toString() !== lightScrimColor);
            } finally {
                JamiTheme.setTheme(originalTheme);
            }
        }

        function test_welcomeLogoHas64pxTopMargin() {
            const logo = findChild(uut, "welcomeLogo");
            verify(logo);
            compare(Math.round(logo.mapToItem(uut, 0, 0).y), 64);
            compare(Math.round(logo.mapToItem(uut, logo.width / 2, 0).x), Math.round(uut.width / 2));
        }

        function test_backButtonUsesWelcomeInkForPhotoContrast() {
            const backButton = findChild(uut, "welcomePageBackButton");
            verify(backButton);

            const originalTheme = JamiTheme.darkTheme;
            try {
                JamiTheme.setTheme(false);
                wait(0);
                tryCompare(backButton, "iconColor", JamiTheme.welcomeInk);

                JamiTheme.setTheme(true);
                wait(0);
                tryCompare(backButton, "iconColor", JamiTheme.welcomeInk);
            } finally {
                JamiTheme.setTheme(originalTheme);
            }
        }

        function test_primaryActionIsCenteredAndCompact() {
            const primaryAction = findChild(uut, "newAccountButton");
            const actionsArea = findChild(uut, "welcomeActionsArea");
            verify(primaryAction);
            verify(actionsArea);

            const originalWidth = uut.width;
            const widths = [
                {page: 380, button: 348},
                {page: 600, button: 360},
                {page: 900, button: 360},
                {page: 1600, button: 360}
            ];
            for (const testCase of widths) {
                uut.width = testCase.page;
                wait(0);
                compare(Math.round(uut.width), testCase.page);
                compare(Math.round(actionsArea.width), Math.min(480, testCase.page - 32));
                compare(Math.round(primaryAction.mapToItem(uut, 0, primaryAction.height / 2).y),
                        Math.round(uut.height / 2));
                compare(Math.round(primaryAction.width), testCase.button);
            }
            uut.width = originalWidth;
        }

        function test_existingAccountActionIsAProminentSecondaryButton() {
            const primaryAction = findChild(uut, "newAccountButton");
            const existingAccountAction = findChild(uut, "alreadyHaveAccountButton");
            verify(primaryAction);
            verify(existingAccountAction);
            verify(existingAccountAction.secondary);
            verify(!primaryAction.secondary);
            compare(existingAccountAction.width, primaryAction.width);
            compare(existingAccountAction.height, primaryAction.height);
        }

        function test_utilitiesStayInBottomCorners() {
            const aboutButton = findChild(uut, "aboutJamiButton");
            const languageControl = findChild(uut, "welcomeLanguageControl");
            verify(aboutButton);
            verify(languageControl);

            const margin = JamiTheme.preferredMarginSize;
            const languageCenter = languageControl.mapToItem(uut, 0, languageControl.height / 2);
            const aboutCenter = aboutButton.mapToItem(uut, aboutButton.width, aboutButton.height / 2);
            fuzzyCompare(languageCenter.x, margin, 1);
            fuzzyCompare(aboutCenter.x, uut.width - margin, 1);
            fuzzyCompare(languageCenter.y, aboutCenter.y, 1);
            fuzzyCompare(Math.max(languageCenter.y + languageControl.height / 2,
                                  aboutCenter.y + aboutButton.height / 2), uut.height - margin, 1);
        }

        function test_aboutDialogIsCenteredInTheWindow() {
            const aboutButton = findChild(uut, "aboutJamiButton");
            aboutButton.clicked();
            tryVerify(() => !!wrapper.viewManager.getView("AboutPopUp"));
            const dialog = wrapper.viewManager.getView("AboutPopUp");
            try {
                tryCompare(dialog, "opened", true);
                const content = wrapper.appWindow.contentItem;
                const center = dialog.parent.mapToItem(content, dialog.x + dialog.width / 2,
                                                       dialog.y + dialog.height / 2);
                fuzzyCompare(center.x, content.width / 2, 1);
                fuzzyCompare(center.y, content.height / 2, 1);
            } finally {
                dialog.close();
            }
        }

        function test_actionsDoNotOverlapUtilitiesAtMinimumHeight() {
            const actionsArea = findChild(uut, "welcomeActionsArea");
            const aboutButton = findChild(uut, "aboutJamiButton");
            const languageControl = findChild(uut, "welcomeLanguageControl");
            verify(actionsArea);
            verify(aboutButton);
            verify(languageControl);

            const originalHeight = uut.height;
            const heights = [600, 700];
            for (const viewportHeight of heights) {
                uut.height = Math.max(viewportHeight, uut.preferredHeight);
                wait(0);
                const actionBottom = actionsArea.mapToItem(uut, 0, actionsArea.height).y;
                const utilitiesTop = Math.min(aboutButton.mapToItem(uut, 0, 0).y,
                                             languageControl.mapToItem(uut, 0, 0).y);
                verify(actionBottom <= utilitiesTop - JamiTheme.preferredMarginSize);
            }
            uut.height = originalHeight;
        }

        function test_actionsHaveMoreVerticalBreathingRoom() {
            const primaryAction = findChild(uut, "newAccountButton");
            const existingAccountAction = findChild(uut, "alreadyHaveAccountButton");
            const advancedAction = findChild(uut, "showAdvancedButton");
            const claims = findChild(uut, "welcomeClaims");
            verify(primaryAction);
            verify(existingAccountAction);
            verify(advancedAction);
            verify(claims);

            compare(Math.round(claims.mapToItem(uut, 0, 0).y
                               - advancedAction.mapToItem(uut, 0, advancedAction.height).y),
                    60);
            const firstGap = existingAccountAction.mapToItem(uut, 0, 0).y
                             - primaryAction.mapToItem(uut, 0, primaryAction.height).y;
            const secondGap = advancedAction.mapToItem(uut, 0, 0).y
                              - existingAccountAction.mapToItem(uut, 0, existingAccountAction.height).y;
            verify(firstGap > 2);
            compare(firstGap, secondGap);
        }

        function test_defaultViewportDoesNotRequireScrolling() {
            verify(uut.preferredHeight <= 700);
        }

        Component {
            id: defaultPrimaryButtonComponent

            WizardComponents.WelcomeButton {
                visible: false
            }
        }

        Component {
            id: defaultSecondaryButtonComponent

            CommonComponents.NewMaterialButton {
                visible: false
                textButton: true
            }
        }

        function test_welcomeActionsUseLargerTextAndSharedButtonsKeepDefaults() {
            const primaryAction = findChild(uut, "newAccountButton");
            const existingAccountAction = findChild(uut, "alreadyHaveAccountButton");
            const advancedAction = findChild(uut, "showAdvancedButton");
            verify(primaryAction);
            verify(existingAccountAction);
            verify(advancedAction);
            compare(primaryAction.contentItem.font.pixelSize, 19);
            compare(existingAccountAction.contentItem.font.pixelSize, 17);
            compare(advancedAction.contentItem.font.pixelSize, 17);

            const defaultPrimaryButton = createTemporaryObject(defaultPrimaryButtonComponent, uut);
            const defaultSecondaryButton = createTemporaryObject(defaultSecondaryButtonComponent, uut);
            verify(defaultPrimaryButton);
            verify(defaultSecondaryButton);
            compare(defaultPrimaryButton.contentItem.font.pixelSize, 17);
            compare(defaultSecondaryButton.contentItem.font.pixelSize, JamiTheme.buttontextFontPixelSize);
        }
    }
}
