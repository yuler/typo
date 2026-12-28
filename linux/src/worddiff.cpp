#include "worddiff.h"

#include <QVariantList>

#include <vector>

namespace {

enum class CharClass { Space, Word, Single };

bool isCjk(QChar c) {
    switch (c.script()) {
    case QChar::Script_Han:
    case QChar::Script_Hiragana:
    case QChar::Script_Katakana:
    case QChar::Script_Hangul:
        return true;
    default:
        return false;
    }
}

CharClass classify(QChar c) {
    if (c.isSpace())
        return CharClass::Space;
    if ((c.isLetterOrNumber() || c == QLatin1Char('_')) && !isCjk(c))
        return CharClass::Word;
    return CharClass::Single;
}

// Above this many LCS cells, fall back to "all deleted, all inserted".
constexpr qsizetype MaxCells = 4'000'000;

void push(QList<WordDiff::Segment> &out, const QString &text, WordDiff::Kind kind) {
    if (text.isEmpty())
        return;
    if (!out.isEmpty() && out.last().kind == kind)
        out.last().text += text;
    else
        out.append({text, kind});
}

QVariantMap segmentMap(const QString &text, WordDiff::Kind kind) {
    return {{QStringLiteral("text"), text}, {QStringLiteral("kind"), WordDiff::kindName(kind)}};
}

// Split segments into lines on '\n', keeping only the kinds a side shows.
QVariantList lines(const QList<WordDiff::Segment> &segments, WordDiff::Kind hidden) {
    QVariantList result;
    QVariantList current;
    for (const WordDiff::Segment &segment : segments) {
        if (segment.kind == hidden)
            continue;
        const QStringList parts = segment.text.split(QLatin1Char('\n'));
        for (int i = 0; i < parts.size(); ++i) {
            if (i > 0) {
                result.append(QVariant(current));
                current.clear();
            }
            if (!parts.at(i).isEmpty())
                current.append(segmentMap(parts.at(i), segment.kind));
        }
    }
    if (!current.isEmpty() || result.isEmpty())
        result.append(QVariant(current));
    return result;
}

}

namespace WordDiff {

QString kindName(Kind kind) {
    switch (kind) {
    case Kind::Ins:
        return QStringLiteral("ins");
    case Kind::Del:
        return QStringLiteral("del");
    case Kind::Same:
        break;
    }
    return QStringLiteral("same");
}

QStringList tokenize(const QString &text) {
    QStringList tokens;
    qsizetype i = 0;
    const qsizetype n = text.size();
    while (i < n) {
        const QChar c = text.at(i);
        if (c.isHighSurrogate() && i + 1 < n) {
            tokens.append(text.mid(i, 2));
            i += 2;
            continue;
        }
        const CharClass cls = classify(c);
        if (cls == CharClass::Single) {
            tokens.append(QString(c));
            ++i;
            continue;
        }
        qsizetype j = i + 1;
        while (j < n && classify(text.at(j)) == cls && !text.at(j).isHighSurrogate())
            ++j;
        tokens.append(text.mid(i, j - i));
        i = j;
    }
    return tokens;
}

QList<Segment> diff(const QString &before, const QString &after) {
    const QStringList a = tokenize(before);
    const QStringList b = tokenize(after);

    qsizetype prefix = 0;
    while (prefix < a.size() && prefix < b.size() && a.at(prefix) == b.at(prefix))
        ++prefix;
    qsizetype suffix = 0;
    while (suffix < a.size() - prefix && suffix < b.size() - prefix
           && a.at(a.size() - 1 - suffix) == b.at(b.size() - 1 - suffix))
        ++suffix;

    QList<Segment> out;
    push(out, a.mid(0, prefix).join(QString()), Kind::Same);

    const QStringList ma = a.mid(prefix, a.size() - prefix - suffix);
    const QStringList mb = b.mid(prefix, b.size() - prefix - suffix);
    const qsizetype n = ma.size();
    const qsizetype m = mb.size();

    if (n * m > MaxCells) {
        push(out, ma.join(QString()), Kind::Del);
        push(out, mb.join(QString()), Kind::Ins);
    } else if (n > 0 || m > 0) {
        // lcs[i][j] = LCS length of ma[i..] and mb[j..]
        std::vector<int> lcs(static_cast<size_t>((n + 1) * (m + 1)), 0);
        const auto at = [m](qsizetype i, qsizetype j) { return static_cast<size_t>(i * (m + 1) + j); };
        for (qsizetype i = n - 1; i >= 0; --i)
            for (qsizetype j = m - 1; j >= 0; --j)
                lcs[at(i, j)] = ma.at(i) == mb.at(j) ? lcs[at(i + 1, j + 1)] + 1
                                                     : std::max(lcs[at(i + 1, j)], lcs[at(i, j + 1)]);
        qsizetype i = 0;
        qsizetype j = 0;
        while (i < n && j < m) {
            if (ma.at(i) == mb.at(j)) {
                push(out, ma.at(i), Kind::Same);
                ++i;
                ++j;
            } else if (lcs[at(i + 1, j)] >= lcs[at(i, j + 1)]) {
                push(out, ma.at(i++), Kind::Del);
            } else {
                push(out, mb.at(j++), Kind::Ins);
            }
        }
        while (i < n)
            push(out, ma.at(i++), Kind::Del);
        while (j < m)
            push(out, mb.at(j++), Kind::Ins);
    }

    push(out, a.mid(a.size() - suffix).join(QString()), Kind::Same);
    return out;
}

QVariantMap unified(const QString &before, const QString &after) {
    const QList<Segment> segments = diff(before.trimmed(), after.trimmed());
    return {{QStringLiteral("removed"), lines(segments, Kind::Ins)},
            {QStringLiteral("added"), lines(segments, Kind::Del)}};
}

}
