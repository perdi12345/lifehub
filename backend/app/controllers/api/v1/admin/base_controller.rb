module Api
  module V1
    module Admin
      class BaseController < ApplicationController
        before_action :require_admin!

        private

        def require_admin!
          return if current_user&.admin?

          render_error("管理者権限が必要です", status: :forbidden)
        end

        def require_super_admin!
          return if current_user&.super_admin?

          render_error("スーパー管理者権限が必要です", status: :forbidden)
        end

        def user_payload(user)
          {
            id: user.id,
            name: user.name,
            email: user.email,
            role: user.role,
            suspended_at: user.suspended_at,
            created_at: user.created_at,
            last_seen_at: user.last_seen_at,
            online: user.online?,
          }
        end

        def file_storage_bytes(user)
          direct_bytes = user.user_files.where.not(storage_key: nil).sum(:storage_byte_size)
          attached_file_ids = user.user_files.where(storage_key: nil).select(:id)
          attached_bytes = ActiveStorage::Attachment
            .where(record_type: "UserFile", name: "file", record_id: attached_file_ids)
            .joins(:blob)
            .sum("active_storage_blobs.byte_size")
          direct_bytes + attached_bytes
        end
      end
    end
  end
end
