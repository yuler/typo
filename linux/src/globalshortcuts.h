#pragma once

#include <QObject>
#include <QString>
#include <QDBusObjectPath>
#include <QVariantMap>

// Best-effort in-process shortcuts via the XDG Desktop Portal GlobalShortcuts
// API. On Hyprland this is often unavailable or flaky — prefer CLI binds.
class GlobalShortcuts : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY availabilityChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY availabilityChanged)

public:
    explicit GlobalShortcuts(QObject *parent = nullptr);

    bool available() const { return m_available; }
    QString statusMessage() const { return m_statusMessage; }

    Q_INVOKABLE void bind(const QString &selectionAccel, const QString &quickPickAccel);
    Q_INVOKABLE void unbind();

signals:
    void activated(const QString &id);
    void availabilityChanged();

private slots:
    void onActivated(const QDBusObjectPath &sessionHandle, const QString &shortcutId,
                     qulonglong timestamp, const QVariantMap &options);
    void onRequestResponse(uint response, const QVariantMap &results);

private:
    void setAvailable(bool available, const QString &message);
    void createSession();
    void bindOnSession();
    static QString toPortalAccelerator(const QString &qtAccel);

    bool m_available = false;
    QString m_statusMessage = QStringLiteral(
        "Prefer Hyprland binds to typo --selection / typo --quick-pick on Wayland.");
    QString m_sessionHandle;
    QString m_selectionAccel;
    QString m_quickPickAccel;
    QString m_requestPath;
};
