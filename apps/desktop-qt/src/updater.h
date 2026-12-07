#pragma once

#include <QObject>
#include <QNetworkAccessManager>
#include <QJsonObject>

// Sideload updater: checks the shared GitHub Releases latest.json feed,
// downloads the Qt Linux artifact, verifies the minisign signature with the
// same public key as the Tauri desktop, installs beside the running binary,
// and relaunches. Pacman/omarchy installs are detected and skipped.
class Updater : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString availableVersion READ availableVersion NOTIFY changed)
    Q_PROPERTY(QString notes READ notes NOTIFY changed)
    Q_PROPERTY(double progress READ progress NOTIFY changed)
    Q_PROPERTY(bool updateAvailable READ updateAvailable NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool managedInstall READ managedInstall NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit Updater(QObject *parent = nullptr);

    QString status() const { return m_status; }
    QString availableVersion() const { return m_availableVersion; }
    QString notes() const { return m_notes; }
    double progress() const { return m_progress; }
    bool updateAvailable() const { return m_updateAvailable; }
    bool busy() const { return m_busy; }
    bool managedInstall() const { return m_managedInstall; }
    QString error() const { return m_error; }

    Q_INVOKABLE void check();
    Q_INVOKABLE void downloadAndInstall();
    Q_INVOKABLE void ignoreAvailable();
    Q_INVOKABLE void dismiss();

    static QString feedUrl();
    static QString publicKey();
    static QString platformKey();
    static bool isManagedInstall();
    static int compareVersions(const QString &a, const QString &b);

signals:
    void changed();
    void finishedRelaunch();

private:
    void setStatus(const QString &status);
    void fail(const QString &error);
    void applyIgnored();
    QString ignoredVersion() const;
    void setIgnoredVersion(const QString &version);
    QString installRoot() const;
    bool verifyMinisign(const QString &filePath, const QByteArray &signatureBytes) const;
    bool extractAndReplace(const QString &archivePath);
    void relaunchFrom(const QString &binaryPath);

    QNetworkAccessManager m_nam;
    QString m_status = QStringLiteral("idle");
    QString m_availableVersion;
    QString m_notes;
    QString m_downloadUrl;
    QString m_signatureB64;
    QString m_error;
    double m_progress = 0;
    bool m_updateAvailable = false;
    bool m_busy = false;
    bool m_managedInstall = false;
};
