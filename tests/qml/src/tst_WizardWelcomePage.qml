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
import "../../../src/app/wizardview/components" as WizardComponents
import net.jami.Constants 1.1

TestWrapper {
    WizardComponents.WelcomePage {
        id: uut

        width: 900
        height: 700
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

        function test_sunsetImageIsBundledAndScrimTracksTheme() {
            const painting = findChild(uut, "welcomePainting");
            const scrim = findChild(uut, "welcomeImageScrim");
            verify(painting);
            verify(scrim);

            compare(painting.source.toString(), JamiResources.welcome_sunset_jpg);
            tryCompare(painting, "status", Image.Ready);
            compare(painting.opacity, 0.5);

            const originalTheme = JamiTheme.darkTheme;
            try {
                JamiTheme.setTheme(false);
                wait(0);
                const lightSource = painting.source.toString();
                const lightScrimColor = scrim.gradient.stops[1].color.toString();

                JamiTheme.setTheme(true);
                wait(0);
                compare(painting.source.toString(), lightSource);
                verify(scrim.gradient.stops[1].color.toString() !== lightScrimColor);
            } finally {
                JamiTheme.setTheme(originalTheme);
            }
        }

        function test_welcomeLogoHas32pxTopMargin() {
            const logo = findChild(uut, "welcomeLogo");
            verify(logo);
            compare(Math.round(logo.mapToItem(uut, 0, 0).y), 32);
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

        Component {
            id: defaultPrimaryButtonComponent

            WizardComponents.WelcomeButton {
                visible: false
                primary: true
            }
        }

        Component {
            id: defaultSecondaryButtonComponent

            WizardComponents.WelcomeButton {
                visible: false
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
            compare(defaultSecondaryButton.contentItem.font.pixelSize, 15);
        }
    }
}
