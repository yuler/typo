#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

namespace PickFilter {
// Indices of `lines` matching `query` (case-insensitive substring over the
// whole line), key-prefix matches first, original order otherwise.
QList<int> rank(const QStringList &lines, const QString &query);
// "/key  instruction" → {key, instruction}
QPair<QString, QString> split(const QString &line);
}

// dmenu-protocol picker (`typo-gui --pick`): lines from stdin, the choice on
// stdout. Never talks to the CLI.
class PickController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString label READ label CONSTANT)
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(QVariantList results READ results NOTIFY queryChanged)
    Q_PROPERTY(int lineCount READ lineCount CONSTANT)

public:
    PickController(const QStringList &lines, const QString &label, QObject *parent = nullptr);

    static QStringList parseInput(const QByteArray &input);

    QString label() const { return m_label; }
    QString query() const { return m_query; }
    void setQuery(const QString &query);
    QVariantList results() const { return m_results; }
    int lineCount() const { return m_lines.size(); }

    // index < results.length picks that row; anything else runs the typed text.
    Q_INVOKABLE void accept(int index);
    Q_INVOKABLE void cancel();

signals:
    void queryChanged();
    // exitCode 0 with the text to print, or 1 with empty output.
    void finished(int exitCode, const QString &output);

private:
    void refilter();

    QStringList m_lines;
    QString m_label;
    QString m_query;
    QVariantList m_results;
    bool m_done = false;
};
