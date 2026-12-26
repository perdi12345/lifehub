class UserOperationLog < ApplicationRecord
  belongs_to :user, optional: true

  validates :user_email, :http_method, :endpoint, :status, :occurred_at, presence: true
end
