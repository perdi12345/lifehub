module Api
  module V1
    module Auth
      class SessionsController < Devise::SessionsController
        respond_to :json
        skip_before_action :verify_signed_out_user, only: :destroy

        def destroy
          request.env["lifehub.operation_log_user"] = current_user
          request.session_options[:skip] = true
          super
        end

        private

        def respond_with(resource, _opts = {})
          resource.record_activity!
          render json: {
            message: "ログインしました",
            data: {
              id:         resource.id,
              email:      resource.email,
              name:       resource.name,
              role:       resource.role,
              suspended_at: resource.suspended_at,
              created_at: resource.created_at,
            },
          }, status: :ok
        end

        def respond_to_on_destroy(_options = {})
          render json: { message: "ログアウトしました" }, status: :ok
        end

      end
    end
  end
end
