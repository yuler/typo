class AddCostAndTokenMetricsToCompletions < ActiveRecord::Migration[8.2]
  def up
    add_column :completions, :cost_usd, :decimal, precision: 12, scale: 8
    add_column :completions, :input_tokens, :integer
    add_column :completions, :output_tokens, :integer
    add_column :completions, :cached_tokens, :integer

    Completion.reset_column_information
    Completion.backfill_usage_metrics!
  end

  def down
    remove_column :completions, :cached_tokens
    remove_column :completions, :output_tokens
    remove_column :completions, :input_tokens
    remove_column :completions, :cost_usd
  end
end
