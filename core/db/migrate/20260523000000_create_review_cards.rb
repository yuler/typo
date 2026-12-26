class CreateReviewCards < ActiveRecord::Migration[8.2]
  def change
    create_table :review_cards, id: :uuid do |t|
      t.references :account, type: :uuid, null: false, index: true
      t.references :user, type: :uuid, null: true, index: true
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

    add_index :review_cards, [ :account_id, :fingerprint ], unique: true
    add_index :review_cards, [ :account_id, :status, :last_reviewed_at ], name: "index_review_cards_on_account_status_reviewed"

    add_column :completions, :distilled_at, :datetime
    add_index :completions, [ :account_id, :distilled_at ]
  end
end
