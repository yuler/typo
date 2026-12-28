#include <QFile>
#include <QJsonDocument>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QtTest>

#include "clirunner.h"
#include "flashcardsmodel.h"

// FlashcardsModel against tests/fake-typo (TYPO_CLI is set by CTest).
class FlashcardsModelTest : public QObject {
    Q_OBJECT

private slots:
    void init() {
        qputenv("FAKE_TYPO_DIR", dir.path().toUtf8());
        qputenv("FAKE_TYPO_LOG", logPath().toUtf8());
        QFile::remove(logPath());
        qunsetenv("FAKE_TYPO_SCENARIO");
        qunsetenv("FAKE_TYPO_FLASHCARDS");
    }

    void parsesDeck() {
        const QByteArray json = R"({"cards":[
            {"id":"a","language":"EN","category":"grammar","front":"f","back":"b","explanation":null,
             "widget_snippet":"w","occurrences_count":3,"status":"active","reviews_count":1},
            {"id":"","language":"en","front":"skipped"},
            {"id":"c","language":"ja","category":"vocabulary","front":"x","back":"y","explanation":"why"}],
            "meta":{"active_count":5,"mastered_count":2,"reviewed_today_count":1,"pending_completions_count":7}})";
        const FlashcardDeck deck = FlashcardsModel::parseDeck(QJsonDocument::fromJson(json).object());
        QCOMPARE(deck.cards.size(), 2);
        QCOMPARE(deck.cards.at(0).language, QStringLiteral("en"));
        QCOMPARE(deck.cards.at(0).explanation, QString());
        QCOMPARE(deck.cards.at(0).widgetSnippet, QStringLiteral("w"));
        QCOMPARE(deck.cards.at(0).occurrencesCount, 3);
        QCOMPARE(deck.cards.at(1).explanation, QStringLiteral("why"));
        QCOMPARE(deck.activeCount, 5);
        QCOMPARE(deck.masteredCount, 2);
        QCOMPARE(deck.reviewedTodayCount, 1);
        QCOMPARE(deck.pendingCount, 7);
        QCOMPARE(FlashcardsModel::languagesOf(deck.cards), QStringList({"en", "ja"}));

        const FlashcardDeck empty = FlashcardsModel::parseDeck(QJsonValue());
        QVERIFY(empty.cards.isEmpty());
        QCOMPARE(empty.pendingCount, 0);
        QVERIFY(FlashcardsModel::isDecision("master") && FlashcardsModel::isDecision("again")
                && FlashcardsModel::isDecision("dismiss") && !FlashcardsModel::isDecision("skip"));
        QCOMPARE(FlashcardsModel::categoryLabel("spelling"), QStringLiteral("Spelling"));
    }

    void reviewsThroughDeck() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        cards.refresh();
        QVERIFY(cards.loading());
        QTRY_VERIFY(cards.loaded());
        QCOMPARE(cards.total(), 3);
        QCOMPARE(cards.index(), 0);
        QCOMPARE(cards.languages(), QStringList({"en", "ja"}));
        QCOMPARE(cards.masteredCount(), 4);
        QCOMPARE(cards.current().value("cardId").toString(), QStringLiteral("f1"));
        QCOMPARE(cards.current().value("categoryLabel").toString(), QStringLiteral("Grammar"));

        // Decisions need the back side first.
        cards.review("master");
        QVERIFY(!cards.reviewing());
        cards.flip();
        QVERIFY(cards.flipped());
        QSignalSpy reviewed(&cards, &FlashcardsModel::reviewed);
        cards.review("master");
        QVERIFY(cards.reviewing());
        QVERIFY(reviewed.wait());
        QCOMPARE(cards.index(), 1);
        QVERIFY(!cards.flipped());
        QCOMPARE(cards.masteredCount(), 5);
        QVERIFY(called({"flashcards", "review", "f1", "master"}));

        cards.flip();
        cards.review("again");
        QVERIFY(reviewed.wait());
        cards.flip();
        cards.review("dismiss");
        QVERIFY(reviewed.wait());
        QVERIFY(cards.finished());
        QVERIFY(!cards.hasCard());
        QVERIFY(cards.current().isEmpty());
        QCOMPARE(cards.masteredCount(), 5);
        QCOMPARE(cards.activeCount(), 1);
        QVERIFY(called({"flashcards", "review", "f3", "dismiss"}));

        // A finished deck stays finished when the tab is shown again.
        cards.refreshIfStale();
        QVERIFY(!cards.loading());
        cards.setToday(QDate::currentDate().addDays(1));
        cards.refreshIfStale();
        QVERIFY(cards.loading());
        QTRY_COMPARE(cards.index(), 0);
    }

    void reviewFailureStaysOnCard() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        // The fake CLI rejects reviews of the "missing" card.
        qputenv("FAKE_TYPO_FLASHCARDS", "missing");
        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        cards.flip();
        QSignalSpy failed(&cards, &FlashcardsModel::reviewFailed);
        cards.review("master");
        QVERIFY(failed.wait());
        QVERIFY(failed.first().first().toString().contains("404"));
        QCOMPARE(cards.index(), 0);
        QVERIFY(cards.flipped());
        QCOMPARE(cards.masteredCount(), 4);

        // Nothing to flip or review in an empty deck.
        qputenv("FAKE_TYPO_FLASHCARDS", "empty");
        cards.refresh();
        QTRY_VERIFY(!cards.loading());
        QCOMPARE(cards.total(), 0);
        QVERIFY(!cards.finished());
        QVERIFY(!cards.hasCard());
        cards.flip();
        QVERIFY(!cards.flipped());
        cards.review("again");
        QVERIFY(!cards.reviewing());
    }

    void languageFilter() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        QSignalSpy state(&cards, &FlashcardsModel::stateChanged);
        cards.setLanguage("ja");
        QVERIFY(cards.loading());
        QTRY_VERIFY(!cards.loading());
        QCOMPARE(cards.total(), 1);
        QCOMPARE(cards.current().value("language").toString(), QStringLiteral("ja"));
        // Filtered decks don't shrink the language options.
        QCOMPARE(cards.languages(), QStringList({"en", "ja"}));
        QVERIFY(called({"flashcards", "daily", "--language", "ja"}));
        cards.setLanguage(QString());
        QTRY_COMPARE(cards.total(), 3);
    }

    void emptyAndPending() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        qputenv("FAKE_TYPO_FLASHCARDS", "pending");
        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        QCOMPARE(cards.total(), 0);
        QCOMPARE(cards.pendingCount(), 3);
        QVERIFY(!cards.finished());
        QVERIFY(cards.languages().isEmpty());
    }

    void errors() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        cards.refresh();
        QTRY_VERIFY(cards.loaded());

        // A transient failure keeps the loaded deck.
        qputenv("FAKE_TYPO_SCENARIO", "network");
        cards.refresh();
        QTRY_COMPARE(cards.errorCode(), QStringLiteral("network_error"));
        QVERIFY(cards.loaded());
        QCOMPARE(cards.total(), 3);

        // Signing out drops it.
        qputenv("FAKE_TYPO_SCENARIO", "signed_out");
        cards.refresh();
        QTRY_COMPARE(cards.errorCode(), QStringLiteral("unauthorized"));
        QVERIFY(!cards.loaded());
        QCOMPARE(cards.total(), 0);

        qunsetenv("FAKE_TYPO_SCENARIO");
        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        QVERIFY(cards.errorCode().isEmpty());
    }

    void clearDropsFilterAndPendingLoad() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        cards.setLanguage("ja");
        cards.clear();
        QVERIFY(!cards.loading());
        QTest::qWait(200);
        QVERIFY(!cards.loaded());
        QVERIFY(cards.language().isEmpty());
        QVERIFY(cards.languages().isEmpty());

        cards.refresh();
        QTRY_VERIFY(cards.loaded());
        qputenv("FAKE_TYPO_SCENARIO", "network");
        cards.setLanguage("ja");
        QTRY_COMPARE(cards.errorCode(), QStringLiteral("network_error"));
        QVERIFY(cards.language().isEmpty());
        QCOMPARE(cards.total(), 3);
    }

    void staleJobsAreIgnored() {
        CliRunner cli;
        FlashcardsModel cards(&cli);
        cards.setLanguage("en");
        cards.setLanguage("ja");
        QTRY_VERIFY(cards.loaded());
        QTest::qWait(200);
        QCOMPARE(cards.total(), 1);
        QCOMPARE(cards.current().value("language").toString(), QStringLiteral("ja"));
    }

private:
    QString logPath() const { return dir.filePath(QStringLiteral("argv.log")); }
    bool called(const QStringList &args) const {
        QFile file(logPath());
        if (!file.open(QIODevice::ReadOnly))
            return false;
        const QStringList expected = QStringList{QStringLiteral("--json")} + args;
        for (const QByteArray &line : file.readAll().split('\n'))
            if (QString::fromUtf8(line).split(QChar(0x1f)) == expected)
                return true;
        return false;
    }

    QTemporaryDir dir;
};

QTEST_GUILESS_MAIN(FlashcardsModelTest)

#include "flashcards_tests.moc"
