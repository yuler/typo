#include "translator.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QRegularExpression>

Translator::Translator(QObject *parent) : QTranslator(parent) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Translator::reload);

    const QString omarchyDir = QDir::homePath() + QStringLiteral("/.config/omarchy");
    if (QDir(omarchyDir).exists())
        m_watcher.addPath(omarchyDir);
    const QString languageFile = omarchyDir + QStringLiteral("/language");
    if (QFile::exists(languageFile))
        m_watcher.addPath(languageFile);

    reload();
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
    return m_strings.value(key, key);
}

void Translator::reload() {
    QString code = readOmarchyLanguage(QDir::homePath() + QStringLiteral("/.config/omarchy/language"));
    if (code.isEmpty()) {
        const QString ui = QLocale::system().name(); // e.g. zh_CN
        code = ui;
    }
    code = mapToCatalog(code);
    loadCatalog(code);
}

QString Translator::readOmarchyLanguage(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    const QString raw = QString::fromUtf8(file.readLine()).trimmed();
    static const QRegularExpression valid(QStringLiteral("^[a-z]{2,3}(-[A-Za-z]{2})?$"));
    return valid.match(raw).hasMatch() ? raw : QString();
}

QString Translator::mapToCatalog(const QString &code) {
    const QString normalized = QString(code).replace(QLatin1Char('_'), QLatin1Char('-'));
    if (normalized.startsWith(QLatin1String("zh")))
        return QStringLiteral("zh-CN");
    if (normalized.startsWith(QLatin1String("en")) || normalized.isEmpty())
        return QStringLiteral("en");
    // Fall back to English for languages we do not ship yet.
    if (normalized != QLatin1String("en") && normalized != QLatin1String("zh-CN"))
        return QStringLiteral("en");
    return normalized;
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

    const bool rtl = code.startsWith(QLatin1String("ar")) || code.startsWith(QLatin1String("he"))
        || code.startsWith(QLatin1String("fa")) || code.startsWith(QLatin1String("ur"));
    if (QGuiApplication::instance())
        QGuiApplication::setLayoutDirection(rtl ? Qt::RightToLeft : Qt::LeftToRight);

    emit changed();
}
