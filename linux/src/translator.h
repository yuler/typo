#pragma once

#include <QHash>
#include <QReadWriteLock>
#include <QTranslator>

#include <functional>

// JSON catalogs keyed by English source text. The language comes from the
// CLI `locale` setting; "auto" follows LC_ALL / LC_MESSAGES / LANG.
class Translator : public QTranslator {
    Q_OBJECT
    Q_PROPERTY(QString language READ language NOTIFY changed)

public:
    using EnvFn = std::function<QString(const char *)>;

    explicit Translator(QObject *parent = nullptr);

    // Returns a shipped catalog: "en" or "zh-CN".
    static QString resolveLocale(const QString &configured, const EnvFn &env);

    QString language() const;
    bool isEmpty() const override;
    QString translate(const char *context, const char *sourceText, const char *disambiguation = nullptr,
                      int n = -1) const override;

public slots:
    void setConfiguredLocale(const QString &configured);

signals:
    void changed();

private:
    void loadCatalog(const QString &code);

    QString m_language = QStringLiteral("en");
    QHash<QString, QString> m_strings;
    mutable QReadWriteLock m_lock;
};
