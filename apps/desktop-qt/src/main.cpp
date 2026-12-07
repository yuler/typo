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

int main(int argc, char *argv[]) {
    if (const std::optional<int> code = Cli::handleEarly(argc, argv))
        return *code;

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("typo"));
    app.setApplicationDisplayName(QStringLiteral("Typo"));
    app.setOrganizationName(QStringLiteral("yuler"));
    app.setOrganizationDomain(QStringLiteral("yuler.cc"));
    app.setDesktopFileName(QStringLiteral("typo"));
    app.setApplicationVersion(QStringLiteral(TYPO_VERSION));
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

    controller.setEngine(&engine);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical("Failed to load Typo QML interface");
        return -1;
    }

    controller.rebindShortcuts();
    if (settings.loggedIn())
        auth.syncPromptsFromServer();

    QTimer::singleShot(0, &controller, [&controller, args]() {
        controller.handleCli(args);
        if (args.size() <= 1)
            controller.hideIndicator(); // respects pin_indicator
    });

    return app.exec();
}
