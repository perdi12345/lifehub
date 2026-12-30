class ApiRequestLoggingMiddleware
  API_PREFIX = "/api/v1/"
  OPERATION_METHODS = %w[POST PUT PATCH DELETE].freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    return @app.call(env) unless api_request?(env)

    requested_at = Time.current
    status, headers, body = @app.call(env)
    record_access(env, requested_at) unless env["REQUEST_METHOD"] == "OPTIONS"
    record_user_access(env, status, requested_at) unless env["REQUEST_METHOD"] == "OPTIONS"
    if OPERATION_METHODS.include?(env["REQUEST_METHOD"]) && !admin_endpoint?(env)
      record_operation(env, status, requested_at)
    end
    [status, headers, body]
  rescue StandardError => error
    record_access(env, requested_at || Time.current) unless env["REQUEST_METHOD"] == "OPTIONS"
    record_user_access(env, 500, requested_at || Time.current) unless env["REQUEST_METHOD"] == "OPTIONS"
    if OPERATION_METHODS.include?(env["REQUEST_METHOD"]) && !admin_endpoint?(env)
      record_operation(env, 500, requested_at || Time.current)
    end
    raise error
  end

  private

  def api_request?(env)
    env["PATH_INFO"].to_s.start_with?(API_PREFIX)
  end

  def endpoint_for(env)
    path_parameters = env["action_dispatch.request.path_parameters"] || {}
    controller = path_parameters[:controller] || path_parameters["controller"]
    action = path_parameters[:action] || path_parameters["action"]

    return "#{controller}##{action}" if controller.present? && action.present?

    env["PATH_INFO"].to_s
  end

  def admin_endpoint?(env)
    endpoint_for(env).start_with?("api/v1/admin/")
  end

  def record_access(env, at)
    AccessCountLog.record_request!(
      http_method: env["REQUEST_METHOD"].to_s.upcase,
      endpoint: endpoint_for(env),
      at: at,
    )
  rescue StandardError => error
    Rails.logger.warn("Access count logging failed: #{error.class}")
  end

  def record_operation(env, status, at)
    user = request_user(env)
    UserOperationLog.create!(
      user: user,
      user_email: user&.email || "未認証",
      http_method: env["REQUEST_METHOD"].to_s.upcase,
      endpoint: endpoint_for(env),
      status: status.to_i,
      occurred_at: at,
    )
  rescue StandardError => error
    Rails.logger.warn("User operation logging failed: #{error.class}")
  end

  def record_user_access(env, status, at)
    user = request_user(env)
    return unless user

    UserAccessCountLog.record_request!(
      user: user,
      http_method: env["REQUEST_METHOD"].to_s.upcase,
      endpoint: endpoint_for(env),
      status: status,
      at: at,
    )
  rescue StandardError => error
    Rails.logger.warn("User access count logging failed: #{error.class}")
  end

  def request_user(env)
    env["lifehub.operation_log_user"] || env["warden"]&.user(:user)
  end
end
