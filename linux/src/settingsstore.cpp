#include "settingsstore.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QVariantMap>

SettingsStore::SettingsStore(QObject *parent) : QObject(parent) {
    load();
}

QString SettingsStore::settingsPath() const {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/settings.json");
}

QString SettingsStore::authPath() const {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/auth.json");
}

void SettingsStore::load() {
    QFile settingsFile(settingsPath());
    if (settingsFile.open(QIODevice::ReadOnly)) {
        const QJsonObject obj = QJsonDocument::fromJson(settingsFile.readAll()).object();
        m_globalShortcut = obj.value(QStringLiteral("global_shortcut")).toString(m_globalShortcut);
        m_quickPickShortcut = obj.value(QStringLiteral("quick_pick_shortcut")).toString(m_quickPickShortcut);
        m_defaultPrompt = obj.value(QStringLiteral("default_prompt")).toString();
        m_copyResult = obj.value(QStringLiteral("copy_result")).toBool(false);
        m_pinIndicator = obj.value(QStringLiteral("pin_indicator")).toBool(false);
        m_slashPrompts.clear();
        const QJsonArray prompts = obj.value(QStringLiteral("slash_prompts")).toArray();
        for (const QJsonValue &value : prompts)
            m_slashPrompts.append(SlashPrompt::fromJson(value.toObject()));
    }

    QFile authFile(authPath());
    if (authFile.open(QIODevice::ReadOnly)) {
        const QJsonObject obj = QJsonDocument::fromJson(authFile.readAll()).object();
        m_accessToken = obj.value(QStringLiteral("access_token")).toString();
        m_email = obj.value(QStringLiteral("email")).toString();
    }
}

void SettingsStore::saveSettings() {
    QJsonObject obj;
    obj.insert(QStringLiteral("global_shortcut"), m_globalShortcut);
    obj.insert(QStringLiteral("quick_pick_shortcut"), m_quickPickShortcut);
    obj.insert(QStringLiteral("default_prompt"), m_defaultPrompt);
    obj.insert(QStringLiteral("copy_result"), m_copyResult);
    obj.insert(QStringLiteral("pin_indicator"), m_pinIndicator);
    QJsonArray prompts;
    for (const SlashPrompt &prompt : m_slashPrompts)
        prompts.append(prompt.toJson());
    obj.insert(QStringLiteral("slash_prompts"), prompts);

    QFile file(settingsPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void SettingsStore::saveAuth() {
    QJsonObject obj;
    obj.insert(QStringLiteral("access_token"), m_accessToken);
    obj.insert(QStringLiteral("email"), m_email);
    QFile file(authPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void SettingsStore::save() {
    saveSettings();
    saveAuth();
}

void SettingsStore::setGlobalShortcut(const QString &value) {
    if (m_globalShortcut == value)
        return;
    m_globalShortcut = value;
    emit changed();
}

void SettingsStore::setQuickPickShortcut(const QString &value) {
    if (m_quickPickShortcut == value)
        return;
    m_quickPickShortcut = value;
    emit changed();
}

void SettingsStore::setDefaultPrompt(const QString &value) {
    if (m_defaultPrompt == value)
        return;
    m_defaultPrompt = value;
    emit changed();
}

void SettingsStore::setCopyResult(bool value) {
    if (m_copyResult == value)
        return;
    m_copyResult = value;
    emit changed();
}

void SettingsStore::setPinIndicator(bool value) {
    if (m_pinIndicator == value)
        return;
    m_pinIndicator = value;
    emit changed();
}

void SettingsStore::setSlashPrompts(const QVector<SlashPrompt> &prompts) {
    m_slashPrompts = prompts;
    emit changed();
}

void SettingsStore::setAuth(const QString &token, const QString &email) {
    m_accessToken = token;
    m_email = email;
    saveAuth();
    emit authChanged();
}

void SettingsStore::clearAuth() {
    m_accessToken.clear();
    m_email.clear();
    saveAuth();
    emit authChanged();
}

QVariantList SettingsStore::slashPromptList() const {
    QVariantList list;
    for (const SlashPrompt &prompt : m_slashPrompts) {
        QVariantMap map;
        map.insert(QStringLiteral("id"), prompt.id);
        map.insert(QStringLiteral("key"), prompt.key);
        map.insert(QStringLiteral("value"), prompt.value);
        map.insert(QStringLiteral("aliases"), prompt.aliases);
        list.append(map);
    }
    return list;
}
