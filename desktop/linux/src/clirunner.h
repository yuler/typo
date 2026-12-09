#pragma once

#include <QJsonObject>
#include <QJsonValue>
#include <QObject>
#include <QProcess>
#include <QTimer>

#include <functional>

// Outcome of one `typo --json …` invocation.
struct CliResult {
    bool ok = false;
    int exitCode = -1;
    // Last JSON document printed on stdout (object or array).
    QJsonValue data;
    // The CLI's own error code (e.g. "unauthorized"), or one of the runner's:
    // "cli_not_found", "timeout", "cancelled", "exit_failed".
    QString errorCode;
    QString errorMessage;
};

// A running CLI process. Emits one `event` per NDJSON object that carries an
// "event" key, then `finished` exactly once, then deletes itself.
class CliJob : public QObject {
    Q_OBJECT

public:
    CliJob(const QString &program, const QStringList &args, int timeoutMs, QObject *parent = nullptr);
    ~CliJob() override;

    void start();
    void cancel();
    bool isRunning() const { return !m_done; }

signals:
    void event(const QJsonObject &event);
    void finished(const CliResult &result);

private:
    void readStdout();
    void handleLine(const QByteArray &line);
    void finish();
    void fail(const QString &code, const QString &message);

    QString m_program;
    QStringList m_args;
    QProcess m_process;
    QTimer m_timeout;
    QByteArray m_buffer;
    CliResult m_result;
    QString m_forcedError;
    bool m_done = false;
};

class CliRunner : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY programChanged)
    Q_PROPERTY(QString program READ program NOTIFY programChanged)
    Q_PROPERTY(QString cliVersion READ cliVersion NOTIFY versionChanged)
    Q_PROPERTY(QString appVersion READ appVersion CONSTANT)
    Q_PROPERTY(bool needsUpdate READ needsUpdate NOTIFY versionChanged)

public:
    static constexpr int DefaultTimeoutMs = 30000;

    explicit CliRunner(QObject *parent = nullptr);
    ~CliRunner() override;

    // TYPO_CLI first, then ~/.local/bin/typo, then `typo` on PATH. Empty when none exists.
    static QString resolveProgram();

    bool available() const { return !m_program.isEmpty(); }
    QString program() const { return m_program; }
    QString cliVersion() const { return m_cliVersion; }
    QString appVersion() const { return QStringLiteral(TYPO_VERSION); }
    bool needsUpdate() const;

    // `--json` is prepended so values that start with "-" stay positional.
    CliJob *start(const QStringList &args, int timeoutMs = DefaultTimeoutMs);
    void call(const QStringList &args, QObject *context,
              std::function<void(const CliResult &)> done, int timeoutMs = DefaultTimeoutMs);

    Q_INVOKABLE void recheck();
    Q_INVOKABLE void probeVersion();

signals:
    void programChanged();
    void versionChanged();

private:
    QString m_program;
    QString m_cliVersion;
    QProcess *m_versionProcess = nullptr;
};

Q_DECLARE_METATYPE(CliResult)
