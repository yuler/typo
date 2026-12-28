module Ai
  # One LLM call per batch: decides what is worth learning, tags each card's language,
  # and reuses known fingerprints so repeated mistakes merge instead of duplicating.
  # #perform returns nil on failure (so callers can retry) and [] when nothing is worth learning.
  class FlashcardDistillation
    include ActiveModel::Model
    include ActiveModel::Attributes

    MAX_BATCH_SIZE = 40
    MAX_CARDS = 10
    MAX_ITEM_CHARS = 600

    SYSTEM_PROMPT = <<~PROMPT.freeze
      You are a language coach. You turn a user's writing corrections, translations, and word lookups into high-signal, lock-screen-safe flashcards.

      The user may be learning several languages at once. Infer, per item, which language the user is practicing: usually the language they are trying to write in, or the language of the word they looked up.

      Input: a JSON object with
      - `completions`: recent Typo completions, each with `id`, `prompt_key`, `input`, and `output`. `prompt_key` is a user-defined shortcut name and is only a weak hint.
      - `known_fingerprints`: cards the user already has, each with `language` and `fingerprint`.

      Extract ONLY genuinely learnable items in these categories:
      - `grammar`: systematic grammar, tense, article, particle, conjugation, preposition, or collocation mistakes.
      - `expression`: unnatural phrasing rewritten idiomatically, or useful expressions the user translated into the language they are learning.
      - `spelling`: confusable word pairs or recurring spelling/script mistakes. Skip one-off typos with no learning value.
      - `vocabulary`: words or phrases the user explicitly looked up, or valuable new vocabulary.

      RULES:
      1. Skip noise: general Q&A, long translations into the user's own native language, capitalization/punctuation-only edits, and basic phrases. Return `[]` if nothing is worth learning.
      2. PRIVACY IS MANDATORY: strip personal names, company/product names, emails, account or billing IDs, secrets, and private work context. Rewrite examples as short generic phrases safe to show on a phone lock screen.
      3. Merge repeated mistakes in the batch into one card listing every contributing `source_completion_ids`.
      4. `fingerprint` is a stable, concise lowercase ASCII snake_case key for the underlying concept (e.g. `thanks_for_your`, `reply_vs_replay`, `te_form_of_iku`). If the concept matches one in `known_fingerprints` for the same language, reuse that fingerprint exactly.
      5. `language` is the ISO 639-1 code of the language being learned (e.g. `en`, `ja`).
      6. `explanation` is one sentence written in the user's native language. Infer it from how the user writes: the language of their own notes, mixed-language input, or translation targets.
      7. `widget_snippet` is ultra-compact, under 80 characters (e.g. `✗ thanks for you reply → ✓ thanks for your reply`).

      OUTPUT: ONLY a valid JSON array (no commentary) of at most the requested number of cards. Each object:
      {
        "language": "en",
        "category": "grammar" | "expression" | "spelling" | "vocabulary",
        "fingerprint": "lowercase_snake_case_key",
        "front": "Short cloze, wrong phrase, question, or word",
        "back": "Correct expression or concise definition",
        "explanation": "One sentence on why",
        "widget_snippet": "Ultra-short lock screen teaser",
        "source_completion_ids": ["completion_id_1"]
      }
    PROMPT

    attribute :completions, default: -> { [] }
    attribute :known_fingerprints, default: -> { [] }
    attribute :max_cards, :integer, default: MAX_CARDS

    def perform
      records = Array(completions).first(MAX_BATCH_SIZE)
      return [] if records.empty?

      chat = RubyLLM.chat
        .with_params(thinking: { type: "disabled" }, stream: false)
      response = chat.with_instructions(SYSTEM_PROMPT).ask(build_payload(records))

      parse_cards(response.content, valid_ids: records.map { |c| c.id.to_s })
    rescue StandardError => e
      Rails.logger.warn({ tag: "Ai::FlashcardDistillation", error: e.class.name, message: e.message }.to_json)
      nil
    end

    private
      def card_limit
        max_cards.to_i.clamp(1, MAX_CARDS)
      end

      def build_payload(records)
        payload = {
          completions: records.map do |c|
            {
              id: c.id,
              prompt_key: c.prompt_key,
              input: c.input.to_s.truncate(MAX_ITEM_CHARS),
              output: c.output.to_s.truncate(MAX_ITEM_CHARS)
            }
          end,
          known_fingerprints: Array(known_fingerprints)
        }

        "Extract up to #{card_limit} highest-value flashcards:\n#{payload.to_json}"
      end

      def parse_cards(raw_content, valid_ids:)
        json_text = extract_json(raw_content)
        return nil if json_text.blank?

        parsed = JSON.parse(json_text)
        parsed = parsed["cards"] if parsed.is_a?(Hash) && parsed["cards"].is_a?(Array)
        return nil unless parsed.is_a?(Array)

        parsed.filter_map { |item| sanitize_card(item, valid_ids: valid_ids) }.first(card_limit)
      rescue JSON::ParserError => e
        Rails.logger.warn({ tag: "Ai::FlashcardDistillation", error: "JSON::ParserError", message: e.message }.to_json)
        nil
      end

      def extract_json(content)
        text = content.to_s.strip
        if (match = text.match(/```(?:json)?\s*(.*?)\s*```/m))
          match[1].strip
        else
          text
        end
      end

      def sanitize_card(item, valid_ids:)
        return nil unless item.is_a?(Hash)

        category = item["category"].to_s.strip.downcase
        language = item["language"].to_s.strip.downcase
        front = item["front"].to_s.strip
        back = item["back"].to_s.strip
        return nil unless Flashcard::CATEGORIES.include?(category)
        return nil unless language.match?(Flashcard::LANGUAGE_FORMAT)
        return nil if front.blank? || back.blank?

        {
          language: language,
          category: category,
          fingerprint: item["fingerprint"].to_s.strip.presence,
          front: front,
          back: back,
          explanation: item["explanation"].to_s.strip.presence,
          widget_snippet: item["widget_snippet"].to_s.strip.presence&.truncate(Flashcard::MAX_WIDGET_SNIPPET_LENGTH),
          source_completion_ids: Array(item["source_completion_ids"]).map(&:to_s) & valid_ids
        }
      end
  end
end
