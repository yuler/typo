#include "authcontroller.h"

#include "clirunner.h"

#include <QJsonObject>

namespace {
// Device codes expire server-side; the CLI ends the flow itself, this is a backstop.
constexpr int LoginTimeoutMs = 20 * 60 * 1000;
}

AuthController::AuthController(CliRunner *cli, QObject *parent) : QObject(parent), m_cli(cli) {}

void AuthController::refresh() {
    m_busy = true;
    emit changed();
    m_cli->call({QStringLiteral("auth"), QStringLiteral("status")}, this, [this](const CliResult &r) {
        m_busy = false;
        if (!r.ok) {
            setError(r.errorCode, r.errorMessage);
            return;
        }
        const QJsonObject status = r.data.toObject();
        const bool wasLoggedIn = m_loggedIn;
        m_known = true;
        m_loggedIn = status.value(QLatin1String("logged_in")).toBool();
        m_email = status.value(QLatin1String("email")).toString();
        m_error.clear();
        m_errorCode.clear();
        emit changed();
        if (m_loggedIn && !wasLoggedIn)
            emit signedIn();
    });
}

void AuthController::login() {
    if (m_login)
        return;
    m_userCode.clear();
    m_verificationUri.clear();
    m_error.clear();
    m_errorCode.clear();
    CliJob *job = m_cli->start({QStringLiteral("auth"), QStringLiteral("login")}, LoginTimeoutMs);
    m_login = job;
    emit changed();

    connect(job, &CliJob::event, this, [this](const QJsonObject &event) {
        const QString name = event.value(QLatin1String("event")).toString();
        if (name == QLatin1String("code")) {
            m_userCode = event.value(QLatin1String("user_code")).toString();
            m_verificationUri = event.value(QLatin1String("verification_uri")).toString();
            emit changed();
        } else if (name == QLatin1String("authenticated")) {
            m_loggedIn = true;
            m_known = true;
            m_email = event.value(QLatin1String("email")).toString();
            emit changed();
        }
    });
    connect(job, &CliJob::finished, this, [this](const CliResult &r) {
        m_login.clear();
        m_userCode.clear();
        m_verificationUri.clear();
        if (!r.ok && r.errorCode != QLatin1String("cancelled"))
            setError(r.errorCode, r.errorMessage);
        emit changed();
        if (r.ok && m_loggedIn)
            emit signedIn();
    });
}

void AuthController::cancelLogin() {
    if (m_login)
        m_login->cancel();
}

void AuthController::logout() {
    m_busy = true;
    emit changed();
    m_cli->call({QStringLiteral("auth"), QStringLiteral("logout")}, this, [this](const CliResult &r) {
        m_busy = false;
        if (!r.ok) {
            setError(r.errorCode, r.errorMessage);
            return;
        }
        m_loggedIn = false;
        m_email.clear();
        emit changed();
        emit signedOut();
    });
}

void AuthController::setError(const QString &code, const QString &message) {
    m_errorCode = code;
    m_error = message;
    emit changed();
}
