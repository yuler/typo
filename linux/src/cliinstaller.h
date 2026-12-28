#pragma once

#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QPointer>
#include <QUrl>

// Downloads, SHA-256 verifies, and installs the `typo` CLI binary into ~/.local/bin/typo.
class CliInstaller : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool installing READ installing NOTIFY stateChanged)
    Q_PROPERTY(double progress READ progress NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString errorText READ errorText NOTIFY stateChanged)

public:
    explicit CliInstaller(QObject *parent = nullptr);

    bool installing() const { return m_installing; }
    double progress() const { return m_progress; }
    QString statusText() const { return m_statusText; }
    QString errorText() const { return m_errorText; }

    static QString targetTriple();
    static QString defaultInstallDir();

    Q_INVOKABLE void install(const QString &version = QString());

signals:
    void stateChanged();
    void installed(const QString &path);

private:
    void startNextCandidate();
    void handleArchiveReply(QNetworkReply *reply);
    void fetchChecksum(const QByteArray &archiveData, const QString &baseUrl);
    void finishInstall(const QByteArray &archiveData, const QString &expectedSha256);
    void setFailed(const QString &message);
    void setInstallingState(bool installing, double progress, const QString &status, const QString &error = QString());

    QNetworkAccessManager m_network;
    QPointer<QNetworkReply> m_activeReply;
    QStringList m_candidateBaseUrls;
    QString m_archiveName;
    bool m_installing = false;
    double m_progress = -1.0;
    QString m_statusText;
    QString m_errorText;
};
