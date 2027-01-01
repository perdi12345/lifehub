module Api
  module V1
    module Admin
      class VisitorsController < BaseController
        def index
          end_date = Date.current
          start_date = end_date - 3.years + 1.day
          selected_date = selected_date_for(start_date, end_date)
          return unless selected_date

          logs = UserAccessCountLog.where(access_date: start_date..end_date)
          daily_counts = logs.group(:access_date).distinct.count(:user_email)
          by_day = (start_date..end_date).map do |date|
            { date: date, count: daily_counts.fetch(date, 0) }
          end

          selected_day_logs = logs.where(access_date: selected_date)
          render json: {
            start_date: start_date,
            end_date: end_date,
            selected_date: selected_date,
            today_visitor_count: daily_counts.fetch(end_date, 0),
            total_visitor_days: by_day.sum { |row| row[:count] },
            by_day: by_day,
            selected_day: {
              visitor_count: selected_day_logs.distinct.count(:user_email),
              accounts: account_request_summary(selected_day_logs),
            },
          }
        end

        private

        def selected_date_for(start_date, end_date)
          selected_date = params[:date].present? ? Date.iso8601(params[:date]) : end_date
          return selected_date if selected_date.between?(start_date, end_date)

          render_error("選択できる日付は過去3年間です", status: :unprocessable_entity)
          nil
        rescue ArgumentError
          render_error("日付の形式が正しくありません", status: :unprocessable_entity)
          nil
        end

        def account_request_summary(logs)
          grouped_requests = logs.group(
            :user_id,
            :user_email,
            :user_name,
            :http_method,
            :endpoint,
            :status,
          ).sum(:request_count)

          accounts = grouped_requests.each_with_object({}) do |((user_id, email, name, method, endpoint, status), count), result|
            key = [user_id, email, name]
            account = result[key] ||= {
              user_id: user_id,
              user_email: email,
              user_name: name,
              request_count: 0,
              requests: [],
            }
            account[:request_count] += count
            account[:requests] << {
              http_method: method,
              endpoint: endpoint,
              status: status,
              count: count,
            }
          end

          accounts.values
            .sort_by { |account| [-account[:request_count], account[:user_email]] }
            .each do |account|
              account[:requests].sort_by! { |request| [-request[:count], request[:endpoint], request[:http_method]] }
            end
        end
      end
    end
  end
end
