#include "cli.h"

#include <QTextStream>

QString Cli::usage() {
    return QStringLiteral(
        "Usage: typo [options]\n"
        "\n"
        "Typo is a selected-text AI helper. It runs in the background and\n"
        "opens a small indicator or Quick Pick when invoked.\n"
        "\n"
        "Options:\n"
        "  --selection    Capture the current selection, rewrite it with Typo\n"
        "                 Cloud, and paste the result back.\n"
        "  --quick-pick   Capture the current selection and open Quick Pick\n"
        "                 so you can choose a slash prompt.\n"
        "  --settings     Show the settings window.\n"
        "  --version      Print the version and exit.\n"
        "  -h, --help     Show this message and exit.\n"
        "\n"
        "On Hyprland, prefer binding these CLI flags (in-process global\n"
        "shortcuts can be flaky on Wayland):\n"
        "  bind = CTRL SHIFT, X, exec, typo --selection\n"
        "  bind = CTRL SHIFT, SPACE, exec, typo --quick-pick\n");
}

CliOptions Cli::parse(const QStringList &arguments) {
    CliOptions options;
    for (int i = 1; i < arguments.size(); ++i) {
        const QString &arg = arguments.at(i);
        if (arg == QLatin1String("-h") || arg == QLatin1String("--help"))
            options.help = true;
        else if (arg == QLatin1String("--version"))
            options.version = true;
        else if (arg == QLatin1String("--selection"))
            options.selection = true;
        else if (arg == QLatin1String("--quick-pick"))
            options.quickPick = true;
        else if (arg == QLatin1String("--settings"))
            options.settings = true;
        else {
            options.unknown = true;
            options.unknownArg = arg;
        }
    }
    return options;
}

std::optional<int> Cli::handleEarly(int argc, char *argv[]) {
    QStringList arguments;
    arguments.reserve(argc);
    for (int i = 0; i < argc; ++i)
        arguments.append(QString::fromLocal8Bit(argv[i]));

    const CliOptions options = parse(arguments);
    if (options.help) {
        QTextStream(stdout) << usage();
        return 0;
    }
    if (options.version) {
        QTextStream(stdout) << "typo " TYPO_VERSION "\n";
        return 0;
    }
    if (options.unknown) {
        QTextStream(stderr) << "Unknown option: " << options.unknownArg << "\n\n" << usage();
        return 2;
    }
    return std::nullopt;
}
