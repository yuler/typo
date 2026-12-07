#pragma once

#include <QObject>
#include <QTimer>

class ApiClient;
class SettingsStore;

class AuthManager : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString userCode READ userCode NOTIFY statusChanged)
    Q_PROPERTY(QString verificationUri READ verificationUri NOTIFY statusChanged)
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY statusChanged)
    Q_PROPERTY(QString email READ email NOTIFY statusChanged)

public:
    AuthManager(ApiClient *api, SettingsStore *settings, QObject *parent = nullptr);

    QString status() const { return m_status; }
    QString userCode() const { return m_userCode; }
    QString verificationUri() const { return m_verificationUri; }
    bool loggedIn() const;
    QString email() const;

    Q_INVOKABLE void login();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void logout();
    Q_INVOKABLE void openVerificationUri();
    void syncPromptsFromServer();

signals:
    void statusChanged();
    void promptsSynced();

private:
    void poll();
    void setStatus(const QString &status);

    ApiClient *m_api = nullptr;
    SettingsStore *m_settings = nullptr;
    QTimer m_pollTimer;
    QString m_status = QStringLiteral("idle");
    QString m_deviceCode;
    QString m_userCode;
    QString m_verificationUri;
    int m_intervalSec = 5;
    qint64 m_expiresAtMs = 0;
};
