#include "doctormodel.h"

#include "clirunner.h"

#include <QJsonArray>
#include <QJsonObject>

DoctorModel::DoctorModel(CliRunner *cli, QObject *parent) : QObject(parent), m_cli(cli) {}

void DoctorModel::run() {
    if (m_loading)
        return;
    m_loading = true;
    emit changed();
    m_cli->call({QStringLiteral("doctor")}, this, [this](const CliResult &r) {
        m_loading = false;
        if (!r.ok) {
            m_error = r.errorMessage;
            emit changed();
            return;
        }
        apply(r.data);
    });
}

void DoctorModel::apply(const QJsonValue &data) {
    const QJsonObject report = data.toObject();
    const QJsonObject distro = report.value(QLatin1String("distro")).toObject();
    m_session = report.value(QLatin1String("session")).toString();
    m_desktop = report.value(QLatin1String("desktop")).toString();
    m_distroId = distro.value(QLatin1String("id")).toString();
    m_distroName = distro.value(QLatin1String("name")).toString();
    m_packageManager = distro.value(QLatin1String("package_manager")).toString();

    m_checks.clear();
    m_failingRequired = 0;
    m_failingOptional = 0;
    const QJsonArray checks = report.value(QLatin1String("checks")).toArray();
    for (const QJsonValue &value : checks) {
        const QJsonObject check = value.toObject();
        const bool ok = check.value(QLatin1String("ok")).toBool();
        const bool required = check.value(QLatin1String("required")).toBool();
        if (!ok)
            ++(required ? m_failingRequired : m_failingOptional);
        m_checks.append(QVariantMap{
            {QStringLiteral("id"), check.value(QLatin1String("id")).toString()},
            {QStringLiteral("ok"), ok},
            {QStringLiteral("required"), required},
            {QStringLiteral("detail"), check.value(QLatin1String("detail")).toString()},
            {QStringLiteral("fix"), check.value(QLatin1String("fix")).toString()},
        });
    }
    m_loaded = true;
    m_error.clear();
    emit changed();
}
