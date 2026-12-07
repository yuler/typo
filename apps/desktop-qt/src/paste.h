#pragma once

#include <QString>

namespace Paste {
// Write text to the clipboard and simulate Ctrl+V (ydotool on Wayland).
bool pasteText(const QString &text);
}
