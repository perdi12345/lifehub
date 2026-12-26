class AddAdminRolesAndLogs < ActiveRecord::Migration[7.2]
  def up
    add_column :users, :role, :string, null: false, default: "member"
    add_column :users, :suspended_at, :datetime
    add_index :users, :role

    execute <<~SQL
      UPDATE users
      SET role = 'super_admin'
      WHERE LOWER(TRIM(email)) = 'admin@lifehubs.com'
    SQL

    create_table :user_operation_logs do |t|
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :user_email, null: false, default: ""
      t.string :http_method, null: false
      t.string :endpoint, null: false
      t.integer :status, null: false
      t.datetime :occurred_at, null: false
      t.timestamps
    end

    add_index :user_operation_logs, %i[occurred_at id]
    add_index :user_operation_logs, :endpoint

    create_table :access_count_logs do |t|
      t.date :access_date, null: false
      t.string :http_method, null: false
      t.string :endpoint, null: false
      t.bigint :request_count, null: false, default: 0
      t.timestamps
    end

    add_index :access_count_logs,
      %i[access_date http_method endpoint],
      unique: true,
      name: "index_access_count_logs_on_day_method_endpoint"
    add_index :access_count_logs, :access_date
  end

  def down
    drop_table :access_count_logs
    drop_table :user_operation_logs

    remove_index :users, :role
    remove_column :users, :suspended_at
    remove_column :users, :role
  end
end
