require "aws-sdk-dynamodb"

class MonthlyDbWindowLimiter
  WINDOW_SECONDS = 300
  TTL_SECONDS = 90 * 24 * 60 * 60
  UPLOADS_PER_USER_PER_DAY = 10

  class LimitExceeded < StandardError; end

  def initialize(table_name:, limit:, client: Aws::DynamoDB::Client.new)
    @table_name = table_name
    @limit = Integer(limit)
    @client = client
  end

  def allow?(time: Time.now.utc)
    month = time.utc.strftime("%Y-%m")
    partition_key = "MONTH##{month}"
    window_key = "WINDOW##{time.to_i / WINDOW_SECONDS}"

    return true if item_exists?(partition_key, window_key)

    reserve_window!(partition_key, window_key, time)
  end

  # Limit short-lived S3 upload credentials as well as stored file metadata.
  # The S3 lifecycle rule expires abandoned pending/ objects after one day.
  def allow_upload?(user_id:, time: Time.now.utc)
    date = time.utc.strftime("%Y-%m-%d")
    expires_at = time.to_i + TTL_SECONDS

    @client.update_item(
      table_name: @table_name,
      key: {
        "pk" => { "S" => "UPLOAD##{user_id}##{date}" },
        "sk" => { "S" => "COUNT" },
      },
      update_expression: "SET #expires_at = :expires_at ADD #used :one",
      condition_expression: "attribute_not_exists(#used) OR #used < :limit",
      expression_attribute_names: {
        "#expires_at" => "expires_at",
        "#used" => "used",
      },
      expression_attribute_values: {
        ":expires_at" => { "N" => expires_at.to_s },
        ":one" => { "N" => "1" },
        ":limit" => { "N" => UPLOADS_PER_USER_PER_DAY.to_s },
      },
    )

    true
  rescue Aws::DynamoDB::Errors::ConditionalCheckFailedException
    false
  end

  private

  def item_exists?(partition_key, sort_key)
    @client.get_item(
      table_name: @table_name,
      key: {
        "pk" => { "S" => partition_key },
        "sk" => { "S" => sort_key },
      },
      consistent_read: true
    ).item.present?
  end

  def reserve_window!(partition_key, window_key, time)
    attempts = 0
    expires_at = time.to_i + TTL_SECONDS

    begin
      @client.transact_write_items(
        transact_items: [
          {
            put: {
              table_name: @table_name,
              item: {
                "pk" => { "S" => partition_key },
                "sk" => { "S" => window_key },
                "expires_at" => { "N" => expires_at.to_s },
              },
              condition_expression: "attribute_not_exists(#pk)",
              expression_attribute_names: { "#pk" => "pk" },
            },
          },
          {
            update: {
              table_name: @table_name,
              key: {
                "pk" => { "S" => partition_key },
                "sk" => { "S" => "COUNT" },
              },
              update_expression: "SET #expires_at = :expires_at ADD #used :one",
              condition_expression: "attribute_not_exists(#used) OR #used < :limit",
              expression_attribute_names: {
                "#expires_at" => "expires_at",
                "#used" => "used",
              },
              expression_attribute_values: {
                ":expires_at" => { "N" => expires_at.to_s },
                ":one" => { "N" => "1" },
                ":limit" => { "N" => @limit.to_s },
              },
            },
          },
        ]
      )

      true
    rescue Aws::DynamoDB::Errors::TransactionCanceledException
      return true if item_exists?(partition_key, window_key)

      item = @client.get_item(
        table_name: @table_name,
        key: {
          "pk" => { "S" => partition_key },
          "sk" => { "S" => "COUNT" },
        },
        consistent_read: true
      ).item
      count = item&.dig("used", "N").to_i

      raise LimitExceeded if count >= @limit

      attempts += 1
      retry if attempts < 3

      raise
    end
  end
end
