# frozen_string_literal: true

class CreateWatchpointTrafficBuckets < ActiveRecord::Migration[7.2]
  def change
    create_table :watchpoint_traffic_buckets do |t|
      t.string :reporter_id, null: false, limit: 100
      t.string :bucket_start, null: false, limit: 24
      t.bigint :request_count, null: false, default: 0
      t.datetime :reported_at
    end

    add_index :watchpoint_traffic_buckets, %i[reporter_id bucket_start], unique: true
    add_index :watchpoint_traffic_buckets, %i[bucket_start reporter_id],
      where: "reported_at IS NULL",
      name: "index_watchpoint_buckets_pending"
  end
end
