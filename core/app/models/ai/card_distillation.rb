module Ai
  class CardDistillation
    include ActiveModel::Model
    include ActiveModel::Attributes

    MAX_BATCH_SIZE = 40
    DEFAULT_MAX_CARDS = 5
    MAX_ITEM_CHARS = 600

    SYSTEM_PROMPT = <<~PROMPT.freeze
      You are an expert English language coach distilling a user's writing corrections and vocabulary lookups into high-signal, lock-screen-safe flashcards.

      Given a JSON array of recent Typo completions (each with `id`, `prompt_key`, `input`, and `output`), extract ONLY genuinely learnable items across these 4 categories:
      - `grammar`: systematic grammar, tense, article, plural, preposition, or collocation mistakes (e.g. "thanks for you reply" -> "thanks for your reply", "for future" -> "in the future")
      - `expression`: Chinglish word order or unnatural phrasing improved into idiomatic English, or useful English expressions translated from Chinese (e.g. "authorization hold")
      - `spelling`: confusable word pairs (e.g. "replay" vs "reply") or recurring/systematic spelling mistakes (e.g. "furture" -> "future", "explation" -> "explanation"); skip trivial one-off fat-finger slips unless clearly educational
      - `vocabulary`: English words the user explicitly looked up (e.g. `/ex` dictionary prompts) or valuable new vocabulary

      STRICT FILTERING RULES:
      1. Skip noise completely: long translations, general Q&A, trivial capitalization/punctuation-only edits, or basic everyday phrases with no learning value. Return `[]` if nothing is worth learning.
      2. PRIVACY DESENSITIZATION IS MANDATORY: Strip all personal names, company/product names, emails, billing/account IDs, secrets, and private work context. Rewrite examples into short, generic phrases safe to display on an iPhone Lock Screen.
      3. Deduplicate repeated mistakes within the batch into a single card and list all contributing `source_completion_ids`.
      4. Assign each card a stable, concise lowercase snake_case `fingerprint` describing the underlying concept (e.g. `thanks_for_your`, `reply_vs_replay`, `in_the_future`, `authorization_hold`, `stitched`).
      5. Keep `explanation` concise (1 sentence, in Chinese when the user writes Chinese or mixed Chinese/English, otherwise English).
      6. Keep `widget_snippet` ultra-compact (under 80 characters, e.g. `✗ thanks for you reply → ✓ thanks for your reply`).

      OUTPUT FORMAT:
      Return ONLY a valid JSON array (no markdown commentary) of at most the requested number of cards. Each object must have:
      {
        "category": "grammar" | "expression" | "spelling" | "vocabulary",
        "fingerprint": "lowercase_snake_case_key",
        "front": "Short cloze, wrong phrase, question, or word",
        "back": "Correct idiomatic expression or concise definition",
        "explanation": "One-sentence explanation of why",
        "widget_snippet": "Ultra-short lock screen teaser",
        "source_completion_ids": ["completion_id_1"]
      }
    PROMPT

    attribute :completions, default: -> { [] }
    attribute :max_cards, :integer, default: DEFAULT_MAX_CARDS

    def perform
      records = Array(completions).first(MAX_BATCH_SIZE)
      return [] if records.empty?

      chat = RubyLLM.chat
        .with_params(thinking: { type: "disabled" }, stream: false)
      response = chat.with_instructions(SYSTEM_PROMPT).ask(build_payload(records))

      parse_cards(response.content, valid_ids: records.map(&:id))
    rescue StandardError => e
      Rails.logger.warn({ tag: "Ai::CardDistillation", error: e.class.name, message: e.message }.to_json)
      []
    end

    private
      def build_payload(records)
        items = records.map do |c|
          {
            id: c.id,
            prompt_key: c.prompt_key,
            input: c.input.to_s.truncate(MAX_ITEM_CHARS),
            output: c.output.to_s.truncate(MAX_ITEM_CHARS)
          }
        end

        "Extract up to #{max_cards.to_i.clamp(1, 10)} highest-value review cards from these completions:\n#{items.to_json}"
      end

      def parse_cards(raw_content, valid_ids:)
        json_text = extract_json(raw_content)
        return [] if json_text.blank?

        parsed = JSON.parse(json_text)
        parsed = parsed["cards"] if parsed.is_a?(Hash) && parsed["cards"].is_a?(Array)
        return [] unless parsed.is_a?(Array)

        parsed.filter_map { |item| sanitize_card(item, valid_ids: valid_ids) }.first(max_cards.to_i.clamp(1, 10))
      rescue JSON::ParserError => e
        Rails.logger.warn({ tag: "Ai::CardDistillation", error: "JSON::ParserError", message: e.message }.to_json)
        []
      end

      def extract_json(content)
        text = content.to_s.strip
        return "" if text.blank?

        if (match = text.match(/```(?:json)?\s*(.*?)\s*```/m))
          match[1].strip
        else
          text
        end
      end

      def sanitize_card(item, valid_ids:)
        return nil unless item.is_a?(Hash)

        category = item["category"].to_s.strip.downcase
        front = item["front"].to_s.strip
        back = item["back"].to_s.strip
        return nil unless ReviewCard::CATEGORIES.include?(category)
        return nil if front.blank? || back.blank?

        source_ids = Array(item["source_completion_ids"]).map(&:to_s) & valid_ids.map(&:to_s)

        {
          category: category,
          fingerprint: item["fingerprint"].to_s.strip.presence,
          front: front,
          back: back,
          explanation: item["explanation"].to_s.strip.presence,
          widget_snippet: item["widget_snippet"].to_s.strip.presence&.truncate(ReviewCard::MAX_WIDGET_SNIPPET_LENGTH),
          source_completion_ids: source_ids
        }
      end
  end
end
