#include "translator.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>

Translator::Translator(QObject *parent) : QTranslator(parent) {
    setConfiguredLocale(QStringLiteral("auto"));
}

QString Translator::resolveLocale(const QString &configured, const EnvFn &env) {
    QString tag = configured.trimmed();
    if (tag.isEmpty() || tag.compare(QLatin1String("auto"), Qt::CaseInsensitive) == 0) {
        tag.clear();
        for (const char *name : {"LC_ALL", "LC_MESSAGES", "LANG"}) {
            const QString value = env(name);
            if (!value.isEmpty() && value != QLatin1String("C") && value != QLatin1String("POSIX")) {
                tag = value;
                break;
            }
        }
    }
    const QString language = tag.section(QLatin1Char('.'), 0, 0)
                                 .section(QLatin1Char('@'), 0, 0)
                                 .replace(QLatin1Char('_'), QLatin1Char('-'))
                                 .section(QLatin1Char('-'), 0, 0)
                                 .toLower();
    return language == QLatin1String("zh") ? QStringLiteral("zh-CN") : QStringLiteral("en");
}

void Translator::setConfiguredLocale(const QString &configured) {
    loadCatalog(resolveLocale(configured, [](const char *name) { return qEnvironmentVariable(name); }));
}

QString Translator::language() const {
    QReadLocker locker(&m_lock);
    return m_language;
}

bool Translator::isEmpty() const {
    QReadLocker locker(&m_lock);
    return m_strings.isEmpty();
}

QString Translator::translate(const char *, const char *sourceText, const char *, int) const {
    if (!sourceText)
        return {};
    const QString key = QString::fromUtf8(sourceText);
    QReadLocker locker(&m_lock);
    return m_strings.value(key);
}

void Translator::loadCatalog(const QString &code) {
    QHash<QString, QString> strings;
    if (code != QLatin1String("en")) {
        QFile file(QStringLiteral(":/i18n/%1.json").arg(code));
        if (file.open(QIODevice::ReadOnly)) {
            const QJsonObject obj = QJsonDocument::fromJson(file.readAll()).object();
            for (auto it = obj.begin(); it != obj.end(); ++it)
                strings.insert(it.key(), it.value().toString());
        }
    }
    {
        QWriteLocker locker(&m_lock);
        if (m_language == code && m_strings == strings)
            return;
        m_language = code;
        m_strings = strings;
    }
    QLocale::setDefault(QLocale(code == QLatin1String("zh-CN") ? QStringLiteral("zh_CN") : QStringLiteral("en_US")));
    emit changed();
}
