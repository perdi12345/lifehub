require Rails.root.join("app/services/monthly_db_window_limiter")
require Rails.root.join("app/middleware/monthly_db_window_gate")

Rails.application.config.middleware.insert_before 0, MonthlyDbWindowGate
