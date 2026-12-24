# frozen_string_literal: true

namespace :watchpoint_traffic do
  desc "Send durable WatchPoint traffic buckets that have not been reported yet"
  task flush: :environment do
    app = ->(_env) { [200, {}, []] }
    WatchpointTraffic::Middleware.new(app).flush_pending!
  end
end
