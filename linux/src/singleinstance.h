#pragma once

#include <QLocalServer>
#include <QObject>

// One main window per user: a second launch forwards its arguments (and its
// XDG activation token) to the running instance, which raises its window.
class SingleInstance : public QObject {
    Q_OBJECT

public:
    explicit SingleInstance(const QString &key, QObject *parent = nullptr);

    // True when this process is the primary instance.
    bool ensurePrimary();
    bool sendToPrimary(const QStringList &args);

signals:
    void messageReceived(const QStringList &args, const QString &activationToken);

private:
    void onNewConnection();

    QString m_key;
    QLocalServer m_server;
};
