#include "cliinstaller.h"

#include <QCryptographicHash>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTemporaryDir>

namespace {

constexpr const char *kRepo = "yuler/typo";

QStringList buildCandidateBaseUrls(const QString &version) {
    QStringList urls;
    const QString trimmed = version.trimmed();
    if (!trimmed.isEmpty() && trimmed != QLatin1String("0.0.0")) {
        const QString tag = trimmed.startsWith(QLatin1Char('v')) ? trimmed : QStringLiteral("v") + trimmed;
        urls.append(QStringLiteral("https://github.com/%1/releases/download/%2").arg(QLatin1String(kRepo), tag));
    }
    urls.append(QStringLiteral("https://github.com/%1/releases/latest/download").arg(QLatin1String(kRepo)));
    return urls;
}

bool isUnsafeArchiveMember(const QString &member) {
    QString normalized = member;
    normalized.replace(QLatin1Char('\\'), QLatin1Char('/'));
    if (normalized.startsWith(QLatin1Char('/')))
        return true;
    if (normalized.size() >= 2 && normalized.at(1) == QLatin1Char(':') && normalized.at(0).isLetter())
        return true;
    const QStringList parts = normalized.split(QLatin1Char('/'));
    for (const QString &part : parts) {
        if (part == QLatin1String(".."))
            return true;
    }
    return false;
}

} // namespace

CliInstaller::CliInstaller(QObject *parent) : QObject(parent) {}

QString CliInstaller::targetTriple() {
    const QString arch = QSysInfo::currentCpuArchitecture();
    if (arch == QLatin1String("arm64") || arch == QLatin1String("aarch64"))
        return QStringLiteral("aarch64-unknown-linux-gnu");
    return QStringLiteral("x86_64-unknown-linux-gnu");
}

QString CliInstaller::defaultInstallDir() {
    const QString xdgBin = qEnvironmentVariable("XDG_BIN_HOME");
    if (!xdgBin.isEmpty())
        return xdgBin;
    return QDir::homePath() + QStringLiteral("/.local/bin");
}

void CliInstaller::install(const QString &version) {
    if (m_installing)
        return;

    m_archiveName = QStringLiteral("typo-cli-%1.tar.gz").arg(targetTriple());
    m_candidateBaseUrls = buildCandidateBaseUrls(version);
    setInstallingState(true, -1.0, tr("Downloading typo CLI…"));
    startNextCandidate();
}

void CliInstaller::startNextCandidate() {
    if (m_candidateBaseUrls.isEmpty()) {
        setFailed(tr("Could not download the typo CLI archive."));
        return;
    }

    const QString baseUrl = m_candidateBaseUrls.takeFirst();
    const QUrl url(baseUrl + QLatin1Char('/') + m_archiveName);
    QNetworkRequest request(url);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("typo-gui/" TYPO_VERSION));

    QNetworkReply *reply = m_network.get(request);
    m_activeReply = reply;
    reply->setProperty("baseUrl", baseUrl);

    connect(reply, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
        if (!m_installing)
            return;
        const double fraction = total > 0 ? static_cast<double>(received) / static_cast<double>(total) : -1.0;
        setInstallingState(true, fraction, tr("Downloading typo CLI…"));
    });
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        handleArchiveReply(reply);
    });
}

void CliInstaller::handleArchiveReply(QNetworkReply *reply) {
    reply->deleteLater();
    const int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    const QString baseUrl = reply->property("baseUrl").toString();

    if (reply->error() != QNetworkReply::NoError || statusCode < 200 || statusCode >= 300) {
        // Fall back to `latest` if a specific version tag is not yet published (404).
        if (statusCode == 404 && !m_candidateBaseUrls.isEmpty()) {
            startNextCandidate();
            return;
        }
        const QString reason = statusCode > 0
            ? tr("Download failed (HTTP %1).").arg(statusCode)
            : reply->errorString();
        setFailed(reason);
        return;
    }

    const QByteArray archiveData = reply->readAll();
    if (archiveData.isEmpty()) {
        setFailed(tr("Downloaded archive was empty."));
        return;
    }

    fetchChecksum(archiveData, baseUrl);
}

void CliInstaller::fetchChecksum(const QByteArray &archiveData, const QString &baseUrl) {
    setInstallingState(true, -1.0, tr("Verifying checksum…"));

    const QUrl checksumUrl(baseUrl + QLatin1Char('/') + m_archiveName + QStringLiteral(".sha256"));
    QNetworkRequest request(checksumUrl);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("typo-gui/" TYPO_VERSION));

    QNetworkReply *reply = m_network.get(request);
    m_activeReply = reply;
    connect(reply, &QNetworkReply::finished, this, [this, reply, archiveData]() {
        reply->deleteLater();
        const int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        // Fail closed: abort when the checksum sidecar cannot be fetched or parsed.
        if (reply->error() != QNetworkReply::NoError || statusCode != 200) {
            const QString reason = statusCode > 0
                ? tr("Could not download the SHA-256 checksum (HTTP %1).").arg(statusCode)
                : tr("Could not download the SHA-256 checksum: %1").arg(reply->errorString());
            setFailed(reason);
            return;
        }
        const QString body = QString::fromUtf8(reply->readAll()).trimmed();
        const QString expected = body.section(QRegularExpression(QStringLiteral("\\s+")), 0, 0).toLower();
        if (expected.isEmpty()) {
            setFailed(tr("SHA-256 checksum file was empty."));
            return;
        }
        finishInstall(archiveData, expected);
    });
}

void CliInstaller::finishInstall(const QByteArray &archiveData, const QString &expectedSha256) {
    if (expectedSha256.isEmpty()) {
        setFailed(tr("SHA-256 checksum file was empty."));
        return;
    }
    const QString actual = QString::fromLatin1(
        QCryptographicHash::hash(archiveData, QCryptographicHash::Sha256).toHex());
    if (actual != expectedSha256) {
        setFailed(tr("Downloaded archive failed SHA-256 verification."));
        return;
    }

    setInstallingState(true, -1.0, tr("Installing…"));

    QTemporaryDir tempDir;
    if (!tempDir.isValid()) {
        setFailed(tr("Could not create temporary directory."));
        return;
    }

    const QString archivePath = tempDir.filePath(m_archiveName);
    {
        QFile archiveFile(archivePath);
        if (!archiveFile.open(QIODevice::WriteOnly) || archiveFile.write(archiveData) != archiveData.size()) {
            setFailed(tr("Could not write temporary archive."));
            return;
        }
    }

    QProcess listTar;
    listTar.start(QStringLiteral("tar"), {QStringLiteral("-tzf"), archivePath});
    if (!listTar.waitForFinished(30000) || listTar.exitStatus() != QProcess::NormalExit || listTar.exitCode() != 0) {
        const QString err = QString::fromUtf8(listTar.readAllStandardError()).trimmed();
        setFailed(err.isEmpty() ? tr("Could not list the CLI archive.") : err);
        return;
    }
    const QString listing = QString::fromUtf8(listTar.readAllStandardOutput());
    const QStringList members = listing.split(QLatin1Char('\n'));
    for (QString member : members) {
        if (member.endsWith(QLatin1Char('\r')))
            member.chop(1);
        if (member.isEmpty())
            continue;
        if (isUnsafeArchiveMember(member)) {
            setFailed(tr("The downloaded archive contains an unsafe path: %1").arg(member));
            return;
        }
    }

    QProcess tar;
    tar.start(QStringLiteral("tar"), {QStringLiteral("-xzf"), archivePath, QStringLiteral("-C"), tempDir.path()});
    if (!tar.waitForFinished(30000) || tar.exitStatus() != QProcess::NormalExit || tar.exitCode() != 0) {
        const QString err = QString::fromUtf8(tar.readAllStandardError()).trimmed();
        setFailed(err.isEmpty() ? tr("Could not extract the CLI archive.") : err);
        return;
    }

    QString extractedBinary;
    QDirIterator it(tempDir.path(), {QStringLiteral("typo")}, QDir::Files, QDirIterator::Subdirectories);
    if (it.hasNext())
        extractedBinary = it.next();

    if (extractedBinary.isEmpty()) {
        setFailed(tr("The downloaded archive did not contain the typo binary."));
        return;
    }

    const QString installDir = defaultInstallDir();
    if (!QDir().mkpath(installDir)) {
        setFailed(tr("Could not create %1.").arg(installDir));
        return;
    }

    const QString destPath = installDir + QStringLiteral("/typo");
    QFile srcFile(extractedBinary);
    if (!srcFile.open(QIODevice::ReadOnly)) {
        setFailed(tr("Could not read extracted typo binary."));
        return;
    }
    const QByteArray binaryBytes = srcFile.readAll();

    QSaveFile destFile(destPath);
    if (!destFile.open(QIODevice::WriteOnly) || destFile.write(binaryBytes) != binaryBytes.size() || !destFile.commit()) {
        setFailed(tr("Could not write %1.").arg(destPath));
        return;
    }

    QFile::setPermissions(
        destPath,
        QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner
            | QFileDevice::ReadGroup | QFileDevice::ExeGroup
            | QFileDevice::ReadOther | QFileDevice::ExeOther);

    setInstallingState(false, -1.0, QString());
    emit installed(destPath);
}

void CliInstaller::setFailed(const QString &message) {
    setInstallingState(false, -1.0, QString(), message);
}

void CliInstaller::setInstallingState(bool installing, double progress, const QString &status, const QString &error) {
    m_installing = installing;
    m_progress = progress;
    m_statusText = status;
    m_errorText = error;
    emit stateChanged();
}
