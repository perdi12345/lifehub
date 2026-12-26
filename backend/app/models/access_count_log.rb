class AccessCountLog < ApplicationRecord
  validates :access_date, :http_method, :endpoint, presence: true
  validates :request_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  def self.record_request!(http_method:, endpoint:, at: Time.current)
    now = at
    upsert_all(
      [{
        access_date: now.to_date,
        http_method: http_method,
        endpoint: endpoint,
        request_count: 1,
        created_at: now,
        updated_at: now,
      }],
      unique_by: :index_access_count_logs_on_day_method_endpoint,
      on_duplicate: Arel.sql(
        "request_count = access_count_logs.request_count + 1, updated_at = EXCLUDED.updated_at",
      ),
    )
  end
end
