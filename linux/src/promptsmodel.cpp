#include "promptsmodel.h"

#include "clirunner.h"
#include "settingsmodel.h"

#include <QRegularExpression>

PromptsModel::PromptsModel(CliRunner *cli, SettingsModel *settings, QObject *parent)
    : QAbstractListModel(parent), m_cli(cli), m_settings(settings) {
    connect(m_settings, &SettingsModel::changed, this, &PromptsModel::resetFromSettings);
    resetFromSettings();
}

QList<SlashPromptRow> PromptsModel::rowsFromVariant(const QVariantList &list) {
    QList<SlashPromptRow> rows;
    for (const QVariant &item : list) {
        const QVariantMap map = item.toMap();
        SlashPromptRow row;
        row.id = map.value(QStringLiteral("id")).toString();
        row.key = map.value(QStringLiteral("key")).toString();
        row.aliases = map.value(QStringLiteral("aliases")).toStringList();
        row.value = map.value(QStringLiteral("value")).toString();
        if (!row.key.isEmpty())
            rows.append(row);
    }
    return rows;
}

void PromptsModel::resetFromSettings() {
    const QList<SlashPromptRow> rows = rowsFromVariant(m_settings->slashPrompts());
    const bool same = rows.size() == m_rows.size()
        && std::equal(rows.begin(), rows.end(), m_rows.begin(), [](const auto &a, const auto &b) {
               return a.id == b.id && a.key == b.key && a.aliases == b.aliases && a.value == b.value;
           });
    if (same)
        return;
    const int before = m_rows.size();
    beginResetModel();
    m_rows = rows;
    endResetModel();
    if (before != m_rows.size())
        emit countChanged();
}

int PromptsModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_rows.size();
}

QVariant PromptsModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_rows.size())
        return {};
    const SlashPromptRow &row = m_rows.at(index.row());
    switch (role) {
    case IdRole:
        return row.id;
    case KeyRole:
        return row.key;
    case AliasesRole:
        return row.aliases;
    case AliasTextRole:
        return row.aliases.join(QStringLiteral(", "));
    case ValueRole:
        return row.value;
    case SummaryRole:
        return row.value.simplified();
    }
    return {};
}

QHash<int, QByteArray> PromptsModel::roleNames() const {
    return {{IdRole, "promptId"}, {KeyRole, "key"},     {AliasesRole, "aliases"},
            {AliasTextRole, "aliasText"}, {ValueRole, "value"}, {SummaryRole, "summary"}};
}

QVariantMap PromptsModel::get(int row) const {
    QVariantMap map;
    if (row < 0 || row >= m_rows.size())
        return map;
    const QModelIndex idx = index(row);
    const auto roles = roleNames();
    for (auto it = roles.begin(); it != roles.end(); ++it)
        map.insert(QString::fromUtf8(it.value()), data(idx, it.key()));
    return map;
}

int PromptsModel::indexOfKey(const QString &key) const {
    for (int i = 0; i < m_rows.size(); ++i)
        if (m_rows.at(i).key == key)
            return i;
    return -1;
}

QStringList PromptsModel::parseAliases(const QString &text) {
    static const QRegularExpression separators(QStringLiteral("[,\\s]+"));
    QStringList out;
    for (const QString &part : text.split(separators, Qt::SkipEmptyParts))
        out.append(part.trimmed());
    return out;
}

QString PromptsModel::shellQuote(const QString &value) {
    static const QRegularExpression safe(QStringLiteral("^[A-Za-z0-9_@%+=:,./-]+$"));
    if (!value.isEmpty() && safe.match(value).hasMatch())
        return value;
    QString quoted = value;
    quoted.replace(QLatin1Char('\''), QStringLiteral("'\\''"));
    return QLatin1Char('\'') + quoted + QLatin1Char('\'');
}

void PromptsModel::run(const QStringList &args, std::function<void()> onSuccess) {
    m_busy = true;
    emit busyChanged();
    m_cli->call(args, this, [this, onSuccess = std::move(onSuccess)](const CliResult &r) {
        m_busy = false;
        emit busyChanged();
        if (!r.ok) {
            emit failed(r.errorMessage);
            return;
        }
        onSuccess();
        m_settings->reload();
    });
}

void PromptsModel::save(const QString &target, const QString &key, const QString &aliases,
                        const QString &value) {
    QStringList args{QStringLiteral("prompts")};
    const QStringList aliasList = parseAliases(aliases);
    if (target.isEmpty()) {
        args << QStringLiteral("add") << QStringLiteral("--key") << key.trimmed()
             << QStringLiteral("--value") << value;
        for (const QString &alias : aliasList)
            args << QStringLiteral("--alias") << alias;
    } else {
        args << QStringLiteral("update") << target << QStringLiteral("--key") << key.trimmed()
             << QStringLiteral("--value") << value;
        // An empty alias clears the list; the CLI skips blank aliases.
        if (aliasList.isEmpty())
            args << QStringLiteral("--alias") << QString();
        for (const QString &alias : aliasList)
            args << QStringLiteral("--alias") << alias;
    }
    QString normalized = key.trimmed();
    if (!normalized.startsWith(QLatin1Char('/')))
        normalized.prepend(QLatin1Char('/'));
    run(args, [this, normalized]() { emit saved(normalized); });
}

void PromptsModel::remove(const QString &target) {
    run({QStringLiteral("prompts"), QStringLiteral("delete"), target},
        [this, target]() { emit removed(target); });
}

void PromptsModel::saveDefault(const QString &value) {
    run({QStringLiteral("prompts"), QStringLiteral("default"), value},
        [this]() { emit saved(QString()); });
}

QString PromptsModel::cliPreview(const QString &target, const QString &key, const QString &aliases,
                                 const QString &value, bool isDefault) const {
    QString shown = value.simplified();
    if (shown.size() > 60)
        shown = shown.left(57) + QStringLiteral("…");
    if (isDefault)
        return QStringLiteral("$ typo prompts default %1").arg(shellQuote(shown));

    QStringList parts{QStringLiteral("$ typo prompts")};
    if (target.isEmpty())
        parts << QStringLiteral("add --key") << shellQuote(key.trimmed().isEmpty() ? QStringLiteral("/key") : key.trimmed());
    else {
        parts << QStringLiteral("update") << shellQuote(target);
        if (key.trimmed() != target && !key.trimmed().isEmpty())
            parts << QStringLiteral("--key") << shellQuote(key.trimmed());
    }
    for (const QString &alias : parseAliases(aliases))
        parts << QStringLiteral("--alias") << shellQuote(alias);
    parts << QStringLiteral("--value") << shellQuote(shown);
    return parts.join(QLatin1Char(' '));
}
