#include "picker.h"

#include <QRegularExpression>

namespace PickFilter {

QPair<QString, QString> split(const QString &line) {
    static const QRegularExpression gap(QStringLiteral("\\s+"));
    const QString trimmed = line.trimmed();
    const QRegularExpressionMatch match = gap.match(trimmed);
    if (!match.hasMatch())
        return {trimmed, QString()};
    return {trimmed.left(match.capturedStart()), trimmed.mid(match.capturedEnd())};
}

QList<int> rank(const QStringList &lines, const QString &query) {
    const QString needle = query.trimmed();
    QList<int> prefix;
    QList<int> other;
    for (int i = 0; i < lines.size(); ++i) {
        const QString &line = lines.at(i);
        if (needle.isEmpty()) {
            other.append(i);
            continue;
        }
        if (!line.contains(needle, Qt::CaseInsensitive))
            continue;
        const QString key = split(line).first;
        const bool keyPrefix = key.startsWith(needle, Qt::CaseInsensitive)
            || (key.startsWith(QLatin1Char('/')) && key.mid(1).startsWith(needle, Qt::CaseInsensitive));
        (keyPrefix ? prefix : other).append(i);
    }
    return prefix + other;
}

}

PickController::PickController(const QStringList &lines, const QString &label, QObject *parent)
    : QObject(parent), m_lines(lines), m_label(label) {
    refilter();
}

void PickController::refilter() {
    m_results.clear();
    for (int i : PickFilter::rank(m_lines, m_query)) {
        const auto parts = PickFilter::split(m_lines.at(i));
        m_results.append(QVariantMap{{QStringLiteral("line"), m_lines.at(i)},
                                     {QStringLiteral("key"), parts.first},
                                     {QStringLiteral("instruction"), parts.second}});
    }
}

QStringList PickController::parseInput(const QByteArray &input) {
    QStringList lines;
    for (const QString &line : QString::fromUtf8(input).split(QLatin1Char('\n'))) {
        const QString trimmed = line.trimmed();
        if (!trimmed.isEmpty())
            lines.append(trimmed);
    }
    return lines;
}

void PickController::setQuery(const QString &query) {
    if (query == m_query)
        return;
    m_query = query;
    refilter();
    emit queryChanged();
}

void PickController::accept(int index) {
    if (m_done)
        return;
    QString output;
    if (index >= 0 && index < m_results.size())
        output = m_results.at(index).toMap().value(QStringLiteral("line")).toString();
    else
        output = m_query.trimmed();
    if (output.isEmpty())
        return;
    m_done = true;
    emit finished(0, output);
}

void PickController::cancel() {
    if (m_done)
        return;
    m_done = true;
    emit finished(1, QString());
}
