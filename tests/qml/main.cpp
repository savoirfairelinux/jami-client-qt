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

#include "appsettingsmanager.h"
#include "accountsettingsmanager.h"
#include "connectivitymonitor.h"
#include "mainapplication.h"
#include "previewengine.h"
#include "qmlregister.h"
#include "systemtray.h"

#include <api/profile.h>
#include <api/account.h>
#include <api/conversationmodel.h>
#include <api/contactmodel.h>
#include <api/contact.h>

#include <QClipboard>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QHttpServer>
#include <QKeyEvent>
#include <QMimeData>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QScopedPointer>
#include <QtQuickTest/quicktest.h>
#include <QSignalSpy>
#include <QTcpServer>
#include <QTest>

#if WITH_WEBENGINE
#include <QtWebEngineCore>
#include <QtWebEngineQuick>
#endif

#ifdef Q_OS_WIN
#include <windows.h>
#endif

#ifdef Q_OS_WIN
#define DATA_DIR   "JAMI_DATA_HOME"
#define CONFIG_DIR "JAMI_CONFIG_HOME"
#define CACHE_DIR  "JAMI_CACHE_HOME"
#else
#define DATA_DIR   "XDG_DATA_HOME"
#define CONFIG_DIR "XDG_CONFIG_HOME"
#define CACHE_DIR  "XDG_CACHE_HOME"
#endif

using namespace std::literals::chrono_literals;

bool useCache = false;
bool muteDaemon = false;

class Setup : public QObject
{
    Q_OBJECT

public:
    Q_INVOKABLE bool seedConversationUnreadCount(const QString& accountId, const QString& convId)
    {
        const auto& account = lrcInstance_->accountModel().getAccountInfo(accountId);
        const auto conversation = account.conversationModel->getConversationForUid(convId);
        if (!conversation)
            return false;
        conversation->get().unreadMessages = 1;
        return true;
    }

    Q_INVOKABLE bool copyRemoteTestImage()
    {
        if (!pasteImageServer_) {
            pasteImageServer_.reset(new QHttpServer);
            pasteImageServer_->route("/image.gif",
                                     [] { return QHttpServerResponse::fromFile(":/src/resources/gif_test.gif"); });
            auto* listener = new QTcpServer(pasteImageServer_.get());
            if (!listener->listen(QHostAddress::LocalHost) || !pasteImageServer_->bind(listener)) {
                pasteImageServer_.reset();
                return false;
            }
        }
        auto* mime = new QMimeData;
        mime->setHtml(
            QString("<img src=\"http://127.0.0.1:%1/image.gif\">").arg(pasteImageServer_->serverPorts().first()));
        QGuiApplication::clipboard()->setMimeData(mime);
        return true;
    }

    Q_INVOKABLE void clearTestClipboard()
    {
        QGuiApplication::clipboard()->clear();
    }

public Q_SLOTS:

    void keyClick(QQuickItem* target, int key, int modifiers)
    {
        const auto character = QTest::keyToAscii(Qt::Key(key));
        const auto text = character ? QString(QChar::fromLatin1(character)) : QString();
        for (auto type : {QEvent::KeyPress, QEvent::KeyRelease}) {
            QKeyEvent event(type, key, Qt::KeyboardModifiers(modifiers), text);
            for (auto* item = target; item; item = item->parentItem()) {
                event.accept();
                QCoreApplication::sendEvent(item, &event);
                if (event.isAccepted())
                    break;
            }
        }
    }

    /*
     * Called once before qmlEngineAvailable.
     */
    void applicationAvailable()
    {
        QLoggingCategory::setFilterRules("\n"
                                         "*.debug=false\n"
                                         "libclient.debug=false\n"
                                         "\n");

        connectivityMonitor_.reset(new ConnectivityMonitor(this));
        settingsManager_.reset(new AppSettingsManager(this));
        settingsManager_->setValue(Settings::Key::EnableNotifications, false);
        accountSettingsManager_.reset(new AccountSettingsManager(this));
        systemTray_.reset(new SystemTray(settingsManager_.get(), this));
        previewEngine_.reset(new PreviewEngine(connectivityMonitor_.get(), this));

        QFontDatabase::addApplicationFont(":/images/FontAwesome.otf");

        lrcInstance_.reset(new LRCInstance("", connectivityMonitor_.get(), true, muteDaemon));
        lrcInstance_->subscribeToDebugReceived();

        auto downloadPath = settingsManager_->getValue(Settings::Key::DownloadPath);
        lrcInstance_->accountModel().downloadDirectory = downloadPath.toString() + "/";

        // We use accounts for testing but account creation time can be long, so we
        // check if the account list exists first. If the test accounts exist, we can
        // assume the conversation also exists.
        if (useCache) {
            qInfo() << "Attempting to load cached accounts/conversation for testing.";
            const auto accounts_used = 2;
            const auto accountList = lrcInstance_->accountModel().getAccountList();
            if (accountList.size() >= accounts_used) {
                qInfo() << "Using existing test accounts.";
                try {
                    aliceId = accountList[0];
                    bobId = accountList[1];
                    return;
                } catch (...) {
                    qInfo() << "Failed to get existing accounts.";
                }
            }
        }

        qInfo() << "Creating test accounts and conversation, this may take some time...";

        // Create 2 Accounts
        QSignalSpy accountAddedSpy(&lrcInstance_->accountModel(), &AccountModel::accountAdded);

        MapStringString aliceDetails;
        aliceDetails["alias"] = "Alice";
        qInfo() << "Creating Alice account...";
        aliceId = lrcInstance_->accountModel().createNewAccount(profile::Type::JAMI, aliceDetails);
        accountAddedSpy.wait(15000);
        QCOMPARE(accountAddedSpy.count(), 1);

        MapStringString bobDetails;
        bobDetails["alias"] = "Bob";
        qInfo() << "Creating Bob account...";
        bobId = lrcInstance_->accountModel().createNewAccount(profile::Type::JAMI, bobDetails);
        accountAddedSpy.wait(15000);
        QCOMPARE(accountAddedSpy.count(), 2);

        // Create a conversation
        auto& aliceInfo = lrcInstance_->accountModel().getAccountInfo(aliceId);
        auto& bobInfo = lrcInstance_->accountModel().getAccountInfo(bobId);
        ConversationModel* bobCM = bobInfo.conversationModel.get();
        QSignalSpy conversationReqSpy(&*bobCM, &ConversationModel::newConversation);
        contact::Info bobContact;
        bobContact.profileInfo.uri = bobInfo.profileInfo.uri;
        bobContact.profileInfo.type = profile::Type::TEMPORARY;
        qInfo() << "Adding conversation...";
        aliceInfo.contactModel->addContact(bobContact);
        conversationReqSpy.wait(15000);
        QCOMPARE(conversationReqSpy.count(), 1);
    }

    /*
     * Called when the QML engine is available. Any import paths, plugin paths,
     * and extra file selectors will have been set on the engine by this point.
     * This function is called once for each QML test file, so any arguments are
     * unique to that test. For example, this means that each QML test file will
     * have its own QML engine.
     *
     * This function can be used to register QML types and add import paths,
     * amongst other things.
     */
    void qmlEngineAvailable(QQmlEngine* engine)
    {
        engine->rootContext()->setContextProperty("TestInput", this);
        engine->rootContext()->setContextProperty("TestClipboard", this);
        lrcInstance_->set_currentAccountId(aliceId);
        auto& aliceInfo = lrcInstance_->accountModel().getAccountInfo(aliceId);
        lrcInstance_->set_selectedConvUid(aliceInfo.conversationModel->getConversations()[0].uid);

        // Expose custom types to the QML engine.
        Utils::registerTypes(engine,
                             lrcInstance_.get(),
                             systemTray_.get(),
                             settingsManager_.get(),
                             accountSettingsManager_.get(),
                             connectivityMonitor_.get(),
                             previewEngine_.get(),
                             &screenInfo_,
                             this);
    }

    /*
     * Called once right after the all test execution has finished. Use this
     * function to clean up before everything is destroyed.
     *
     * This must run the account teardown, not ~Setup(): quick_test_main_with_setup()
     * destroys its QCoreApplication before returning to main(), where the local
     * Setup object then goes out of scope. By that point QSignalSpy::wait() can no
     * longer pump a real event loop ("QEventLoop: Cannot be used without
     * QCoreApplication"), so it returns immediately without the signal ever
     * arriving, turning `while (...) spy.wait();` into an infinite busy loop that
     * hangs the process after the test results are printed.
     */
    void cleanupTestCase()
    {
        pasteImageServer_.reset();
        if (useCache)
            return;

        QSignalSpy accountRemovedSpy(&lrcInstance_->accountModel(), &AccountModel::accountRemoved);
        lrcInstance_->accountModel().removeAccount(aliceId);
        lrcInstance_->accountModel().removeAccount(bobId);
        while (accountRemovedSpy.count() != 2) {
            accountRemovedSpy.wait();
        }
    }

private:
    QScopedPointer<QHttpServer> pasteImageServer_;
    QScopedPointer<LRCInstance> lrcInstance_;

    QScopedPointer<ConnectivityMonitor> connectivityMonitor_;
    QScopedPointer<AppSettingsManager> settingsManager_;
    QScopedPointer<AccountSettingsManager> accountSettingsManager_;
    QScopedPointer<SystemTray> systemTray_;
    QScopedPointer<PreviewEngine> previewEngine_;
    ScreenInfo screenInfo_;

    bool muteDaemon_ {false};
    QString aliceId;
    QString bobId;
};

int
main(int argc, char** argv)
{
    QDir tempDir(QStandardPaths::writableLocation(QStandardPaths::TempLocation));

    // See if we should run these UI tests offscreen.
    Utils::remove_argument(argv, argc, "--offscreen", [&]() { qputenv("QT_QPA_PLATFORM", "offscreen"); });

    // Check if we should use the cache.
    Utils::remove_argument(argv, argc, "--use-cache", [&]() { useCache = true; });

    // We likely want to mute the daemon for log clarity.
    Utils::remove_argument(argv, argc, "--mutejamid", [&]() { muteDaemon = true; });

    // Allow the user to enable fatal warnings for certain tests.
    Utils::remove_argument(argv, argc, "--failonwarn", [&]() { qputenv("QT_FATAL_WARNINGS", "1"); });

    auto jamiDataDir = tempDir.absolutePath() + "/jami_test/jami";
    auto jamiConfigDir = tempDir.absolutePath() + "/jami_test/.config";
    auto jamiCacheDir = tempDir.absolutePath() + "/jami_test/.cache";

    if (!useCache) {
        // Ensure the temp directories are clean.
        QDir(jamiDataDir).removeRecursively();
        QDir(jamiConfigDir).removeRecursively();
        QDir(jamiCacheDir).removeRecursively();
    }

    bool envSet = qputenv(DATA_DIR, jamiDataDir.toLocal8Bit());
    envSet &= qputenv(CONFIG_DIR, jamiConfigDir.toLocal8Bit());
    envSet &= qputenv(CACHE_DIR, jamiCacheDir.toLocal8Bit());
    if (!envSet)
        return 1;

#if WITH_WEBENGINE
    QtWebEngineQuick::initialize();
#endif
    QTEST_SET_MAIN_SOURCE_PATH
    Setup setup;
    return quick_test_main_with_setup(argc, argv, "qml_test", nullptr, &setup);
}

#include "main.moc"
