require "aws-sdk-s3"

class UserFile < ApplicationRecord
  belongs_to :user
  has_one_attached :file

  validate :file_or_direct_upload_metadata

  def original_name
    storage_key.present? ? storage_filename.to_s : file.filename.to_s
  end

  def content_type
    storage_key.present? ? storage_content_type.to_s : file.content_type
  end

  def byte_size
    storage_key.present? ? storage_byte_size.to_i : file.byte_size
  end

  def url
    return nil if storage_key.present?

    Rails.application.routes.url_helpers.rails_blob_url(file, only_path: false)
  end

  def purge_storage!
    if storage_key.present? && upload_completed_at.present?
      Aws::S3::Client.new(region: ENV.fetch("AWS_REGION")).delete_object(
        bucket: ENV.fetch("AWS_BUCKET"),
        key: storage_key,
      )
    end

    file.purge if file.attached?
  end

  private

  def file_or_direct_upload_metadata
    return if file.attached?
    return if storage_key.present? && storage_filename.present? && storage_content_type.present? && storage_byte_size.present?

    errors.add(:file, :blank)
  end
end
