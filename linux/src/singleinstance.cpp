#include "singleinstance.h"

#include <QDataStream>

SingleInstance::SingleInstance(const QString &key, QObject *parent)
    : QObject(parent), m_key(key) {
    connect(&m_server, &QLocalServer::newConnection, this, &SingleInstance::onNewConnection);
}

bool SingleInstance::ensurePrimary() {
    QLocalServer::removeServer(m_key);
    if (!m_server.listen(m_key)) {
        // Another instance owns the socket.
        return false;
    }
    return true;
}

bool SingleInstance::sendToPrimary(const QStringList &args) {
    QLocalSocket socket;
    socket.connectToServer(m_key);
    if (!socket.waitForConnected(500))
        return false;
    QByteArray payload;
    QDataStream out(&payload, QIODevice::WriteOnly);
    out << args;
    socket.write(payload);
    socket.flush();
    socket.waitForBytesWritten(500);
    socket.disconnectFromServer();
    return true;
}

void SingleInstance::onNewConnection() {
    while (QLocalSocket *socket = m_server.nextPendingConnection()) {
        connect(socket, &QLocalSocket::readyRead, this, [this, socket]() {
            QDataStream in(socket);
            QStringList args;
            in >> args;
            emit messageReceived(args);
            socket->disconnectFromServer();
            socket->deleteLater();
        });
        connect(socket, &QLocalSocket::disconnected, socket, &QLocalSocket::deleteLater);
    }
}
