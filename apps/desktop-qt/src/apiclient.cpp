#include "apiclient.h"
#include "settingsstore.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QJsonDocument>
#include <QNetworkRequest>
#include <QUrl>

ApiClient::ApiClient(SettingsStore *settings, QObject *parent)
    : QObject(parent), m_settings(settings) {}

QString ApiClient::userAgent() const {
    return QStringLiteral("Typo Desktop/%1 (Linux; Qt)").arg(QStringLiteral(TYPO_VERSION));
}

void ApiClient::request(const QByteArray &method, const QString &path, const QJsonObject &body,
                        bool auth, const JsonCallback &callback) {
    QNetworkRequest req{QUrl(QStringLiteral(TYPO_API_BASE_URL) + path)};
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setHeader(QNetworkRequest::UserAgentHeader, userAgent());
    if (auth && m_settings && !m_settings->accessToken().isEmpty()) {
        req.setRawHeader("Authorization",
                         QByteArray("Bearer ") + m_settings->accessToken().toUtf8());
    }

    QNetworkReply *reply = nullptr;
    const QByteArray payload = body.isEmpty() ? QByteArray()
                                              : QJsonDocument(body).toJson(QJsonDocument::Compact);
    if (method == "GET")
        reply = m_nam.get(req);
    else if (method == "POST")
        reply = m_nam.post(req, payload);
    else if (method == "PATCH")
        reply = m_nam.sendCustomRequest(req, "PATCH", payload);
    else if (method == "DELETE")
        reply = m_nam.sendCustomRequest(req, "DELETE", payload);
    else {
        if (callback)
            callback(false, {}, QStringLiteral("Unsupported method"));
        return;
    }

    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QByteArray raw = reply->readAll();
        QJsonParseError err;
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &err);
        QJsonObject obj = doc.isObject() ? doc.object() : QJsonObject{};

        if (reply->error() != QNetworkReply::NoError && status == 0) {
            if (callback)
                callback(false, obj, reply->errorString());
            return;
        }

        if (status >= 200 && status < 300) {
            if (callback)
                callback(true, obj, {});
            return;
        }

        const QString message = obj.value(QStringLiteral("error")).toString(
            QStringLiteral("HTTP %1").arg(status));
        if (callback)
            callback(false, obj, message);
    });
}

void ApiClient::postDeviceAuthorization(const JsonCallback &callback) {
    request("POST", QStringLiteral("/api/v1/device/authorization"), {}, false, callback);
}

void ApiClient::postDeviceToken(const QString &deviceCode, const JsonCallback &callback) {
    QJsonObject body{{QStringLiteral("device_code"), deviceCode}};
    request("POST", QStringLiteral("/api/v1/device/token"), body, false, callback);
}

void ApiClient::deleteSession(const JsonCallback &callback) {
    request("DELETE", QStringLiteral("/api/v1/session"), {}, true, callback);
}

void ApiClient::heartbeat(const JsonCallback &callback) {
    request("GET", QStringLiteral("/api/v1/session/heartbeat"), {}, true, callback);
}

void ApiClient::complete(const QString &text, const QString &prompt, const QString &promptKey,
                         const JsonCallback &callback) {
    QJsonObject body{
        {QStringLiteral("text"), text},
        {QStringLiteral("prompt"), prompt},
        {QStringLiteral("prompt_key"), promptKey.isEmpty() ? QStringLiteral("/default") : promptKey},
    };
    request("POST", QStringLiteral("/api/v1/completions"), body, true, callback);
}

void ApiClient::fetchDefaultPrompt(const JsonCallback &callback) {
    request("GET", QStringLiteral("/api/v1/default_prompt"), {}, true, callback);
}

void ApiClient::fetchSlashPrompts(const ArrayCallback &callback) {
    QNetworkRequest req{QUrl(QStringLiteral(TYPO_API_BASE_URL) + QStringLiteral("/api/v1/slash_prompts"))};
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setHeader(QNetworkRequest::UserAgentHeader, userAgent());
    if (m_settings && !m_settings->accessToken().isEmpty()) {
        req.setRawHeader("Authorization",
                         QByteArray("Bearer ") + m_settings->accessToken().toUtf8());
    }
    QNetworkReply *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [reply, callback]() {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QByteArray raw = reply->readAll();
        const QJsonDocument doc = QJsonDocument::fromJson(raw);
        if (status >= 200 && status < 300 && doc.isArray()) {
            if (callback)
                callback(true, doc.array(), {});
            return;
        }
        QString message = QStringLiteral("HTTP %1").arg(status);
        if (doc.isObject())
            message = doc.object().value(QStringLiteral("error")).toString(message);
        if (callback)
            callback(false, {}, message);
    });
}

void ApiClient::patchDefaultPrompt(const QString &value, const JsonCallback &callback) {
    QJsonObject body{{QStringLiteral("default_prompt"), QJsonObject{{QStringLiteral("value"), value}}}};
    request("PATCH", QStringLiteral("/api/v1/default_prompt"), body, true, callback);
}
