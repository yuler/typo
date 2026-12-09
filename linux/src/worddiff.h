#pragma once

#include <QList>
#include <QString>
#include <QStringList>
#include <QVariantMap>

// Word-level diff: LCS over word / whitespace / punctuation tokens (CJK
// characters are one token each, since they are not space separated).
namespace WordDiff {

enum class Kind { Same, Ins, Del };

struct Segment {
    QString text;
    Kind kind;
    bool operator==(const Segment &other) const { return text == other.text && kind == other.kind; }
};

QStringList tokenize(const QString &text);

// Adjacent segments of the same kind are merged.
QList<Segment> diff(const QString &before, const QString &after);

QString kindName(Kind kind);

// {removed: [[{text, kind}]…], added: [[…]…]} — the original split into lines
// with deletions marked, and the result split into lines with insertions marked.
QVariantMap unified(const QString &before, const QString &after);

}
