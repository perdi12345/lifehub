module Api
  module V1
    module Admin
      class UsersController < BaseController
        before_action :set_user, only: %i[show suspend reactivate update_role destroy]

        def index
          query = params[:q].to_s.strip
          return render_error("検索語は100文字以内にしてください") if query.length > 100

          users = User.order(created_at: :desc, id: :desc)
          if query.present?
            pattern = "%#{User.sanitize_sql_like(query)}%"
            users = users.where("name ILIKE :pattern OR email ILIKE :pattern", pattern: pattern)
          end

          page = [params.fetch(:page, 1).to_i, 1].max
          per_page = 20
          total_count = users.count

          render json: {
            users: users.offset((page - 1) * per_page).limit(per_page).map { |user| user_payload(user) },
            meta: {
              page: page,
              per_page: per_page,
              total_count: total_count,
              total_pages: (total_count.to_f / per_page).ceil,
            },
          }
        end

        def show
          render json: user_payload(@user).merge(
            asset_item_count: @user.asset_items.count,
            asset_snapshot_count: @user.asset_snapshots.count,
            transaction_count: @user.transactions.count,
            memo_count: @user.memos.count,
            file_count: @user.user_files.count,
            file_storage_bytes: file_storage_bytes(@user),
          )
        end

        def suspend
          return protected_account_error if protected_account?
          return forbidden_role_management if @user.admin? && !current_user.super_admin?
          return render_error("このアカウントはすでに停止中です") if @user.suspended?

          @user.update!(suspended_at: Time.current, jti: SecureRandom.uuid)
          render json: { message: "アカウントを停止しました", data: user_payload(@user) }
        end

        def reactivate
          return protected_account_error if protected_account?
          return forbidden_role_management if @user.admin? && !current_user.super_admin?
          return render_error("このアカウントは停止されていません") unless @user.suspended?

          @user.update!(suspended_at: nil, jti: SecureRandom.uuid)
          render json: { message: "アカウントを再開しました", data: user_payload(@user) }
        end

        def update_role
          return require_super_admin! unless current_user.super_admin?
          return protected_account_error if @user.super_admin? || @user.id == current_user.id

          requested_role = params.dig(:user, :role).to_s
          unless %w[member admin].include?(requested_role)
            return render_error("設定できる権限が不正です")
          end

          @user.update!(role: requested_role)
          render json: { message: "権限を更新しました", data: user_payload(@user) }
        end

        def destroy
          return protected_account_error if protected_account?
          return forbidden_role_management if @user.admin? && !current_user.super_admin?

          @user.user_files.find_each(&:purge_storage!)
          @user.destroy!
          render json: { message: "アカウントを削除しました" }
        rescue StandardError => error
          Rails.logger.error("Admin account deletion failed: #{error.class}")
          render_error("アカウントを削除できませんでした。保存ファイルの状態を確認してください。", status: :bad_gateway)
        end

        private

        def set_user
          @user = User.find(params[:id])
        rescue ActiveRecord::RecordNotFound
          render_error("ユーザーが見つかりません", status: :not_found)
        end

        def protected_account?
          @user.super_admin? || @user.id == current_user.id
        end

        def protected_account_error
          render_error("このアカウントは停止・削除できません", status: :forbidden)
        end

        def forbidden_role_management
          render_error("このユーザーを管理する権限がありません", status: :forbidden)
        end
      end
    end
  end
end
