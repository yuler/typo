class CreateFlashcards < ActiveRecord::Migration[8.2]
  BACKFILL_WINDOW = 14.days

  def change
    create_table :flashcards, id: :uuid do |t|
      t.references :account, type: :uuid, null: false, index: true
      t.references :user, type: :uuid, null: false, index: false
      t.string :language, null: false
      t.string :category, null: false
      t.text :front, null: false
      t.text :back, null: false
      t.text :explanation
      t.string :widget_snippet
      t.string :fingerprint, null: false
      t.integer :occurrences_count, default: 1, null: false
      t.string :status, default: "active", null: false
      t.integer :reviews_count, default: 0, null: false
      t.datetime :last_reviewed_at
      t.json :source_completion_ids, default: [], null: false

      t.timestamps
    end

    add_index :flashcards, [ :user_id, :language, :fingerprint ], unique: true
    add_index :flashcards, [ :user_id, :status, :last_reviewed_at ]

    add_column :completions, :distilled_at, :datetime
    add_column :completions, :distillation_attempts, :integer, default: 0, null: false
    add_index :completions, [ :user_id, :distilled_at ]

    # Only the most recent completions are worth distilling at launch; older history is skipped.
    up_only do
      now = connection.quote(Time.current)
      cutoff = connection.quote(BACKFILL_WINDOW.ago)
      execute "UPDATE completions SET distilled_at = #{now} WHERE created_at < #{cutoff}"
    end
  end
end
