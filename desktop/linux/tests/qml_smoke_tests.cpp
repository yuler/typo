#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QtTest>

#include <memory>

#include "authcontroller.h"
#include "cliinstaller.h"
#include "clirunner.h"
#include "doctormodel.h"
#include "flashcardsmodel.h"
#include "historymodel.h"
#include "picker.h"
#include "platform.h"
#include "promptsmodel.h"
#include "settingsmodel.h"
#include "systemtheme.h"
#include "translator.h"

namespace {

QStringList warnings;

void collect(QtMsgType type, const QMessageLogContext &, const QString &message) {
    if (type != QtDebugMsg && type != QtInfoMsg)
        warnings.append(message);
}

// The same objects main() exposes to QML.
struct App {
    App() : settings(&cli), prompts(&cli, &settings), history(&cli), flashcards(&cli), auth(&cli), doctor(&cli) {
        QQmlContext *root = engine.rootContext();
        root->setContextProperty("theme", &theme);
        root->setContextProperty("translator", &translator);
        root->setContextProperty("cli", &cli);
        root->setContextProperty("cliInstaller", &cliInstaller);
        root->setContextProperty("settings", &settings);
        root->setContextProperty("prompts", &prompts);
        root->setContextProperty("history", &history);
        root->setContextProperty("flashcards", &flashcards);
        root->setContextProperty("auth", &auth);
        root->setContextProperty("doctor", &doctor);
        root->setContextProperty("platform", &platform);
        root->setContextProperty("screenshotMode", false);
        QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
        QObject::connect(&settings, &SettingsModel::changed, &translator,
                         [this]() { translator.setConfiguredLocale(settings.locale()); });
    }

    QQuickWindow *load() {
        engine.load(QUrl("qrc:/qml/Main.qml"));
        if (engine.rootObjects().isEmpty())
            return nullptr;
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        if (cli.available()) {
            settings.reload();
            auth.refresh();
            doctor.run();
        }
        return window;
    }

    SystemTheme theme;
    Translator translator;
    CliRunner cli;
    CliInstaller cliInstaller;
    SettingsModel settings;
    PromptsModel prompts;
    HistoryModel history;
    FlashcardsModel flashcards;
    AuthController auth;
    DoctorModel doctor;
    Platform platform;
    QQmlApplicationEngine engine;
};

}

class QmlSmokeTest : public QObject {
    Q_OBJECT

private slots:
    void init() {
        warnings.clear();
        qputenv("FAKE_TYPO_DIR", dir.path().toUtf8());
        qunsetenv("FAKE_TYPO_SCENARIO");
    }

    void cleanup() {
        if (!warnings.isEmpty())
            qInstallMessageHandler(nullptr);
        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join("\n")));
        qInstallMessageHandler(collect);
    }

    void mainWindowTabs_data() {
        QTest::addColumn<QString>("scheme");
        QTest::newRow("dark") << "dark";
        QTest::newRow("light") << "light";
    }

    void mainWindowTabs() {
        QFETCH(QString, scheme);
        App app;
        app.theme.setColorScheme(scheme);
        QQuickWindow *window = app.load();
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        QTRY_VERIFY(app.settings.loaded() && app.doctor.loaded() && app.history.loaded());

        for (int tab = 0; tab < 5; ++tab) {
            window->setProperty("currentTab", tab);
            QTest::qWait(80);
            QVERIFY(!window->grabWindow().isNull());
        }

        // Global keys: number keys switch tabs, ? toggles help, j/k move in History.
        window->setProperty("currentTab", 0);
        QTest::qWait(50);
        QTest::keyClick(window, Qt::Key_2);
        QCOMPARE(window->property("currentTab").toInt(), 1);
        QTest::keyClick(window, Qt::Key_J);
        QTest::keyClick(window, Qt::Key_Tab);
        QCOMPARE(app.history.filter(), QStringLiteral("today"));
        app.history.setFilter("all");
        QTest::keyClick(window, Qt::Key_3);
        QCOMPARE(window->property("currentTab").toInt(), 2);
        QTRY_VERIFY(app.flashcards.loaded() && !app.flashcards.loading());
        QCOMPARE(app.flashcards.languages().size(), 2);
        QTest::keyClick(window, Qt::Key_Space);
        QVERIFY(app.flashcards.flipped());
        QTest::keyClick(window, Qt::Key_M);
        QTRY_COMPARE(app.flashcards.index(), 1);
        QTest::keyClick(window, Qt::Key_4);
        QCOMPARE(window->property("currentTab").toInt(), 3);
        QTest::keyClick(window, Qt::Key_J);
        QTest::keyClick(window, Qt::Key_5);
        QTest::keyClick(window, Qt::Key_J);
        QTest::keyClick(window, Qt::Key_Question, Qt::ShiftModifier);
        QVERIFY(window->property("helpOpen").toBool());
        QTest::qWait(50);
        QTest::keyClick(window, Qt::Key_Escape);
        QVERIFY(!window->property("helpOpen").toBool());
        QVERIFY(window->isVisible());
        QTest::keyClick(window, Qt::Key_Q);
        QTRY_VERIFY(!window->isVisible());
    }

    void signedOutAndChinese() {
        qputenv("FAKE_TYPO_SCENARIO", "signed_out");
        App app;
        app.translator.setConfiguredLocale("zh-CN");
        QQuickWindow *window = app.load();
        QVERIFY(window);
        QTRY_VERIFY(app.settings.loaded() && app.auth.known());
        for (int tab = 0; tab < 5; ++tab) {
            window->setProperty("currentTab", tab);
            QTest::qWait(60);
        }
        QVERIFY(!app.auth.loggedIn());
        QVERIFY(!app.flashcards.loaded());
    }

    void cliMissing() {
        const QByteArray saved = qgetenv("TYPO_CLI");
        qputenv("TYPO_CLI", "/nonexistent/typo");
        App app;
        qputenv("TYPO_CLI", saved);
        QVERIFY(!app.cli.available());
        QQuickWindow *window = app.load();
        QVERIFY(window);
        QTest::qWait(100);
        QVERIFY(!window->grabWindow().isNull());
    }

    void pickPanel() {
        App app;
        PickController pick({"/fix  Fix grammar", "/short  Make it shorter"}, "Firefox · 3 lines");
        QSignalSpy finished(&pick, &PickController::finished);
        auto *context = new QQmlContext(app.engine.rootContext(), &pick);
        context->setContextProperty("pick", &pick);
        QQmlComponent component(&app.engine, QUrl("qrc:/qml/PickWindow.qml"));
        QObject *object = component.create(context);
        QVERIFY2(object, qPrintable(component.errorString()));
        std::unique_ptr<QQuickWindow> window(qobject_cast<QQuickWindow *>(object));
        window->show();
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowExposed(window.get()));
        QTest::keyClick(window.get(), Qt::Key_S);
        QTest::keyClick(window.get(), Qt::Key_H);
        QCOMPARE(pick.query(), QStringLiteral("sh"));
        QCOMPARE(pick.results().size(), 1);
        QTest::keyClick(window.get(), Qt::Key_Down);
        QTest::keyClick(window.get(), Qt::Key_Up);
        QTest::keyClick(window.get(), Qt::Key_Return);
        QCOMPARE(finished.size(), 1);
        QCOMPARE(finished.first().at(1).toString(), QStringLiteral("/short  Make it shorter"));
        window.reset();
    }

    void pickPanelEmptyEscape() {
        App app;
        PickController pick({}, QString());
        QSignalSpy finished(&pick, &PickController::finished);
        auto *context = new QQmlContext(app.engine.rootContext(), &pick);
        context->setContextProperty("pick", &pick);
        QQmlComponent component(&app.engine, QUrl("qrc:/qml/PickWindow.qml"));
        QObject *object = component.create(context);
        QVERIFY2(object, qPrintable(component.errorString()));
        std::unique_ptr<QQuickWindow> window(qobject_cast<QQuickWindow *>(object));
        window->show();
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowExposed(window.get()));
        QTest::keyClick(window.get(), Qt::Key_Escape);
        QCOMPARE(finished.size(), 1);
        QCOMPARE(finished.first().at(0).toInt(), 1);
        window.reset();
    }

private:
    QTemporaryDir dir;
};

int main(int argc, char *argv[]) {
    QQuickStyle::setStyle("Basic");
    QGuiApplication app(argc, argv);
    app.setQuitOnLastWindowClosed(false);
    qInstallMessageHandler(collect);
    QmlSmokeTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "qml_smoke_tests.moc"
