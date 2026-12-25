require "rails_helper"

RSpec.describe "Request parameter filtering" do
  it "filters authentication secrets before Rails logs request parameters" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter(
      "user" => {
        "email" => "user@example.test",
        "password" => "not-for-logs",
        "password_confirmation" => "not-for-logs",
        "current_password" => "not-for-logs",
        "token" => "not-for-logs",
      },
    )

    expect(filtered.dig("user", "email")).to eq("user@example.test")
    expect(filtered.dig("user", "password")).to eq("[FILTERED]")
    expect(filtered.dig("user", "password_confirmation")).to eq("[FILTERED]")
    expect(filtered.dig("user", "current_password")).to eq("[FILTERED]")
    expect(filtered.dig("user", "token")).to eq("[FILTERED]")
  end
end
