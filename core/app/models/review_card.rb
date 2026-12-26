require "digest"

class ReviewCard < ApplicationRecord
  CATEGORIES = %w[ grammar expression spelling vocabulary ].freeze
  STATUSES = %w[ active mastered dismissed ].freeze
  REVIEW_ACTIONS = %w[ master again dismiss ].freeze
  DAILY_LIMIT = 5
  MAX_WIDGET_SNIPPET_LENGTH = 120

  belongs_to :account
  belongs_to :user, optional: true

  validates :category, presence: true, inclusion: { in: CATEGORIES }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :front, presence: true
  validates :back, presence: true
  validates :fingerprint, presence: true, uniqueness: { scope: :account_id }

  before_validation :assign_default_fingerprint
  before_validation :assign_default_widget_snippet

  scope :ordered, -> { order(occurrences_count: :desc, created_at: :desc) }
  scope :active, -> { where(status: "active") }
  scope :mastered, -> { where(status: "mastered") }
  scope :dismissed, -> { where(status: "dismissed") }
  scope :for_category, ->(category) { category.present? ? where(category: category) : all }
  scope :reviewed_today, -> { where(last_reviewed_at: Time.current.all_day) }
  scope :daily_deck, ->(limit: DAILY_LIMIT) {
    active
      .order(
        Arel.sql("CASE WHEN last_reviewed_at IS NULL THEN 0 ELSE 1 END ASC"),
        last_reviewed_at: :asc,
        occurrences_count: :desc,
        created_at: :desc
      )
      .limit(limit.to_i.clamp(1, 20))
  }

  class << self
    def normalize_fingerprint(category, raw)
      cleaned = raw.to_s.strip.downcase.delete_prefix("#{category}:")
      slug = cleaned.gsub(/[^a-z0-9]+/, "_").gsub(/\A_|_\z/, "").first(80)
      slug = Digest::SHA256.hexdigest(raw.to_s).first(12) if slug.blank?
      "#{category}:#{slug}"
    end

    def record_distilled!(account:, user: nil, attributes:, completion_ids: [])
      attrs = attributes.symbolize_keys
      category = attrs[:category].to_s
      fingerprint = normalize_fingerprint(category, attrs[:fingerprint].presence || attrs[:back].presence || attrs[:front])
      ids = Array(completion_ids).map(&:to_s).reject(&:blank?).uniq

      existing = find_by(account: account, fingerprint: fingerprint)
      if existing
        return nil if existing.dismissed?

        existing.merge_occurrence!(attributes: attrs, completion_ids: ids)
        existing
      else
        create!(
          account: account,
          user: user,
          category: category,
          front: attrs[:front],
          back: attrs[:back],
          explanation: attrs[:explanation],
          widget_snippet: attrs[:widget_snippet],
          fingerprint: fingerprint,
          occurrences_count: [ ids.size, 1 ].max,
          source_completion_ids: ids
        )
      end
    end
  end

  def active?
    status == "active"
  end

  def mastered?
    status == "mastered"
  end

  def dismissed?
    status == "dismissed"
  end

  def review!(action)
    action = action.to_s
    raise ArgumentError, "Invalid review action: #{action}" unless REVIEW_ACTIONS.include?(action)

    new_status = case action
    when "master" then "mastered"
    when "dismiss" then "dismissed"
    when "again" then "active"
    end

    update!(
      status: new_status,
      reviews_count: reviews_count + 1,
      last_reviewed_at: Time.current
    )
    self
  end

  def merge_occurrence!(attributes:, completion_ids: [])
    attrs = attributes.symbolize_keys
    merged_ids = (Array(source_completion_ids) + Array(completion_ids).map(&:to_s)).uniq
    added_count = [ (Array(completion_ids).map(&:to_s) - Array(source_completion_ids)).size, 1 ].max

    update!(
      front: attrs[:front].presence || front,
      back: attrs[:back].presence || back,
      explanation: attrs[:explanation].presence || explanation,
      widget_snippet: attrs[:widget_snippet].presence || widget_snippet,
      status: "active",
      occurrences_count: occurrences_count + added_count,
      source_completion_ids: merged_ids
    )
    self
  end

  private
    def assign_default_fingerprint
      return if fingerprint.present? || category.blank?

      source = category == "vocabulary" ? (front.presence || back) : (back.presence || front)
      self.fingerprint = self.class.normalize_fingerprint(category, source)
    end

    def assign_default_widget_snippet
      return if widget_snippet.present? || front.blank? || back.blank?

      self.widget_snippet = "#{front} → #{back}".squish.truncate(MAX_WIDGET_SNIPPET_LENGTH)
    end
end
