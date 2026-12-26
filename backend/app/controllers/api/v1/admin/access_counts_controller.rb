module Api
  module V1
    module Admin
      class AccessCountsController < BaseController
        def index
          days = params.fetch(:days, 30).to_i.clamp(1, 90)
          first_date = Date.current - days + 1
          logs = AccessCountLog.where(access_date: first_date..Date.current)
          by_day = logs.group(:access_date).sum(:request_count)
          by_endpoint = logs.group(:http_method, :endpoint).sum(:request_count)

          render json: {
            days: days,
            total_count: logs.sum(:request_count),
            by_day: by_day.map { |date, count| { date: date, count: count } }.sort_by { |row| row[:date] },
            by_endpoint: by_endpoint.map do |(method, endpoint), count|
              { http_method: method, endpoint: endpoint, count: count }
            end.sort_by { |row| [-row[:count], row[:endpoint], row[:http_method]] },
          }
        end
      end
    end
  end
end
