#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTimer>
#include <QUrl>

#include "apiclient.h"
#include "appcontroller.h"
#include "authmanager.h"
#include "cli.h"
#include "globalshortcuts.h"
#include "settingsstore.h"
#include "singleinstance.h"
#include "systemtheme.h"
#include "translator.h"
#include "updater.h"

int main(int argc, char *argv[]) {
    if (const std::optional<int> code = Cli::handleEarly(argc, argv))
        return *code;

    QCoreApplication::setApplicationName(QStringLiteral("typo"));
    QCoreApplication::setOrganizationName(QStringLiteral("yuler"));
    QCoreApplication::setOrganizationDomain(QStringLiteral("yuler.cc"));
    QCoreApplication::setApplicationVersion(QStringLiteral(TYPO_VERSION));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("Typo"));
    QGuiApplication::setDesktopFileName(QStringLiteral("typo"));

    QApplication app(argc, argv);
    app.setWindowIcon(QIcon(QStringLiteral(":/logo.png")));
    app.setQuitOnLastWindowClosed(false);

    QQuickStyle::setStyle(QStringLiteral("Material"));

    SingleInstance instance(QStringLiteral("typo-desktop-qt"));
    const QStringList args = app.arguments();
    if (!instance.ensurePrimary()) {
        if (!instance.sendToPrimary(args)) {
            qWarning("Typo is already running, but the primary instance did not accept the command.");
            return 1;
        }
        return 0;
    }

    Translator translator;
    app.installTranslator(&translator);

    SettingsStore settings;
    ApiClient api(&settings);
    AuthManager auth(&api, &settings);
    GlobalShortcuts shortcuts;
    SystemTheme theme;
    Updater updater;

    AppController controller(&settings, &api, &auth, &shortcuts, &theme, &translator);
    QObject::connect(&instance, &SingleInstance::messageReceived, &controller,
                     &AppController::handleCli);

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty(QStringLiteral("app"), &controller);
    engine.rootContext()->setContextProperty(QStringLiteral("settings"), &settings);
    engine.rootContext()->setContextProperty(QStringLiteral("auth"), &auth);
    engine.rootContext()->setContextProperty(QStringLiteral("shortcuts"), &shortcuts);
    engine.rootContext()->setContextProperty(QStringLiteral("theme"), &theme);
    engine.rootContext()->setContextProperty(QStringLiteral("translator"), &translator);
    engine.rootContext()->setContextProperty(QStringLiteral("updater"), &updater);

    controller.setEngine(&engine);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical("Failed to load Typo QML interface");
        return -1;
    }

    controller.rebindShortcuts();
    if (settings.loggedIn())
        auth.syncPromptsFromServer();

    // Match Tauri: delayed silent update check for sideload builds.
    QTimer::singleShot(60 * 1000, &updater, &Updater::check);
    QObject::connect(&updater, &Updater::finishedRelaunch, &app, &QCoreApplication::quit);

    QTimer::singleShot(0, &controller, [&controller, args]() {
        controller.handleCli(args);
        if (args.size() <= 1)
            controller.hideIndicator(); // respects pin_indicator
    });

    return app.exec();
}
