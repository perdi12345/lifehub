require Rails.root.join("app/services/monthly_db_window_limiter")
require Rails.root.join("app/middleware/monthly_db_window_gate")
require Rails.root.join("app/middleware/api_request_logging_middleware")

Rails.application.config.middleware.insert_before 0, MonthlyDbWindowGate
Rails.application.config.middleware.insert_after MonthlyDbWindowGate, ApiRequestLoggingMiddleware
