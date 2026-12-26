module Api
  module V1
    module Admin
      class OverviewController < BaseController
        def show
          render json: {
            user_count: User.count,
            asset_item_count: AssetItem.count,
            asset_snapshot_count: AssetSnapshot.count,
            transaction_count: Transaction.count,
            memo_count: Memo.count,
            file_count: UserFile.count,
            file_storage_bytes: total_file_storage_bytes,
          }
        end

        private

        def total_file_storage_bytes
          direct_bytes = UserFile.where.not(storage_key: nil).sum(:storage_byte_size)
          attached_bytes = ActiveStorage::Attachment
            .where(record_type: "UserFile", name: "file")
            .joins(:blob)
            .sum("active_storage_blobs.byte_size")
          direct_bytes + attached_bytes
        end
      end
    end
  end
end
