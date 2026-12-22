require "rake"
require_relative "../config/environment"

module MigrationHandler
  def self.handler(event:, context:)
    return create_user!(event) if event["operation"] == "create_user"

    Rails.application.load_tasks
    create_database = Rake::Task["db:create"]
    create_database.reenable
    create_database.invoke

    task = Rake::Task["db:migrate"]
    task.reenable
    task.invoke

    { statusCode: 200, body: "Database migrations completed" }
  rescue StandardError => error
    Rails.logger.error("Private database operation failed: #{error.class}")
    raise
  ensure
    ActiveRecord::Base.connection_handler.clear_all_connections!
  end

  def self.create_user!(event)
    email = event.fetch("email").to_s.strip.downcase
    name = event.fetch("name").to_s.strip
    password = event.fetch("password").to_s

    raise ArgumentError, "Email and name are required" if email.blank? || name.blank?
    raise ArgumentError, "Password must be at least 12 characters" if password.length < 12
    raise ArgumentError, "Email is already in use" if User.exists?(email: email)

    user = User.create!(
      email: email,
      name: name,
      password: password,
      password_confirmation: password,
      jti: SecureRandom.uuid,
    )

    { statusCode: 201, body: "Created user #{user.id} (#{user.email})" }
  end
end
