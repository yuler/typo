#pragma once

#include <QString>

namespace Selection {
bool inLinuxWayland();
// Capture currently selected text. Wayland uses ydotool + sentinel + wl-paste --primary.
QString capture();
}
