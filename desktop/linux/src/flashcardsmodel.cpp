#include "flashcardsmodel.h"

#include "clirunner.h"

#include <QJsonArray>
#include <QJsonObject>

FlashcardsModel::FlashcardsModel(CliRunner *cli, QObject *parent) : QObject(parent), m_cli(cli) {}

Flashcard FlashcardsModel::parseCard(const QJsonValue &value) {
    const QJsonObject o = value.toObject();
    Flashcard c;
    c.id = o.value(QLatin1String("id")).toString();
    c.language = o.value(QLatin1String("language")).toString().toLower();
    c.category = o.value(QLatin1String("category")).toString();
    c.front = o.value(QLatin1String("front")).toString();
    c.back = o.value(QLatin1String("back")).toString();
    c.explanation = o.value(QLatin1String("explanation")).toString();
    c.widgetSnippet = o.value(QLatin1String("widget_snippet")).toString();
    c.status = o.value(QLatin1String("status")).toString();
    c.occurrencesCount = o.value(QLatin1String("occurrences_count")).toInt();
    c.reviewsCount = o.value(QLatin1String("reviews_count")).toInt();
    return c;
}

FlashcardDeck FlashcardsModel::parseDeck(const QJsonValue &data) {
    const QJsonObject root = data.toObject();
    FlashcardDeck deck;
    const QJsonArray cards = root.value(QLatin1String("cards")).toArray();
    for (const QJsonValue &value : cards) {
        Flashcard c = parseCard(value);
        if (!c.id.isEmpty())
            deck.cards.append(c);
    }
    const QJsonObject meta = root.value(QLatin1String("meta")).toObject();
    deck.activeCount = meta.value(QLatin1String("active_count")).toInt();
    deck.masteredCount = meta.value(QLatin1String("mastered_count")).toInt();
    deck.reviewedTodayCount = meta.value(QLatin1String("reviewed_today_count")).toInt();
    deck.pendingCount = meta.value(QLatin1String("pending_completions_count")).toInt();
    return deck;
}

QStringList FlashcardsModel::languagesOf(const QList<Flashcard> &cards) {
    QStringList languages;
    for (const Flashcard &c : cards)
        if (!c.language.isEmpty() && !languages.contains(c.language))
            languages.append(c.language);
    languages.sort();
    return languages;
}

bool FlashcardsModel::isDecision(const QString &decision) {
    return decision == QLatin1String("master") || decision == QLatin1String("again")
        || decision == QLatin1String("dismiss");
}

QString FlashcardsModel::categoryLabel(const QString &category) {
    if (category == QLatin1String("grammar"))
        return tr("Grammar");
    if (category == QLatin1String("expression"))
        return tr("Expression");
    if (category == QLatin1String("spelling"))
        return tr("Spelling");
    if (category == QLatin1String("vocabulary"))
        return tr("Vocabulary");
    return category;
}

QVariantMap FlashcardsModel::current() const {
    if (!hasCard())
        return {};
    const Flashcard &c = m_deck.cards.at(m_index);
    return {
        {QStringLiteral("cardId"), c.id},
        {QStringLiteral("language"), c.language},
        {QStringLiteral("category"), c.category},
        {QStringLiteral("categoryLabel"), categoryLabel(c.category)},
        {QStringLiteral("front"), c.front},
        {QStringLiteral("back"), c.back},
        {QStringLiteral("explanation"), c.explanation},
    };
}

void FlashcardsModel::setLanguage(const QString &language) {
    if (language == m_language || reviewing())
        return;
    m_language = language;
    emit languagesChanged();
    refresh();
}

void FlashcardsModel::refreshIfStale() {
    if (loading() || reviewing())
        return;
    if (!m_loaded || m_index == 0 || m_loadedOn != today())
        refresh();
}

void FlashcardsModel::refresh() {
    if (reviewing())
        return;
    if (m_job)
        m_job->cancel();
    QStringList args{QStringLiteral("flashcards"), QStringLiteral("daily")};
    const QString filter = m_language;
    if (!filter.isEmpty())
        args << QStringLiteral("--language") << filter;
    CliJob *job = m_cli->start(args);
    m_job = job;
    emit stateChanged();
    connect(job, &CliJob::finished, this, [this, job, filter](const CliResult &r) {
        if (m_job != job)
            return;
        m_job.clear();
        if (!r.ok) {
            if (r.errorCode != QLatin1String("cancelled")) {
                m_errorCode = r.errorCode;
                m_error = r.errorMessage;
                // Keep a loaded deck on transient errors; the page shows a banner.
                if (r.errorCode == QLatin1String("unauthorized") || !m_loaded) {
                    clear();
                } else if (m_language != m_loadedLanguage) {
                    // The deck on screen still belongs to the previous filter.
                    m_language = m_loadedLanguage;
                    emit languagesChanged();
                }
            }
            emit stateChanged();
            return;
        }
        m_deck = parseDeck(r.data);
        m_loadedLanguage = filter;
        m_index = 0;
        m_flipped = false;
        m_loaded = true;
        m_loadedOn = today();
        m_error.clear();
        m_errorCode.clear();
        if (filter.isEmpty()) {
            const QStringList languages = languagesOf(m_deck.cards);
            if (languages != m_languages) {
                m_languages = languages;
                emit languagesChanged();
            }
        }
        emit deckChanged();
        emit stateChanged();
    });
}

void FlashcardsModel::clear() {
    if (m_job) {
        CliJob *job = m_job;
        m_job.clear();
        job->cancel();
    }
    if (m_reviewJob) {
        CliJob *job = m_reviewJob;
        m_reviewJob.clear();
        job->cancel();
    }
    m_loadedLanguage.clear();
    if (!m_language.isEmpty() || !m_languages.isEmpty()) {
        m_language.clear();
        m_languages.clear();
        emit languagesChanged();
    }
    m_deck = {};
    m_index = 0;
    m_flipped = false;
    m_loaded = false;
    m_loadedOn = {};
    emit deckChanged();
    emit stateChanged();
}

void FlashcardsModel::flip() {
    if (!hasCard() || reviewing())
        return;
    m_flipped = !m_flipped;
    emit deckChanged();
}

void FlashcardsModel::review(const QString &decision) {
    if (!hasCard() || !m_flipped || reviewing() || loading() || !isDecision(decision))
        return;
    const QString id = m_deck.cards.at(m_index).id;
    CliJob *job = m_cli->start({QStringLiteral("flashcards"), QStringLiteral("review"), id, decision});
    m_reviewJob = job;
    emit stateChanged();
    connect(job, &CliJob::finished, this, [this, job, id, decision](const CliResult &r) {
        if (m_reviewJob != job)
            return;
        m_reviewJob.clear();
        if (!r.ok) {
            if (r.errorCode != QLatin1String("cancelled"))
                emit reviewFailed(r.errorMessage);
            emit stateChanged();
            return;
        }
        if (hasCard() && m_deck.cards.at(m_index).id == id) {
            if (decision == QLatin1String("master")) {
                ++m_deck.masteredCount;
                m_deck.activeCount = qMax(0, m_deck.activeCount - 1);
            } else if (decision == QLatin1String("dismiss")) {
                m_deck.activeCount = qMax(0, m_deck.activeCount - 1);
            }
            ++m_deck.reviewedTodayCount;
            ++m_index;
            m_flipped = false;
            emit deckChanged();
        }
        emit stateChanged();
        emit reviewed(id, decision);
    });
}
