# Nightly batch distillation of a user's completions into flashcards.
# Newest completions first, looping in batches until drained or the nightly caps are hit.
class Flashcard::Distillation
  BATCH_SIZE = Ai::FlashcardDistillation::MAX_BATCH_SIZE
  MAX_BATCHES_PER_RUN = 5
  MAX_CARDS_PER_RUN = 10
  MAX_ITEM_CHARS = Ai::FlashcardDistillation::MAX_ITEM_CHARS
  KNOWN_FINGERPRINTS_LIMIT = 100

  attr_reader :user

  class << self
    def distill_all!
      User.where(id: Completion.pending_distillation.select(:user_id)).find_each do |user|
        new(user).distill!
      rescue StandardError => e
        Rails.logger.error({ tag: "Flashcard::Distillation", user_id: user.id, error: e.class.name, message: e.message }.to_json)
      end
    end

    # Content-based rules only; prompt keys are user-defined and can't tell us what is learnable.
    def noise?(completion)
      input = completion.input.to_s.strip
      output = completion.output.to_s.strip

      input == output || input.length > MAX_ITEM_CHARS || output.length > MAX_ITEM_CHARS
    end
  end

  def initialize(user)
    @user = user
  end

  def distill!
    cards = []

    MAX_BATCHES_PER_RUN.times do
      budget = MAX_CARDS_PER_RUN - cards.size
      break if budget <= 0

      batch = pending.limit(BATCH_SIZE).to_a
      break if batch.empty?

      extracted = distill_batch(batch, max_cards: budget)
      break if extracted.nil?

      cards.concat(extracted)
    end

    cards
  end

  private
    def pending
      user.completions.pending_distillation.order(created_at: :desc)
    end

    # Returns the recorded cards, or nil when the LLM call failed and the run should stop.
    def distill_batch(batch, max_cards:)
      noise, candidates = batch.partition { |c| self.class.noise?(c) }
      mark_distilled(noise)
      return [] if candidates.empty?

      extracted = Ai::FlashcardDistillation.new(
        completions: candidates,
        known_fingerprints: known_fingerprints,
        max_cards: max_cards
      ).perform

      if extracted.nil?
        Completion.where(id: candidates.map(&:id)).update_all("distillation_attempts = distillation_attempts + 1")
        return nil
      end

      cards = extracted.filter_map do |attrs|
        Flashcard.record_distilled!(user: user, attributes: attrs, completion_ids: attrs[:source_completion_ids])
      end
      mark_distilled(candidates)
      cards
    end

    def mark_distilled(completions)
      Completion.where(id: completions.map(&:id)).update_all(distilled_at: Time.current) if completions.any?
    end

    # Includes dismissed cards so a dismissed concept keeps its fingerprint and stays dismissed.
    def known_fingerprints
      user.flashcards
        .order(updated_at: :desc)
        .limit(KNOWN_FINGERPRINTS_LIMIT)
        .pluck(:language, :fingerprint)
        .map { |language, fingerprint| { language: language, fingerprint: fingerprint } }
    end
end
