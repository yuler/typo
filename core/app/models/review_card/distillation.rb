class ReviewCard::Distillation
  SKIPPED_PROMPT_KEYS = %w[ /zh /p ].freeze
  DEFAULT_BATCH_SIZE = 40

  class << self
    def distill_account!(account, batch_size: DEFAULT_BATCH_SIZE, max_cards: ReviewCard::DAILY_LIMIT)
      pending = Completion.where(account: account)
        .pending_distillation
        .order(created_at: :asc)
        .limit(batch_size.to_i.clamp(1, Ai::CardDistillation::MAX_BATCH_SIZE))
        .to_a

      return { processed_completions: 0, skipped_completions: 0, cards: [] } if pending.empty?

      skipped, candidates = pending.partition { |c| SKIPPED_PROMPT_KEYS.include?(c.prompt_key) }
      now = Time.current

      if skipped.any?
        Completion.where(id: skipped.map(&:id)).update_all(distilled_at: now)
      end

      cards = []
      if candidates.any?
        extracted = Ai::CardDistillation.new(completions: candidates, max_cards: max_cards).perform
        candidates_by_id = candidates.index_by { |c| c.id.to_s }

        cards = extracted.filter_map do |attrs|
          ids = Array(attrs[:source_completion_ids]).presence || [ candidates.first.id.to_s ]
          source_user = ids.filter_map { |id| candidates_by_id[id]&.user }.first

          ReviewCard.record_distilled!(
            account: account,
            user: source_user,
            attributes: attrs,
            completion_ids: ids
          )
        end

        Completion.where(id: candidates.map(&:id)).update_all(distilled_at: now)
      end

      {
        processed_completions: pending.size,
        skipped_completions: skipped.size,
        cards: cards
      }
    end

    def distill_all_accounts!(batch_size: DEFAULT_BATCH_SIZE)
      account_ids = Completion.pending_distillation
        .where.not(account_id: nil)
        .distinct
        .pluck(:account_id)

      Account.where(id: account_ids).find_each do |account|
        distill_account!(account, batch_size: batch_size)
      rescue StandardError => e
        Rails.logger.error({ tag: "ReviewCard::Distillation", account_id: account.id, error: e.class.name, message: e.message }.to_json)
      end
    end

    def refine_and_distill!(account:, user: nil, text:, prompt: nil, prompt_key: "/default")
      resolved_key = prompt_key.presence || "/default"
      resolved_prompt = resolve_prompt(account: account, prompt: prompt, prompt_key: resolved_key)

      ai_completion = Ai::Completion.new(text: text, prompt: resolved_prompt)
      return { error: ai_completion.errors.full_messages.to_sentence } if ai_completion.invalid?

      result = ai_completion.perform

      completion = Completion.create!(
        account: account,
        user: user,
        prompt: resolved_prompt,
        prompt_key: resolved_key,
        input: ai_completion.text,
        output: result.content,
        model: result.model_id,
        tokens: result.tokens&.to_h,
        duration_ms: result.duration_ms,
        status: result.status,
        distilled_at: Time.current
      )

      cards = []
      unless SKIPPED_PROMPT_KEYS.include?(resolved_key)
        extracted = Ai::CardDistillation.new(completions: [ completion ], max_cards: 3).perform
        cards = extracted.filter_map do |attrs|
          ReviewCard.record_distilled!(
            account: account,
            user: user,
            attributes: attrs,
            completion_ids: [ completion.id ]
          )
        end
      end

      {
        refined_text: result.content,
        completion: completion,
        cards: cards
      }
    end

    private
      def resolve_prompt(account:, prompt:, prompt_key:)
        return prompt if prompt.present?

        if prompt_key != "/default"
          slash = account.slash_prompts.find_by(key: prompt_key)
          return slash.value if slash&.value.present?
        end

        account.default_prompt&.value.presence || Ai::Completion::DEFAULT_PROMPT
      end
  end
end
