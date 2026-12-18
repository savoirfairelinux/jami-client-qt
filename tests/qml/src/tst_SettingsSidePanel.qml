/*
 * Copyright (C) 2021-2026 Savoir-faire Linux Inc.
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

import "../../../src/app/settingsview"
import "../../../src/app/settingsview/components"
import "../../../src/app/mainview/components"
import "../../../src/app/commoncomponents"

TestWrapper {
    Item {
        id: viewNode
        readonly property bool isSinglePane: false
    }

    Component {
        id: managePage
        ManageAccountPage {}
    }

    Component {
        id: customizePage
        CustomizeProfilePage {}
    }

    QuickSwitcher {
        id: switcher
    }

    DeleteAccountDialog {
        id: deleteDialog
    }

    SettingsSidePanel {
        id: uut

        SignalSpy {
            id: spyUpdated

            target: uut
            signalName: "updated"
        }

        SignalSpy {
            id: spyChangeLang

            target: UtilsAdapter
            signalName: "changeLanguage"
        }

        TestCase {
            name: "WelcomePage to different account creation page and return back"
            when: windowShown

            function test_profileEditingIsPartOfManageIdentity() {
                const page = createTemporaryObject(managePage, uut, {isSIP: false, width: 800, height: 700});
                verify(page);
                const enableSection = findChild(page, "enableIdentitySection");
                const avatar = findChild(page, "profileAvatarEditor");
                const displayName = findChild(page, "profileDisplayNameEditor");
                const label = findChild(page, "profileDisplayNameLabel");
                const subtitle = findChild(page, "profileDisplayNameSubtitle");
                verify(enableSection && avatar && displayName && label && subtitle);
                tryVerify(() => enableSection.mapToItem(page, 0, enableSection.height).y
                                 <= avatar.mapToItem(page, 0, 0).y);
                verify(label.visible);
                compare(label.text, "Display name");
                verify(subtitle.visible);
                compare(subtitle.text, JamiStrings.customizeAccountDescription);
                verify(label.mapToItem(page, 0, label.height).y <= subtitle.mapToItem(page, 0, 0).y);
                verify(subtitle.mapToItem(page, 0, subtitle.height).y <= displayName.mapToItem(page, 0, 0).y);
                verify(!findChild(page, "profileSharingDescription").visible);

                page.isSIP = true;
                tryVerify(() => !findChild(page, "profileAvatarEditor"));

                const standalone = createTemporaryObject(customizePage, uut);
                verify(standalone);
                verify(findChild(standalone, "profileAvatarEditor"));
                verify(findChild(standalone, "profileDisplayNameEditor"));
                verify(findChild(standalone, "profileSharingDescription").visible);
            }

            function test_profileSearchOpensManageIdentity() {
                compare(CurrentAccount.type, Profile.Type.JAMI);
                const groups = uut.getHeaders();
                const profile = groups[0].children.find(item => item.id === 1);
                verify(!profile || profile.visible === false);

                switcher.openSwitcher([], groups);
                tryCompare(switcher, "opened", true);
                try {
                    const input = findChild(switcher, "quickSwitcherSearch");
                    for (const term of ["profile", "avatar", "display name"]) {
                        input.text = term;
                        compare(switcher.resultCount, 1);
                        compare(switcher.resultAt(0).settingIndex, 0);
                    }
                } finally {
                    switcher.close();
                }
            }

            function test_deleteDialogUsesTerminologyForSelectedType_data() {
                return [
                    {tag: "jami", sip: false, title: "Delete identity"},
                    {tag: "sip", sip: true, title: "Delete account"}
                ];
            }

            function test_deleteDialogUsesTerminologyForSelectedType(data) {
                deleteDialog.isSIP = data.sip;
                compare(deleteDialog.titleText, data.title);
            }

            function test_retranslate() {
                spyUpdated.clear()
                UtilsAdapter.setAppValue(Settings.Key.LANG, "en_EN")
                spyChangeLang.wait(1000)
                compare(spyChangeLang.count, 1)
                spyUpdated.wait(1000)
                compare(spyUpdated.count, 1)
                UtilsAdapter.setAppValue(Settings.Key.LANG, "fr")
                spyChangeLang.wait(1000)
                compare(spyChangeLang.count, 2)
                spyUpdated.wait(1000)
                compare(spyUpdated.count, 2)
            }
        }

    }
}
