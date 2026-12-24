# frozen_string_literal: true

require "base64"
require "json"
require "net/http"
require "openssl"
require "socket"
require "time"
require "uri"

module WatchpointTraffic
  BUCKET_SECONDS = 5 * 60
  RETENTION_SECONDS = 30 * 24 * 60 * 60
  FLUSH_INTERVAL_SECONDS = BUCKET_SECONDS
  MAX_FLUSH_ROWS = 100
  DEFAULT_EXCLUDED_PATHS = %w[/up /health /healthcheck].freeze

  class Middleware
    def initialize(app)
      @app = app
      @mutex = Mutex.new
      @last_flush_at = 0.0
      @reporter_id = reporter_id
    end

    def call(env)
      return @app.call(env) unless configured?
      return @app.call(env) if excluded_path?(env["PATH_INFO"])

      begin
        @app.call(env)
      ensure
        record_request
      end
    end

    def flush_pending!(current_bucket = nil)
      return unless configured?

      current_bucket ||= Time.at((Time.now.to_i / BUCKET_SECONDS) * BUCKET_SECONDS).utc
      flush_reports(current_bucket)
    end

    private

    def configured?
      ENV["WATCHPOINT_TRAFFIC_ENDPOINT"].to_s != "" &&
        ENV["WATCHPOINT_TRAFFIC_SOURCE_ID"].to_s != "" &&
        ENV["WATCHPOINT_TRAFFIC_SECRET"].to_s != ""
    end

    def excluded_path?(path)
      excluded = ENV.fetch("WATCHPOINT_TRAFFIC_EXCLUDED_PATHS", DEFAULT_EXCLUDED_PATHS.join(","))
        .split(",")
        .map(&:strip)
        .reject(&:empty?)
      excluded.include?(path)
    end

    def reporter_id
      configured = ENV["WATCHPOINT_TRAFFIC_REPORTER_ID"].to_s
      return configured if configured.match?(/\A[A-Za-z0-9._-]{1,100}\z/)

      host = Socket.gethostname.gsub(/[^A-Za-z0-9._-]/, "-")[0, 70]
      "#{host}-#{Process.pid}"
    end

    def record_request
      now = Time.now.utc
      bucket_time = Time.at((now.to_i / BUCKET_SECONDS) * BUCKET_SECONDS).utc
      bucket_start = bucket_time.iso8601(3)
      connection = WatchpointTrafficBucket.connection
      quoted_reporter = connection.quote(@reporter_id)
      quoted_bucket = connection.quote(bucket_start)
      connection.execute(<<~SQL)
        INSERT INTO watchpoint_traffic_buckets (reporter_id, bucket_start, request_count)
        VALUES (#{quoted_reporter}, #{quoted_bucket}, 1)
        ON CONFLICT (reporter_id, bucket_start)
        DO UPDATE SET
          request_count = watchpoint_traffic_buckets.request_count + 1,
          reported_at = NULL
      SQL
    rescue StandardError => error
      Rails.logger.warn(
        JSON.generate(event: "watchpoint_traffic_record_failed", error: error.class.name),
      )
    end

    def flush_reports(current_bucket)
      monotonic_now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return if monotonic_now - @last_flush_at < FLUSH_INTERVAL_SECONDS

      @mutex.synchronize do
        monotonic_now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        return if monotonic_now - @last_flush_at < FLUSH_INTERVAL_SECONDS

        @last_flush_at = monotonic_now
        rows = WatchpointTrafficBucket
          .where(reported_at: nil)
          .where("bucket_start <= ?", current_bucket.iso8601(3))
          .order(:bucket_start, :reporter_id)
          .limit(MAX_FLUSH_ROWS)

        rows.each do |row|
          break unless send_report(row)
        end

        expired_before = (current_bucket - RETENTION_SECONDS).iso8601(3)
        WatchpointTrafficBucket.where("bucket_start < ?", expired_before).delete_all
      end
    end

    def send_report(row)
      endpoint = URI.parse(ENV.fetch("WATCHPOINT_TRAFFIC_ENDPOINT"))
      return false unless %w[http https].include?(endpoint.scheme) && endpoint.host && !endpoint.userinfo

      payload = {
        schemaVersion: 1,
        sourceId: ENV.fetch("WATCHPOINT_TRAFFIC_SOURCE_ID"),
        reporterId: row.reporter_id,
        bucketStart: row.bucket_start,
        requestCount: row.request_count,
      }
      body = JSON.generate(payload)
      timestamp = Time.now.to_i
      digest = OpenSSL::HMAC.digest(
        "SHA256",
        ENV.fetch("WATCHPOINT_TRAFFIC_SECRET"),
        "#{timestamp}.#{body}",
      )
      signature = Base64.urlsafe_encode64(digest, padding: false)
      request = Net::HTTP::Post.new(endpoint.request_uri)
      request["Content-Type"] = "application/json"
      request["X-WatchPoint-Signature"] = "t=#{timestamp},v1=#{signature}"
      request.body = body

      response = Net::HTTP.start(
        endpoint.host,
        endpoint.port,
        use_ssl: endpoint.scheme == "https",
        open_timeout: 2,
        read_timeout: 3,
      ) { |http| http.request(request) }
      return false unless response.code.to_i == 202

      WatchpointTrafficBucket
        .where(id: row.id, reported_at: nil, request_count: row.request_count)
        .update_all(reported_at: Time.now.utc)
      true
    rescue StandardError => error
      Rails.logger.warn(
        JSON.generate(event: "watchpoint_traffic_send_failed", error: error.class.name),
      )
      false
    end
  end
end
