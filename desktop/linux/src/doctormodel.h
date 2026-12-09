#pragma once

#include <QJsonValue>
#include <QObject>
#include <QVariantList>

class CliRunner;

// `typo doctor` report: session, desktop, distro and per-requirement checks.
class DoctorModel : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loaded READ loaded NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString session READ session NOTIFY changed)
    Q_PROPERTY(QString desktop READ desktop NOTIFY changed)
    Q_PROPERTY(QString distroId READ distroId NOTIFY changed)
    Q_PROPERTY(QString distroName READ distroName NOTIFY changed)
    Q_PROPERTY(QString packageManager READ packageManager NOTIFY changed)
    Q_PROPERTY(QVariantList checks READ checks NOTIFY changed)
    Q_PROPERTY(int failingRequired READ failingRequired NOTIFY changed)
    Q_PROPERTY(int failingOptional READ failingOptional NOTIFY changed)

public:
    explicit DoctorModel(CliRunner *cli, QObject *parent = nullptr);

    bool loaded() const { return m_loaded; }
    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    QString session() const { return m_session; }
    QString desktop() const { return m_desktop; }
    QString distroId() const { return m_distroId; }
    QString distroName() const { return m_distroName; }
    QString packageManager() const { return m_packageManager; }
    QVariantList checks() const { return m_checks; }
    int failingRequired() const { return m_failingRequired; }
    int failingOptional() const { return m_failingOptional; }

    Q_INVOKABLE void run();
    void apply(const QJsonValue &report);

signals:
    void changed();

private:
    CliRunner *m_cli;
    bool m_loaded = false;
    bool m_loading = false;
    QString m_error;
    QString m_session;
    QString m_desktop;
    QString m_distroId;
    QString m_distroName;
    QString m_packageManager;
    QVariantList m_checks;
    int m_failingRequired = 0;
    int m_failingOptional = 0;
};
