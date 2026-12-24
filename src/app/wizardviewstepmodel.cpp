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
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#include "wizardviewstepmodel.h"

#include "appsettingsmanager.h"
#include "lrcinstance.h"
#include "global.h"

#include "api/accountmodel.h"

WizardViewStepModel::WizardViewStepModel(LRCInstance* lrcInstance,
                                         AppSettingsManager* appSettingsManager,
                                         QObject* parent)
    : QObject(parent)
    , lrcInstance_(lrcInstance)
    , appSettingsManager_(appSettingsManager)
{
    reset();
    // Connect to account model signals to track import progress
    connect(&lrcInstance_->accountModel(),
            &AccountModel::deviceAuthStateChanged,
            this,
            [this](const QString& accountID, int state, const MapStringString& details) {
                set_deviceLinkDetails(Utils::mapStringStringToVariantMap(details));
                set_deviceAuthState(static_cast<lrc::api::account::DeviceAuthState>(state));
            });
}

void
WizardViewStepModel::startAccountCreationFlow(AccountCreationOption accountCreationOption)
{
    using namespace lrc::api::account;
    set_accountCreationOption(accountCreationOption);
    if (accountCreationOption == AccountCreationOption::ImportFromDevice) {
        set_mainStep(MainSteps::DeviceAuthorization);
        Q_EMIT createAccountRequested(accountCreationOption);
    } else if (accountCreationOption == AccountCreationOption::CreateJamiAccount
               || accountCreationOption == AccountCreationOption::CreateRendezVous) {
        set_mainStep(MainSteps::NameRegistration);
    } else {
        set_mainStep(MainSteps::AccountCreation);
    }
}

void
WizardViewStepModel::nextStep()
{
    switch (mainStep_) {
    case MainSteps::Initial:
    case MainSteps::ProfileCustomization:
        break;
    case MainSteps::NameRegistration:
        if (!get_accountWithFailedUsername().isEmpty()) {
            completeAccountSetup(get_accountWithFailedUsername(), false);
            break;
        }
        Q_EMIT createAccountRequested(accountCreationOption_);
        break;
    default:
        Q_EMIT createAccountRequested(accountCreationOption_);
        if (accountCreationOption_ != AccountCreationOption::ConnectToAccountManager
            && accountCreationOption_ != AccountCreationOption::CreateSipAccount
            && accountCreationOption_ != AccountCreationOption::ImportFromBackup) {
            Q_EMIT closeWizardView();
        }
        break;
    }
}

void
WizardViewStepModel::previousStep()
{
    switch (get_mainStep()) {
    case MainSteps::Initial: {
        Q_EMIT closeWizardView();
        break;
    }
    case MainSteps::AccountCreation:
    case MainSteps::NameRegistration: {
        reset();
        break;
    }
    case MainSteps::DeviceAuthorization: {
        reset();
        break;
    }
    case MainSteps::ProfileCustomization:
        break;
    }
}

void
WizardViewStepModel::completeAccountSetup(const QString& accountId, bool usernameFailed)
{
    if (accountCreationOption_ == AccountCreationOption::None || mainStep_ == MainSteps::ProfileCustomization
        || accountId.isEmpty() || accountId != lrcInstance_->get_currentAccountId()) {
        return;
    }
    if (usernameFailed) {
        set_accountWithFailedUsername(accountId);
        return;
    }
    if (mainStep_ == MainSteps::NameRegistration
        && (accountCreationOption_ == AccountCreationOption::CreateJamiAccount
            || accountCreationOption_ == AccountCreationOption::CreateRendezVous)) {
        profileAccountId_ = accountId;
        set_mainStep(MainSteps::ProfileCustomization);
        return;
    }
    finishAccountSetup(accountId);
}

void
WizardViewStepModel::finishProfileSetup(const QString& displayName, const QString& avatar)
{
    if (mainStep_ != MainSteps::ProfileCustomization)
        return;

    const auto accountId = profileAccountId_;
    auto& accountModel = lrcInstance_->accountModel();
    if (!accountModel.hasAccount(accountId)) {
        Q_EMIT closeWizardView();
        reset();
        return;
    }

    if (!displayName.isEmpty())
        accountModel.setAlias(accountId, displayName);
    if (!avatar.isEmpty())
        accountModel.setAvatar(accountId, avatar, true, 1);

    lrcInstance_->set_currentAccountId(accountId);
    finishAccountSetup(accountId);
}

void
WizardViewStepModel::finishAccountSetup(const QString& accountId)
{
    Q_EMIT closeWizardView();
    reset();
    Q_EMIT accountIsReady(accountId);
}

void
WizardViewStepModel::reset()
{
    profileAccountId_.clear();
    set_accountCreationOption(AccountCreationOption::None);
    set_mainStep(MainSteps::Initial);
    set_accountWithFailedUsername({});
    set_deviceAuthState(lrc::api::account::DeviceAuthState::INIT);
    set_deviceLinkDetails({});
}
