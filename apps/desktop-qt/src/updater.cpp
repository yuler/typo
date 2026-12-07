#include "updater.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTemporaryDir>
#include <QUrl>
#include <QVersionNumber>

namespace {
constexpr auto kFeed = "https://github.com/yuler/typo/releases/latest/download/latest.json";
// Same minisign public key as apps/desktop/src-tauri/tauri.conf.json (decoded).
constexpr auto kPubKey = "RWQi4iQ6gLoiuAJHBHgrg0nNk/3aVcYokZ+2klwObacRlnqoc8jx1lPQ";
}

Updater::Updater(QObject *parent) : QObject(parent) {
    m_managedInstall = isManagedInstall();
}

QString Updater::feedUrl() { return QString::fromLatin1(kFeed); }
QString Updater::publicKey() { return QString::fromLatin1(kPubKey); }

QString Updater::platformKey() {
#if defined(Q_PROCESSOR_ARM)
    return QStringLiteral("linux-aarch64-qt");
#else
    return QStringLiteral("linux-x86_64-qt");
#endif
}

bool Updater::isManagedInstall() {
    const QString path = QCoreApplication::applicationFilePath();
    return path.startsWith(QLatin1String("/usr/"))
        || path.startsWith(QLatin1String("/app/"))
        || qEnvironmentVariableIsSet("TYPO_MANAGED_INSTALL");
}

int Updater::compareVersions(const QString &a, const QString &b) {
    const auto va = QVersionNumber::fromString(a.startsWith(QLatin1Char('v')) ? a.mid(1) : a);
    const auto vb = QVersionNumber::fromString(b.startsWith(QLatin1Char('v')) ? b.mid(1) : b);
    return QVersionNumber::compare(va, vb);
}

void Updater::setStatus(const QString &status) {
    m_status = status;
    emit changed();
}

void Updater::fail(const QString &error) {
    m_error = error;
    m_busy = false;
    m_status = QStringLiteral("error");
    emit changed();
}

QString Updater::ignoredVersion() const {
    const QString path = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
        + QStringLiteral("/updater.json");
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    return QJsonDocument::fromJson(file.readAll()).object().value(QStringLiteral("ignored_version")).toString();
}

void Updater::setIgnoredVersion(const QString &version) {
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    QFile file(dir + QStringLiteral("/updater.json"));
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return;
    QJsonObject obj{{QStringLiteral("ignored_version"), version}};
    file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
}

void Updater::ignoreAvailable() {
    if (!m_availableVersion.isEmpty())
        setIgnoredVersion(m_availableVersion);
    m_updateAvailable = false;
    setStatus(QStringLiteral("ignored"));
}

void Updater::dismiss() {
    m_updateAvailable = false;
    m_error.clear();
    setStatus(QStringLiteral("idle"));
}

void Updater::check() {
    if (m_busy)
        return;
    m_error.clear();
    m_busy = true;
    setStatus(QStringLiteral("checking"));

    if (m_managedInstall) {
        m_busy = false;
        m_updateAvailable = false;
        setStatus(QStringLiteral("managed"));
        return;
    }

    QNetworkRequest req{QUrl(feedUrl())};
    req.setHeader(QNetworkRequest::UserAgentHeader,
                  QStringLiteral("Typo Desktop/%1 (Linux; Qt-Updater)").arg(QStringLiteral(TYPO_VERSION)));
    QNetworkReply *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            fail(reply->errorString());
            return;
        }
        const QJsonObject root = QJsonDocument::fromJson(reply->readAll()).object();
        const QString version = root.value(QStringLiteral("version")).toString();
        const QJsonObject platforms = root.value(QStringLiteral("platforms")).toObject();
        const QJsonObject platform = platforms.value(platformKey()).toObject();
        if (version.isEmpty() || platform.isEmpty()) {
            m_busy = false;
            m_updateAvailable = false;
            setStatus(QStringLiteral("up-to-date"));
            return;
        }
        if (compareVersions(version, QStringLiteral(TYPO_VERSION)) <= 0) {
            m_busy = false;
            m_updateAvailable = false;
            setStatus(QStringLiteral("up-to-date"));
            return;
        }
        if (ignoredVersion() == version) {
            m_busy = false;
            m_updateAvailable = false;
            setStatus(QStringLiteral("ignored"));
            return;
        }
        m_availableVersion = version;
        m_notes = root.value(QStringLiteral("notes")).toString();
        m_downloadUrl = platform.value(QStringLiteral("url")).toString();
        m_signatureB64 = platform.value(QStringLiteral("signature")).toString();
        m_updateAvailable = !m_downloadUrl.isEmpty() && !m_signatureB64.isEmpty();
        m_busy = false;
        setStatus(m_updateAvailable ? QStringLiteral("available") : QStringLiteral("up-to-date"));
    });
}

QString Updater::installRoot() const {
    return QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation)
        + QStringLiteral("/sideload");
}

bool Updater::verifyMinisign(const QString &filePath, const QByteArray &signatureBytes) const {
    QTemporaryDir dir;
    if (!dir.isValid())
        return false;
    const QString sigPath = dir.path() + QStringLiteral("/artifact.sig");
    QFile sig(sigPath);
    if (!sig.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    sig.write(signatureBytes);
    sig.close();

    QProcess process;
    process.start(QStringLiteral("minisign"),
                  {QStringLiteral("-Vm"), filePath,
                   QStringLiteral("-x"), sigPath,
                   QStringLiteral("-P"), publicKey()});
    if (!process.waitForFinished(15000))
        return false;
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

bool Updater::extractAndReplace(const QString &archivePath) {
    const QString root = installRoot();
    QDir().mkpath(root);
    QProcess tar;
    tar.setWorkingDirectory(root);
    tar.start(QStringLiteral("tar"), {QStringLiteral("-xzf"), archivePath, QStringLiteral("-C"), root});
    if (!tar.waitForFinished(60000) || tar.exitCode() != 0)
        return false;

    const QString binary = root + QStringLiteral("/typo");
    if (!QFile::exists(binary)) {
        // Allow nested typo/typo layout from the package script.
        const QString nested = root + QStringLiteral("/typo-qt/typo");
        if (QFile::exists(nested)) {
            QFile::remove(binary);
            return QFile::rename(nested, binary) || QFile::copy(nested, binary);
        }
        return false;
    }
    QFile::setPermissions(binary, QFile::permissions(binary) | QFileDevice::ExeUser | QFileDevice::ExeGroup | QFileDevice::ExeOther);
    return true;
}

void Updater::relaunchFrom(const QString &binaryPath) {
    QProcess::startDetached(binaryPath, {});
    emit finishedRelaunch();
    QCoreApplication::quit();
}

void Updater::downloadAndInstall() {
    if (m_busy || !m_updateAvailable || m_managedInstall)
        return;
    m_busy = true;
    m_progress = 0;
    m_error.clear();
    setStatus(QStringLiteral("downloading"));

    QNetworkRequest req{QUrl(m_downloadUrl)};
    req.setHeader(QNetworkRequest::UserAgentHeader,
                  QStringLiteral("Typo Desktop/%1 (Linux; Qt-Updater)").arg(QStringLiteral(TYPO_VERSION)));
    QNetworkReply *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
        if (total > 0)
            m_progress = double(received) / double(total);
        else
            m_progress = 0;
        emit changed();
    });
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            fail(reply->errorString());
            return;
        }

        setStatus(QStringLiteral("verifying"));
        QTemporaryDir dir;
        if (!dir.isValid()) {
            fail(QStringLiteral("Could not create temp dir"));
            return;
        }
        const QString archivePath = dir.path() + QStringLiteral("/typo-qt.tar.gz");
        QFile archive(archivePath);
        if (!archive.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            fail(QStringLiteral("Could not write download"));
            return;
        }
        archive.write(reply->readAll());
        archive.close();

        const QByteArray signature = QByteArray::fromBase64(m_signatureB64.toUtf8());
        if (signature.isEmpty() || !verifyMinisign(archivePath, signature)) {
            fail(QStringLiteral("Signature verification failed (is minisign installed?)"));
            return;
        }

        setStatus(QStringLiteral("installing"));
        if (!extractAndReplace(archivePath)) {
            fail(QStringLiteral("Failed to extract update"));
            return;
        }

        const QString binary = installRoot() + QStringLiteral("/typo");
        setStatus(QStringLiteral("relaunching"));
        m_busy = false;
        m_progress = 1;
        emit changed();
        relaunchFrom(binary);
    });
}
