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

import "../../../src/app/wizardview"
import "../../../src/app/commoncomponents"

TestWrapper {
    WizardView {
        id: uut

        width: 400
        height: 600
        property string accountAtWizardClose

        Connections {
            target: WizardViewStepModel

            function onCloseWizardView() {
                uut.accountAtWizardClose = CurrentAccount.id;
            }
        }

        function clearSignalSpy() {
            spyAccountIsReady.clear()
            spyAccountIsRemoved.clear()
            spyAccountConfigFinalized.clear()
            spyReportFailure.clear()
            spyCloseWizardView.clear()

            spyBackButtonVisible.target = undefined
        }

        SignalSpy {
            id: spyAccountIsReady

            target: WizardViewStepModel
            signalName: "accountIsReady"
        }

        SignalSpy {
            id: spyAccountIsRemoved

            target: AccountAdapter
            signalName: "accountRemoved"
        }

        SignalSpy {
            id: spyAdapterAccountAdded

            target: AccountAdapter
            signalName: "accountAdded"
        }

        SignalSpy {
            id: spyAccountStatusChanged

            target: AccountAdapter
            signalName: "accountStatusChanged"
        }

        SignalSpy {
            id: spyAccountConfigFinalized

            target: AccountAdapter
            signalName: "accountConfigFinalized"
        }

        SignalSpy {
            id: spyReportFailure

            target: AccountAdapter
            signalName: "reportFailure"
        }

        SignalSpy {
            id: spyCloseWizardView

            target: WizardViewStepModel
            signalName: "closeWizardView"
        }

        SignalSpy {
            id: spyBackButtonVisible

            signalName: "visibleChanged"
        }

        TestCase {
            name: "WelcomePage to different account creation page and return back"
            when: windowShown

            function test_getStartedShowsUnifiedIdentityForm() {
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                try {
                    tryCompare(form, "visible", true);
                    for (const name of ["identityAvatarEditor", "displayNameEdit", "usernameEdit"]) {
                        const field = findChild(form, name);
                        verify(field && field.visible, name + " is visible");
                    }
                    compare(findChild(form, "displayNameEdit").placeholderText, "Display name");
                    verify(findChild(form, "joinJamiButton").enabled);
                } finally {
                    WizardViewStepModel.previousStep();
                }
            }

            function test_identityCreationKeepsDisplayNameAndClosesWizard() {
                uut.clearSignalSpy();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                const displayName = "Test identity";
                findChild(welcome, "newAccountButton").clicked();
                findChild(form, "anonymousIdentitySwitch").checked = true;
                findChild(form, "displayNameEdit").modifiedTextFieldContent = displayName;
                findChild(form, "joinJamiButton").clicked();
                try {
                    if (spyAccountIsReady.count === 0)
                        spyAccountIsReady.wait();
                    compare(spyAccountIsReady.count, 1);
                    compare(uut.accountAtWizardClose, spyAccountIsReady.signalArguments[0][0]);
                    tryCompare(CurrentAccount, "alias", displayName);
                    verify(!CurrentAccount.hasArchivePassword);
                    compare(spyCloseWizardView.count, 1);
                } finally {
                    if (spyAccountIsReady.count > 0) {
                        AccountAdapter.deleteCurrentAccount();
                        if (spyAccountIsRemoved.count === 0)
                            spyAccountIsRemoved.wait();
                    }
                    if (spyCloseWizardView.count === 0)
                        WizardViewStepModel.previousStep();
                }
            }

            function test_identityEncryptionIsOptInAndRequiresMatchingPasswords() {
                uut.clearSignalSpy();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                const encryption = findChild(form, "encryptIdentitySwitch");
                const password = findChild(form, "identityPasswordEdit");
                const confirmation = findChild(form, "identityPasswordConfirmation");
                const join = findChild(form, "joinJamiButton");
                try {
                    verify(encryption && password && confirmation);
                    verify(!encryption.checked && !password.visible && !confirmation.visible);
                    tryVerify(() => encryption.mapToItem(form, 0, 0).y >= join.mapToItem(form, 0, join.height).y, 1000,
                              "The encryption switch is below the create button");
                    join.forceActiveFocus();
                    keyClick(Qt.Key_Down);
                    verify(encryption.toggleSwitch.activeFocus);
                    keyClick(Qt.Key_Space);
                    verify(password.visible && confirmation.visible && !join.enabled);
                    tryVerify(() => password.mapToItem(form, 0, 0).y >= encryption.mapToItem(form, 0, encryption.height).y, 1000,
                              "The password fields open below the switch");
                    password.modifiedTextFieldContent = "Test identity password";
                    confirmation.modifiedTextFieldContent = "Does not match";
                    verify(!join.enabled);
                    encryption.checked = false;
                    verify(join.enabled && !password.visible && !confirmation.visible);
                    verify(!password.modifiedTextFieldContent.length && !confirmation.modifiedTextFieldContent.length);
                    encryption.checked = true;
                    password.modifiedTextFieldContent = "Test identity password";
                    confirmation.modifiedTextFieldContent = password.modifiedTextFieldContent;
                    verify(join.enabled);
                    findChild(form, "anonymousIdentitySwitch").checked = true;
                    join.clicked();
                    if (spyAccountIsReady.count === 0)
                        spyAccountIsReady.wait();
                    tryCompare(CurrentAccount, "hasArchivePassword", true);
                } finally {
                    if (spyAccountIsReady.count > 0) {
                        AccountAdapter.deleteCurrentAccount();
                        if (spyAccountIsRemoved.count === 0)
                            spyAccountIsRemoved.wait();
                    }
                    if (spyCloseWizardView.count === 0)
                        WizardViewStepModel.previousStep();
                }
            }

            function test_identityRequiresUsernameUnlessAnonymous() {
                uut.clearSignalSpy();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                const username = findChild(form, "usernameEdit");
                const anonymous = findChild(form, "anonymousIdentitySwitch");
                const join = findChild(form, "joinJamiButton");
                try {
                    tryCompare(form, "visible", true);
                    verify(!anonymous.checked && username.visible);
                    const subtitle = findChild(form, "identitySubtitle");
                    compare(subtitle.text, JamiStrings.identityCreationSubtitle);
                    tryVerify(() => username.mapToItem(form, 0, 0).y
                              < findChild(form, "displayNameEdit").mapToItem(form, 0, 0).y, 1000,
                              "The username is above the display name");

                    findChild(form, "displayNameEdit").forceActiveFocus();
                    join.clicked();
                    verify(username.missingNameError);
                    verify(username.textFieldActiveFocus);
                    compare(spyAccountIsReady.count, 0);
                    compare(spyCloseWizardView.count, 0);

                    username.modifiedTextFieldContent = "a";
                    verify(!username.missingNameError);

                    anonymous.checked = true;
                    verify(!username.visible);
                    compare(username.modifiedTextFieldContent, "");
                    compare(subtitle.text, JamiStrings.anonymousIdentityCreationSubtitle);
                    anonymous.checked = false;
                    compare(subtitle.text, JamiStrings.identityCreationSubtitle);
                } finally {
                    WizardViewStepModel.previousStep();
                }
            }

            function test_editingAvailableUsernameInvalidatesItBeforeLookup() {
                uut.clearSignalSpy();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                const username = findChild(form, "usernameEdit");
                const join = findChild(form, "joinJamiButton");
                try {
                    tryCompare(form, "visible", true);
                    for (const edited of ["", "available-name-edited"]) {
                        username.modifiedTextFieldContent = "available-name";
                        // Simulate a completed lookup for the previous text.
                        username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.FREE;
                        username.modifiedTextFieldContent = edited;
                        verify(username.nameRegistrationState !== UsernameTextEdit.NameRegistrationState.FREE,
                               "stale lookup result after editing to '" + edited + "'");
                        join.clicked();
                        verify(username.textFieldActiveFocus);
                        compare(form.creatingIdentity, false);
                        compare(spyAccountIsReady.count, 0);
                    }
                } finally {
                    if (spyAccountIsReady.count > 0) {
                        AccountAdapter.deleteCurrentAccount();
                        if (spyAccountIsRemoved.count === 0)
                            spyAccountIsRemoved.wait();
                    }
                    if (spyCloseWizardView.count === 0)
                        WizardViewStepModel.previousStep();
                }
            }

            function test_usernameFailureKeepsCreatedIdentityAndOffersContinue() {
                uut.clearSignalSpy();
                spyAdapterAccountAdded.clear();
                const accountCount = UtilsAdapter.getAccountListSize();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                const join = findChild(form, "joinJamiButton");
                AccountAdapter.createJamiAccount({alias: "Test identity without username"});
                try {
                    if (spyAdapterAccountAdded.count === 0)
                        spyAdapterAccountAdded.wait();
                    const createdId = spyAdapterAccountAdded.signalArguments[0][0];
                    compare(CurrentAccount.id, createdId);
                    findChild(welcome, "newAccountButton").clicked();
                    form.creatingIdentity = true;
                    // Deliver the failure outcome without contacting the name service.
                    AccountAdapter.accountAdded(createdId, 0, true, true);
                    tryCompare(join, "text", JamiStrings.continueWithoutUsername);
                    verify(join.enabled);
                    compare(spyCloseWizardView.count, 0);
                    join.clicked();
                    compare(spyCloseWizardView.count, 1);
                    compare(uut.accountAtWizardClose, createdId);
                    compare(UtilsAdapter.getAccountListSize(), accountCount + 1);
                } finally {
                    if (UtilsAdapter.getAccountListSize() > accountCount && CurrentAccount.id.length > 0) {
                        AccountAdapter.deleteCurrentAccount();
                        if (spyAccountIsRemoved.count === 0)
                            spyAccountIsRemoved.wait();
                    }
                    if (spyCloseWizardView.count === 0)
                        WizardViewStepModel.previousStep();
                }
            }

            function test_welcomePageStepInStepOut() {
                var controlPanelStackView = findChild(uut, "controlPanelStackView")

                var welcomePage = findChild(uut, "welcomePage")
                var createAccountPage = findChild(uut, "createAccountPage")
                var importFromDevicePage = findChild(uut, "importFromDevicePage")
                var importFromBackupPage = findChild(uut, "importFromBackupPage")
                var connectToAccountManagerPage = findChild(uut, "connectToAccountManagerPage")
                var createSIPAccountPage = findChild(uut, "createSIPAccountPage")

                // Go to createAccount page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.CreateJamiAccount)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        createAccountPage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)

                // Go to CreateRendezVous page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.CreateRendezVous)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        createAccountPage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)

                // Go to CreateRendezVous page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.ImportFromDevice)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        importFromDevicePage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)

                // Go to ImportFromBackup page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.ImportFromBackup)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        importFromBackupPage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)

                // Go to ConnectToAccountManager page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.ConnectToAccountManager)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        connectToAccountManagerPage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)

                // Go to CreateSipAccount page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.CreateSipAccount)
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        createSIPAccountPage)
                WizardViewStepModel.previousStep()
                compare(controlPanelStackView.children[controlPanelStackView.currentIndex],
                        welcomePage)
            }
        }

        TestCase {
            name: "Create Sip account ui flow"
            when: windowShown

            // Tracks whether this run created a SIP account that still needs
            // tearing down. Set once account creation is confirmed, cleared
            // once it's deleted. Used by cleanup() below so a failed compare()
            // (which aborts the test function early) can't leave behind an
            // orphaned account that later blocks daemon/process shutdown.
            property bool accountPendingCleanup: false

            function cleanup() {
                if (!accountPendingCleanup)
                    return;
                spyAccountIsRemoved.clear();
                AccountAdapter.deleteCurrentAccount();
                spyAccountIsRemoved.wait();
                accountPendingCleanup = false;
            }

            function test_createSipAccountUiFlow() {
                uut.clearSignalSpy()

                var controlPanelStackView = findChild(uut, "controlPanelStackView")

                var welcomePage = findChild(uut, "welcomePage")
                var createSIPAccountPage = findChild(uut, "createSIPAccountPage")

                var sipUsernameEdit = findChild(createSIPAccountPage, "sipUsernameEdit")
                var sipPasswordEdit = findChild(createSIPAccountPage, "sipPasswordEdit")
                var sipServernameEdit = findChild(createSIPAccountPage, "sipServernameEdit")
                var createAccountButton = findChild(createSIPAccountPage, "createSIPAccountButton")

                // Go to createSipAccount page
                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.CreateSipAccount)

                // Set up paras
                var userName = "testUserName"
                var serverName = "testServerName"
                var password = "testPassword"
                var proxy = "testProxy"

                sipUsernameEdit.modifiedTextFieldContent = userName
                sipPasswordEdit.modifiedTextFieldContent = password
                sipServernameEdit.modifiedTextFieldContent = serverName

                createAccountButton.clicked()

                // Wait until the account creation is finished
                spyAccountIsReady.wait()
                compare(spyAccountIsReady.count, 1)
                accountPendingCleanup = true;

                // Check if paras match with setup
                compare(CurrentAccount.username, userName)
                compare(CurrentAccount.hostname, serverName)
                compare(CurrentAccount.password, password)

                compare(spyCloseWizardView.count, 1)

                AccountAdapter.deleteCurrentAccount()

                // Wait until the account removal is finished
                spyAccountIsRemoved.wait()
                compare(spyAccountIsRemoved.count, 1)
                accountPendingCleanup = false;
            }
        }

        TestCase {
            name: "Import from backup failure keeps the wizard open"
            when: windowShown

            function test_importFromBackupFailure() {
                uut.clearSignalSpy()

                var importFromBackupPage = findChild(uut, "importFromBackupPage")
                var connectBtn = findChild(importFromBackupPage, "importFromBackupPageConnectBtn")
                var accountCount = UtilsAdapter.getAccountListSize()

                WizardViewStepModel.startAccountCreationFlow(
                            WizardViewStepModel.AccountCreationOption.ImportFromBackup)
                importFromBackupPage.filePath = "/nonexistent/backup.jac"
                connectBtn.clicked()

                verify(importFromBackupPage.spinnerTriggered)
                verify(!connectBtn.enabled)
                verify(!findChild(importFromBackupPage, "importFromBackupPageBackButton").visible)

                spyReportFailure.wait(10000)
                compare(spyCloseWizardView.count, 0)
                verify(importFromBackupPage.errorText.length > 0)
                verify(!importFromBackupPage.spinnerTriggered)

                // Let the daemon finish removing the failed account so its
                // removal can't be taken as a failure by the next test.
                tryVerify(function () {
                    return UtilsAdapter.getAccountListSize() === accountCount
                }, 10000)
                WizardViewStepModel.previousStep()
            }
        }
    }
}
