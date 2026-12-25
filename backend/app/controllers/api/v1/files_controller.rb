require "aws-sdk-s3"
require "securerandom"

module Api
  module V1
    class FilesController < ApplicationController
      MAX_FILE_UPLOAD_BYTES = 100.megabytes
      MAX_USER_FILE_BYTES = 100.megabytes
      MAX_USER_FILE_COUNT = 50
      PRESIGNED_URL_TTL = 5.minutes
      DOWNLOAD_URL_TTL = 15.minutes
      CONTENT_TYPES_BY_EXTENSION = {
        ".csv" => "text/csv",
        ".docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ".jpeg" => "image/jpeg",
        ".jpg" => "image/jpeg",
        ".pdf" => "application/pdf",
        ".png" => "image/png",
        ".svg" => "image/svg+xml",
        ".txt" => "text/plain",
        ".webp" => "image/webp",
        ".xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      }.freeze

      before_action :set_file, only: %i[destroy download]

      def index
        files = current_user.user_files.with_attached_file.order(created_at: :desc)
        render json: files.map { |user_file| serialize_file(user_file) }
      end

      # Retained for Docker/local development. Production uploads go directly to S3.
      def create
        return render_error("この環境では直接S3アップロードを使用してください", status: :gone) if Rails.env.production?

        upload = params.dig(:file, :file) || params[:file]
        return render_error("ファイルがありません") unless upload
        return render_error("ファイルは100MB以下にしてください", status: :content_too_large) if upload.size > MAX_FILE_UPLOAD_BYTES

        user_file = nil
        current_user.with_lock do
          return render_error("保存容量またはファイル数の上限に達しました", status: :content_too_large) if user_file_quota_exceeded?(upload.size)

          user_file = current_user.user_files.build
          user_file.file.attach(upload)
          user_file.save
        end

        if user_file.persisted?
          render json: serialize_file(user_file), status: :created
        else
          render_errors(user_file)
        end
      end

      def direct_upload
        return render_error("S3アップロードが設定されていません", status: :service_unavailable) unless direct_upload_available?

        original_name = sanitized_filename(params[:filename])
        return render_error("対応していないファイル形式です") unless original_name

        expected_size = parsed_upload_size(params[:byte_size])
        unless expected_size&.positive?
          invalid_size = params[:byte_size]
          Rails.logger.warn(
            "S3 upload request had invalid byte_size " \
            "(#{invalid_size.class}, value=#{invalid_size.inspect[0, 32]})",
          )
          return render_error("ファイルサイズが不正です")
        end
        return render_error("ファイルは100MB以下にしてください", status: :content_too_large) if expected_size > MAX_FILE_UPLOAD_BYTES
        return render_error("保存容量またはファイル数の上限に達しました", status: :content_too_large) if user_file_quota_exceeded?(expected_size)

        content_type = CONTENT_TYPES_BY_EXTENSION.fetch(File.extname(original_name).downcase)
        upload_key = "pending/#{current_user.id}/#{SecureRandom.uuid}"
        post = s3_resource.bucket(s3_bucket).presigned_post(
          key: upload_key,
          signature_expiration: Time.current + PRESIGNED_URL_TTL,
          content_type: content_type,
          content_length_range: expected_size..expected_size,
          success_action_status: "201",
        )

        unless upload_limiter.allow_upload?(user_id: current_user.id)
          return render_error("1日あたりのアップロード準備は10回までです", status: :too_many_requests)
        end

        render json: {
          upload_url: post.url,
          upload_fields: post.fields,
          key: upload_key,
          original_name: original_name,
          content_type: content_type,
        }, status: :created
      rescue ArgumentError, TypeError => error
        Rails.logger.warn("S3 upload setup failed: #{error.class}")
        render_error("アップロードの準備に失敗しました", status: :bad_gateway)
      rescue Aws::DynamoDB::Errors::ServiceError => error
        Rails.logger.warn("S3 upload quota check failed: #{error.class}")
        render_error("アップロードの利用枠を確認できません", status: :service_unavailable)
      rescue Aws::S3::Errors::ServiceError => error
        Rails.logger.warn("S3 upload signing failed: #{error.class}")
        render_error("アップロードの準備に失敗しました", status: :bad_gateway)
      end

      def complete
        return render_error("S3アップロードが設定されていません", status: :service_unavailable) unless direct_upload_available?

        upload_key = params[:key].to_s
        upload_uuid = upload_uuid_for(upload_key)
        return render_error("アップロードが見つかりません", status: :not_found) unless upload_uuid

        original_name = sanitized_filename(params[:original_name])
        return render_error("対応していないファイル形式です") unless original_name

        content_type = CONTENT_TYPES_BY_EXTENSION.fetch(File.extname(original_name).downcase)
        pending_object = s3_client.head_object(bucket: s3_bucket, key: upload_key)
        unless pending_object.content_length.positive? &&
            pending_object.content_length <= MAX_FILE_UPLOAD_BYTES &&
            pending_object.content_type.to_s.split(";").first == content_type
          s3_client.delete_object(bucket: s3_bucket, key: upload_key)
          return render_error("アップロード内容を確認できませんでした", status: :unprocessable_entity)
        end

        permanent_key = "files/#{current_user.id}/#{upload_uuid}/#{File.extname(original_name).downcase}"
        user_file = nil
        orphaned_upload_key = nil

        current_user.with_lock do
          user_file = current_user.user_files.find_by(storage_key: permanent_key)
          unless user_file
            if user_file_quota_exceeded?(pending_object.content_length)
              return render_error("保存容量またはファイル数の上限に達しました", status: :content_too_large)
            end

            s3_client.copy_object(
              bucket: s3_bucket,
              key: permanent_key,
              copy_source: "#{s3_bucket}/#{upload_key}",
              metadata_directive: "COPY",
            )
            orphaned_upload_key = permanent_key

            user_file = current_user.user_files.create!(
              storage_key: permanent_key,
              storage_filename: original_name,
              storage_content_type: content_type,
              storage_byte_size: pending_object.content_length,
              upload_completed_at: Time.current,
            )
          end

          begin
            s3_client.delete_object(bucket: s3_bucket, key: upload_key)
          rescue Aws::S3::Errors::ServiceError => error
            # The pending/ lifecycle rule removes an upload if this cleanup fails.
            Rails.logger.warn("S3 pending upload cleanup failed: #{error.class}")
          end
        end
        orphaned_upload_key = nil

        render json: serialize_file(user_file), status: :created
      rescue Aws::S3::Errors::NotFound, Aws::S3::Errors::NoSuchKey
        render_error("アップロードが見つからないか、有効期限が切れました", status: :not_found)
      rescue ActiveRecord::RecordInvalid => error
        Rails.logger.warn("Uploaded file metadata rejected: #{error.class}")
        render_errors(error.record)
      rescue Aws::S3::Errors::ServiceError => error
        Rails.logger.warn("S3 upload completion failed: #{error.class}")
        render_error("アップロードの確定に失敗しました", status: :bad_gateway)
      ensure
        if orphaned_upload_key
          begin
            s3_client.delete_object(bucket: s3_bucket, key: orphaned_upload_key)
          rescue StandardError => error
            Rails.logger.warn("Orphaned S3 upload cleanup failed: #{error.class}")
          end
        end
      end

      def download
        if @user_file.storage_key.present?
          return render_error("ファイルのアップロードが完了していません", status: :not_found) unless @user_file.upload_completed_at

          disposition_name = ERB::Util.url_encode(@user_file.original_name).tr("+", "%20")
          url = Aws::S3::Presigner.new(client: s3_client).presigned_url(
            :get_object,
            bucket: s3_bucket,
            key: @user_file.storage_key,
            expires_in: DOWNLOAD_URL_TTL.to_i,
            response_content_disposition: "attachment; filename*=UTF-8''#{disposition_name}",
            response_content_type: "application/octet-stream",
          )
          return render json: { url: url }, headers: { "Cache-Control" => "private, no-store" }
        end

        render json: { url: url_for(@user_file.file) }, headers: { "Cache-Control" => "private, no-store" }
      rescue Aws::S3::Errors::ServiceError => error
        Rails.logger.warn("S3 download signing failed: #{error.class}")
        render_error("ダウンロードの準備に失敗しました", status: :bad_gateway)
      end

      def destroy
        @user_file.purge_storage!
        @user_file.destroy!
        head :no_content
      rescue Aws::S3::Errors::ServiceError => error
        Rails.logger.warn("S3 file deletion failed: #{error.class}")
        render_error("ファイルを削除できませんでした", status: :bad_gateway)
      end

      private

      def set_file
        @user_file = current_user.user_files.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render_error("ファイルが見つかりません", status: :not_found)
      end

      def serialize_file(user_file)
        {
          id: user_file.id,
          original_name: user_file.original_name,
          content_type: user_file.content_type,
          byte_size: user_file.byte_size,
          url: user_file.url,
          created_at: user_file.created_at,
        }
      end

      def sanitized_filename(value)
        filename = File.basename(value.to_s.tr("\\", "/")).unicode_normalize(:nfc)
        filename = filename.gsub(/[[:cntrl:]]/, "").strip
        return if filename.blank? || filename.bytesize > 255
        return unless CONTENT_TYPES_BY_EXTENSION.key?(File.extname(filename).downcase)

        filename
      end

      def parsed_upload_size(value)
        case value
        when Integer
          value
        when Numeric
          value.to_i if value.finite? && value == value.to_i
        when String
          Integer(value, 10) if value.match?(/\A[0-9]+\z/)
        end
      end

      def upload_uuid_for(key)
        match = key.match(%r{\Apending/#{Regexp.escape(current_user.id.to_s)}/([0-9a-f-]{36})\z}i)
        match && match[1]
      end

      def user_file_quota_exceeded?(additional_bytes = 0)
        files = current_user.user_files.with_attached_file.to_a
        return true if files.length >= MAX_USER_FILE_COUNT

        files.sum(&:byte_size) + additional_bytes > MAX_USER_FILE_BYTES
      end

      def direct_upload_available?
        ENV["AWS_BUCKET"].present? && ENV["AWS_REGION"].present? && ENV["LIFEHUB_DB_WINDOW_TABLE"].present?
      end

      def upload_limiter
        MonthlyDbWindowLimiter.new(
          table_name: ENV.fetch("LIFEHUB_DB_WINDOW_TABLE"),
          limit: ENV.fetch("LIFEHUB_DB_WINDOW_LIMIT", "1800"),
        )
      end

      def s3_bucket
        ENV.fetch("AWS_BUCKET")
      end

      def s3_client
        @s3_client ||= Aws::S3::Client.new(region: ENV.fetch("AWS_REGION"))
      end

      def s3_resource
        @s3_resource ||= Aws::S3::Resource.new(client: s3_client)
      end
    end
  end
end
