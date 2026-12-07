#pragma once

#include <QString>
#include <QStringList>
#include <optional>

struct CliOptions {
    bool help = false;
    bool version = false;
    bool selection = false;
    bool quickPick = false;
    bool settings = false;
    bool unknown = false;
    QString unknownArg;
};

namespace Cli {
QString usage();
CliOptions parse(const QStringList &arguments);
// Handle --help/--version before QApplication exists. Returns exit code when done.
std::optional<int> handleEarly(int argc, char *argv[]);
}
