#include "appcontroller.h"
#include "apiclient.h"
#include "authmanager.h"
#include "cli.h"
#include "globalshortcuts.h"
#include "paste.h"
#include "selection.h"
#include "settingsstore.h"
#include "slashprompts.h"
#include "systemtheme.h"
#include "translator.h"

#include <algorithm>
#include <QClipboard>
#include <QCursor>
#include <QGuiApplication>
#include <QJsonObject>
#include <QQuickWindow>
#include <QScreen>
#include <QTimer>

AppController::AppController(SettingsStore *settings, ApiClient *api, AuthManager *auth,
                             GlobalShortcuts *shortcuts, SystemTheme *theme, Translator *translator,
                             QObject *parent)
    : QObject(parent), m_settings(settings), m_api(api), m_auth(auth), m_shortcuts(shortcuts),
      m_theme(theme), m_translator(translator) {
    m_hideTimer.setSingleShot(true);
    connect(&m_hideTimer, &QTimer::timeout, this, &AppController::hideIndicator);
    connect(m_theme, &SystemTheme::darkModeChanged, this, &AppController::themeChanged);
    connect(m_theme, &SystemTheme::textScaleChanged, this, &AppController::themeChanged);
    connect(m_shortcuts, &GlobalShortcuts::activated, this, [this](const QString &id) {
        if (id == QLatin1String("selection"))
            triggerSelection();
        else if (id == QLatin1String("quick-pick"))
            triggerQuickPick();
    });
    connect(m_settings, &SettingsStore::changed, this, &AppController::rebindShortcuts);
}

void AppController::setEngine(QQmlApplicationEngine *engine) {
    m_engine = engine;
}

bool AppController::darkMode() const {
    return m_theme ? m_theme->darkMode() : true;
}

qreal AppController::textScale() const {
    return m_theme ? m_theme->textScale() : 1.0;
}

void AppController::handleCli(const QStringList &args) {
    const CliOptions options = Cli::parse(args);
    if (options.settings)
        showSettings();
    if (options.selection)
        triggerSelection();
    if (options.quickPick)
        triggerQuickPick();
    if (!options.selection && !options.quickPick && !options.settings
        && args.size() <= 1) {
        // Bare launch: keep resident; optionally show settings once for discoverability.
        // Stay quiet in the background.
    }
}

QQuickWindow *AppController::ensureWindow(const QString &objectName) {
    if (!m_engine)
        return nullptr;
    for (QObject *root : m_engine->rootObjects()) {
        if (root->objectName() == objectName) {
            if (auto *window = qobject_cast<QQuickWindow *>(root))
                return window;
        }
        const auto windows = root->findChildren<QQuickWindow *>(objectName);
        if (!windows.isEmpty())
            return windows.first();
        // Fallback: match by objectName among all quick windows under this root.
        for (QQuickWindow *window : root->findChildren<QQuickWindow *>()) {
            if (window->objectName() == objectName)
                return window;
        }
    }
    return nullptr;
}

QPoint AppController::cursorPos() const {
    return QCursor::pos();
}

void AppController::placeIndicator(QQuickWindow *window) {
    if (!window)
        return;
    QScreen *screen = QGuiApplication::screenAt(cursorPos());
    if (!screen)
        screen = QGuiApplication::primaryScreen();
    if (!screen)
        return;
    const QRect geo = screen->availableGeometry();
    const int width = window->width() > 0 ? window->width() : 280;
    const int height = window->height() > 0 ? window->height() : 56;
    const int x = geo.center().x() - width / 2;
    const int y = geo.bottom() - height - 48;
    window->setPosition(x, y);
}

void AppController::placeQuickPick(QQuickWindow *window) {
    if (!window)
        return;
    const QPoint cursor = cursorPos();
    QScreen *screen = QGuiApplication::screenAt(cursor);
    if (!screen)
        screen = QGuiApplication::primaryScreen();
    const QRect geo = screen ? screen->availableGeometry() : QRect(0, 0, 1280, 800);
    const int width = window->width() > 0 ? window->width() : 360;
    const int height = window->height() > 0 ? window->height() : 420;
    int x = cursor.x() + 12;
    int y = cursor.y() + 12;
    if (x + width > geo.right())
        x = geo.right() - width - 8;
    if (y + height > geo.bottom())
        y = geo.bottom() - height - 8;
    window->setPosition(qMax(geo.left(), x), qMax(geo.top(), y));
}

void AppController::setIndicator(const QString &state, const QString &text, const QString &error,
                                 const QString &command) {
    m_indicatorState = state;
    m_indicatorText = text;
    m_indicatorError = error;
    m_indicatorCommand = command;
    emit indicatorChanged();

    if (auto *window = ensureWindow(QStringLiteral("indicatorWindow"))) {
        placeIndicator(window);
        if (state == QLatin1String("idle") && !m_settings->pinIndicator()) {
            window->hide();
        } else {
            window->show();
            window->raise();
        }
    }
}

void AppController::showSettings() {
    if (auto *window = ensureWindow(QStringLiteral("settingsWindow"))) {
        window->show();
        window->raise();
        window->requestActivate();
    }
}

void AppController::hideSettings() {
    if (auto *window = ensureWindow(QStringLiteral("settingsWindow")))
        window->hide();
}

void AppController::hideIndicator() {
    if (m_settings->pinIndicator()) {
        setIndicator(QStringLiteral("idle"));
        return;
    }
    m_indicatorState = QStringLiteral("idle");
    m_indicatorText.clear();
    m_indicatorError.clear();
    m_indicatorCommand.clear();
    emit indicatorChanged();
    if (auto *window = ensureWindow(QStringLiteral("indicatorWindow")))
        window->hide();
}

void AppController::hideQuickPick() {
    m_quickPickState = QStringLiteral("hidden");
    emit quickPickChanged();
    if (auto *window = ensureWindow(QStringLiteral("quickPickWindow")))
        window->hide();
}

void AppController::triggerSelection() {
    if (m_processing)
        return;
    const QString text = Selection::capture();
    if (text.trimmed().isEmpty()) {
        setIndicator(QStringLiteral("error"), {}, QObject::tr("No text to improve"));
        m_hideTimer.start(1500);
        return;
    }
    runSelectionPipeline(text);
}

void AppController::runSelectionPipeline(const QString &text) {
    m_processing = true;
    const auto map = SlashPrompts::parseMap(m_settings->slashPrompts());
    const ResolvedPrompt resolved = SlashPrompts::resolve(text, m_settings->defaultPrompt(), map);
    setIndicator(QStringLiteral("processing"), resolved.text, {}, resolved.command);

    m_api->complete(resolved.text, resolved.prompt, resolved.command.isEmpty()
                                                        ? QStringLiteral("/default")
                                                        : resolved.command,
                    [this](bool ok, const QJsonObject &body, const QString &error) {
        m_processing = false;
        if (!ok) {
            QString message = error;
            if (error.contains(QStringLiteral("429"), Qt::CaseInsensitive)
                || error.contains(QStringLiteral("rate limit"), Qt::CaseInsensitive)) {
                message = QObject::tr("Rate limit exceeded. Sign in for Unlimited Access");
            }
            setIndicator(QStringLiteral("error"), {}, message);
            m_hideTimer.start(message.contains(QStringLiteral("Rate limit")) ? 15000 : 2500);
            return;
        }
        const QString result = body.value(QStringLiteral("result")).toString();
        setIndicator(QStringLiteral("result"), result);
        Paste::pasteText(result);
        if (m_settings->copyResult()) {
            if (QClipboard *clipboard = QGuiApplication::clipboard())
                clipboard->setText(result);
        }
        m_hideTimer.start(1000);
    });
}

void AppController::triggerQuickPick() {
    const QString text = Selection::capture();
    m_quickPickSelection = text;
    m_quickPickQuery.clear();
    m_quickPickIndex = 0;
    m_quickPickResult.clear();
    m_quickPickError.clear();
    m_quickPickState = QStringLiteral("search");
    emit quickPickChanged();

    if (auto *window = ensureWindow(QStringLiteral("quickPickWindow"))) {
        placeQuickPick(window);
        window->show();
        window->raise();
        window->requestActivate();
    }
}

QVariantList AppController::quickPickPrompts() const {
    QVariantList filtered;
    const QString query = m_quickPickQuery.trimmed().toLower();
    for (const SlashPrompt &prompt : m_settings->slashPrompts()) {
        if (prompt.key.trimmed().isEmpty() || prompt.value.trimmed().isEmpty())
            continue;
        QString command = prompt.key.trimmed();
        if (!command.startsWith(QLatin1Char('/')))
            command.prepend(QLatin1Char('/'));
        const bool match = query.isEmpty()
            || command.toLower().contains(query)
            || prompt.value.toLower().contains(query)
            || std::any_of(prompt.aliases.begin(), prompt.aliases.end(), [&](const QString &a) {
                   return a.toLower().contains(query);
               });
        if (!match)
            continue;
        QVariantMap map;
        map.insert(QStringLiteral("key"), command);
        map.insert(QStringLiteral("value"), prompt.value);
        map.insert(QStringLiteral("aliases"), prompt.aliases);
        filtered.append(map);
    }
    return filtered;
}

void AppController::setQuickPickQuery(const QString &query) {
    if (m_quickPickQuery == query)
        return;
    m_quickPickQuery = query;
    m_quickPickIndex = 0;
    emit quickPickChanged();
}

void AppController::setQuickPickIndex(int index) {
    if (m_quickPickIndex == index)
        return;
    m_quickPickIndex = index;
    emit quickPickChanged();
}

void AppController::confirmQuickPick() {
    const QVariantList prompts = quickPickPrompts();
    QString promptValue;
    QString promptKey;
    if (!prompts.isEmpty()) {
        const int index = qBound(0, m_quickPickIndex, prompts.size() - 1);
        const QVariantMap map = prompts.at(index).toMap();
        promptKey = map.value(QStringLiteral("key")).toString();
        promptValue = map.value(QStringLiteral("value")).toString();
    } else if (!m_quickPickQuery.trimmed().isEmpty()) {
        promptKey = QStringLiteral("/custom");
        promptValue = m_quickPickQuery.trimmed();
    } else {
        return;
    }

    m_quickPickState = QStringLiteral("processing");
    m_quickPickError.clear();
    m_quickPickResult.clear();
    emit quickPickChanged();

    const QString text = m_quickPickSelection;
    m_api->complete(text, promptValue, promptKey,
                    [this](bool ok, const QJsonObject &body, const QString &error) {
        if (!ok) {
            m_quickPickState = QStringLiteral("error");
            m_quickPickError = error;
            emit quickPickChanged();
            return;
        }
        m_quickPickResult = body.value(QStringLiteral("result")).toString();
        m_quickPickState = QStringLiteral("result");
        emit quickPickChanged();
    });
}

void AppController::insertQuickPickResult() {
    const QString text = m_quickPickResult;
    hideQuickPick();
    QTimer::singleShot(80, this, [text]() { Paste::pasteText(text); });
}

void AppController::copyQuickPickResult() {
    if (QClipboard *clipboard = QGuiApplication::clipboard())
        clipboard->setText(m_quickPickResult);
    hideQuickPick();
}

void AppController::saveSettings() {
    m_settings->save();
    if (m_settings->loggedIn()) {
        m_api->patchDefaultPrompt(m_settings->defaultPrompt(), [](bool, const QJsonObject &, const QString &) {});
    }
    rebindShortcuts();
}

void AppController::rebindShortcuts() {
    m_shortcuts->bind(m_settings->globalShortcut(), m_settings->quickPickShortcut());
}
