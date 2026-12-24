# frozen_string_literal: true

require "rails_helper"

RSpec.describe WatchpointTraffic::Middleware do
  let(:app) { ->(_env) { [200, { "content-type" => "text/plain" }, ["ok"]] } }
  let(:middleware) { described_class.new(app) }

  around do |example|
    names = %w[
      WATCHPOINT_TRAFFIC_ENDPOINT
      WATCHPOINT_TRAFFIC_SOURCE_ID
      WATCHPOINT_TRAFFIC_SECRET
      WATCHPOINT_TRAFFIC_REPORTER_ID
    ]
    previous = names.to_h { |name| [name, ENV[name]] }
    names.each { |name| ENV.delete(name) }
    example.run
  ensure
    previous.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
  end

  it "counts Rails requests when the signed collector is configured" do
    ENV["WATCHPOINT_TRAFFIC_ENDPOINT"] = "https://watchpoint.example/ingest/traffic"
    ENV["WATCHPOINT_TRAFFIC_SOURCE_ID"] = "source-id"
    ENV["WATCHPOINT_TRAFFIC_SECRET"] = "secret"
    ENV["WATCHPOINT_TRAFFIC_REPORTER_ID"] = "test-reporter"
    expect(middleware).not_to receive(:flush_reports)

    expect { middleware.call("PATH_INFO" => "/api/v1/dashboard") }
      .to change(WatchpointTrafficBucket, :count).by(1)
    bucket = WatchpointTrafficBucket.last
    expect(bucket.reporter_id).to eq("test-reporter")
    expect(bucket.request_count).to eq(1)
    expect(bucket.bucket_start).to match(/\.000Z\z/)
  end

  it "does not count health probes" do
    ENV["WATCHPOINT_TRAFFIC_ENDPOINT"] = "https://watchpoint.example/ingest/traffic"
    ENV["WATCHPOINT_TRAFFIC_SOURCE_ID"] = "source-id"
    ENV["WATCHPOINT_TRAFFIC_SECRET"] = "secret"

    expect { middleware.call("PATH_INFO" => "/up") }
      .not_to change(WatchpointTrafficBucket, :count)
  end

  it "does not send reports from the request path" do
    ENV["WATCHPOINT_TRAFFIC_ENDPOINT"] = "https://watchpoint.example/ingest/traffic"
    ENV["WATCHPOINT_TRAFFIC_SOURCE_ID"] = "source-id"
    ENV["WATCHPOINT_TRAFFIC_SECRET"] = "secret"
    expect(middleware).not_to receive(:flush_reports)

    expect { middleware.call("PATH_INFO" => "/api/v1/dashboard") }
      .to change(WatchpointTrafficBucket, :count).by(1)
  end
end
