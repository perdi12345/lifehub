class UserAccessCountLog < ApplicationRecord
  belongs_to :user, optional: true

  validates :user_email, :user_name, :access_date, :http_method, :endpoint, :status, presence: true
  validates :request_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  def self.record_request!(user:, http_method:, endpoint:, status:, at: Time.current)
    return unless user&.persisted?

    upsert_all(
      [{
        user_id: user.id,
        user_email: user.email,
        user_name: user.name,
        access_date: at.to_date,
        http_method: http_method,
        endpoint: endpoint,
        status: status.to_i,
        request_count: 1,
        created_at: at,
        updated_at: at,
      }],
      unique_by: :index_user_access_count_logs_on_daily_request,
      on_duplicate: Arel.sql(
        "user_email = EXCLUDED.user_email, user_name = EXCLUDED.user_name, " \
        "request_count = user_access_count_logs.request_count + 1, updated_at = EXCLUDED.updated_at",
      ),
    )
  end
end
