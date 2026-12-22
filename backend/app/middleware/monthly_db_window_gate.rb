class MonthlyDbWindowGate
  API_PREFIX = "/api/v1/"
  REGISTRATION_PATH = "/api/v1/auth"
  MAX_API_BODY_BYTES = 1_048_576

  def initialize(app)
    @app = app
  end

  def call(env)
    return origin_rejected_response if Rails.env.production? && !valid_cloudfront_origin?(env)
    return @app.call(env) unless api_request?(env)
    return request_too_large_response if oversized_api_body?(env)
    return @app.call(env) if env["REQUEST_METHOD"] == "OPTIONS"
    return route_not_found_response unless route_exists?(env)
    return registration_disabled_response if registration_disabled_request?(env)
    return legacy_upload_disabled_response if legacy_upload_request?(env)
    return @app.call(env) unless database_request?(env)
    return @app.call(env) if ENV["LIFEHUB_DB_WINDOW_TABLE"].blank? && !Rails.env.production?

    decision = limiter_decision
    return unavailable_response if decision == :unavailable
    return quota_response if decision == :limited

    @app.call(env)
  ensure
    disconnect_lambda_database_connections if database_request?(env)
  end

  private

  def api_request?(env)
    env["PATH_INFO"].to_s.start_with?(API_PREFIX)
  end

  def database_request?(env)
    api_request?(env)
  end

  def oversized_api_body?(env)
    return false unless Rails.env.production?

    content_length = env["CONTENT_LENGTH"].to_s
    return false if content_length.blank?

    Integer(content_length, 10) > MAX_API_BODY_BYTES
  rescue ArgumentError
    true
  end

  def route_exists?(env)
    Rails.application.routes.recognize_path(
      env["PATH_INFO"],
      method: env["REQUEST_METHOD"].to_s.downcase.to_sym,
    )
    true
  rescue ActionController::RoutingError, ActionController::MethodNotAllowed, ActionController::UnknownHttpMethod
    false
  end

  def registration_disabled_request?(env)
    normalized_path(env) == REGISTRATION_PATH &&
      env["REQUEST_METHOD"] == "POST" &&
      !registration_enabled?
  end

  def normalized_path(env)
    env["PATH_INFO"].to_s.sub(%r{/+\z}, "")
  end

  def registration_enabled?
    return true unless Rails.env.production?

    ActiveModel::Type::Boolean.new.cast(ENV.fetch("ALLOW_USER_REGISTRATION", "false"))
  end

  def legacy_upload_request?(env)
    Rails.env.production? && normalized_path(env) == "/api/v1/files" && env["REQUEST_METHOD"] == "POST"
  end

  def build_limiter
    table_name = ENV["LIFEHUB_DB_WINDOW_TABLE"]
    return nil if table_name.blank? && Rails.env.production?
    return nil if table_name.blank?

    MonthlyDbWindowLimiter.new(
      table_name: table_name,
      limit: ENV.fetch("LIFEHUB_DB_WINDOW_LIMIT", "1800")
    )
  end

  def limiter_decision
    limiter = build_limiter
    return :unavailable unless limiter

    limiter.allow? ? :allowed : :limited
  rescue MonthlyDbWindowLimiter::LimitExceeded
    :limited
  rescue StandardError => error
    Rails.logger.error("DB window gate failed: #{error.class}: #{error.message}")
    :unavailable
  end

  def valid_cloudfront_origin?(env)
    expected = ENV["LIFEHUB_CLOUDFRONT_ORIGIN_SECRET"]
    return !Rails.env.production? if expected.blank?

    actual = env["HTTP_X_LIFEHUB_ORIGIN"].to_s
    actual.bytesize == expected.bytesize && ActiveSupport::SecurityUtils.secure_compare(actual, expected)
  end

  def disconnect_lambda_database_connections
    return unless ENV["AWS_LAMBDA_FUNCTION_NAME"].present?

    ActiveRecord::Base.connection_handler.clear_all_connections!
  rescue StandardError => error
    Rails.logger.error("DB connection cleanup failed: #{error.class}")
  end

  def origin_rejected_response
    json_response(403, "このAPIへのアクセスは許可されていません。")
  end

  def route_not_found_response
    json_response(404, "APIが見つかりません")
  end

  def registration_disabled_response
    json_response(404, "新規登録は停止中です")
  end

  def legacy_upload_disabled_response
    json_response(410, "この環境では直接S3アップロードを使用してください")
  end

  def quota_response
    json_response(429, "今月のデータ利用上限に達しました。翌月に再度ご利用ください。")
  end

  def unavailable_response
    json_response(503, "データ利用枠を確認できないため、一時的にAPIを停止しています。")
  end

  def request_too_large_response
    json_response(413, "リクエストのサイズは1MB以下にしてください。")
  end

  def json_response(status, message)
    body = { error: message }.to_json
    [status, { "content-type" => "application/json; charset=utf-8", "cache-control" => "no-store" }, [body]]
  end
end
