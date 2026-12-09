#include "selection.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QProcess>
#include <QThread>
#include <cstdlib>

namespace {
constexpr auto kSentinel = u"\uFEFF\u200Btypo-sel\u200B";

bool ydotoolChord(const QList<QPair<int, int>> &events) {
    QStringList args{QStringLiteral("key")};
    for (const auto &event : events)
        args << QStringLiteral("%1:%2").arg(event.first).arg(event.second);
    QProcess process;
    process.start(QStringLiteral("ydotool"), args);
    if (!process.waitForFinished(2000))
        return false;
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

void ydotoolReleaseModifiers() {
    // KEY_LEFTCTRL=29, KEY_LEFTSHIFT=42, KEY_LEFTALT=56
    ydotoolChord({{29, 0}, {42, 0}, {56, 0}});
}

bool ydotoolCopy() {
    ydotoolReleaseModifiers();
    QThread::msleep(50);
    // Ctrl+C via keycodes (KEY_C=46)
    if (ydotoolChord({{29, 1}, {46, 1}, {46, 0}, {29, 0}}))
        return true;
    QProcess process;
    process.start(QStringLiteral("ydotool"), {QStringLiteral("key"), QStringLiteral("CTRL+c")});
    process.waitForFinished(2000);
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

QString wlPastePrimary() {
    QProcess process;
    process.start(QStringLiteral("wl-paste"),
                  {QStringLiteral("--primary"), QStringLiteral("--no-newline")});
    if (!process.waitForFinished(1500))
        return {};
    if (process.exitCode() != 0)
        return {};
    return QString::fromUtf8(process.readAllStandardOutput());
}

QString clipboardText() {
    QClipboard *clipboard = QGuiApplication::clipboard();
    return clipboard ? clipboard->text(QClipboard::Clipboard) : QString();
}

void setClipboardText(const QString &text) {
    if (QClipboard *clipboard = QGuiApplication::clipboard())
        clipboard->setText(text, QClipboard::Clipboard);
}

QString captureWayland() {
    const QString previous = clipboardText();
    setClipboardText(QString::fromUtf16(kSentinel));
    QThread::msleep(40);

    if (ydotoolCopy()) {
        QThread::msleep(100);
        const QString text = clipboardText();
        if (!text.isEmpty() && text != QString::fromUtf16(kSentinel)) {
            if (!previous.isEmpty())
                setClipboardText(previous);
            return text;
        }
    }

    if (!previous.isEmpty())
        setClipboardText(previous);

    const QString primary = wlPastePrimary().trimmed();
    if (!primary.isEmpty())
        return primary;

    return {};
}

QString captureFallback() {
    // Best-effort: read primary selection, then clipboard.
    if (QClipboard *clipboard = QGuiApplication::clipboard()) {
        const QString primary = clipboard->text(QClipboard::Selection).trimmed();
        if (!primary.isEmpty())
            return primary;
        return clipboard->text(QClipboard::Clipboard).trimmed();
    }
    return {};
}
} // namespace

bool Selection::inLinuxWayland() {
#if defined(Q_OS_LINUX)
    if (qEnvironmentVariableIsSet("WAYLAND_DISPLAY"))
        return true;
    const QByteArray session = qgetenv("XDG_SESSION_TYPE");
    return session.compare("wayland", Qt::CaseInsensitive) == 0;
#else
    return false;
#endif
}

QString Selection::capture() {
    if (inLinuxWayland())
        return captureWayland();
    return captureFallback();
}
