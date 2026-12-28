namespace :completions do
  desc "Backfill normalized token counts and cost_usd from completions.tokens (set FORCE=1 to recalculate all)"
  task backfill_costs: :environment do
    force = ActiveModel::Type::Boolean.new.cast(ENV["FORCE"]) || false
    stats = Completion.backfill_usage_metrics!(force: force)
    puts "Backfill complete (force=#{force}): scanned=#{stats[:scanned]} updated=#{stats[:updated]} skipped=#{stats[:skipped]}"
  end

  desc "Backfill missing tokens and cost_usd from a Rails log file (LOG_PATH=... [DRY_RUN=1])"
  task backfill_from_log: :environment do
    log_path = ENV["LOG_PATH"].presence
    abort "Please provide LOG_PATH=/path/to/rails.log" unless log_path
    abort "Log file not found: #{log_path}" unless File.exist?(log_path)

    dry_run = ActiveModel::Type::Boolean.new.cast(ENV["DRY_RUN"]) || false
    stats = Completion.backfill_from_log(log_path, dry_run: dry_run)
    puts "Log backfill complete (dry_run=#{dry_run}): lines_parsed=#{stats[:lines_parsed]} matched=#{stats[:matched]} updated=#{stats[:updated]} unmatched=#{stats[:unmatched]}"
  end
end
