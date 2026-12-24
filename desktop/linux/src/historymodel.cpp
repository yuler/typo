#include "historymodel.h"

#include "clirunner.h"
#include "worddiff.h"

#include <QJsonArray>
#include <QJsonObject>
#include <QLocale>

HistoryModel::HistoryModel(CliRunner *cli, QObject *parent) : QAbstractListModel(parent), m_cli(cli) {}

int HistoryModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_visible.size();
}

QVariant HistoryModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_visible.size())
        return {};
    const HistoryRecord &r = visible(index.row());
    switch (role) {
    case IdRole:
        return r.id;
    case InputRole:
        return r.input;
    case OutputRole:
        return r.output;
    case PromptRole:
        return r.prompt;
    case PromptKeyRole:
        return r.promptKey;
    case ProviderRole:
        return r.provider;
    case ModelRole:
        return r.model;
    case DurationRole:
        return r.durationMs;
    case StatusRole:
        return r.status;
    case CreatedAtRole:
        return r.createdAt;
    case TimeRole:
        return r.createdAt.isValid() ? r.createdAt.toString(QStringLiteral("HH:mm")) : QString();
    case DayRole:
        return dayLabel(r.createdAt);
    case PreviewRole:
        return (r.output.isEmpty() ? r.input : r.output).simplified();
    }
    return {};
}

QHash<int, QByteArray> HistoryModel::roleNames() const {
    return {{IdRole, "recordId"},       {InputRole, "input"},       {OutputRole, "output"},
            {PromptRole, "prompt"},     {PromptKeyRole, "promptKey"}, {ProviderRole, "provider"},
            {ModelRole, "aiModel"},     {DurationRole, "durationMs"}, {StatusRole, "status"},
            {CreatedAtRole, "createdAt"}, {TimeRole, "time"},       {DayRole, "day"},
            {PreviewRole, "preview"}};
}

QList<HistoryRecord> HistoryModel::parsePage(const QJsonValue &data, int *nextPage) {
    const QJsonObject page = data.toObject();
    const QJsonValue next = page.value(QLatin1String("next_page"));
    if (nextPage)
        *nextPage = next.isDouble() ? next.toInt() : 0;

    QList<HistoryRecord> records;
    const QJsonArray items = page.value(QLatin1String("completions")).toArray();
    for (const QJsonValue &value : items) {
        const QJsonObject o = value.toObject();
        HistoryRecord r;
        r.id = o.value(QLatin1String("id")).toString();
        r.input = o.value(QLatin1String("input")).toString();
        r.output = o.value(QLatin1String("output")).toString();
        r.prompt = o.value(QLatin1String("prompt")).toString();
        r.promptKey = o.value(QLatin1String("prompt_key")).toString();
        r.provider = o.value(QLatin1String("provider")).toString();
        r.model = o.value(QLatin1String("model")).toString();
        const QJsonValue duration = o.value(QLatin1String("duration_ms"));
        r.durationMs = duration.isDouble() ? static_cast<qint64>(duration.toDouble()) : -1;
        r.status = o.value(QLatin1String("status")).toString();
        r.createdAt = QDateTime::fromString(o.value(QLatin1String("created_at")).toString(), Qt::ISODateWithMs)
                          .toLocalTime();
        if (!r.id.isEmpty())
            records.append(r);
    }
    return records;
}

bool HistoryModel::matchesFilter(const QDateTime &createdAt, const QString &filter, const QDateTime &now) {
    if (filter == QLatin1String("today"))
        return createdAt.date() == now.date();
    if (filter == QLatin1String("week"))
        return createdAt.date() > now.date().addDays(-7);
    if (filter == QLatin1String("month"))
        return createdAt.date() > now.date().addDays(-30);
    return true;
}

QString HistoryModel::dayLabel(const QDateTime &createdAt) const {
    if (!createdAt.isValid())
        return QString();
    const QDate day = createdAt.date();
    const QDate today = now().date();
    if (day == today)
        return tr("Today");
    if (day == today.addDays(-1))
        return tr("Yesterday");
    const QLocale locale;
    const bool chinese = locale.language() == QLocale::Chinese;
    QString pattern = chinese ? QStringLiteral("M月d日 ddd") : QStringLiteral("ddd, MMM d");
    if (day.year() != today.year())
        pattern = chinese ? QStringLiteral("yyyy年M月d日") : QStringLiteral("MMM d, yyyy");
    return locale.toString(day, pattern);
}

QString HistoryModel::durationLabel(int durationMs) const {
    if (durationMs < 0)
        return QString();
    if (durationMs < 1000)
        return QStringLiteral("%1ms").arg(durationMs);
    return QStringLiteral("%1s").arg(QString::number(durationMs / 1000.0, 'f', 1));
}

QString HistoryModel::providerLabel(const QString &provider, const QString &model) const {
    QString name;
    if (provider == QLatin1String("typo"))
        name = QStringLiteral("Typo Cloud");
    else if (provider == QLatin1String("deepseek"))
        name = QStringLiteral("DeepSeek");
    else if (provider == QLatin1String("bailian"))
        name = tr("Alibaba Bailian");
    else if (provider == QLatin1String("ollama"))
        name = QStringLiteral("Ollama");
    else if (provider == QLatin1String("custom"))
        name = tr("Custom");
    else
        name = provider;

    const QString cleanModel = model.trimmed();
    if (!name.isEmpty() && !cleanModel.isEmpty())
        return name + QStringLiteral(" · ") + cleanModel;
    return !name.isEmpty() ? name : cleanModel;
}

void HistoryModel::setFilter(const QString &filter) {
    if (filter == m_filter)
        return;
    m_filter = filter;
    emit filterChanged();
    rebuild();
}

void HistoryModel::setSearch(const QString &search) {
    if (search == m_search)
        return;
    m_search = search;
    emit filterChanged();
    rebuild();
}

void HistoryModel::rebuild() {
    const int before = m_visible.size();
    beginResetModel();
    m_visible.clear();
    const QString needle = m_search.trimmed();
    const QDateTime clock = now();
    for (int i = 0; i < m_records.size(); ++i) {
        const HistoryRecord &r = m_records.at(i);
        if (!matchesFilter(r.createdAt, m_filter, clock))
            continue;
        if (!needle.isEmpty() && !r.input.contains(needle, Qt::CaseInsensitive)
            && !r.output.contains(needle, Qt::CaseInsensitive)
            && !r.promptKey.contains(needle, Qt::CaseInsensitive))
            continue;
        m_visible.append(i);
    }
    endResetModel();
    if (before != m_visible.size())
        emit countChanged();
}

void HistoryModel::refresh() {
    fetch(1);
}

void HistoryModel::loadMore() {
    if (m_nextPage > 0 && m_job.isNull())
        fetch(m_nextPage);
}

void HistoryModel::fetch(int page) {
    if (m_job)
        m_job->cancel();
    QStringList args{QStringLiteral("history"), QStringLiteral("list")};
    if (page > 1)
        args << QStringLiteral("--page") << QString::number(page);
    CliJob *job = m_cli->start(args);
    m_job = job;
    emit stateChanged();
    connect(job, &CliJob::finished, this, [this, job, page](const CliResult &r) {
        if (m_job != job)
            return;
        m_job.clear();
        if (!r.ok) {
            if (r.errorCode != QLatin1String("cancelled")) {
                m_errorCode = r.errorCode;
                m_error = r.errorMessage;
                if (page == 1)
                    clear();
            }
            emit stateChanged();
            return;
        }
        int next = 0;
        const QList<HistoryRecord> records = parsePage(r.data, &next);
        if (page == 1)
            m_records = records;
        else
            m_records += records;
        m_nextPage = next;
        m_loaded = true;
        m_error.clear();
        m_errorCode.clear();
        rebuild();
        emit countChanged();
        emit stateChanged();
    });
}

void HistoryModel::remove(const QString &id) {
    m_cli->call({QStringLiteral("history"), QStringLiteral("delete"), id}, this,
                [this, id](const CliResult &r) {
                    if (!r.ok) {
                        emit removeFailed(r.errorMessage);
                        return;
                    }
                    for (int i = 0; i < m_records.size(); ++i) {
                        if (m_records.at(i).id == id) {
                            m_records.removeAt(i);
                            break;
                        }
                    }
                    rebuild();
                    emit countChanged();
                    emit removed(id);
                });
}

void HistoryModel::clear() {
    m_records.clear();
    m_nextPage = 0;
    m_loaded = false;
    rebuild();
    emit countChanged();
    emit stateChanged();
}

QVariantMap HistoryModel::get(int row) const {
    QVariantMap map;
    if (row < 0 || row >= m_visible.size())
        return map;
    const QModelIndex idx = index(row);
    const auto roles = roleNames();
    for (auto it = roles.begin(); it != roles.end(); ++it)
        map.insert(QString::fromUtf8(it.value()), data(idx, it.key()));
    return map;
}

int HistoryModel::indexOfId(const QString &id) const {
    for (int row = 0; row < m_visible.size(); ++row)
        if (visible(row).id == id)
            return row;
    return -1;
}

QVariantList HistoryModel::recent() const {
    QVariantList list;
    for (int i = 0; i < m_records.size() && i < 6; ++i) {
        const HistoryRecord &r = m_records.at(i);
        list.append(QVariantMap{
            {QStringLiteral("recordId"), r.id},
            {QStringLiteral("promptKey"), r.promptKey},
            {QStringLiteral("time"), r.createdAt.toString(QStringLiteral("HH:mm"))},
            {QStringLiteral("day"), dayLabel(r.createdAt)},
            {QStringLiteral("preview"), (r.output.isEmpty() ? r.input : r.output).simplified()},
        });
    }
    return list;
}

QVariantMap HistoryModel::diff(const QString &before, const QString &after) const {
    return WordDiff::unified(before, after);
}
