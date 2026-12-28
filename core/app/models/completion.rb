class Completion < ApplicationRecord
  include Costable

  PROVIDERS = %w[ typo deepseek bailian ollama custom ].freeze
  MAX_DISTILLATION_ATTEMPTS = 3

  belongs_to :account, optional: true
  belongs_to :user, optional: true

  validates :input, presence: true
  validates :status, presence: true
  validates :provider, inclusion: { in: PROVIDERS }

  scope :ordered, -> { order(created_at: :desc) }
  scope :pending_distillation, -> {
    where(status: "success", distilled_at: nil)
      .where.not(user_id: nil)
      .where.not(output: [ nil, "" ])
      .where(distillation_attempts: ...MAX_DISTILLATION_ATTEMPTS)
  }

  WEEK_GROUP_SQL = Arel.sql("date(created_at, '-6 days', 'weekday 1')")

  def self.counts_by_week(weeks: 12)
    grouped = group(WEEK_GROUP_SQL).count

    weeks.times.map do |i|
      week_start = i.weeks.ago.to_date.beginning_of_week(:monday)
      { week_start: week_start, count: grouped[week_start.to_s] || 0 }
    end
  end
end
