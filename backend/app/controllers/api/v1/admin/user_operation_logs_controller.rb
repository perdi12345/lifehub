module Api
  module V1
    module Admin
      class UserOperationLogsController < BaseController
        def index
          page = [params.fetch(:page, 1).to_i, 1].max
          per_page = 50
          logs = UserOperationLog.order(occurred_at: :desc, id: :desc)
          total_count = logs.count

          render json: {
            logs: logs.offset((page - 1) * per_page).limit(per_page).map do |log|
              {
                id: log.id,
                user_id: log.user_id,
                user_email: log.user_email,
                http_method: log.http_method,
                endpoint: log.endpoint,
                status: log.status,
                occurred_at: log.occurred_at,
              }
            end,
            meta: {
              page: page,
              per_page: per_page,
              total_count: total_count,
              total_pages: (total_count.to_f / per_page).ceil,
            },
          }
        end
      end
    end
  end
end
