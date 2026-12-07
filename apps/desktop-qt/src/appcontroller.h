#pragma once

#include <QObject>
#include <QVariantList>
#include <QQmlApplicationEngine>
#include <QTimer>
#include <QPoint>

class ApiClient;
class AuthManager;
class GlobalShortcuts;
class SettingsStore;
class SystemTheme;
class Translator;
class QWindow;
class QQuickWindow;

class AppController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString indicatorState READ indicatorState NOTIFY indicatorChanged)
    Q_PROPERTY(QString indicatorText READ indicatorText NOTIFY indicatorChanged)
    Q_PROPERTY(QString indicatorError READ indicatorError NOTIFY indicatorChanged)
    Q_PROPERTY(QString indicatorCommand READ indicatorCommand NOTIFY indicatorChanged)
    Q_PROPERTY(bool darkMode READ darkMode NOTIFY themeChanged)
    Q_PROPERTY(qreal textScale READ textScale NOTIFY themeChanged)
    Q_PROPERTY(QString quickPickState READ quickPickState NOTIFY quickPickChanged)
    Q_PROPERTY(QString quickPickSelection READ quickPickSelection NOTIFY quickPickChanged)
    Q_PROPERTY(QString quickPickResult READ quickPickResult NOTIFY quickPickChanged)
    Q_PROPERTY(QString quickPickError READ quickPickError NOTIFY quickPickChanged)
    Q_PROPERTY(QString quickPickQuery READ quickPickQuery WRITE setQuickPickQuery NOTIFY quickPickChanged)
    Q_PROPERTY(int quickPickIndex READ quickPickIndex WRITE setQuickPickIndex NOTIFY quickPickChanged)
    Q_PROPERTY(QVariantList quickPickPrompts READ quickPickPrompts NOTIFY quickPickChanged)
    Q_PROPERTY(QString version READ version CONSTANT)

public:
    AppController(SettingsStore *settings, ApiClient *api, AuthManager *auth,
                  GlobalShortcuts *shortcuts, SystemTheme *theme, Translator *translator,
                  QObject *parent = nullptr);

    void setEngine(QQmlApplicationEngine *engine);
    void handleCli(const QStringList &args);

    QString indicatorState() const { return m_indicatorState; }
    QString indicatorText() const { return m_indicatorText; }
    QString indicatorError() const { return m_indicatorError; }
    QString indicatorCommand() const { return m_indicatorCommand; }
    bool darkMode() const;
    qreal textScale() const;
    QString quickPickState() const { return m_quickPickState; }
    QString quickPickSelection() const { return m_quickPickSelection; }
    QString quickPickResult() const { return m_quickPickResult; }
    QString quickPickError() const { return m_quickPickError; }
    QString quickPickQuery() const { return m_quickPickQuery; }
    int quickPickIndex() const { return m_quickPickIndex; }
    QVariantList quickPickPrompts() const;
    QString version() const { return QStringLiteral(TYPO_VERSION); }

    void setQuickPickQuery(const QString &query);
    void setQuickPickIndex(int index);

    Q_INVOKABLE void showSettings();
    Q_INVOKABLE void hideSettings();
    Q_INVOKABLE void triggerSelection();
    Q_INVOKABLE void triggerQuickPick();
    Q_INVOKABLE void hideIndicator();
    Q_INVOKABLE void hideQuickPick();
    Q_INVOKABLE void confirmQuickPick();
    Q_INVOKABLE void insertQuickPickResult();
    Q_INVOKABLE void copyQuickPickResult();
    Q_INVOKABLE void saveSettings();
    Q_INVOKABLE void rebindShortcuts();

signals:
    void indicatorChanged();
    void themeChanged();
    void quickPickChanged();

private:
    QQuickWindow *ensureWindow(const QString &objectName);
    void placeIndicator(QQuickWindow *window);
    void placeQuickPick(QQuickWindow *window);
    void runSelectionPipeline(const QString &text);
    void setIndicator(const QString &state, const QString &text = {}, const QString &error = {},
                      const QString &command = {});
    QPoint cursorPos() const;

    SettingsStore *m_settings = nullptr;
    ApiClient *m_api = nullptr;
    AuthManager *m_auth = nullptr;
    GlobalShortcuts *m_shortcuts = nullptr;
    SystemTheme *m_theme = nullptr;
    Translator *m_translator = nullptr;
    QQmlApplicationEngine *m_engine = nullptr;

    QString m_indicatorState = QStringLiteral("idle");
    QString m_indicatorText;
    QString m_indicatorError;
    QString m_indicatorCommand;
    bool m_processing = false;

    QString m_quickPickState = QStringLiteral("hidden");
    QString m_quickPickSelection;
    QString m_quickPickResult;
    QString m_quickPickError;
    QString m_quickPickQuery;
    int m_quickPickIndex = 0;

    QTimer m_hideTimer;
};
