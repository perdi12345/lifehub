module Api
  module V1
    class DashboardController < ApplicationController
      def show
        assets = current_user.asset_items.alphabetical
        snapshots = current_user.asset_snapshots.includes(:asset_item).recent
        memos = current_user.memos.pinned_first

        render json: {
          assets: assets,
          asset_snapshots: snapshots,
          memos: memos,
          file_count: current_user.user_files.count,
        }
      end
    end
  end
end
