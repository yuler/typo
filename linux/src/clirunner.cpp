#include "clirunner.h"

#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QStandardPaths>

CliJob::CliJob(const QString &program, const QStringList &args, int timeoutMs, QObject *parent)
    : QObject(parent), m_program(program), m_args(args) {
    m_process.setProcessChannelMode(QProcess::SeparateChannels);
    m_timeout.setSingleShot(true);
    if (timeoutMs > 0)
        m_timeout.setInterval(timeoutMs);

    connect(&m_process, &QProcess::readyReadStandardOutput, this, &CliJob::readStdout);
    connect(&m_process, &QProcess::finished, this, [this](int, QProcess::ExitStatus) { finish(); });
    connect(&m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            fail(QStringLiteral("cli_not_found"),
                 tr("Could not start the typo CLI (%1).").arg(m_program));
    });
    connect(&m_timeout, &QTimer::timeout, this, [this]() {
        m_forcedError = QStringLiteral("timeout");
        m_process.kill();
    });
}

CliJob::~CliJob() {
    if (m_process.state() != QProcess::NotRunning) {
        m_process.disconnect(this);
        m_process.kill();
        m_process.waitForFinished(1000);
    }
}

void CliJob::start() {
    if (m_program.isEmpty()) {
        QTimer::singleShot(0, this, [this]() {
            fail(QStringLiteral("cli_not_found"), tr("The typo CLI was not found on PATH."));
        });
        return;
    }
    m_process.start(m_program, m_args);
    m_process.closeWriteChannel();
    if (m_timeout.interval() > 0)
        m_timeout.start();
}

void CliJob::cancel() {
    if (m_done)
        return;
    m_forcedError = QStringLiteral("cancelled");
    if (m_process.state() == QProcess::NotRunning) {
        fail(QStringLiteral("cancelled"), tr("Cancelled"));
        return;
    }
    m_process.terminate();
    QTimer::singleShot(1500, this, [this]() {
        if (m_process.state() != QProcess::NotRunning)
            m_process.kill();
    });
}

void CliJob::readStdout() {
    m_buffer += m_process.readAllStandardOutput();
    qsizetype newline;
    while ((newline = m_buffer.indexOf('\n')) >= 0) {
        const QByteArray line = m_buffer.left(newline);
        m_buffer.remove(0, newline + 1);
        handleLine(line);
    }
}

void CliJob::handleLine(const QByteArray &raw) {
    const QByteArray line = raw.trimmed();
    if (line.isEmpty())
        return;
    QJsonParseError error{};
    const QJsonDocument doc = QJsonDocument::fromJson(line, &error);
    if (error.error != QJsonParseError::NoError)
        return;

    if (doc.isArray()) {
        m_result.data = doc.array();
        return;
    }
    const QJsonObject object = doc.object();
    m_result.data = object;
    const QString name = object.value(QLatin1String("event")).toString();
    if (name.isEmpty())
        return;
    if (name == QLatin1String("error")) {
        m_result.errorCode = object.value(QLatin1String("code")).toString(QStringLiteral("error"));
        m_result.errorMessage = object.value(QLatin1String("message")).toString();
    } else if (name == QLatin1String("cancelled")) {
        m_result.errorCode = QStringLiteral("cancelled");
        m_result.errorMessage = tr("Cancelled");
    }
    emit event(object);
}

void CliJob::finish() {
    if (m_done)
        return;
    m_timeout.stop();
    readStdout();
    if (!m_buffer.isEmpty()) {
        handleLine(m_buffer);
        m_buffer.clear();
    }

    const bool crashed = m_process.exitStatus() != QProcess::NormalExit;
    m_result.exitCode = crashed ? -1 : m_process.exitCode();

    if (!m_forcedError.isEmpty()) {
        m_result.errorCode = m_forcedError;
        m_result.errorMessage = m_forcedError == QLatin1String("timeout")
            ? tr("The typo CLI did not answer in time.")
            : tr("Cancelled");
    } else if ((crashed || m_result.exitCode != 0) && m_result.errorCode.isEmpty()) {
        const QString stderrText = QString::fromUtf8(m_process.readAllStandardError()).trimmed();
        m_result.errorCode = QStringLiteral("exit_failed");
        m_result.errorMessage = stderrText.isEmpty()
            ? tr("typo exited with code %1").arg(m_result.exitCode)
            : stderrText.section(QLatin1Char('\n'), -1);
    }
    m_result.ok = m_result.errorCode.isEmpty();

    m_done = true;
    emit finished(m_result);
    deleteLater();
}

void CliJob::fail(const QString &code, const QString &message) {
    if (m_done)
        return;
    m_timeout.stop();
    m_result.ok = false;
    m_result.errorCode = code;
    m_result.errorMessage = message;
    m_done = true;
    emit finished(m_result);
    deleteLater();
}

CliRunner::CliRunner(QObject *parent) : QObject(parent), m_program(resolveProgram()) {
    qRegisterMetaType<CliResult>();
}

QString CliRunner::resolveProgram() {
    const QString fromEnv = qEnvironmentVariable("TYPO_CLI");
    if (!fromEnv.isEmpty()) {
        if (fromEnv.contains(QLatin1Char('/')))
            return QFileInfo(fromEnv).isExecutable() ? fromEnv : QString();
        return QStandardPaths::findExecutable(fromEnv);
    }
    return QStandardPaths::findExecutable(QStringLiteral("typo"));
}

CliJob *CliRunner::start(const QStringList &args, int timeoutMs) {
    auto *job = new CliJob(m_program, QStringList{QStringLiteral("--json")} + args, timeoutMs, this);
    job->start();
    return job;
}

void CliRunner::call(const QStringList &args, QObject *context,
                     std::function<void(const CliResult &)> done, int timeoutMs) {
    CliJob *job = start(args, timeoutMs);
    connect(job, &CliJob::finished, context, [done = std::move(done)](const CliResult &result) {
        done(result);
    });
}

void CliRunner::recheck() {
    const QString program = resolveProgram();
    if (program == m_program)
        return;
    m_program = program;
    emit programChanged();
}
