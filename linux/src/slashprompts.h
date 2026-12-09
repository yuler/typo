#pragma once

#include <QHash>
#include <QString>
#include <QStringList>
#include <QVector>
#include <QJsonObject>

struct SlashPrompt {
    QString id;
    QString key;
    QStringList aliases;
    QString value;

    QJsonObject toJson() const;
    static SlashPrompt fromJson(const QJsonObject &obj);
};

struct ResolvedPrompt {
    QString text;
    QString prompt;
    QString command; // empty => /default
};

namespace SlashPrompts {
QHash<QString, QString> parseMap(const QVector<SlashPrompt> &prompts);
ResolvedPrompt resolve(const QString &text, const QString &defaultPrompt,
                       const QHash<QString, QString> &map);
}
