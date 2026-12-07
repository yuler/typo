#pragma once

#include "slashprompts.h"

#include <QObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <functional>

class QJsonArray;
class QJsonObject;

class SettingsStore;

class ApiClient : public QObject {
    Q_OBJECT

public:
    explicit ApiClient(SettingsStore *settings, QObject *parent = nullptr);

    using JsonCallback = std::function<void(bool ok, const QJsonObject &body, const QString &error)>;
    using ArrayCallback = std::function<void(bool ok, const QJsonArray &body, const QString &error)>;

    void postDeviceAuthorization(const JsonCallback &callback);
    void postDeviceToken(const QString &deviceCode, const JsonCallback &callback);
    void deleteSession(const JsonCallback &callback);
    void heartbeat(const JsonCallback &callback);
    void complete(const QString &text, const QString &prompt, const QString &promptKey,
                  const JsonCallback &callback);
    void fetchDefaultPrompt(const JsonCallback &callback);
    void fetchSlashPrompts(const ArrayCallback &callback);
    void patchDefaultPrompt(const QString &value, const JsonCallback &callback);

    QString userAgent() const;

private:
    void request(const QByteArray &method, const QString &path, const QJsonObject &body,
                 bool auth, const JsonCallback &callback);
    SettingsStore *m_settings = nullptr;
    QNetworkAccessManager m_nam;
};
