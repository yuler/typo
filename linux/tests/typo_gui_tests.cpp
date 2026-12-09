#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonObject>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTimeZone>
#include <QtTest>

#include "authcontroller.h"
#include "clirunner.h"
#include "doctormodel.h"
#include "historymodel.h"
#include "picker.h"
#include "platform.h"
#include "promptsmodel.h"
#include "settingsmodel.h"
#include "translator.h"
#include "worddiff.h"

namespace {

// Per-test fake CLI state: a temp config dir and an argv log.
class FakeCli {
public:
    FakeCli() {
        qputenv("FAKE_TYPO_DIR", dir.path().toUtf8());
        qputenv("FAKE_TYPO_LOG", logPath().toUtf8());
        qunsetenv("FAKE_TYPO_SCENARIO");
    }
    QString logPath() const { return dir.filePath(QStringLiteral("argv.log")); }
    QList<QStringList> calls() const {
        QList<QStringList> out;
        QFile file(logPath());
        if (!file.open(QIODevice::ReadOnly))
            return out;
        for (const QByteArray &line : file.readAll().split('\n'))
            if (!line.isEmpty())
                out.append(QString::fromUtf8(line).split(QChar(0x1f)));
        return out;
    }
    bool called(const QStringList &args) const {
        for (const QStringList &call : calls())
            if (call.mid(1) == args)
                return true;
        return false;
    }

    QTemporaryDir dir;
};

CliResult runSync(CliRunner &cli, const QStringList &args, int timeoutMs = CliRunner::DefaultTimeoutMs,
                  QList<QJsonObject> *events = nullptr) {
    CliJob *job = cli.start(args, timeoutMs);
    QSignalSpy finished(job, &CliJob::finished);
    if (events)
        QObject::connect(job, &CliJob::event, [events](const QJsonObject &e) { events->append(e); });
    if (!finished.wait(10000))
        return {};
    return finished.first().first().value<CliResult>();
}

void writeAtomically(const QString &path, const QByteArray &content) {
    const QString tmp = path + QStringLiteral(".tmp");
    QFile file(tmp);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(content);
    file.close();
    QFile::remove(path);
    QVERIFY(QFile::rename(tmp, path));
}

}

class CliRunnerTest : public QObject {
    Q_OBJECT

private slots:
    void resolvesFromEnv() {
        CliRunner cli;
        QVERIFY(cli.available());
        QVERIFY(cli.program().endsWith(QStringLiteral("fake-typo")));
    }

    void oneShotJson() {
        FakeCli fake;
        CliRunner cli;
        const CliResult r = runSync(cli, {QStringLiteral("config"), QStringLiteral("path")});
        QVERIFY(r.ok);
        QCOMPARE(r.exitCode, 0);
        QCOMPARE(r.data.toObject().value(QStringLiteral("dir")).toString(), fake.dir.path());
        QCOMPARE(fake.calls().first(), QStringList({"--json", "config", "path"}));
    }

    void jsonArrayData() {
        FakeCli fake;
        CliRunner cli;
        const CliResult r = runSync(cli, {QStringLiteral("prompts"), QStringLiteral("list")});
        QVERIFY(r.ok);
        QCOMPARE(r.data.toArray().size(), 2);
    }

    void streamsEvents() {
        FakeCli fake;
        CliRunner cli;
        QList<QJsonObject> events;
        const CliResult r = runSync(cli, {QStringLiteral("stream")}, CliRunner::DefaultTimeoutMs, &events);
        QVERIFY(r.ok);
        QStringList names;
        for (const QJsonObject &e : events)
            names << e.value(QStringLiteral("event")).toString();
        QCOMPARE(names, QStringList({"capturing", "processing", "done"}));
        QCOMPARE(r.data.toObject().value(QStringLiteral("result")).toString(), QStringLiteral("Hello"));
    }

    void errorEventAndExitCode() {
        FakeCli fake;
        CliRunner cli;
        QList<QJsonObject> events;
        const CliResult r = runSync(cli, {QStringLiteral("fail")}, CliRunner::DefaultTimeoutMs, &events);
        QVERIFY(!r.ok);
        QCOMPARE(r.exitCode, 4);
        QCOMPARE(r.errorCode, QStringLiteral("invalid_input"));
        QCOMPARE(r.errorMessage, QStringLiteral("Prompt value cannot be empty"));
        QCOMPARE(events.size(), 1);
    }

    void missingBinary() {
        const QByteArray saved = qgetenv("TYPO_CLI");
        qputenv("TYPO_CLI", "/nonexistent/typo");
        CliRunner cli;
        qputenv("TYPO_CLI", saved);
        QVERIFY(!cli.available());
        const CliResult r = runSync(cli, {QStringLiteral("doctor")});
        QVERIFY(!r.ok);
        QCOMPARE(r.errorCode, QStringLiteral("cli_not_found"));
    }

    void cancel() {
        FakeCli fake;
        CliRunner cli;
        CliJob *job = cli.start({QStringLiteral("sleep")});
        QSignalSpy finished(job, &CliJob::finished);
        QTimer::singleShot(150, job, &CliJob::cancel);
        QVERIFY(finished.wait(5000));
        const CliResult r = finished.first().first().value<CliResult>();
        QVERIFY(!r.ok);
        QCOMPARE(r.errorCode, QStringLiteral("cancelled"));
    }

    void timeout() {
        FakeCli fake;
        CliRunner cli;
        QElapsedTimer timer;
        timer.start();
        const CliResult r = runSync(cli, {QStringLiteral("sleep")}, 300);
        QCOMPARE(r.errorCode, QStringLiteral("timeout"));
        QVERIFY(timer.elapsed() < 5000);
    }

    void valuesStayPositional() {
        FakeCli fake;
        CliRunner cli;
        runSync(cli, {QStringLiteral("config"), QStringLiteral("set"), QStringLiteral("default_prompt"),
                      QStringLiteral("--not-a-flag")});
        QCOMPARE(fake.calls().first().first(), QStringLiteral("--json"));
        QVERIFY(fake.called({"config", "set", "default_prompt", "--not-a-flag"}));
    }
};

class SettingsModelTest : public QObject {
    Q_OBJECT

private slots:
    void loadsSettings() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        QSignalSpy changed(&settings, &SettingsModel::changed);
        settings.reload();
        QTRY_VERIFY(settings.loaded());
        QCOMPARE(settings.settingsPath(), fake.dir.filePath(QStringLiteral("settings.json")));
        QCOMPARE(settings.aiProvider(), QStringLiteral("typo"));
        QVERIFY(settings.copyResult());
        QVERIFY(!settings.autoselect());
        QCOMPARE(settings.locale(), QStringLiteral("en"));
        QCOMPARE(settings.status(), QStringLiteral("auto"));
        QCOMPARE(settings.defaultPrompt(), QStringLiteral("Fix grammar and spelling."));
        QCOMPARE(settings.slashPrompts().size(), 2);
        QVERIFY(!settings.deepseekKeySet());
    }

    void writesThroughCli() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        settings.reload();
        QTRY_VERIFY(settings.loaded());
        QSignalSpy saved(&settings, &SettingsModel::saved);
        settings.setBool(QStringLiteral("autoselect"), true);
        QVERIFY(settings.autoselect());
        QVERIFY(saved.wait());
        QVERIFY(fake.called({"config", "set", "autoselect", "true"}));
        settings.set(QStringLiteral("deepseek_api_key"), QStringLiteral("sk-secret"));
        QVERIFY(settings.deepseekKeySet());
        QVERIFY(saved.wait());
        QVERIFY(fake.called({"config", "set", "deepseek_api_key", "sk-secret"}));
    }

    void reloadsOnExternalEditsAcrossAtomicRenames() {
        FakeCli fake;
        const QString path = fake.dir.filePath(QStringLiteral("settings.json"));
        writeAtomically(path, R"({"ai_provider":"typo","locale":"auto"})");
        CliRunner cli;
        SettingsModel settings(&cli);
        settings.reload();
        QTRY_VERIFY(settings.loaded());
        QCOMPARE(settings.aiProvider(), QStringLiteral("typo"));

        writeAtomically(path, R"({"ai_provider":"ollama","ollama_model":"llama3"})");
        QTRY_COMPARE_WITH_TIMEOUT(settings.aiProvider(), QStringLiteral("ollama"), 5000);
        QCOMPARE(settings.ollamaModel(), QStringLiteral("llama3"));

        writeAtomically(path, R"({"ai_provider":"deepseek","deepseek_api_key":"***"})");
        QTRY_COMPARE_WITH_TIMEOUT(settings.aiProvider(), QStringLiteral("deepseek"), 5000);
        QVERIFY(settings.deepseekKeySet());
    }

    void reportsCliErrors() {
        const QByteArray saved = qgetenv("TYPO_CLI");
        qputenv("TYPO_CLI", "/nonexistent/typo");
        CliRunner cli;
        qputenv("TYPO_CLI", saved);
        SettingsModel settings(&cli);
        settings.reload();
        QTRY_COMPARE(settings.errorCode(), QStringLiteral("cli_not_found"));
        QVERIFY(!settings.loaded());
    }
};

class PromptsModelTest : public QObject {
    Q_OBJECT

private slots:
    void rowsFollowSettings() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        PromptsModel prompts(&cli, &settings);
        settings.reload();
        QTRY_COMPARE(prompts.rowCount(), 2);
        const QVariantMap first = prompts.get(0);
        QCOMPARE(first.value(QStringLiteral("key")).toString(), QStringLiteral("/fix"));
        QCOMPARE(first.value(QStringLiteral("aliasText")).toString(), QStringLiteral("/f"));
        QCOMPARE(first.value(QStringLiteral("promptId")).toString(), QStringLiteral("p1"));
        QCOMPARE(prompts.indexOfKey(QStringLiteral("/short")), 1);
        QCOMPARE(prompts.indexOfKey(QStringLiteral("/nope")), -1);
    }

    void addPassesAliases() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        PromptsModel prompts(&cli, &settings);
        QSignalSpy saved(&prompts, &PromptsModel::saved);
        prompts.save(QString(), QStringLiteral("new"), QStringLiteral("/n, nn"), QStringLiteral("Do it"));
        QVERIFY(saved.wait());
        QCOMPARE(saved.first().first().toString(), QStringLiteral("/new"));
        QVERIFY(fake.called({"prompts", "add", "--key", "new", "--value", "Do it", "--alias", "/n", "--alias", "nn"}));
    }

    void updateCanClearAliases() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        PromptsModel prompts(&cli, &settings);
        QSignalSpy saved(&prompts, &PromptsModel::saved);
        prompts.save(QStringLiteral("/fix"), QStringLiteral("/fix"), QString(), QStringLiteral("Fix it"));
        QVERIFY(saved.wait());
        QVERIFY(fake.called({"prompts", "update", "/fix", "--key", "/fix", "--value", "Fix it", "--alias", ""}));
    }

    void deleteAndDefault() {
        FakeCli fake;
        CliRunner cli;
        SettingsModel settings(&cli);
        PromptsModel prompts(&cli, &settings);
        QSignalSpy removed(&prompts, &PromptsModel::removed);
        prompts.remove(QStringLiteral("/short"));
        QVERIFY(removed.wait());
        QSignalSpy saved(&prompts, &PromptsModel::saved);
        prompts.saveDefault(QStringLiteral("Be nice"));
        QVERIFY(saved.wait());
        QVERIFY(fake.called({"prompts", "delete", "/short"}));
        QVERIFY(fake.called({"prompts", "default", "Be nice"}));
    }

    void cliPreview() {
        CliRunner cli;
        SettingsModel settings(&cli);
        PromptsModel prompts(&cli, &settings);
        QCOMPARE(prompts.cliPreview("/t", "/t", "", "Translate to English", false),
                 QStringLiteral("$ typo prompts update /t --value 'Translate to English'"));
        QCOMPARE(prompts.cliPreview("/t", "/tr", "a, b", "x", false),
                 QStringLiteral("$ typo prompts update /t --key /tr --alias a --alias b --value x"));
        QCOMPARE(prompts.cliPreview("", "", "", "Don't", false),
                 QStringLiteral("$ typo prompts add --key /key --value 'Don'\\''t'"));
        QCOMPARE(prompts.cliPreview("", "", "", "Be brief", true),
                 QStringLiteral("$ typo prompts default 'Be brief'"));
    }

    void parsesAliases() {
        QCOMPARE(PromptsModel::parseAliases(" /a, b  /c,,"), QStringList({"/a", "b", "/c"}));
        QVERIFY(PromptsModel::parseAliases("  ").isEmpty());
    }
};

class HistoryModelTest : public QObject {
    Q_OBJECT

private slots:
    void pages() {
        FakeCli fake;
        CliRunner cli;
        HistoryModel history(&cli);
        history.refresh();
        QVERIFY(history.loading());
        QTRY_VERIFY(history.loaded());
        QCOMPARE(history.rowCount(), 2);
        QVERIFY(history.hasMore());
        QCOMPARE(history.get(0).value(QStringLiteral("promptKey")).toString(), QStringLiteral("/fix"));
        QCOMPARE(history.get(0).value(QStringLiteral("durationMs")).toLongLong(), 1200);

        history.loadMore();
        QTRY_COMPARE(history.loadedCount(), 3);
        QVERIFY(!history.hasMore());
        QVERIFY(fake.called({"history", "list", "--page", "2"}));
        QCOMPARE(history.get(2).value(QStringLiteral("durationMs")).toLongLong(), -1);
        QCOMPARE(history.recent().size(), 3);
    }

    void filtersAndSearchLoadedItems() {
        FakeCli fake;
        CliRunner cli;
        HistoryModel history(&cli);
        history.setNow(QDateTime(QDate(2026, 12, 9), QTime(12, 0), QTimeZone::utc()).toLocalTime());
        history.refresh();
        QTRY_VERIFY(history.loaded());
        history.loadMore();
        QTRY_COMPARE(history.loadedCount(), 3);

        history.setFilter(QStringLiteral("today"));
        QCOMPARE(history.rowCount(), 1);
        history.setFilter(QStringLiteral("week"));
        QCOMPARE(history.rowCount(), 2);
        history.setFilter(QStringLiteral("month"));
        QCOMPARE(history.rowCount(), 3);
        history.setFilter(QStringLiteral("all"));
        history.setSearch(QStringLiteral("SHORTER"));
        QCOMPARE(history.rowCount(), 1);
        QCOMPARE(history.get(0).value(QStringLiteral("recordId")).toString(), QStringLiteral("h2"));
        QCOMPARE(history.indexOfId(QStringLiteral("h1")), -1);
        history.setSearch(QString());
        QCOMPARE(history.indexOfId(QStringLiteral("h1")), 0);
    }

    void dayLabels() {
        CliRunner cli;
        HistoryModel history(&cli);
        const QDateTime now(QDate(2026, 12, 9), QTime(12, 0));
        history.setNow(now);
        QCOMPARE(history.dayLabel(now.addSecs(-3600)), QStringLiteral("Today"));
        QCOMPARE(history.dayLabel(now.addDays(-1)), QStringLiteral("Yesterday"));
        QCOMPARE(history.dayLabel(QDateTime(QDate(2026, 12, 2), QTime(9, 0))), QStringLiteral("Wed, Dec 2"));
        QCOMPARE(history.dayLabel(QDateTime(QDate(2025, 3, 1), QTime(9, 0))), QStringLiteral("Mar 1, 2025"));
        QCOMPARE(history.durationLabel(1234), QStringLiteral("1.2s"));
        QCOMPARE(history.durationLabel(800), QStringLiteral("800ms"));
        QCOMPARE(history.durationLabel(-1), QString());
    }

    void unauthorized() {
        FakeCli fake;
        qputenv("FAKE_TYPO_SCENARIO", "signed_out");
        CliRunner cli;
        HistoryModel history(&cli);
        history.refresh();
        QTRY_COMPARE(history.errorCode(), QStringLiteral("unauthorized"));
        QVERIFY(!history.loaded());
        qunsetenv("FAKE_TYPO_SCENARIO");
    }

    void removes() {
        FakeCli fake;
        CliRunner cli;
        HistoryModel history(&cli);
        history.refresh();
        QTRY_VERIFY(history.loaded());
        QSignalSpy removed(&history, &HistoryModel::removed);
        history.remove(QStringLiteral("h1"));
        QVERIFY(removed.wait());
        QCOMPARE(history.rowCount(), 1);
        QSignalSpy failed(&history, &HistoryModel::removeFailed);
        history.remove(QStringLiteral("missing"));
        QVERIFY(failed.wait());
        QVERIFY(fake.called({"history", "delete", "h1"}));
    }
};

class DoctorAuthTest : public QObject {
    Q_OBJECT

private slots:
    void parsesDoctor() {
        FakeCli fake;
        CliRunner cli;
        DoctorModel doctor(&cli);
        doctor.run();
        QTRY_VERIFY(doctor.loaded());
        QCOMPARE(doctor.session(), QStringLiteral("wayland"));
        QCOMPARE(doctor.desktop(), QStringLiteral("gnome"));
        QCOMPARE(doctor.distroName(), QStringLiteral("Ubuntu"));
        QCOMPARE(doctor.packageManager(), QStringLiteral("apt"));
        QCOMPARE(doctor.checks().size(), 4);
        QCOMPARE(doctor.failingRequired(), 1);
        QCOMPARE(doctor.failingOptional(), 1);
        const QVariantMap notify = doctor.checks().at(2).toMap();
        QCOMPARE(notify.value(QStringLiteral("fix")).toString(), QStringLiteral("sudo apt install libnotify-bin"));
        QCOMPARE(doctor.checks().at(0).toMap().value(QStringLiteral("fix")).toString(), QString());
    }

    void authStatus() {
        FakeCli fake;
        CliRunner cli;
        AuthController auth(&cli);
        auth.refresh();
        QTRY_VERIFY(auth.known());
        QVERIFY(auth.loggedIn());
        QCOMPARE(auth.email(), QStringLiteral("ada@example.com"));

        qputenv("FAKE_TYPO_SCENARIO", "signed_out");
        AuthController out(&cli);
        out.refresh();
        QTRY_VERIFY(out.known());
        QVERIFY(!out.loggedIn());
        qunsetenv("FAKE_TYPO_SCENARIO");
    }

    void loginStreamsCodeThenAuthenticated() {
        FakeCli fake;
        qputenv("FAKE_TYPO_SCENARIO", "signed_out");
        CliRunner cli;
        AuthController auth(&cli);
        QSignalSpy signedIn(&auth, &AuthController::signedIn);
        auth.login();
        QVERIFY(auth.signingIn());
        QTRY_COMPARE(auth.userCode(), QStringLiteral("ABCD-1234"));
        QCOMPARE(auth.verificationUri(), QStringLiteral("https://example.com/device"));
        QVERIFY(signedIn.wait());
        QVERIFY(auth.loggedIn());
        QVERIFY(!auth.signingIn());
        QCOMPARE(auth.email(), QStringLiteral("ada@example.com"));
        qunsetenv("FAKE_TYPO_SCENARIO");
    }

    void loginCanBeCancelled() {
        FakeCli fake;
        qputenv("FAKE_TYPO_LOGIN_DELAY", "20");
        CliRunner cli;
        AuthController auth(&cli);
        auth.login();
        QTRY_COMPARE(auth.userCode(), QStringLiteral("ABCD-1234"));
        auth.cancelLogin();
        QTRY_VERIFY_WITH_TIMEOUT(!auth.signingIn(), 5000);
        QVERIFY(auth.error().isEmpty());
        QCOMPARE(auth.userCode(), QString());
        qunsetenv("FAKE_TYPO_LOGIN_DELAY");
    }
};

class WordDiffTest : public QObject {
    Q_OBJECT

private slots:
    void tokenizes() {
        QCOMPARE(WordDiff::tokenize("Hello, world  ok"), QStringList({"Hello", ",", " ", "world", "  ", "ok"}));
        QCOMPARE(WordDiff::tokenize(QStringLiteral("你好 ab")), QStringList({"你", "好", " ", "ab"}));
        QVERIFY(WordDiff::tokenize(QString()).isEmpty());
    }

    void diffsWords() {
        using WordDiff::Kind;
        const QList<WordDiff::Segment> segments = WordDiff::diff("helo wrld, this are a test", "Hello world, this is a test.");
        QString before;
        QString after;
        for (const WordDiff::Segment &s : segments) {
            if (s.kind != Kind::Ins)
                before += s.text;
            if (s.kind != Kind::Del)
                after += s.text;
        }
        QCOMPARE(before, QStringLiteral("helo wrld, this are a test"));
        QCOMPARE(after, QStringLiteral("Hello world, this is a test."));
        QVERIFY(segments.contains(WordDiff::Segment{", this ", Kind::Same}));
        QVERIFY(segments.contains(WordDiff::Segment{"are", Kind::Del}));
        QVERIFY(segments.contains(WordDiff::Segment{"is", Kind::Ins}));
        QCOMPARE(segments.last(), (WordDiff::Segment{".", Kind::Ins}));
    }

    void identicalAndEmpty() {
        const auto same = WordDiff::diff("a b", "a b");
        QCOMPARE(same.size(), 1);
        QCOMPARE(same.first().kind, WordDiff::Kind::Same);
        const auto inserted = WordDiff::diff("", "new");
        QCOMPARE(inserted.size(), 1);
        QCOMPARE(inserted.first(), (WordDiff::Segment{"new", WordDiff::Kind::Ins}));
    }

    void unifiedSplitsLines() {
        const QVariantMap u = WordDiff::unified("one\ntwo old", "one\ntwo new");
        const QVariantList removed = u.value("removed").toList();
        const QVariantList added = u.value("added").toList();
        QCOMPARE(removed.size(), 2);
        QCOMPARE(added.size(), 2);
        const QVariantList lastAdded = added.at(1).toList();
        QCOMPARE(lastAdded.last().toMap().value("kind").toString(), QStringLiteral("ins"));
        QCOMPARE(lastAdded.last().toMap().value("text").toString(), QStringLiteral("new"));
        for (const QVariant &segment : removed.at(1).toList())
            QVERIFY(segment.toMap().value("kind").toString() != QLatin1String("ins"));
    }
};

class LocaleTest : public QObject {
    Q_OBJECT

private slots:
    void resolves_data() {
        QTest::addColumn<QString>("configured");
        QTest::addColumn<QString>("lcAll");
        QTest::addColumn<QString>("lang");
        QTest::addColumn<QString>("expected");
        QTest::newRow("auto zh") << "auto" << "" << "zh_CN.UTF-8" << "zh-CN";
        QTest::newRow("LC_ALL wins") << "auto" << "de_DE.UTF-8" << "zh_CN.UTF-8" << "en";
        QTest::newRow("C locale") << "auto" << "" << "C" << "en";
        QTest::newRow("empty") << "" << "" << "" << "en";
        QTest::newRow("explicit zh") << "zh-CN" << "" << "en_US.UTF-8" << "zh-CN";
        QTest::newRow("explicit en") << "en" << "zh_TW.UTF-8" << "" << "en";
        QTest::newRow("zh_TW auto") << "AUTO" << "zh_TW.UTF-8" << "" << "zh-CN";
    }

    void resolves() {
        QFETCH(QString, configured);
        QFETCH(QString, lcAll);
        QFETCH(QString, lang);
        QFETCH(QString, expected);
        const auto env = [&](const char *name) {
            if (qstrcmp(name, "LC_ALL") == 0)
                return lcAll;
            if (qstrcmp(name, "LANG") == 0)
                return lang;
            return QString();
        };
        QCOMPARE(Translator::resolveLocale(configured, env), expected);
    }

    void translates() {
        Translator translator;
        translator.setConfiguredLocale(QStringLiteral("zh-CN"));
        QCOMPARE(translator.language(), QStringLiteral("zh-CN"));
        QCOMPARE(translator.translate("", "Settings"), QStringLiteral("设置"));
        QCOMPARE(translator.translate("", "no such string"), QString());
        translator.setConfiguredLocale(QStringLiteral("en"));
        QCOMPARE(translator.translate("", "Settings"), QString());
    }
};

class PickTest : public QObject {
    Q_OBJECT

private slots:
    void ranksKeyPrefixFirst() {
        const QStringList lines{"/short  Make it shorter", "/fix  Fix grammar", "/t  Translate shortly", "/s  Summarize"};
        QCOMPARE(PickFilter::rank(lines, ""), QList<int>({0, 1, 2, 3}));
        QCOMPARE(PickFilter::rank(lines, "s"), QList<int>({0, 3, 2}));
        QCOMPARE(PickFilter::rank(lines, "/S"), QList<int>({0, 3}));
        QCOMPARE(PickFilter::rank(lines, "SHORT"), QList<int>({0, 2}));
        QCOMPARE(PickFilter::rank(lines, "grammar"), QList<int>({1}));
        QVERIFY(PickFilter::rank(lines, "zzz").isEmpty());
    }

    void splitsLines() {
        QCOMPARE(PickFilter::split("/t  Translate to English"), (QPair<QString, QString>("/t", "Translate to English")));
        QCOMPARE(PickFilter::split("/solo"), (QPair<QString, QString>("/solo", "")));
        QCOMPARE(PickController::parseInput("/a  x\n\n  /b  y \n"), QStringList({"/a  x", "/b  y"}));
    }

    void acceptsRowsOrTypedText() {
        PickController pick({"/fix  Fix grammar", "/short  Make it shorter"}, "Firefox · 3 lines");
        QSignalSpy finished(&pick, &PickController::finished);
        pick.setQuery("sh");
        QCOMPARE(pick.results().size(), 1);
        pick.accept(0);
        QCOMPARE(finished.size(), 1);
        QCOMPARE(finished.first().at(0).toInt(), 0);
        QCOMPARE(finished.first().at(1).toString(), QStringLiteral("/short  Make it shorter"));

        PickController typed({"/fix  Fix grammar"}, QString());
        QSignalSpy typedFinished(&typed, &PickController::finished);
        typed.setQuery("  make it funny ");
        QVERIFY(typed.results().isEmpty());
        typed.accept(0);
        QCOMPARE(typedFinished.first().at(1).toString(), QStringLiteral("make it funny"));

        PickController asTyped({"/fix  Fix grammar"}, QString());
        QSignalSpy asTypedFinished(&asTyped, &PickController::finished);
        asTyped.setQuery("fix");
        asTyped.accept(asTyped.results().size());
        QCOMPARE(asTypedFinished.first().at(1).toString(), QStringLiteral("fix"));
    }

    void cancelsOnce() {
        PickController pick({"/fix  Fix grammar"}, QString());
        QSignalSpy finished(&pick, &PickController::finished);
        pick.accept(5);
        QCOMPARE(finished.size(), 0);
        pick.cancel();
        pick.cancel();
        pick.accept(0);
        QCOMPARE(finished.size(), 1);
        QCOMPARE(finished.first().at(0).toInt(), 1);
    }
};

class PlatformTest : public QObject {
    Q_OBJECT

private slots:
    void detectsDesktop_data() {
        QTest::addColumn<QString>("current");
        QTest::addColumn<QString>("hypr");
        QTest::addColumn<QString>("sway");
        QTest::addColumn<QString>("expected");
        QTest::newRow("gnome") << "ubuntu:GNOME" << "" << "" << "gnome";
        QTest::newRow("kde") << "KDE" << "" << "" << "kde";
        QTest::newRow("hyprland env") << "" << "abc" << "" << "hyprland";
        QTest::newRow("hyprland xdg") << "Hyprland" << "" << "" << "hyprland";
        QTest::newRow("sway") << "" << "" << "/run/sway.sock" << "sway";
        QTest::newRow("other") << "XFCE" << "" << "" << "other";
    }

    void detectsDesktop() {
        QFETCH(QString, current);
        QFETCH(QString, hypr);
        QFETCH(QString, sway);
        QFETCH(QString, expected);
        const auto env = [&](const QString &name) {
            if (name == QLatin1String("XDG_CURRENT_DESKTOP"))
                return current;
            if (name == QLatin1String("HYPRLAND_INSTANCE_SIGNATURE"))
                return hypr;
            if (name == QLatin1String("SWAYSOCK"))
                return sway;
            return QString();
        };
        QCOMPARE(Platform::detectDesktop(env), expected);
    }

    void editorCommand() {
        QHash<QString, QString> vars;
        QHash<QString, QString> programs;
        const auto env = [&](const QString &name) { return vars.value(name); };
        const auto find = [&](const QString &name) { return programs.value(name); };
        const QString file = QStringLiteral("/home/u/.config/typo/settings.json");

        QCOMPARE(Platform::editorCommand(file, env, find), QStringList({"xdg-open", file}));

        vars.insert("EDITOR", "nvim");
        vars.insert("TERMINAL", "foot");
        QCOMPARE(Platform::editorCommand(file, env, find), QStringList({"foot", "-e", "nvim", file}));

        programs.insert("xdg-terminal-exec", "/usr/bin/xdg-terminal-exec");
        vars.insert("VISUAL", "hx --vsplit");
        QCOMPARE(Platform::editorCommand(file, env, find),
                 QStringList({"/usr/bin/xdg-terminal-exec", "hx", "--vsplit", file}));
    }

    void gnomeBindings() {
        const QStringList existing = Platform::parseGVariantStringList(
            "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/']");
        QCOMPARE(existing.size(), 1);
        QVERIFY(Platform::parseGVariantStringList("@as []").isEmpty());
        const QStringList ours{"/x/typo-refine/", "/x/typo-pick/"};
        const QStringList merged = Platform::mergeGnomeBindings(existing, ours);
        QCOMPARE(merged.size(), 3);
        QCOMPARE(merged.first(), existing.first());
        QCOMPARE(Platform::mergeGnomeBindings(merged, ours), merged);
        QCOMPARE(Platform::formatGVariantStringList({"/a/", "it's"}), QStringLiteral("['/a/', 'it\\'s']"));
        QCOMPARE(Platform::parseGVariantStringList(Platform::formatGVariantStringList({"/a/", "it's"})).first(),
                 QStringLiteral("/a/"));
    }

    void autostart() {
        QTemporaryDir config;
        qputenv("XDG_CONFIG_HOME", config.path().toUtf8());
        Platform platform;
        QVERIFY(!platform.autostart());
        QSignalSpy changed(&platform, &Platform::autostartChanged);
        platform.setAutostart(true);
        QVERIFY(platform.autostart());
        QFile entry(config.filePath("autostart/typo-gui.desktop"));
        QVERIFY(entry.open(QIODevice::ReadOnly));
        QVERIFY(entry.readAll().contains("Exec=typo-gui"));
        platform.setAutostart(false);
        QVERIFY(!platform.autostart());
        QCOMPARE(changed.size(), 2);
    }
};

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    int status = 0;
    const auto run = [&](QObject &&test) { status |= QTest::qExec(&test, argc, argv); };
    run(CliRunnerTest());
    run(SettingsModelTest());
    run(PromptsModelTest());
    run(HistoryModelTest());
    run(DoctorAuthTest());
    run(WordDiffTest());
    run(LocaleTest());
    run(PickTest());
    run(PlatformTest());
    return status;
}

#include "typo_gui_tests.moc"
