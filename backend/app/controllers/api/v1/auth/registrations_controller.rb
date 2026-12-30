module Api
  module V1
    module Auth
      class RegistrationsController < Devise::RegistrationsController
        respond_to :json
        prepend_before_action :block_disabled_registration, only: :create

        private

        def block_disabled_registration
          return unless Rails.env.production? && !ActiveModel::Type::Boolean.new.cast(ENV.fetch("ALLOW_USER_REGISTRATION", "false"))

          render json: { error: "新規登録は停止中です" }, status: :not_found
        end

        def sign_up(resource_name, resource)
          sign_in(resource_name, resource, store: false)
        end

        def respond_with(resource, _opts = {})
          if resource.persisted?
            render json: {
              message: "アカウントを作成しました",
              data: {
                id:         resource.id,
                email:      resource.email,
                name:       resource.name,
                role:       resource.role,
                suspended_at: resource.suspended_at,
                created_at: resource.created_at,
              },
            }, status: :created
          else
            render json: {
              message: "登録に失敗しました",
              errors: resource.errors.full_messages,
            }, status: :unprocessable_entity
          end
        end

        def sign_up_params
          params.require(:user).permit(:name, :email, :password, :password_confirmation)
        end
      end
    end
  end
end
