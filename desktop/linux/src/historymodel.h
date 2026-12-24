#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QPointer>

class CliRunner;
class CliJob;

struct HistoryRecord {
    QString id;
    QString input;
    QString output;
    QString prompt;
    QString promptKey;
    QString provider;
    QString model;
    qint64 durationMs = -1;
    QString status;
    QDateTime createdAt;
};

// Server-side completion history from `typo history list --page N`. Search and
// the date filter apply to the pages loaded so far.
class HistoryModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(int loadedCount READ loadedCount NOTIFY countChanged)
    Q_PROPERTY(bool loaded READ loaded NOTIFY stateChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY stateChanged)
    Q_PROPERTY(bool hasMore READ hasMore NOTIFY stateChanged)
    Q_PROPERTY(QString error READ error NOTIFY stateChanged)
    Q_PROPERTY(QString errorCode READ errorCode NOTIFY stateChanged)
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY filterChanged)
    // Newest records regardless of search/filter, for Home's RECENT list.
    Q_PROPERTY(QVariantList recent READ recent NOTIFY countChanged)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        InputRole,
        OutputRole,
        PromptRole,
        PromptKeyRole,
        ProviderRole,
        ModelRole,
        DurationRole,
        StatusRole,
        CreatedAtRole,
        TimeRole,
        DayRole,
        PreviewRole,
    };

    explicit HistoryModel(CliRunner *cli, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int loadedCount() const { return m_records.size(); }
    bool loaded() const { return m_loaded; }
    bool loading() const { return !m_job.isNull(); }
    bool hasMore() const { return m_nextPage > 0; }
    QString error() const { return m_error; }
    QString errorCode() const { return m_errorCode; }
    QString filter() const { return m_filter; }
    QString search() const { return m_search; }
    QVariantList recent() const;
    void setFilter(const QString &filter);
    void setSearch(const QString &search);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void loadMore();
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void clear();
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfId(const QString &id) const;
    Q_INVOKABLE QVariantMap diff(const QString &before, const QString &after) const;
    Q_INVOKABLE QString durationLabel(int durationMs) const;
    Q_INVOKABLE QString providerLabel(const QString &provider, const QString &model) const;

    // Fixed clock for tests.
    void setNow(const QDateTime &now) { m_now = now; }

    static QList<HistoryRecord> parsePage(const QJsonValue &data, int *nextPage);
    static bool matchesFilter(const QDateTime &createdAt, const QString &filter, const QDateTime &now);
    QString dayLabel(const QDateTime &createdAt) const;

signals:
    void countChanged();
    void stateChanged();
    void filterChanged();
    void removed(const QString &id);
    void removeFailed(const QString &message);

private:
    void fetch(int page);
    void rebuild();
    QDateTime now() const { return m_now.isValid() ? m_now : QDateTime::currentDateTime(); }
    const HistoryRecord &visible(int row) const { return m_records.at(m_visible.at(row)); }

    CliRunner *m_cli;
    QList<HistoryRecord> m_records;
    QList<int> m_visible;
    QPointer<CliJob> m_job;
    int m_nextPage = 0;
    bool m_loaded = false;
    QString m_error;
    QString m_errorCode;
    QString m_filter = QStringLiteral("all");
    QString m_search;
    QDateTime m_now;
};
