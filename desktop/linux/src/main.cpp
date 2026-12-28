#include <QDir>
#include <QEventLoop>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTextStream>
#include <QTimer>

#include <unistd.h>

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
#include "singleinstance.h"
#include "systemtheme.h"
#include "translator.h"

namespace {

struct Options {
    bool help = false;
    bool version = false;
    bool pick = false;
    QString label;
    QString screenshotDir;
    QString error;
};

const char *Usage =
    "Usage: typo-gui [options]\n"
    "\n"
    "Typo's desktop window: history, prompts and settings for the typo CLI.\n"
    "Global shortcuts are bound by your desktop to `typo refine -s -p` and\n"
    "`typo pick`; this window opens on demand.\n"
    "\n"
    "Options:\n"
    "  --pick [-p <label>]  dmenu-style picker: read lines from stdin, print the\n"
    "                       chosen line (or the typed text) to stdout. Exit 1 on\n"
    "                       cancel. This is what `typo pick` runs by default.\n"
    "  --version            Print the version and exit.\n"
    "  -h, --help           Show this message and exit.\n";

Options parseOptions(int argc, char *argv[]) {
    Options options;
    for (int i = 1; i < argc; ++i) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg == QLatin1String("-h") || arg == QLatin1String("--help"))
            options.help = true;
        else if (arg == QLatin1String("--version"))
            options.version = true;
        else if (arg == QLatin1String("--pick"))
            options.pick = true;
        else if ((arg == QLatin1String("-p") || arg == QLatin1String("--prompt")) && i + 1 < argc)
            options.label = QString::fromLocal8Bit(argv[++i]);
        else if (arg == QLatin1String("--screenshot") && i + 1 < argc)
            options.screenshotDir = QString::fromLocal8Bit(argv[++i]);
        else if (arg.startsWith(QLatin1Char('-')) && !arg.startsWith(QLatin1String("-platform"))
                 && !arg.startsWith(QLatin1String("--platform")))
            options.error = arg;
    }
    return options;
}

void wait(int ms) {
    QEventLoop loop;
    QTimer::singleShot(ms, &loop, &QEventLoop::quit);
    loop.exec();
}

template<typename Ready>
void waitUntil(Ready ready, int timeoutMs) {
    for (int waited = 0; waited < timeoutMs && !ready(); waited += 50)
        wait(50);
}

void setupEngine(QQmlApplicationEngine &engine, SystemTheme &theme, Translator &translator) {
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty(QStringLiteral("theme"), &theme);
    engine.rootContext()->setContextProperty(QStringLiteral("translator"), &translator);
}

QQuickWindow *createPickWindow(QQmlEngine &engine, PickController *pick) {
    auto *context = new QQmlContext(engine.rootContext(), pick);
    context->setContextProperty(QStringLiteral("pick"), pick);
    QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qml/PickWindow.qml")));
    QObject *object = component.create(context);
    if (!object) {
        for (const QQmlError &error : component.errors())
            qCritical("%s", qPrintable(error.toString()));
        return nullptr;
    }
    object->setParent(pick);
    return qobject_cast<QQuickWindow *>(object);
}

int runPick(QGuiApplication &app, const Options &options) {
    QByteArray input;
    if (!isatty(STDIN_FILENO)) {
        QFile in;
        if (in.open(stdin, QIODevice::ReadOnly))
            input = in.readAll();
    }

    SystemTheme theme;
    Translator translator;
    app.installTranslator(&translator);
    QQmlApplicationEngine engine;
    setupEngine(engine, theme, translator);

    PickController pick(PickController::parseInput(input), options.label);
    QObject::connect(&pick, &PickController::finished, &app, [&app](int code, const QString &output) {
        if (code == 0) {
            QTextStream out(stdout);
            out << output << '\n';
            out.flush();
        }
        app.exit(code);
    });

    QQuickWindow *window = createPickWindow(engine, &pick);
    if (!window)
        return 2;
    window->show();
    window->requestActivate();
    return app.exec();
}

void takeScreenshots(QQmlApplicationEngine &engine, QQuickWindow *window, SystemTheme &theme,
                     SettingsModel &settings, HistoryModel &history, DoctorModel &doctor,
                     AuthController &auth, const QString &dir) {
    QDir().mkpath(dir);
    waitUntil([&]() {
        return settings.loaded() && auth.known() && doctor.loaded() && !history.loading()
            && (history.loaded() || !history.errorCode().isEmpty() || !auth.loggedIn());
    }, 20000);
    wait(400);

    const QStringList tabs{QStringLiteral("home"), QStringLiteral("history"), QStringLiteral("flashcards"),
                           QStringLiteral("prompts"),
                           QStringLiteral("settings")};
    for (const QString &scheme : {QStringLiteral("dark"), QStringLiteral("light")}) {
        theme.setColorScheme(scheme);
        for (int i = 0; i < tabs.size(); ++i) {
            window->setProperty("currentTab", i);
            wait(300);
            window->grabWindow().save(QStringLiteral("%1/%2-%3.png").arg(dir, tabs.at(i), scheme));
            if (tabs.at(i) == QLatin1String("settings")) {
                QMetaObject::invokeMethod(window, "scrollSettings", Q_ARG(QVariant, QVariant(1.0)));
                wait(300);
                window->grabWindow().save(QStringLiteral("%1/settings-bottom-%2.png").arg(dir, scheme));
                QMetaObject::invokeMethod(window, "scrollSettings", Q_ARG(QVariant, QVariant(0.0)));
            }
        }
        window->setProperty("currentTab", 0);
        QMetaObject::invokeMethod(window, "toggleHelp");
        wait(300);
        window->grabWindow().save(QStringLiteral("%1/keys-%2.png").arg(dir, scheme));
        QMetaObject::invokeMethod(window, "toggleHelp");
    }

    QStringList lines;
    for (const SlashPromptRow &row : PromptsModel::rowsFromVariant(settings.slashPrompts()))
        lines.append(row.key + QStringLiteral("  ") + row.value.simplified());
    for (const QString &scheme : {QStringLiteral("dark"), QStringLiteral("light")}) {
        theme.setColorScheme(scheme);
        for (const bool typed : {false, true}) {
            PickController pick(lines, QStringLiteral("Firefox · 3 lines"));
            if (typed)
                pick.setQuery(lines.isEmpty() ? QStringLiteral("shorter") : lines.first().mid(1, 2));
            QQuickWindow *pickWindow = createPickWindow(engine, &pick);
            if (!pickWindow)
                continue;
            pickWindow->show();
            wait(300);
            pickWindow->grabWindow().save(
                QStringLiteral("%1/pick%2-%3.png").arg(dir, typed ? QStringLiteral("-query") : QString(), scheme));
            pickWindow->hide();
        }
    }
}

}

int main(int argc, char *argv[]) {
    const Options options = parseOptions(argc, argv);
    if (options.help) {
        QTextStream(stdout) << Usage;
        return 0;
    }
    if (options.version) {
        QTextStream(stdout) << "typo-gui " TYPO_VERSION "\n";
        return 0;
    }
    if (!options.error.isEmpty()) {
        QTextStream(stderr) << "Unknown option: " << options.error << "\n\n" << Usage;
        return 2;
    }

    QCoreApplication::setApplicationName(QStringLiteral("typo-gui"));
    QCoreApplication::setOrganizationDomain(QStringLiteral("yuler.cc"));
    QCoreApplication::setApplicationVersion(QStringLiteral(TYPO_VERSION));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("Typo"));
    QGuiApplication::setDesktopFileName(options.pick ? QStringLiteral("typo-pick") : QStringLiteral("typo-gui"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("typo")));

    if (options.pick)
        return runPick(app, options);

    SingleInstance instance(QStringLiteral("typo-gui-%1").arg(getuid()));
    const bool screenshot = !options.screenshotDir.isEmpty();
    if (!screenshot && !instance.ensurePrimary()) {
        if (instance.sendToPrimary(app.arguments()))
            return 0;
        qWarning("Typo is already running but did not answer; starting another window.");
    }

    Translator translator;
    app.installTranslator(&translator);
    SystemTheme theme;
    CliRunner cli;
    CliInstaller cliInstaller;
    SettingsModel settings(&cli);
    PromptsModel prompts(&cli, &settings);
    HistoryModel history(&cli);
    FlashcardsModel flashcards(&cli);
    AuthController auth(&cli);
    DoctorModel doctor(&cli);
    Platform platform;

    QObject::connect(&settings, &SettingsModel::changed, &translator,
                     [&]() { translator.setConfiguredLocale(settings.locale()); });

    QQmlApplicationEngine engine;
    setupEngine(engine, theme, translator);
    QQmlContext *root = engine.rootContext();
    root->setContextProperty(QStringLiteral("cli"), &cli);
    root->setContextProperty(QStringLiteral("cliInstaller"), &cliInstaller);
    root->setContextProperty(QStringLiteral("settings"), &settings);
    root->setContextProperty(QStringLiteral("prompts"), &prompts);
    root->setContextProperty(QStringLiteral("history"), &history);
    root->setContextProperty(QStringLiteral("flashcards"), &flashcards);
    root->setContextProperty(QStringLiteral("auth"), &auth);
    root->setContextProperty(QStringLiteral("doctor"), &doctor);
    root->setContextProperty(QStringLiteral("platform"), &platform);
    root->setContextProperty(QStringLiteral("screenshotMode"), screenshot);

    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical("Failed to load the Typo window");
        return 1;
    }
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());

    QObject::connect(&instance, &SingleInstance::messageReceived, window,
                     [window](const QStringList &, const QString &token) {
                         if (!token.isEmpty())
                             qputenv("XDG_ACTIVATION_TOKEN", token.toUtf8());
                         window->show();
                         window->raise();
                         window->requestActivate();
                     });

    if (cli.available()) {
        cli.probeVersion();
        settings.reload();
        auth.refresh();
        doctor.run();
    }

    if (screenshot) {
        QTimer::singleShot(0, &app, [&]() {
            takeScreenshots(engine, window, theme, settings, history, doctor, auth, options.screenshotDir);
            app.quit();
        });
    }
    return app.exec();
}
