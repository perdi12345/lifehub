# frozen_string_literal: true

class WatchpointTrafficBucket < ApplicationRecord
  validates :reporter_id, presence: true, length: { maximum: 100 }
  validates :bucket_start, presence: true
  validates :request_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
