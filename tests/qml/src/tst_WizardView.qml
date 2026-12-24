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

            function test_createIdentityShowsRegistrationFirst() {
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                try {
                    tryCompare(form, "visible", true);
                    verify(findChild(form, "usernameEdit").visible);
                    verify(!findChild(form, "identityAvatarEditor").visible);
                    verify(!findChild(form, "displayNameEdit").visible);
                    verify(!findChild(form, "finishIdentityButton").visible);
                } finally {
                    WizardViewStepModel.previousStep();
                }
            }

            function test_anonymousIdentityIsCreatedBeforeSavingProfile_data() {
                return [
                    {tag: "blankName", name: ""},
                    {tag: "pendingName", name: "unused-name"}
                ];
            }

            function test_anonymousIdentityIsCreatedBeforeSavingProfile(data) {
                uut.clearSignalSpy();
                spyAdapterAccountAdded.clear();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                const displayName = "Test identity";
                findChild(welcome, "newAccountButton").clicked();
                const username = findChild(form, "usernameEdit");
                const finish = findChild(form, "finishIdentityButton");
                const avatar = findChild(form, "identityAvatarEditor");
                const displayNameEdit = findChild(form, "displayNameEdit");
                const accountCount = UtilsAdapter.getAccountListSize();
                try {
                    username.modifiedTextFieldContent = data.name;
                    const anonymous = findChild(form, "stayAnonymousButton");
                    verify(anonymous.enabled);
                    anonymous.clicked();
                    tryCompare(finish, "visible", true, 10000);
                    const createdId = CurrentAccount.id;
                    compare(UtilsAdapter.getAccountListSize(), accountCount + 1);
                    compare(CurrentAccount.registeredName, "");
                    compare(spyAccountIsReady.count, 0);
                    compare(spyCloseWizardView.count, 0);
                    verify(!username.visible && avatar.visible && displayNameEdit.visible);
                    verify(displayNameEdit.textFieldActiveFocus);
                    keyClick(Qt.Key_Up);
                    verify(avatar.editButton.activeFocus);
                    keyClick(Qt.Key_Down);
                    verify(displayNameEdit.textFieldActiveFocus);
                    keyClick(Qt.Key_Down);
                    verify(finish.activeFocus);
                    keyClick(Qt.Key_Up);
                    verify(displayNameEdit.textFieldActiveFocus);
                    compare(displayNameEdit.placeholderText, "Display name");
                    displayNameEdit.modifiedTextFieldContent = displayName;
                    UtilsAdapter.setTempCreationImageFromFile(":/src/resources/gif_test.gif", avatar.imageId);
                    verify(!CurrentAccount.hasAvatarSet);
                    finish.clicked();
                    compare(spyAccountIsReady.count, 1);
                    compare(uut.accountAtWizardClose, createdId);
                    compare(spyAccountIsReady.signalArguments[0][0], createdId);
                    compare(UtilsAdapter.getAccountListSize(), accountCount + 1);
                    tryCompare(CurrentAccount, "alias", displayName);
                    tryCompare(CurrentAccount, "hasAvatarSet", true);
                    verify(!CurrentAccount.hasArchivePassword);
                    compare(spyCloseWizardView.count, 1);
                } finally {
                    if (finish && finish.visible)
                        finish.clicked();
                    if (spyAdapterAccountAdded.count > 0) {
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
                spyAdapterAccountAdded.clear();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                const username = findChild(form, "usernameEdit");
                const encryption = findChild(form, "encryptIdentitySwitch");
                const password = findChild(form, "identityPasswordEdit");
                const confirmation = findChild(form, "identityPasswordConfirmation");
                const warning = findChild(form, "identityPasswordWarning");
                const join = findChild(form, "joinJamiButton");
                const anonymous = findChild(form, "stayAnonymousButton");
                const finish = findChild(form, "finishIdentityButton");
                try {
                    verify(!encryption.checked && !password.visible && !confirmation.visible && !warning.visible);
                    username.forceTextFieldActiveFocus();
                    keyClick(Qt.Key_Down);
                    verify(anonymous.activeFocus);
                    keyClick(Qt.Key_Down);
                    verify(encryption.toggleSwitch.activeFocus);
                    username.modifiedTextFieldContent = "available-name";
                    username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.FREE;
                    verify(join.enabled && anonymous.enabled);
                    keyClick(Qt.Key_Space);
                    verify(password.visible && confirmation.visible && warning.visible);
                    verify(!join.enabled && !anonymous.enabled);
                    password.modifiedTextFieldContent = "Test identity password";
                    confirmation.modifiedTextFieldContent = "Does not match";
                    verify(!join.enabled && !anonymous.enabled);
                    encryption.checked = false;
                    verify(join.enabled && !password.enabled && !confirmation.enabled);
                    tryVerify(() => !password.visible && !confirmation.visible && !warning.visible);
                    verify(!password.modifiedTextFieldContent.length && !confirmation.modifiedTextFieldContent.length);
                    encryption.checked = true;
                    password.modifiedTextFieldContent = "Test identity password";
                    confirmation.modifiedTextFieldContent = password.modifiedTextFieldContent;
                    verify(join.enabled && anonymous.enabled);
                    anonymous.clicked();
                    tryCompare(finish, "visible", true, 10000);
                    tryCompare(CurrentAccount, "hasArchivePassword", true);
                    verify(!password.modifiedTextFieldContent.length && !confirmation.modifiedTextFieldContent.length);
                    finish.clicked();
                    compare(spyCloseWizardView.count, 1);
                } finally {
                    if (finish && finish.visible)
                        finish.clicked();
                    if (spyAdapterAccountAdded.count > 0) {
                        AccountAdapter.deleteCurrentAccount();
                        if (spyAccountIsRemoved.count === 0)
                            spyAccountIsRemoved.wait();
                    }
                    if (spyCloseWizardView.count === 0)
                        WizardViewStepModel.previousStep();
                }
            }

            function test_rendezvousRequiresUsername() {
                uut.clearSignalSpy();
                const form = findChild(uut, "createAccountPage");
                WizardViewStepModel.startAccountCreationFlow(WizardViewStepModel.AccountCreationOption.CreateRendezVous);
                const username = findChild(form, "usernameEdit");
                const join = findChild(form, "joinJamiButton");
                const encryption = findChild(form, "encryptIdentitySwitch");
                try {
                    tryCompare(form, "visible", true);
                    verify(!join.enabled);
                    verify(!findChild(form, "stayAnonymousButton").visible);
                    verify(!findChild(form, "identityAvatarEditor").visible);
                    verify(!findChild(form, "displayNameEdit").visible);
                    username.forceTextFieldActiveFocus();
                    keyClick(Qt.Key_Down);
                    verify(encryption.toggleSwitch.activeFocus);

                    username.modifiedTextFieldContent = "available-point";
                    compare(username.nameRegistrationState, UsernameTextEdit.NameRegistrationState.SEARCHING);
                    verify(!join.enabled);
                    username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.TAKEN;
                    verify(!join.enabled);
                    username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.FREE;
                    verify(join.enabled);
                    compare(spyAccountIsReady.count, 0);
                    compare(spyCloseWizardView.count, 0);
                } finally {
                    WizardViewStepModel.previousStep();
                }
            }

            function test_createIdentityRequiresAvailableUsername() {
                uut.clearSignalSpy();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                findChild(welcome, "newAccountButton").clicked();
                const username = findChild(form, "usernameEdit");
                const join = findChild(form, "joinJamiButton");
                const anonymous = findChild(form, "stayAnonymousButton");
                try {
                    tryCompare(form, "visible", true);
                    verify(!join.enabled && anonymous.enabled);

                    username.modifiedTextFieldContent = "available-name";
                    compare(username.nameRegistrationState, UsernameTextEdit.NameRegistrationState.SEARCHING);
                    verify(!join.enabled && anonymous.enabled);
                    username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.FREE;
                    verify(join.enabled && anonymous.enabled);

                    username.modifiedTextFieldContent = "available-name-edited";
                    compare(username.nameRegistrationState, UsernameTextEdit.NameRegistrationState.SEARCHING);
                    verify(!join.enabled && anonymous.enabled);
                    for (const state of [UsernameTextEdit.NameRegistrationState.INVALID, UsernameTextEdit.NameRegistrationState.TAKEN]) {
                        username.nameRegistrationState = state;
                        verify(!join.enabled && anonymous.enabled);
                    }

                    username.nameRegistrationState = UsernameTextEdit.NameRegistrationState.FREE;
                    verify(join.enabled);
                    username.modifiedTextFieldContent = "";
                    compare(username.nameRegistrationState, UsernameTextEdit.NameRegistrationState.BLANK);
                    verify(!join.enabled && anonymous.enabled);
                } finally {
                    WizardViewStepModel.previousStep();
                }
            }

            function test_usernameOutcomeContinuesToProfile_data() {
                return [
                    {tag: "registered", isRendezvous: false, usernameFailed: false},
                    {tag: "failed", isRendezvous: false, usernameFailed: true},
                    {tag: "rendezvousRegistered", isRendezvous: true, usernameFailed: false},
                    {tag: "rendezvousFailed", isRendezvous: true, usernameFailed: true}
                ];
            }

            function test_usernameOutcomeContinuesToProfile(data) {
                uut.clearSignalSpy();
                spyAdapterAccountAdded.clear();
                const accountCount = UtilsAdapter.getAccountListSize();
                const welcome = findChild(uut, "welcomePage");
                const form = findChild(uut, "createAccountPage");
                const join = findChild(form, "joinJamiButton");
                const finish = findChild(form, "finishIdentityButton");
                const displayName = findChild(form, "displayNameEdit");
                const avatar = findChild(form, "identityAvatarEditor");
                const submittedUsername = "chosen-name";
                AccountAdapter.createJamiAccount({isRendezVous: data.isRendezvous});
                try {
                    if (spyAdapterAccountAdded.count === 0)
                        spyAdapterAccountAdded.wait();
                    const createdId = spyAdapterAccountAdded.signalArguments[0][0];
                    compare(CurrentAccount.id, createdId);
                    tryCompare(CurrentAccount, "isRendezVous", data.isRendezvous);
                    if (data.isRendezvous)
                        WizardViewStepModel.startAccountCreationFlow(WizardViewStepModel.AccountCreationOption.CreateRendezVous);
                    else
                        findChild(welcome, "newAccountButton").clicked();
                    findChild(form, "identityRegistrationForm").creatingIdentity = true;
                    form.submittedUsername = submittedUsername;
                    // Deliver either registration result without contacting the name service.
                    AccountAdapter.accountAdded(createdId, 0, true, data.usernameFailed);
                    if (data.usernameFailed) {
                        tryCompare(join, "text", data.isRendezvous ? JamiStrings.continueWithoutPublicName : JamiStrings.continueWithoutUsername);
                        verify(join.enabled);
                        verify(!finish.visible);
                        compare(spyCloseWizardView.count, 0);
                        join.clicked();
                    }
                    tryCompare(finish, "visible", true);
                    compare(displayName.placeholderText, data.usernameFailed ? "Display name" : submittedUsername);
                    compare(displayName.modifiedTextFieldContent, "");
                    compare(spyCloseWizardView.count, 0);
                    if (data.isRendezvous && !data.usernameFailed) {
                        displayName.modifiedTextFieldContent = "Test rendezvous point";
                        UtilsAdapter.setTempCreationImageFromFile(":/src/resources/gif_test.gif", avatar.imageId);
                    }
                    finish.clicked();
                    compare(spyCloseWizardView.count, 1);
                    compare(uut.accountAtWizardClose, createdId);
                    compare(UtilsAdapter.getAccountListSize(), accountCount + 1);
                    if (data.isRendezvous && !data.usernameFailed) {
                        tryCompare(CurrentAccount, "alias", "Test rendezvous point");
                        tryCompare(CurrentAccount, "hasAvatarSet", true);
                    }
                } finally {
                    if (finish && finish.visible)
                        finish.clicked();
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

                // Go to ImportFromDevice page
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
