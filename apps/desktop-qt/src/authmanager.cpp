#include "authmanager.h"
#include "apiclient.h"
#include "settingsstore.h"

#include <QDesktopServices>
#include <QJsonArray>
#include <QJsonObject>
#include <QUrl>
#include <QDateTime>

AuthManager::AuthManager(ApiClient *api, SettingsStore *settings, QObject *parent)
    : QObject(parent), m_api(api), m_settings(settings) {
    m_pollTimer.setSingleShot(true);
    connect(&m_pollTimer, &QTimer::timeout, this, &AuthManager::poll);
    connect(m_settings, &SettingsStore::authChanged, this, &AuthManager::statusChanged);
}

bool AuthManager::loggedIn() const {
    return m_settings && m_settings->loggedIn();
}

QString AuthManager::email() const {
    return m_settings ? m_settings->email() : QString();
}

void AuthManager::setStatus(const QString &status) {
    if (m_status == status)
        return;
    m_status = status;
    emit statusChanged();
}

void AuthManager::login() {
    cancel();
    setStatus(QStringLiteral("authorizing"));
    m_api->postDeviceAuthorization([this](bool ok, const QJsonObject &body, const QString &error) {
        if (!ok) {
            qWarning("device authorization failed: %s", qPrintable(error));
            setStatus(QStringLiteral("error"));
            return;
        }
        m_deviceCode = body.value(QStringLiteral("device_code")).toString();
        m_userCode = body.value(QStringLiteral("user_code")).toString();
        m_verificationUri = body.value(QStringLiteral("verification_uri")).toString();
        m_intervalSec = body.value(QStringLiteral("interval")).toInt(5);
        const int expiresIn = body.value(QStringLiteral("expires_in")).toInt(900);
        m_expiresAtMs = QDateTime::currentMSecsSinceEpoch() + expiresIn * 1000LL;
        emit statusChanged();
        openVerificationUri();
        m_pollTimer.start(m_intervalSec * 1000);
    });
}

void AuthManager::poll() {
    if (QDateTime::currentMSecsSinceEpoch() >= m_expiresAtMs) {
        setStatus(QStringLiteral("error"));
        return;
    }
    m_api->postDeviceToken(m_deviceCode, [this](bool ok, const QJsonObject &body, const QString &error) {
        if (ok && body.contains(QStringLiteral("access_token"))) {
            const QString token = body.value(QStringLiteral("access_token")).toString();
            const QJsonObject identity = body.value(QStringLiteral("identity")).toObject();
            const QString email = identity.value(QStringLiteral("email")).toString();
            m_settings->setAuth(token, email);
            setStatus(QStringLiteral("success"));
            syncPromptsFromServer();
            return;
        }

        if (error == QLatin1String("authorization_pending")) {
            m_pollTimer.start(m_intervalSec * 1000);
            return;
        }
        if (error == QLatin1String("slow_down")) {
            m_intervalSec += 5;
            m_pollTimer.start(m_intervalSec * 1000);
            return;
        }
        if (error == QLatin1String("expired_token")) {
            setStatus(QStringLiteral("error"));
            return;
        }
        setStatus(QStringLiteral("error"));
    });
}

void AuthManager::cancel() {
    m_pollTimer.stop();
    m_deviceCode.clear();
    m_userCode.clear();
    m_verificationUri.clear();
    setStatus(QStringLiteral("idle"));
}

void AuthManager::logout() {
    m_api->deleteSession([this](bool, const QJsonObject &, const QString &) {
        m_settings->clearAuth();
        cancel();
    });
}

void AuthManager::openVerificationUri() {
    if (!m_verificationUri.isEmpty())
        QDesktopServices::openUrl(QUrl(m_verificationUri));
}

void AuthManager::syncPromptsFromServer() {
    if (!m_settings->loggedIn())
        return;
    m_api->fetchDefaultPrompt([this](bool ok, const QJsonObject &body, const QString &) {
        if (ok) {
            const QString value = body.value(QStringLiteral("value")).toString();
            if (!value.isEmpty())
                m_settings->setDefaultPrompt(value);
        }
        m_api->fetchSlashPrompts([this](bool ok, const QJsonArray &arr, const QString &) {
            if (ok) {
                QVector<SlashPrompt> prompts;
                for (const QJsonValue &value : arr)
                    prompts.append(SlashPrompt::fromJson(value.toObject()));
                m_settings->setSlashPrompts(prompts);
                m_settings->save();
            }
            emit promptsSynced();
        });
    });
}
