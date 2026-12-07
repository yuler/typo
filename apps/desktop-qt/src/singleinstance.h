#pragma once

#include <QObject>
#include <QLocalServer>
#include <QLocalSocket>

// Second process sends CLI flags to the resident instance.
class SingleInstance : public QObject {
    Q_OBJECT

public:
    explicit SingleInstance(const QString &key, QObject *parent = nullptr);

    // Returns true when this process is the primary instance.
    bool ensurePrimary();
    // Send a command line to an already-running primary instance.
    bool sendToPrimary(const QStringList &args);

signals:
    void messageReceived(const QStringList &args);

private:
    void onNewConnection();

    QString m_key;
    QLocalServer m_server;
};
