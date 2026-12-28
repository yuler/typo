require "json"

module Completion::Costable
  extend ActiveSupport::Concern

  DEFAULT_USD_TO_CNY_RATE = 7.2
  PLATFORM_PROVIDER = "typo".freeze
  FREE_PROVIDERS = %w[ ollama ].freeze

  included do
    scope :platform, -> { where(provider: PLATFORM_PROVIDER) }
    scope :byok, -> { where.not(provider: PLATFORM_PROVIDER) }

    before_save :sync_usage_metrics
  end

  class_methods do
    def usd_to_cny_rate
      raw = ENV["USD_TO_CNY_RATE"].presence
      rate = raw ? raw.to_f : DEFAULT_USD_TO_CNY_RATE
      rate.positive? ? rate : DEFAULT_USD_TO_CNY_RATE
    end

    def usd_to_cny(usd)
      return 0.0 if usd.nil?

      (usd.to_d * usd_to_cny_rate.to_d).to_f
    end

    def usage_summary
      cost_usd, input_tokens, output_tokens, cached_tokens = pick(
        Arel.sql("COALESCE(SUM(cost_usd), 0)"),
        Arel.sql("COALESCE(SUM(input_tokens), 0)"),
        Arel.sql("COALESCE(SUM(output_tokens), 0)"),
        Arel.sql("COALESCE(SUM(cached_tokens), 0)")
      )

      build_usage_summary(
        cost_usd: cost_usd,
        input_tokens: input_tokens,
        output_tokens: output_tokens,
        cached_tokens: cached_tokens
      )
    end

    def usage_summary_by(column)
      rows = group(column).pluck(
        column,
        Arel.sql("COALESCE(SUM(cost_usd), 0)"),
        Arel.sql("COALESCE(SUM(input_tokens), 0)"),
        Arel.sql("COALESCE(SUM(output_tokens), 0)"),
        Arel.sql("COALESCE(SUM(cached_tokens), 0)")
      )

      rows.each_with_object({}) do |(key, cost_usd, input_tokens, output_tokens, cached_tokens), result|
        result[key] = build_usage_summary(
          cost_usd: cost_usd,
          input_tokens: input_tokens,
          output_tokens: output_tokens,
          cached_tokens: cached_tokens
        )
      end
    end

    def empty_usage_summary
      build_usage_summary(cost_usd: 0, input_tokens: 0, output_tokens: 0, cached_tokens: 0)
    end

    def extract_token_counts(raw_tokens)
      return nil unless raw_tokens.is_a?(Hash) && raw_tokens.present?

      data = raw_tokens.deep_stringify_keys
      prompt_details = data["prompt_tokens_details"].is_a?(Hash) ? data["prompt_tokens_details"] : {}

      cached = integer_value(
        data["cached_tokens"],
        data["cached"],
        data["cache_read"],
        data["prompt_cache_hit_tokens"],
        prompt_details["cached_tokens"]
      )

      output = integer_value(
        data["output_tokens"],
        data["output"],
        data["completion_tokens"]
      )

      input = if data.key?("input_tokens") || data.key?("input")
        integer_value(data["input_tokens"], data["input"])
      elsif data.key?("prompt_cache_miss_tokens")
        integer_value(data["prompt_cache_miss_tokens"])
      elsif data.key?("prompt_tokens")
        prompt_total = integer_value(data["prompt_tokens"])
        cached ? [ prompt_total - cached, 0 ].max : prompt_total
      end

      return nil if input.nil? && output.nil? && cached.nil?

      {
        input_tokens: input || 0,
        output_tokens: output || 0,
        cached_tokens: cached || 0
      }
    end

    def estimate_cost_usd(provider:, model:, input_tokens:, output_tokens:, cached_tokens:)
      return 0.0 if FREE_PROVIDERS.include?(provider.to_s)
      return nil if model.blank?

      input = input_tokens.to_i
      output = output_tokens.to_i
      cached = cached_tokens.to_i
      return nil if input.zero? && output.zero? && cached.zero?

      model_info = RubyLLM.models.find(model)
      return nil unless model_info

      tokens = RubyLLM::Tokens.new(input: input, output: output, cached: cached)
      RubyLLM::Cost.new(tokens: tokens, model: model_info).total
    rescue RubyLLM::ModelNotFoundError
      nil
    end

    def backfill_usage_metrics!(scope = all, force: false)
      stats = { scanned: 0, updated: 0, skipped: 0 }
      target = scope.where.not(tokens: nil)
      target = target.where("cost_usd IS NULL OR input_tokens IS NULL OR output_tokens IS NULL OR cached_tokens IS NULL") unless force

      target.find_each do |completion|
        stats[:scanned] += 1
        if completion.recalculate_usage_metrics!(force: force)
          stats[:updated] += 1
        else
          stats[:skipped] += 1
        end
      end

      stats
    end

    def backfill_from_log(path, dry_run: false)
      stats = { lines_parsed: 0, matched: 0, updated: 0, unmatched: 0 }

      File.foreach(path) do |line|
        entry = parse_ai_log_line(line)
        next unless entry

        stats[:lines_parsed] += 1

        candidates = platform.where(input: entry["text"], output: entry["output"])
        candidates = candidates.where(prompt: entry["prompt"]) if entry["prompt"].present?
        completion = candidates.where("tokens IS NULL OR cost_usd IS NULL").order(:created_at).first

        unless completion
          stats[:unmatched] += 1
          next
        end

        stats[:matched] += 1

        attrs = {}
        attrs[:model] = entry["model"] if completion.model.blank? && entry["model"].present?
        attrs[:tokens] = entry["tokens"] if completion.tokens.blank? && entry["tokens"].is_a?(Hash)
        attrs[:cost_usd] = entry["cost"].to_d if completion.cost_usd.nil? && entry["cost"].present?

        next if attrs.empty?

        unless dry_run
          completion.assign_attributes(attrs)
          completion.sync_usage_metrics(force: false)
          completion.save!
        end

        stats[:updated] += 1
      end

      stats
    end

    private
      def build_usage_summary(cost_usd:, input_tokens:, output_tokens:, cached_tokens:)
        usd = cost_usd.to_f
        input = input_tokens.to_i
        output = output_tokens.to_i
        cached = cached_tokens.to_i

        {
          cost_usd: usd,
          cost_cny: usd_to_cny(usd),
          input_tokens: input,
          output_tokens: output,
          cached_tokens: cached,
          total_tokens: input + output + cached
        }
      end

      def integer_value(*values)
        values.each do |value|
          return value.to_i unless value.nil?
        end
        nil
      end

      def parse_ai_log_line(line)
        start_index = line.index("{")
        return nil unless start_index

        parsed = JSON.parse(line[start_index..])
        return nil unless parsed.is_a?(Hash)
        return nil unless parsed["text"].present? && parsed["output"].present? && parsed["tokens"].is_a?(Hash)

        parsed
      rescue JSON::ParserError
        nil
      end
  end

  def cost_cny
    self.class.usd_to_cny(cost_usd)
  end

  def total_tokens
    input_tokens.to_i + output_tokens.to_i + cached_tokens.to_i
  end

  def platform?
    provider == PLATFORM_PROVIDER
  end

  def recalculate_usage_metrics!(force: false)
    sync_usage_metrics(force: force)
    return false unless changed?

    save!
    true
  end

  def sync_usage_metrics(force: false)
    if tokens.present? && (force || will_save_change_to_tokens? || input_tokens.nil? || output_tokens.nil? || cached_tokens.nil?)
      counts = self.class.extract_token_counts(tokens)
      if counts
        self.input_tokens = counts[:input_tokens]
        self.output_tokens = counts[:output_tokens]
        self.cached_tokens = counts[:cached_tokens]
      end
    end

    should_estimate_cost =
      if force
        true
      elsif will_save_change_to_cost_usd? && !cost_usd.nil?
        false
      else
        cost_usd.nil? || will_save_change_to_tokens? || will_save_change_to_model? || will_save_change_to_provider?
      end

    if should_estimate_cost
      estimated = self.class.estimate_cost_usd(
        provider: provider,
        model: model,
        input_tokens: input_tokens,
        output_tokens: output_tokens,
        cached_tokens: cached_tokens
      )
      self.cost_usd = estimated unless estimated.nil?
    end
  end
end
