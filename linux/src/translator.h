#pragma once

#include <QHash>
#include <QTranslator>
#include <QFileSystemWatcher>
#include <QTimer>
#include <QReadWriteLock>

// Follows Omarchy language file (~/.config/omarchy/language) when present,
// otherwise the system UI language. Catalogs are JSON keyed by English text.
class Translator : public QTranslator {
    Q_OBJECT
    Q_PROPERTY(QString language READ language NOTIFY changed)

public:
    explicit Translator(QObject *parent = nullptr);

    QString language() const;
    bool isEmpty() const override;
    QString translate(const char *context, const char *sourceText,
                      const char *disambiguation = nullptr, int n = -1) const override;

signals:
    void changed();

private slots:
    void reload();

private:
    static QString readOmarchyLanguage(const QString &path);
    static QString mapToCatalog(const QString &code);
    void loadCatalog(const QString &code);

    QString m_language = QStringLiteral("en");
    QHash<QString, QString> m_strings;
    mutable QReadWriteLock m_lock;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
