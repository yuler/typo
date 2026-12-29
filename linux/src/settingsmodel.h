#pragma once

#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <QVariantList>

class CliRunner;

// The CLI's settings object (`typo config list`), kept in sync with
// settings.json through a file watcher. Writes go through `typo config set`.
class SettingsModel : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loaded READ loaded NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString errorCode READ errorCode NOTIFY changed)
    Q_PROPERTY(QString settingsPath READ settingsPath NOTIFY pathsChanged)
    Q_PROPERTY(QString displayPath READ displayPath NOTIFY pathsChanged)
    Q_PROPERTY(QString configDir READ configDir NOTIFY pathsChanged)
    Q_PROPERTY(QString aiProvider READ aiProvider NOTIFY changed)
    Q_PROPERTY(bool autoselect READ autoselect NOTIFY changed)
    Q_PROPERTY(bool copyResult READ copyResult NOTIFY changed)
    Q_PROPERTY(QString defaultPrompt READ defaultPrompt NOTIFY changed)
    Q_PROPERTY(QString locale READ locale NOTIFY changed)
    Q_PROPERTY(QString picker READ picker NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString ollamaModel READ ollamaModel NOTIFY changed)
    Q_PROPERTY(bool deepseekKeySet READ deepseekKeySet NOTIFY changed)
    Q_PROPERTY(QString deepseekModel READ deepseekModel NOTIFY changed)
    Q_PROPERTY(bool bailianKeySet READ bailianKeySet NOTIFY changed)
    Q_PROPERTY(QString bailianModel READ bailianModel NOTIFY changed)
    Q_PROPERTY(QString customBaseUrl READ customBaseUrl NOTIFY changed)
    Q_PROPERTY(bool customKeySet READ customKeySet NOTIFY changed)
    Q_PROPERTY(QString customModel READ customModel NOTIFY changed)
    Q_PROPERTY(bool syncHistory READ syncHistory NOTIFY changed)
    Q_PROPERTY(QVariantList slashPrompts READ slashPrompts NOTIFY changed)

public:
    explicit SettingsModel(CliRunner *cli, QObject *parent = nullptr);

    bool loaded() const { return m_loaded; }
    bool busy() const { return m_pending > 0; }
    QString error() const { return m_error; }
    QString errorCode() const { return m_errorCode; }
    QString settingsPath() const { return m_settingsPath; }
    QString displayPath() const;
    QString configDir() const { return m_configDir; }

    QString aiProvider() const { return string("ai_provider", QStringLiteral("typo")); }
    bool autoselect() const { return m_values.value(QLatin1String("autoselect")).toBool(); }
    bool copyResult() const { return m_values.value(QLatin1String("copy_result")).toBool(); }
    QString defaultPrompt() const { return string("default_prompt"); }
    QString locale() const { return string("locale", QStringLiteral("auto")); }
    QString picker() const { return string("picker"); }
    QString status() const { return string("status", QStringLiteral("auto")); }
    QString ollamaModel() const { return string("ollama_model"); }
    bool deepseekKeySet() const { return !string("deepseek_api_key").isEmpty(); }
    QString deepseekModel() const { return string("deepseek_model"); }
    bool bailianKeySet() const { return !string("bailian_api_key").isEmpty(); }
    QString bailianModel() const { return string("bailian_model"); }
    QString customBaseUrl() const { return string("custom_base_url"); }
    bool customKeySet() const { return !string("custom_api_key").isEmpty(); }
    QString customModel() const { return string("custom_model"); }
    bool syncHistory() const { return m_values.value(QLatin1String("sync_history")).toBool(true); }
    QVariantList slashPrompts() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE void set(const QString &key, const QString &value);
    Q_INVOKABLE void setBool(const QString &key, bool value);

signals:
    void changed();
    void pathsChanged();
    void busyChanged();
    void saved(const QString &key);
    void saveFailed(const QString &key, const QString &message);

private:
    QString string(const char *key, const QString &fallback = {}) const;
    void loadList();
    void write(const QString &key, const QString &value, const QJsonValue &optimistic);
    void watch();
    void setError(const QString &code, const QString &message);

    CliRunner *m_cli;
    QJsonObject m_values;
    QString m_settingsPath;
    QString m_configDir;
    QString m_error;
    QString m_errorCode;
    bool m_loaded = false;
    int m_pending = 0;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
