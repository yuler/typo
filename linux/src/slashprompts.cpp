#include "slashprompts.h"

#include <QJsonArray>
#include <QRegularExpression>
#include <algorithm>

QJsonObject SlashPrompt::toJson() const {
    QJsonObject obj;
    if (!id.isEmpty())
        obj.insert(QStringLiteral("id"), id);
    obj.insert(QStringLiteral("key"), key);
    obj.insert(QStringLiteral("value"), value);
    QJsonArray aliasArray;
    for (const QString &alias : aliases)
        aliasArray.append(alias);
    obj.insert(QStringLiteral("aliases"), aliasArray);
    return obj;
}

SlashPrompt SlashPrompt::fromJson(const QJsonObject &obj) {
    SlashPrompt prompt;
    prompt.id = obj.value(QStringLiteral("id")).toString();
    prompt.key = obj.value(QStringLiteral("key")).toString();
    prompt.value = obj.value(QStringLiteral("value")).toString();
    const QJsonArray aliasArray = obj.value(QStringLiteral("aliases")).toArray();
    for (const QJsonValue &value : aliasArray)
        prompt.aliases.append(value.toString());
    return prompt;
}

QHash<QString, QString> SlashPrompts::parseMap(const QVector<SlashPrompt> &prompts) {
    QHash<QString, QString> map;
    for (const SlashPrompt &item : prompts) {
        const QString key = item.key.trimmed();
        const QString value = item.value.trimmed();
        if (!key.startsWith(QLatin1Char('/')) || value.isEmpty())
            continue;
        map.insert(key, value);
        for (const QString &alias : item.aliases) {
            const QString trimmed = alias.trimmed();
            if (trimmed.startsWith(QLatin1Char('/')))
                map.insert(trimmed, value);
        }
    }
    return map;
}

ResolvedPrompt SlashPrompts::resolve(const QString &text, const QString &defaultPrompt,
                                     const QHash<QString, QString> &map) {
    ResolvedPrompt resolved{text, defaultPrompt, {}};
    const QString trimmed = text.trimmed();
    if (trimmed.isEmpty())
        return resolved;

    const QStringList lines = trimmed.split(QRegularExpression(QStringLiteral("\r?\n")));
    const QString firstLine = lines.isEmpty() ? QString() : lines.first().trimmed();
    const QString lastLine = lines.isEmpty() ? QString() : lines.last().trimmed();

    QStringList keys = map.keys();
    std::sort(keys.begin(), keys.end(), [](const QString &a, const QString &b) {
        return a.size() > b.size();
    });

    auto matches = [](const QString &line, const QString &key) {
        return line == key || line.startsWith(key + QLatin1Char(' '));
    };

    for (const QString &key : keys) {
        const QString def = map.value(key).trimmed();
        if (def.isEmpty())
            continue;

        QString commandLine;
        QStringList contentLines;

        if (matches(firstLine, key)) {
            commandLine = firstLine;
            contentLines = lines.mid(1);
        } else if (matches(lastLine, key)) {
            commandLine = lastLine;
            contentLines = lines.mid(0, lines.size() - 1);
        } else if (lastLine.contains(QLatin1Char(' ') + key)) {
            const int idx = lastLine.lastIndexOf(QLatin1Char(' ') + key);
            const QString potential = lastLine.mid(idx + 1);
            if (!matches(potential, key))
                continue;
            commandLine = potential;
            contentLines = lines.mid(0, lines.size() - 1);
            contentLines.append(lastLine.left(idx));
        } else {
            continue;
        }

        const QString args = commandLine.mid(key.size()).trimmed();
        QString content = contentLines.join(QLatin1Char('\n')).trimmed();
        if (!args.isEmpty())
            content = (args + (content.isEmpty() ? QString() : QLatin1Char('\n') + content)).trimmed();

        resolved.text = content;
        resolved.prompt = def;
        resolved.command = key;
        return resolved;
    }

    return resolved;
}
