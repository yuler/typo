#include "settingsmodel.h"

#include "clirunner.h"

#include <QDir>
#include <QFileInfo>
#include <QJsonArray>

SettingsModel::SettingsModel(CliRunner *cli, QObject *parent) : QObject(parent), m_cli(cli) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(150);
    connect(&m_debounce, &QTimer::timeout, this, [this]() {
        watch();
        loadList();
    });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_debounce, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        // Atomic saves replace the file, which drops it from the watch list.
        if (!m_settingsPath.isEmpty() && !m_watcher.files().contains(m_settingsPath)
            && QFileInfo::exists(m_settingsPath))
            m_debounce.start();
    });
}

QString SettingsModel::displayPath() const {
    const QString home = QDir::homePath();
    if (!home.isEmpty() && m_settingsPath.startsWith(home + QLatin1Char('/')))
        return QLatin1Char('~') + m_settingsPath.mid(home.size());
    return m_settingsPath;
}

QString SettingsModel::string(const char *key, const QString &fallback) const {
    const QJsonValue value = m_values.value(QLatin1String(key));
    return value.isString() ? value.toString() : fallback;
}

QVariantList SettingsModel::slashPrompts() const {
    return m_values.value(QLatin1String("slash_prompts")).toArray().toVariantList();
}

void SettingsModel::reload() {
    if (!m_settingsPath.isEmpty()) {
        loadList();
        return;
    }
    m_cli->call({QStringLiteral("config"), QStringLiteral("path")}, this, [this](const CliResult &r) {
        if (!r.ok) {
            setError(r.errorCode, r.errorMessage);
            return;
        }
        const QJsonObject paths = r.data.toObject();
        m_settingsPath = paths.value(QLatin1String("settings")).toString();
        m_configDir = paths.value(QLatin1String("dir")).toString();
        emit pathsChanged();
        watch();
        loadList();
    });
}

void SettingsModel::loadList() {
    m_cli->call({QStringLiteral("config"), QStringLiteral("list")}, this, [this](const CliResult &r) {
        if (!r.ok) {
            setError(r.errorCode, r.errorMessage);
            return;
        }
        m_values = r.data.toObject();
        m_loaded = true;
        m_error.clear();
        m_errorCode.clear();
        emit changed();
    });
}

void SettingsModel::watch() {
    if (m_settingsPath.isEmpty())
        return;
    const QString dir = QFileInfo(m_settingsPath).absolutePath();
    if (QFileInfo::exists(dir) && !m_watcher.directories().contains(dir))
        m_watcher.addPath(dir);
    if (QFileInfo::exists(m_settingsPath) && !m_watcher.files().contains(m_settingsPath))
        m_watcher.addPath(m_settingsPath);
}

void SettingsModel::set(const QString &key, const QString &value) {
    if (key == QLatin1String("deepseek_api_key") || key == QLatin1String("bailian_api_key")
        || key == QLatin1String("custom_api_key"))
        write(key, value, value.isEmpty() ? QString() : QStringLiteral("***"));
    else
        write(key, value, value);
}

void SettingsModel::setBool(const QString &key, bool value) {
    write(key, value ? QStringLiteral("true") : QStringLiteral("false"), value);
}

void SettingsModel::write(const QString &key, const QString &value, const QJsonValue &optimistic) {
    // Optimistic so toggles respond instantly; the reload afterwards restores the truth.
    m_values.insert(key, optimistic);
    emit changed();

    ++m_pending;
    emit busyChanged();
    m_cli->call({QStringLiteral("config"), QStringLiteral("set"), key, value}, this,
                [this, key](const CliResult &r) {
                    --m_pending;
                    emit busyChanged();
                    if (r.ok)
                        emit saved(key);
                    else
                        emit saveFailed(key, r.errorMessage);
                    loadList();
                });
}

void SettingsModel::setError(const QString &code, const QString &message) {
    m_errorCode = code;
    m_error = message;
    emit changed();
}
