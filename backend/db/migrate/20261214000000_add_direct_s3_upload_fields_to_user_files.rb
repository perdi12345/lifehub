class AddDirectS3UploadFieldsToUserFiles < ActiveRecord::Migration[7.2]
  def change
    add_column :user_files, :storage_key, :string
    add_column :user_files, :storage_filename, :string
    add_column :user_files, :storage_content_type, :string
    add_column :user_files, :storage_byte_size, :bigint
    add_column :user_files, :upload_completed_at, :datetime

    add_index :user_files, :storage_key, unique: true, where: "storage_key IS NOT NULL"
  end
end
