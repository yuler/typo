#pragma once

#include <QObject>
#include <QStringList>

#include <functional>

// Desktop integration that is the GUI's own business: window chrome choice,
// XDG autostart, $EDITOR, clipboard, and GNOME custom shortcuts.
class Platform : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString desktop READ desktop CONSTANT)
    Q_PROPERTY(QString session READ session CONSTANT)
    Q_PROPERTY(bool frameless READ frameless CONSTANT)
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)
    Q_PROPERTY(QString editorName READ editorName CONSTANT)
    Q_PROPERTY(QString version READ version CONSTANT)

public:
    using EnvFn = std::function<QString(const QString &)>;
    using FindFn = std::function<QString(const QString &)>;

    explicit Platform(QObject *parent = nullptr);

    // "gnome", "kde", "hyprland", "sway" or "other".
    static QString detectDesktop(const EnvFn &env);
    static QStringList editorCommand(const QString &path, const EnvFn &env, const FindFn &find);
    static QStringList parseGVariantStringList(const QString &text);
    static QString formatGVariantStringList(const QStringList &items);
    // Existing custom-keybinding paths plus ours, without duplicates, order kept.
    static QStringList mergeGnomeBindings(const QStringList &existing, const QStringList &ours);
    static QString autostartPath();
    static QString autostartEntry();

    QString desktop() const { return m_desktop; }
    QString session() const;
    bool frameless() const;
    bool autostart() const;
    void setAutostart(bool enabled);
    QString editorName() const;
    QString version() const;

    Q_INVOKABLE bool openInEditor(const QString &path);
    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE void openUrl(const QString &url);
    // Writes org.gnome.settings-daemon custom keybindings; returns an error message or "".
    Q_INVOKABLE QString installGnomeShortcuts();

signals:
    void autostartChanged();

private:
    QString m_desktop;
};
