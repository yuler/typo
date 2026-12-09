#pragma once

#include <QObject>
#include <QPointer>

class CliJob;
class CliRunner;

// Sign-in state via `typo auth status|login|logout`.
class AuthController : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool known READ known NOTIFY changed)
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY changed)
    Q_PROPERTY(QString email READ email NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool signingIn READ signingIn NOTIFY changed)
    Q_PROPERTY(QString userCode READ userCode NOTIFY changed)
    Q_PROPERTY(QString verificationUri READ verificationUri NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString errorCode READ errorCode NOTIFY changed)

public:
    explicit AuthController(CliRunner *cli, QObject *parent = nullptr);

    bool known() const { return m_known; }
    bool loggedIn() const { return m_loggedIn; }
    QString email() const { return m_email; }
    bool busy() const { return m_busy; }
    bool signingIn() const { return !m_login.isNull(); }
    QString userCode() const { return m_userCode; }
    QString verificationUri() const { return m_verificationUri; }
    QString error() const { return m_error; }
    QString errorCode() const { return m_errorCode; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void login();
    Q_INVOKABLE void cancelLogin();
    Q_INVOKABLE void logout();

signals:
    void changed();
    void signedIn();
    void signedOut();

private:
    void setError(const QString &code, const QString &message);

    CliRunner *m_cli;
    QPointer<CliJob> m_login;
    bool m_known = false;
    bool m_loggedIn = false;
    bool m_busy = false;
    QString m_email;
    QString m_userCode;
    QString m_verificationUri;
    QString m_error;
    QString m_errorCode;
};
