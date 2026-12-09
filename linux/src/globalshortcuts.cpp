#include "globalshortcuts.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QUuid>

namespace {
const char *kPortal = "org.freedesktop.portal.Desktop";
const char *kPath = "/org/freedesktop/portal/desktop";
const char *kIface = "org.freedesktop.portal.GlobalShortcuts";
}

GlobalShortcuts::GlobalShortcuts(QObject *parent) : QObject(parent) {
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(QString(), QString(), QStringLiteral("org.freedesktop.portal.GlobalShortcuts"),
                QStringLiteral("Activated"), this,
                SLOT(onActivated(QDBusObjectPath,QString,qulonglong,QVariantMap)));
}

void GlobalShortcuts::setAvailable(bool available, const QString &message) {
    m_available = available;
    m_statusMessage = message;
    emit availabilityChanged();
}

QString GlobalShortcuts::toPortalAccelerator(const QString &qtAccel) {
    QString out = qtAccel.trimmed().toUpper();
    out.replace(QStringLiteral("CONTROL"), QStringLiteral("CTRL"));
    out.replace(QStringLiteral("COMMANDORCONTROL"), QStringLiteral("CTRL"));
    out.replace(QStringLiteral("CMDORCTRL"), QStringLiteral("CTRL"));
    out.replace(QStringLiteral("META"), QStringLiteral("SUPER"));
    return out;
}

void GlobalShortcuts::bind(const QString &selectionAccel, const QString &quickPickAccel) {
    m_selectionAccel = toPortalAccelerator(selectionAccel);
    m_quickPickAccel = toPortalAccelerator(quickPickAccel);

    if (!QDBusConnection::sessionBus().isConnected()) {
        setAvailable(false, QStringLiteral(
            "No D-Bus session bus. Use Hyprland binds: typo --selection / typo --quick-pick"));
        return;
    }

    if (m_sessionHandle.isEmpty())
        createSession();
    else
        bindOnSession();
}

void GlobalShortcuts::unbind() {
    m_selectionAccel.clear();
    m_quickPickAccel.clear();
}

void GlobalShortcuts::createSession() {
    const QString token = QUuid::createUuid().toString(QUuid::WithoutBraces).remove(QLatin1Char('-'));
    QVariantMap options;
    options.insert(QStringLiteral("handle_token"), token);
    options.insert(QStringLiteral("session_handle_token"), token + QStringLiteral("_session"));

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kPortal), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("CreateSession"));
    msg << options;

    QDBusPendingCall call = QDBusConnection::sessionBus().asyncCall(msg, 3000);
    auto *watcher = new QDBusPendingCallWatcher(call, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        QDBusPendingReply<QDBusObjectPath> reply = *w;
        if (reply.isError()) {
            setAvailable(false, QStringLiteral(
                "GlobalShortcuts portal unavailable (%1). Prefer Hyprland binds to typo --selection / --quick-pick.")
                .arg(reply.error().message()));
            return;
        }
        m_requestPath = reply.value().path();
        QDBusConnection::sessionBus().connect(
            QString(), m_requestPath, QStringLiteral("org.freedesktop.portal.Request"),
            QStringLiteral("Response"), this, SLOT(onRequestResponse(uint,QVariantMap)));
        setAvailable(false, QStringLiteral("Waiting for GlobalShortcuts portal permission…"));
    });
}

void GlobalShortcuts::onRequestResponse(uint response, const QVariantMap &results) {
    if (response != 0) {
        setAvailable(false, QStringLiteral(
            "GlobalShortcuts portal request dismissed. Prefer Hyprland binds."));
        return;
    }
    const QVariant session = results.value(QStringLiteral("session_handle"));
    if (session.canConvert<QDBusObjectPath>())
        m_sessionHandle = session.value<QDBusObjectPath>().path();
    else
        m_sessionHandle = session.toString();

    if (m_sessionHandle.isEmpty()) {
        setAvailable(false, QStringLiteral("Portal returned no session handle."));
        return;
    }
    bindOnSession();
}

void GlobalShortcuts::bindOnSession() {
    if (m_sessionHandle.isEmpty())
        return;

    QVariantMap options;
    options.insert(QStringLiteral("handle_token"),
                   QUuid::createUuid().toString(QUuid::WithoutBraces).remove(QLatin1Char('-')));

    // Portal expects a(sa{sv}): array of (shortcut_id, metadata).
    QDBusArgument shortcutsArg;
    shortcutsArg.beginArray(qMetaTypeId<QVariant>());
    auto add = [&](const QString &id, const QString &description, const QString &accel) {
        QVariantMap meta;
        meta.insert(QStringLiteral("description"), description);
        meta.insert(QStringLiteral("preferred_trigger"), accel);
        shortcutsArg.beginStructure();
        shortcutsArg << id << meta;
        shortcutsArg.endStructure();
    };
    add(QStringLiteral("selection"), QStringLiteral("Typo rewrite selection"), m_selectionAccel);
    add(QStringLiteral("quick-pick"), QStringLiteral("Typo Quick Pick"), m_quickPickAccel);
    shortcutsArg.endArray();

    QDBusMessage msg = QDBusMessage::createMethodCall(
        QString::fromLatin1(kPortal), QString::fromLatin1(kPath),
        QString::fromLatin1(kIface), QStringLiteral("BindShortcuts"));
    msg << QVariant::fromValue(QDBusObjectPath(m_sessionHandle));
    msg << QVariant::fromValue(shortcutsArg);
    msg << QString();
    msg << options;

    QDBusPendingCall call = QDBusConnection::sessionBus().asyncCall(msg, 3000);
    auto *watcher = new QDBusPendingCallWatcher(call, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        QDBusPendingReply<QDBusObjectPath> reply = *w;
        if (reply.isError()) {
            setAvailable(false, QStringLiteral(
                "Could not bind global shortcuts (%1). Prefer Hyprland binds.")
                .arg(reply.error().message()));
            return;
        }
        setAvailable(true, QStringLiteral("In-process global shortcuts requested via portal."));
    });
}

void GlobalShortcuts::onActivated(const QDBusObjectPath &sessionHandle, const QString &shortcutId,
                                  qulonglong, const QVariantMap &) {
    if (!m_sessionHandle.isEmpty() && sessionHandle.path() != m_sessionHandle)
        return;
    emit activated(shortcutId);
}
