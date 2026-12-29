#pragma once

#include <QDate>
#include <QJsonValue>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QVariantMap>

class CliRunner;
class CliJob;

struct Flashcard {
    QString id;
    QString language;
    QString category;
    QString front;
    QString back;
    QString explanation;
    QString widgetSnippet;
    QString status;
    int occurrencesCount = 0;
    int reviewsCount = 0;
};

struct FlashcardDeck {
    QList<Flashcard> cards;
    int activeCount = 0;
    int masteredCount = 0;
    int reviewedTodayCount = 0;
    int pendingCount = 0;
};

// Today's review deck from `typo flashcards daily`, shown one card at a time.
// Each decision goes through `typo flashcards review <id> <decision>`.
class FlashcardsModel : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loaded READ loaded NOTIFY stateChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY stateChanged)
    Q_PROPERTY(bool reviewing READ reviewing NOTIFY stateChanged)
    Q_PROPERTY(QString error READ error NOTIFY stateChanged)
    Q_PROPERTY(QString errorCode READ errorCode NOTIFY stateChanged)
    Q_PROPERTY(int total READ total NOTIFY deckChanged)
    Q_PROPERTY(int index READ index NOTIFY deckChanged)
    Q_PROPERTY(bool hasCard READ hasCard NOTIFY deckChanged)
    Q_PROPERTY(bool finished READ finished NOTIFY deckChanged)
    Q_PROPERTY(QVariantMap current READ current NOTIFY deckChanged)
    Q_PROPERTY(bool flipped READ flipped NOTIFY deckChanged)
    Q_PROPERTY(int activeCount READ activeCount NOTIFY deckChanged)
    Q_PROPERTY(int masteredCount READ masteredCount NOTIFY deckChanged)
    Q_PROPERTY(int reviewedTodayCount READ reviewedTodayCount NOTIFY deckChanged)
    Q_PROPERTY(int pendingCount READ pendingCount NOTIFY deckChanged)
    // Languages in the last unfiltered deck; the filter shows when there are 2+.
    Q_PROPERTY(QStringList languages READ languages NOTIFY languagesChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languagesChanged)

public:
    explicit FlashcardsModel(CliRunner *cli, QObject *parent = nullptr);

    bool loaded() const { return m_loaded; }
    bool loading() const { return !m_job.isNull(); }
    bool reviewing() const { return !m_reviewJob.isNull(); }
    QString error() const { return m_error; }
    QString errorCode() const { return m_errorCode; }
    int total() const { return m_deck.cards.size(); }
    int index() const { return m_index; }
    bool hasCard() const { return m_index < m_deck.cards.size(); }
    bool finished() const { return m_loaded && !m_deck.cards.isEmpty() && !hasCard(); }
    QVariantMap current() const;
    bool flipped() const { return m_flipped; }
    int activeCount() const { return m_deck.activeCount; }
    int masteredCount() const { return m_deck.masteredCount; }
    int reviewedTodayCount() const { return m_deck.reviewedTodayCount; }
    int pendingCount() const { return m_deck.pendingCount; }
    QStringList languages() const { return m_languages; }
    QString language() const { return m_language; }
    void setLanguage(const QString &language);

    Q_INVOKABLE void refresh();
    // Reload unless a review is under way today: the deck re-serves cards
    // answered "again", so reloading mid-session would undo progress.
    Q_INVOKABLE void refreshIfStale();
    Q_INVOKABLE void clear();
    Q_INVOKABLE void flip();
    Q_INVOKABLE void review(const QString &decision);

    // Fixed clock for tests.
    void setToday(const QDate &today) { m_today = today; }

    static FlashcardDeck parseDeck(const QJsonValue &data);
    static Flashcard parseCard(const QJsonValue &value);
    static QStringList languagesOf(const QList<Flashcard> &cards);
    static bool isDecision(const QString &decision);
    static QString categoryLabel(const QString &category);

signals:
    void stateChanged();
    void deckChanged();
    void languagesChanged();
    void reviewed(const QString &id, const QString &decision);
    void reviewFailed(const QString &message);

private:
    QDate today() const { return m_today.isValid() ? m_today : QDate::currentDate(); }

    CliRunner *m_cli;
    FlashcardDeck m_deck;
    QPointer<CliJob> m_job;
    QPointer<CliJob> m_reviewJob;
    int m_index = 0;
    bool m_flipped = false;
    bool m_loaded = false;
    QDate m_loadedOn;
    QDate m_today;
    QString m_error;
    QString m_errorCode;
    QStringList m_languages;
    QString m_language;
    QString m_loadedLanguage;
};
