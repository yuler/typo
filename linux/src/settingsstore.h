#pragma once

#include "slashprompts.h"

#include <QObject>
#include <QString>
#include <QVector>

class SettingsStore : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString globalShortcut READ globalShortcut WRITE setGlobalShortcut NOTIFY changed)
    Q_PROPERTY(QString quickPickShortcut READ quickPickShortcut WRITE setQuickPickShortcut NOTIFY changed)
    Q_PROPERTY(QString defaultPrompt READ defaultPrompt WRITE setDefaultPrompt NOTIFY changed)
    Q_PROPERTY(bool copyResult READ copyResult WRITE setCopyResult NOTIFY changed)
    Q_PROPERTY(bool pinIndicator READ pinIndicator WRITE setPinIndicator NOTIFY changed)
    Q_PROPERTY(QString accessToken READ accessToken NOTIFY authChanged)
    Q_PROPERTY(QString email READ email NOTIFY authChanged)
    Q_PROPERTY(bool loggedIn READ loggedIn NOTIFY authChanged)

public:
    explicit SettingsStore(QObject *parent = nullptr);

    QString globalShortcut() const { return m_globalShortcut; }
    QString quickPickShortcut() const { return m_quickPickShortcut; }
    QString defaultPrompt() const { return m_defaultPrompt; }
    bool copyResult() const { return m_copyResult; }
    bool pinIndicator() const { return m_pinIndicator; }
    QString accessToken() const { return m_accessToken; }
    QString email() const { return m_email; }
    bool loggedIn() const { return !m_accessToken.isEmpty(); }
    QVector<SlashPrompt> slashPrompts() const { return m_slashPrompts; }

    void setGlobalShortcut(const QString &value);
    void setQuickPickShortcut(const QString &value);
    void setDefaultPrompt(const QString &value);
    void setCopyResult(bool value);
    void setPinIndicator(bool value);
    void setSlashPrompts(const QVector<SlashPrompt> &prompts);
    void setAuth(const QString &token, const QString &email);
    void clearAuth();

    Q_INVOKABLE void save();
    Q_INVOKABLE QVariantList slashPromptList() const;

signals:
    void changed();
    void authChanged();

private:
    QString settingsPath() const;
    QString authPath() const;
    void load();
    void saveSettings();
    void saveAuth();

    QString m_globalShortcut = QStringLiteral("Ctrl+Shift+X");
    QString m_quickPickShortcut = QStringLiteral("Ctrl+Shift+Space");
    QString m_defaultPrompt;
    bool m_copyResult = false;
    bool m_pinIndicator = false;
    QVector<SlashPrompt> m_slashPrompts;
    QString m_accessToken;
    QString m_email;
};
