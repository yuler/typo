#include <QtTest>

#include "cli.h"
#include "slashprompts.h"

class TypoQtTests : public QObject {
    Q_OBJECT

private slots:
    void cliParsesSelectionAndQuickPick();
    void cliHelpAndVersionAreEarly();
    void slashPromptResolvesLeadingCommand();
    void slashPromptFallsBackToDefault();
};

void TypoQtTests::cliParsesSelectionAndQuickPick() {
    const auto options = Cli::parse({QStringLiteral("typo"), QStringLiteral("--selection"), QStringLiteral("--quick-pick")});
    QVERIFY(options.selection);
    QVERIFY(options.quickPick);
    QVERIFY(!options.help);
}

void TypoQtTests::cliHelpAndVersionAreEarly() {
    const auto help = Cli::parse({QStringLiteral("typo"), QStringLiteral("--help")});
    QVERIFY(help.help);
    const auto version = Cli::parse({QStringLiteral("typo"), QStringLiteral("--version")});
    QVERIFY(version.version);
}

void TypoQtTests::slashPromptResolvesLeadingCommand() {
    QHash<QString, QString> map{{QStringLiteral("/p"), QStringLiteral("Polish this")}};
    const ResolvedPrompt resolved = SlashPrompts::resolve(QStringLiteral("/p\nHello world"),
                                                          QStringLiteral("default"), map);
    QCOMPARE(resolved.command, QStringLiteral("/p"));
    QCOMPARE(resolved.prompt, QStringLiteral("Polish this"));
    QCOMPARE(resolved.text, QStringLiteral("Hello world"));
}

void TypoQtTests::slashPromptFallsBackToDefault() {
    QHash<QString, QString> map;
    const ResolvedPrompt resolved = SlashPrompts::resolve(QStringLiteral("Hello"),
                                                          QStringLiteral("default prompt"), map);
    QVERIFY(resolved.command.isEmpty());
    QCOMPARE(resolved.prompt, QStringLiteral("default prompt"));
    QCOMPARE(resolved.text, QStringLiteral("Hello"));
}

QTEST_MAIN(TypoQtTests)
#include "typo_qt_tests.moc"
