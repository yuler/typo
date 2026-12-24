class AddProviderToCompletions < ActiveRecord::Migration[8.2]
  def change
    add_column :completions, :provider, :string, null: false, default: "typo"
    add_index :completions, :provider
  end
end
