#include "platform.h"

#include <QClipboard>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>

namespace {

QString envValue(const QString &name) {
    return qEnvironmentVariable(name.toLocal8Bit().constData());
}

struct GnomeBinding {
    const char *path;
    const char *name;
    const char *command;
    const char *binding;
};

const QString MediaKeysSchema = QStringLiteral("org.gnome.settings-daemon.plugins.media-keys");
const QString BindingSchema = QStringLiteral("org.gnome.settings-daemon.plugins.media-keys.custom-keybinding");

const GnomeBinding GnomeBindings[] = {
    {"/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/typo-refine/",
     "Typo: refine selection", "typo refine -s -p", "<Control><Shift>x"},
    {"/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/typo-pick/",
     "Typo: quick pick", "typo pick", "<Control><Shift>slash"},
};

QString gvariantString(const QString &value) {
    QString escaped = value;
    escaped.replace(QLatin1Char('\\'), QStringLiteral("\\\\")).replace(QLatin1Char('\''), QStringLiteral("\\'"));
    return QLatin1Char('\'') + escaped + QLatin1Char('\'');
}

bool gsettings(const QStringList &args, QString *output, QString *error) {
    QProcess process;
    process.start(QStringLiteral("gsettings"), args);
    if (!process.waitForFinished(5000) || process.exitStatus() != QProcess::NormalExit
        || process.exitCode() != 0) {
        if (error) {
            const QString stderrText = QString::fromUtf8(process.readAllStandardError()).trimmed();
            *error = stderrText.isEmpty() ? process.errorString() : stderrText;
        }
        return false;
    }
    if (output)
        *output = QString::fromUtf8(process.readAllStandardOutput()).trimmed();
    return true;
}

}

Platform::Platform(QObject *parent) : QObject(parent), m_desktop(detectDesktop(envValue)) {}

QString Platform::detectDesktop(const EnvFn &env) {
    const QString current = env(QStringLiteral("XDG_CURRENT_DESKTOP")).toLower();
    if (!env(QStringLiteral("HYPRLAND_INSTANCE_SIGNATURE")).isEmpty() || current.contains(QLatin1String("hyprland")))
        return QStringLiteral("hyprland");
    if (!env(QStringLiteral("SWAYSOCK")).isEmpty() || current.contains(QLatin1String("sway")))
        return QStringLiteral("sway");
    if (current.contains(QLatin1String("gnome")))
        return QStringLiteral("gnome");
    if (current.contains(QLatin1String("kde")))
        return QStringLiteral("kde");
    return QStringLiteral("other");
}

QString Platform::session() const {
    if (!qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY"))
        return QStringLiteral("wayland");
    if (!qEnvironmentVariableIsEmpty("DISPLAY"))
        return QStringLiteral("x11");
    return QString();
}

bool Platform::frameless() const {
    const QString forced = qEnvironmentVariable("TYPO_GUI_FRAMELESS");
    if (!forced.isEmpty())
        return forced != QLatin1String("0");
    return qEnvironmentVariable("XDG_CURRENT_DESKTOP").contains(QLatin1String("GNOME"), Qt::CaseInsensitive);
}

QString Platform::version() const {
    return QCoreApplication::applicationVersion();
}

QString Platform::autostartPath() {
    QString config = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (config.isEmpty())
        config = QDir::homePath() + QStringLiteral("/.config");
    return config + QStringLiteral("/autostart/typo-gui.desktop");
}

QString Platform::autostartEntry() {
    return QStringLiteral("[Desktop Entry]\n"
                          "Type=Application\n"
                          "Name=Typo\n"
                          "Comment=Selected-text AI helper\n"
                          "Exec=typo-gui\n"
                          "Icon=typo\n"
                          "Terminal=false\n"
                          "X-GNOME-Autostart-enabled=true\n");
}

bool Platform::autostart() const {
    return QFileInfo::exists(autostartPath());
}

void Platform::setAutostart(bool enabled) {
    if (enabled == autostart())
        return;
    const QString path = autostartPath();
    if (enabled) {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QSaveFile file(path);
        if (file.open(QIODevice::WriteOnly)) {
            file.write(autostartEntry().toUtf8());
            file.commit();
        }
    } else {
        QFile::remove(path);
    }
    emit autostartChanged();
}

QStringList Platform::editorCommand(const QString &path, const EnvFn &env, const FindFn &find) {
    QString editor = env(QStringLiteral("VISUAL")).trimmed();
    if (editor.isEmpty())
        editor = env(QStringLiteral("EDITOR")).trimmed();
    const QStringList editorArgs = QProcess::splitCommand(editor);
    if (!editorArgs.isEmpty()) {
        const QString terminalExec = find(QStringLiteral("xdg-terminal-exec"));
        if (!terminalExec.isEmpty())
            return QStringList{terminalExec} + editorArgs + QStringList{path};
        const QStringList terminal = QProcess::splitCommand(env(QStringLiteral("TERMINAL")).trimmed());
        if (!terminal.isEmpty())
            return terminal + QStringList{QStringLiteral("-e")} + editorArgs + QStringList{path};
    }
    return {QStringLiteral("xdg-open"), path};
}

QString Platform::editorName() const {
    QString editor = qEnvironmentVariable("VISUAL");
    if (editor.isEmpty())
        editor = qEnvironmentVariable("EDITOR");
    const QStringList parts = QProcess::splitCommand(editor);
    return parts.isEmpty() ? QString() : QFileInfo(parts.first()).fileName();
}

bool Platform::openInEditor(const QString &path) {
    const QStringList command = editorCommand(path, envValue, [](const QString &name) {
        return QStandardPaths::findExecutable(name);
    });
    return QProcess::startDetached(command.first(), command.mid(1));
}

void Platform::copyText(const QString &text) {
    if (QClipboard *clipboard = QGuiApplication::clipboard())
        clipboard->setText(text);
}

void Platform::openUrl(const QString &url) {
    QDesktopServices::openUrl(QUrl(url));
}

QStringList Platform::parseGVariantStringList(const QString &text) {
    static const QRegularExpression item(QStringLiteral("'((?:[^'\\\\]|\\\\.)*)'"));
    QStringList out;
    auto it = item.globalMatch(text);
    while (it.hasNext())
        out.append(it.next().captured(1));
    return out;
}

QString Platform::formatGVariantStringList(const QStringList &items) {
    QStringList quoted;
    for (const QString &value : items)
        quoted.append(gvariantString(value));
    return QLatin1Char('[') + quoted.join(QStringLiteral(", ")) + QLatin1Char(']');
}

QStringList Platform::mergeGnomeBindings(const QStringList &existing, const QStringList &ours) {
    QStringList merged = existing;
    for (const QString &path : ours)
        if (!merged.contains(path))
            merged.append(path);
    return merged;
}

QString Platform::installGnomeShortcuts() {
    if (QStandardPaths::findExecutable(QStringLiteral("gsettings")).isEmpty())
        return tr("gsettings was not found.");

    QString current;
    QString error;
    if (!gsettings({QStringLiteral("get"), MediaKeysSchema, QStringLiteral("custom-keybindings")}, &current, &error))
        return error;

    QStringList ours;
    for (const GnomeBinding &binding : GnomeBindings)
        ours.append(QString::fromLatin1(binding.path));
    const QStringList existing = parseGVariantStringList(current);
    const QStringList merged = mergeGnomeBindings(existing, ours);

    for (const GnomeBinding &binding : GnomeBindings) {
        const QString schema = BindingSchema + QLatin1Char(':') + QString::fromLatin1(binding.path);
        const QList<QPair<QString, QString>> values = {
            {QStringLiteral("name"), QString::fromUtf8(binding.name)},
            {QStringLiteral("command"), QString::fromUtf8(binding.command)},
            {QStringLiteral("binding"), QString::fromUtf8(binding.binding)},
        };
        for (const auto &value : values)
            if (!gsettings({QStringLiteral("set"), schema, value.first, gvariantString(value.second)}, nullptr, &error))
                return error;
    }
    if (merged != existing
        && !gsettings({QStringLiteral("set"), MediaKeysSchema, QStringLiteral("custom-keybindings"),
                       formatGVariantStringList(merged)},
                      nullptr, &error))
        return error;
    return QString();
}
