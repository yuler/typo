require "test_helper"

class CompletionTest < ActiveSupport::TestCase
  test "should be valid with required attributes" do
    account = Account.create!(name: "Test Account")
    completion = Completion.new(
      account: account,
      input: "hello",
      output: "hi",
      prompt: "be helpful",
      prompt_key: "/default",
      model: "test-model",
      tokens: { total: 10 },
      duration_ms: 100,
      status: "success"
    )
    assert completion.valid?
  end

  test "should be invalid without input" do
    account = Account.create!(name: "Test Account")
    completion = Completion.new(
      account: account,
      prompt_key: "/default",
      status: "success"
    )
    assert_not completion.valid?
    assert_includes completion.errors[:input], "can't be blank"
  end

  test "should reject unknown provider" do
    completion = Completion.new(input: "hello", status: "success", provider: "invalid")
    assert_not completion.valid?
    assert_includes completion.errors[:provider], "is not included in the list"
  end

  test "counts_by_week returns completion counts per week" do
    account = Account.create!(name: "Test Account")
    this_week = Time.zone.today.noon
    last_week = 1.week.ago.noon

    Completion.create!(
      account: account,
      input: "this week",
      prompt_key: "/default",
      status: "success",
      created_at: this_week
    )
    Completion.create!(
      account: account,
      input: "last week",
      prompt_key: "/default",
      status: "success",
      created_at: last_week
    )

    counts = Completion.counts_by_week(weeks: 2)

    assert_equal 2, counts.size
    assert_equal 1, counts.first[:count]
    assert_equal 1, counts.second[:count]
  end

  test "normalizes RubyLLM tokens and estimates cost_usd for deepseek-v4-flash" do
    completion = Completion.create!(
      input: "hello",
      output: "Hello.",
      provider: "typo",
      model: "deepseek-v4-flash",
      tokens: { input_tokens: 1_000_000, output_tokens: 500_000, cached_tokens: 500_000 },
      status: "success"
    )

    assert_equal 1_000_000, completion.input_tokens
    assert_equal 500_000, completion.output_tokens
    assert_equal 500_000, completion.cached_tokens
    assert_equal 2_000_000, completion.total_tokens
    # 1M * 0.14 + 0.5M * 0.28 + 0.5M * 0.028 = 0.14 + 0.14 + 0.014 = 0.294
    assert_in_delta 0.294, completion.cost_usd.to_f, 1e-6
    assert_in_delta 0.294 * 7.2, completion.cost_cny, 1e-6
  end

  test "normalizes DeepSeek OpenAI-compatible usage with cache hit/miss tokens" do
    completion = Completion.create!(
      input: "hello",
      output: "Hello.",
      provider: "deepseek",
      model: "deepseek-chat",
      tokens: {
        prompt_tokens: 1000,
        completion_tokens: 200,
        prompt_cache_hit_tokens: 600,
        prompt_cache_miss_tokens: 400
      },
      status: "success"
    )

    assert_equal 400, completion.input_tokens
    assert_equal 200, completion.output_tokens
    assert_equal 600, completion.cached_tokens
    # 400 * 0.14/1M + 200 * 0.28/1M + 600 * 0.028/1M = 0.0001288
    assert_in_delta 0.0001288, completion.cost_usd.to_f, 1e-8
  end

  test "sets zero cost_usd for ollama provider" do
    completion = Completion.create!(
      input: "hello",
      output: "Hello.",
      provider: "ollama",
      model: "llama3.2",
      tokens: { prompt_tokens: 100, completion_tokens: 50 },
      status: "success"
    )

    assert_equal 100, completion.input_tokens
    assert_equal 50, completion.output_tokens
    assert_equal 0, completion.cached_tokens
    assert_equal 0.0, completion.cost_usd.to_f
  end

  test "preserves explicit cost_usd when provided" do
    completion = Completion.create!(
      input: "hello",
      output: "Hello.",
      provider: "typo",
      model: "deepseek-v4-flash",
      tokens: { input_tokens: 100, output_tokens: 50 },
      cost_usd: 0.005,
      status: "success"
    )

    assert_in_delta 0.005, completion.cost_usd.to_f, 1e-8
  end

  test "backfill_usage_metrics! populates missing normalized tokens and cost_usd" do
    completion = Completion.create!(
      input: "legacy",
      output: "Legacy.",
      provider: "typo",
      model: "deepseek-v4-flash",
      tokens: { input_tokens: 1000, output_tokens: 500, cached_tokens: 0 },
      status: "success"
    )
    completion.update_columns(cost_usd: nil, input_tokens: nil, output_tokens: nil, cached_tokens: nil)

    stats = Completion.backfill_usage_metrics!

    assert_equal 1, stats[:updated]
    completion.reload
    assert_equal 1000, completion.input_tokens
    assert_equal 500, completion.output_tokens
    assert_in_delta 0.00028, completion.cost_usd.to_f, 1e-8
  end

  test "backfill_from_log enriches matching rows and skips unmatched lines" do
    completion = Completion.create!(
      input: "teh world",
      output: "the world",
      prompt: "Fix typos",
      provider: "typo",
      status: "success"
    )

    Tempfile.create([ "rails", ".log" ]) do |file|
      file.puts "I, [2026-05-20T10:00:00.000000 #1]  INFO -- : #{{
        model: "deepseek-v4-flash",
        prompt: "Fix typos",
        text: "teh world",
        output: "the world",
        tokens: { input_tokens: 200, output_tokens: 100, cached_tokens: 50 },
        cost: 0.0000574
      }.to_json}"
      file.puts "I, [2026-05-20T10:01:00.000000 #1]  INFO -- : #{{
        model: "deepseek-v4-flash",
        prompt: "Fix typos",
        text: "unmatched input",
        output: "unmatched output",
        tokens: { input_tokens: 100, output_tokens: 50 },
        cost: 0.000028
      }.to_json}"
      file.flush

      dry_stats = Completion.backfill_from_log(file.path, dry_run: true)
      assert_equal 2, dry_stats[:lines_parsed]
      assert_equal 1, dry_stats[:matched]
      assert_equal 1, dry_stats[:updated]
      assert_equal 1, dry_stats[:unmatched]
      assert_nil completion.reload.cost_usd

      assert_no_difference -> { Completion.count } do
        stats = Completion.backfill_from_log(file.path, dry_run: false)
        assert_equal 1, stats[:updated]
        assert_equal 1, stats[:unmatched]
      end

      completion.reload
      assert_equal "deepseek-v4-flash", completion.model
      assert_equal 200, completion.input_tokens
      assert_equal 100, completion.output_tokens
      assert_equal 50, completion.cached_tokens
      assert_in_delta 0.0000574, completion.cost_usd.to_f, 1e-8
    end
  end
end
