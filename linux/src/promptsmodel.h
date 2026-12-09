#pragma once

#include <QAbstractListModel>
#include <QStringList>

#include <functional>

class CliRunner;
class SettingsModel;

struct SlashPromptRow {
    QString id;
    QString key;
    QStringList aliases;
    QString value;
};

// Slash prompts as listed in the settings object; edits go through `typo prompts …`.
class PromptsModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)

public:
    enum Roles { IdRole = Qt::UserRole + 1, KeyRole, AliasesRole, AliasTextRole, ValueRole, SummaryRole };

    PromptsModel(CliRunner *cli, SettingsModel *settings, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    bool busy() const { return m_busy; }

    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfKey(const QString &key) const;

    // Empty target adds a new prompt; otherwise updates the prompt with that key/id.
    Q_INVOKABLE void save(const QString &target, const QString &key, const QString &aliases,
                          const QString &value);
    Q_INVOKABLE void remove(const QString &target);
    Q_INVOKABLE void saveDefault(const QString &value);

    // The `typo prompts …` command equivalent to the editor state, for the CLI caption.
    Q_INVOKABLE QString cliPreview(const QString &target, const QString &key, const QString &aliases,
                                   const QString &value, bool isDefault) const;

    static QStringList parseAliases(const QString &text);
    static QString shellQuote(const QString &value);
    static QList<SlashPromptRow> rowsFromVariant(const QVariantList &list);

signals:
    void countChanged();
    void busyChanged();
    void saved(const QString &key);
    void removed(const QString &key);
    void failed(const QString &message);

private:
    void resetFromSettings();
    void run(const QStringList &args, std::function<void()> onSuccess);

    CliRunner *m_cli;
    SettingsModel *m_settings;
    QList<SlashPromptRow> m_rows;
    bool m_busy = false;
};
