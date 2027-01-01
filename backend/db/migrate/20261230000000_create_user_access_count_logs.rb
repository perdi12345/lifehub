class CreateUserAccessCountLogs < ActiveRecord::Migration[7.2]
  def change
    create_table :user_access_count_logs do |t|
      t.references :user, null: true, foreign_key: { on_delete: :nullify }
      t.string :user_email, null: false
      t.string :user_name, null: false
      t.date :access_date, null: false
      t.string :http_method, null: false
      t.string :endpoint, null: false
      t.integer :status, null: false
      t.bigint :request_count, null: false, default: 0

      t.timestamps
    end

    add_index :user_access_count_logs,
      %i[access_date user_id http_method endpoint status],
      unique: true,
      name: "index_user_access_count_logs_on_daily_request"
    add_index :user_access_count_logs, :access_date
  end
end
