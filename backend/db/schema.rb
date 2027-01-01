# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_31_000000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "access_count_logs", force: :cascade do |t|
    t.date "access_date", null: false
    t.string "http_method", null: false
    t.string "endpoint", null: false
    t.bigint "request_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["access_date", "http_method", "endpoint"], name: "index_access_count_logs_on_day_method_endpoint", unique: true
    t.index ["access_date"], name: "index_access_count_logs_on_access_date"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "asset_items", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.text "description", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_asset_items_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_asset_items_on_user_id"
  end

  create_table "asset_snapshots", force: :cascade do |t|
    t.bigint "asset_item_id", null: false
    t.decimal "amount", precision: 14, scale: 2, null: false
    t.date "recorded_on", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_item_id", "recorded_on"], name: "index_asset_snapshots_on_asset_item_id_and_recorded_on", unique: true
    t.index ["asset_item_id"], name: "index_asset_snapshots_on_asset_item_id"
    t.index ["recorded_on"], name: "index_asset_snapshots_on_recorded_on"
  end

  create_table "memos", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", null: false
    t.text "content", default: "", null: false
    t.string "tags", default: [], array: true
    t.boolean "pinned", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "memo_type", default: "normal", null: false
    t.datetime "deadline_at"
    t.index ["deadline_at"], name: "index_memos_on_deadline_at"
    t.index ["memo_type"], name: "index_memos_on_memo_type"
    t.index ["pinned"], name: "index_memos_on_pinned"
    t.index ["user_id", "memo_type", "deadline_at"], name: "index_memos_on_user_id_and_memo_type_and_deadline_at"
    t.index ["user_id", "updated_at"], name: "index_memos_on_user_id_and_updated_at"
    t.index ["user_id"], name: "index_memos_on_user_id"
  end

  create_table "transactions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.string "transaction_type", null: false
    t.string "category", null: false
    t.date "date", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["transaction_type"], name: "index_transactions_on_transaction_type"
    t.index ["user_id", "date"], name: "index_transactions_on_user_id_and_date"
    t.index ["user_id"], name: "index_transactions_on_user_id"
  end

  create_table "user_access_count_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "user_email", null: false
    t.string "user_name", null: false
    t.date "access_date", null: false
    t.string "http_method", null: false
    t.string "endpoint", null: false
    t.integer "status", null: false
    t.bigint "request_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["access_date", "user_id", "http_method", "endpoint", "status"], name: "index_user_access_count_logs_on_daily_request", unique: true
    t.index ["access_date"], name: "index_user_access_count_logs_on_access_date"
    t.index ["user_id"], name: "index_user_access_count_logs_on_user_id"
  end

  create_table "user_files", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "folder", default: "/"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "storage_key"
    t.string "storage_filename"
    t.string "storage_content_type"
    t.bigint "storage_byte_size"
    t.datetime "upload_completed_at"
    t.index ["storage_key"], name: "index_user_files_on_storage_key", unique: true, where: "(storage_key IS NOT NULL)"
    t.index ["user_id", "created_at"], name: "index_user_files_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_user_files_on_user_id"
  end

  create_table "user_operation_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "user_email", default: "", null: false
    t.string "http_method", null: false
    t.string "endpoint", null: false
    t.integer "status", null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_user_operation_logs_on_endpoint"
    t.index ["occurred_at", "id"], name: "index_user_operation_logs_on_occurred_at_and_id"
    t.index ["user_id"], name: "index_user_operation_logs_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", default: "", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "jti", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "member", null: false
    t.datetime "suspended_at"
    t.datetime "last_seen_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["role"], name: "index_users_on_role"
  end

  create_table "watchpoint_traffic_buckets", force: :cascade do |t|
    t.string "reporter_id", limit: 100, null: false
    t.string "bucket_start", limit: 24, null: false
    t.bigint "request_count", default: 0, null: false
    t.datetime "reported_at"
    t.index ["bucket_start", "reporter_id"], name: "index_watchpoint_buckets_pending", where: "(reported_at IS NULL)"
    t.index ["reporter_id", "bucket_start"], name: "idx_on_reporter_id_bucket_start_770c8bb2fc", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "asset_items", "users"
  add_foreign_key "asset_snapshots", "asset_items"
  add_foreign_key "memos", "users"
  add_foreign_key "transactions", "users"
  add_foreign_key "user_access_count_logs", "users", on_delete: :nullify
  add_foreign_key "user_files", "users"
  add_foreign_key "user_operation_logs", "users", on_delete: :nullify
end
