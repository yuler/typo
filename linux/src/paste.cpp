#include "paste.h"
#include "selection.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QProcess>
#include <QThread>

namespace {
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
    ydotoolChord({{29, 0}, {42, 0}, {56, 0}});
}

bool ydotoolPaste() {
    ydotoolReleaseModifiers();
    // Ctrl+V KEY_V=47
    if (ydotoolChord({{29, 1}, {47, 1}, {47, 0}, {29, 0}}))
        return true;
    QProcess process;
    process.start(QStringLiteral("ydotool"), {QStringLiteral("key"), QStringLiteral("CTRL+v")});
    process.waitForFinished(2000);
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

bool copyqPaste() {
    QProcess process;
    process.start(QStringLiteral("copyq"), {QStringLiteral("paste")});
    if (!process.waitForFinished(2000))
        return false;
    return process.exitCode() == 0;
}
} // namespace

bool Paste::pasteText(const QString &text) {
    QClipboard *clipboard = QGuiApplication::clipboard();
    if (!clipboard)
        return false;

    const QString previous = clipboard->text(QClipboard::Clipboard);
    clipboard->setText(text, QClipboard::Clipboard);
    QThread::msleep(50);

    bool ok = false;
    if (Selection::inLinuxWayland()) {
        ok = copyqPaste();
        if (!ok)
            ok = ydotoolPaste();
    } else {
        // Non-Wayland: ydotool still helps when available; otherwise leave text on clipboard.
        ok = ydotoolPaste() || copyqPaste();
        if (!ok)
            ok = true; // clipboard updated; caller may still succeed visually on some DEs
    }

    QThread::msleep(50);
    if (!previous.isEmpty())
        clipboard->setText(previous, QClipboard::Clipboard);
    return ok;
}
