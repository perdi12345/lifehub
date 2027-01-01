class User < ApplicationRecord
  ROLES = %w[member admin super_admin].freeze
  SUPER_ADMIN_EMAIL = "admin@lifehubs.jp".freeze
  ONLINE_WINDOW = 5.minutes
  LAST_SEEN_UPDATE_INTERVAL = 1.minute

  include Devise::JWT::RevocationStrategies::JTIMatcher

  devise :database_authenticatable, :registerable,
         :recoverable, :validatable,
         :jwt_authenticatable, jwt_revocation_strategy: self

  has_many :asset_items,   dependent: :destroy
  has_many :asset_snapshots, through: :asset_items
  has_many :transactions, dependent: :destroy
  has_many :memos,        dependent: :destroy
  has_many :user_files,   dependent: :destroy
  has_many :user_operation_logs, dependent: :nullify
  has_many :user_access_count_logs, dependent: :nullify

  validates :name, presence: true
  validates :role, inclusion: { in: ROLES }

  before_validation :ensure_super_admin_role

  def admin?
    role == "admin" || super_admin?
  end

  def super_admin?
    role == "super_admin"
  end

  def suspended?
    suspended_at.present?
  end

  def online?(at: Time.current)
    last_seen_at.present? && last_seen_at >= at - ONLINE_WINDOW
  end

  def record_activity!(at: Time.current)
    return if last_seen_at.present? && last_seen_at >= at - LAST_SEEN_UPDATE_INTERVAL

    update_column(:last_seen_at, at)
  end

  def active_for_authentication?
    super && !suspended?
  end

  def inactive_message
    suspended? ? :account_suspended : super
  end

  private

  def ensure_super_admin_role
    self.role = "super_admin" if email.to_s.strip.casecmp?(SUPER_ADMIN_EMAIL)
  end
end
