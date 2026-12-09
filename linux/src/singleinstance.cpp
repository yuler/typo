#include "singleinstance.h"

#include <QDataStream>
#include <QLocalSocket>

SingleInstance::SingleInstance(const QString &key, QObject *parent) : QObject(parent), m_key(key) {
    connect(&m_server, &QLocalServer::newConnection, this, &SingleInstance::onNewConnection);
}

bool SingleInstance::ensurePrimary() {
    {
        QLocalSocket probe;
        probe.connectToServer(m_key);
        if (probe.waitForConnected(300)) {
            probe.disconnectFromServer();
            return false;
        }
    }
    // Nobody answered: any socket file left behind is stale.
    QLocalServer::removeServer(m_key);
    m_server.setSocketOptions(QLocalServer::UserAccessOption);
    return m_server.listen(m_key);
}

bool SingleInstance::sendToPrimary(const QStringList &args) {
    QLocalSocket socket;
    socket.connectToServer(m_key);
    if (!socket.waitForConnected(500))
        return false;
    QByteArray payload;
    QDataStream out(&payload, QIODevice::WriteOnly);
    QString token = qEnvironmentVariable("XDG_ACTIVATION_TOKEN");
    if (token.isEmpty())
        token = qEnvironmentVariable("DESKTOP_STARTUP_ID");
    out << args << token;
    socket.write(payload);
    socket.flush();
    socket.waitForBytesWritten(500);
    socket.disconnectFromServer();
    return true;
}

void SingleInstance::onNewConnection() {
    while (QLocalSocket *socket = m_server.nextPendingConnection()) {
        connect(socket, &QLocalSocket::disconnected, socket, &QLocalSocket::deleteLater);
        connect(socket, &QLocalSocket::readyRead, this, [this, socket]() {
            QDataStream in(socket);
            in.startTransaction();
            QStringList args;
            QString token;
            in >> args >> token;
            if (!in.commitTransaction())
                return;
            emit messageReceived(args, token);
            socket->disconnectFromServer();
        });
    }
}
