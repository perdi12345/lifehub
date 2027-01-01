require "rails_helper"

RSpec.describe "Api::V1::Files", type: :request do
  let(:user) { create(:user) }
  let(:headers) { sign_in_headers(user) }
  let(:s3_resource) do
    client = Aws::S3::Client.new(
      region: "ap-southeast-2",
      credentials: Aws::Credentials.new("test-access-key", "test-secret-key"),
    )
    Aws::S3::Resource.new(client: client)
  end

  before do
    allow_any_instance_of(Api::V1::FilesController).to receive(:direct_upload_available?).and_return(true)
    allow_any_instance_of(Api::V1::FilesController).to receive(:s3_bucket).and_return("lifehub-test-bucket")
    allow_any_instance_of(Api::V1::FilesController).to receive(:s3_resource).and_return(s3_resource)
    allow_any_instance_of(Api::V1::FilesController).to receive(:upload_limiter)
      .and_return(double(allow_upload?: true))
  end

  describe "POST /api/v1/files/direct_upload" do
    [
      ["JSON integer", 3.megabytes],
      ["JSON integer-valued float", 3.megabytes.to_f],
      ["digit string", "#{3.megabytes}"],
    ].each do |description, byte_size|
      it "accepts #{description} byte_size values" do
        post "/api/v1/files/direct_upload",
          params: { filename: "report.pdf", byte_size: byte_size }.to_json,
          headers: headers

        expect(response).to have_http_status(:created)
        expect(JSON.parse(response.body)).to include("upload_url", "upload_fields", "key")
      end
    end

    it "creates a five-minute signed POST policy for a one-GB file without contacting AWS" do
      requested_at = Time.current

      post "/api/v1/files/direct_upload",
        params: { filename: "report.pdf", byte_size: 1.gigabyte }.to_json,
        headers: headers

      upload = JSON.parse(response.body)
      policy = JSON.parse(Base64.decode64(upload.fetch("upload_fields").fetch("policy")))

      expect(response).to have_http_status(:created)
      expect(Time.iso8601(policy.fetch("expiration"))).to be_within(2.seconds).of(requested_at + 5.minutes)
      expect(policy.fetch("conditions")).to include(["content-length-range", 1.gigabyte, 1.gigabyte])
    end

    it "accepts SVG files as image/svg+xml" do
      post "/api/v1/files/direct_upload",
        params: { filename: "diagram.svg", byte_size: 12_000 }.to_json,
        headers: headers

      expect(response).to have_http_status(:created)
      expect(JSON.parse(response.body)["content_type"]).to eq("image/svg+xml")
    end

    it "rejects fractional byte_size values before creating an S3 upload" do
      post "/api/v1/files/direct_upload",
        params: { filename: "report.pdf", byte_size: 3.5 }.to_json,
        headers: headers

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to eq("ファイルサイズが不正です")
    end

    it "rejects a file that would put the user's saved total above 1 GB" do
      user.user_files.create!(
        storage_key: "files/#{user.id}/existing.pdf",
        storage_filename: "existing.pdf",
        storage_content_type: "application/pdf",
        storage_byte_size: 1.gigabyte - 1.megabyte,
        upload_completed_at: Time.current,
      )

      post "/api/v1/files/direct_upload",
        params: { filename: "new.pdf", byte_size: 2.megabytes }.to_json,
        headers: headers

      expect(response).to have_http_status(:content_too_large)
      expect(JSON.parse(response.body)["error"]).to eq("保存容量またはファイル数の上限に達しました")
    end

    it "allows the user's saved total to reach 1 GB exactly" do
      user.user_files.create!(
        storage_key: "files/#{user.id}/existing.pdf",
        storage_filename: "existing.pdf",
        storage_content_type: "application/pdf",
        storage_byte_size: 1.gigabyte - 1.megabyte,
        upload_completed_at: Time.current,
      )

      post "/api/v1/files/direct_upload",
        params: { filename: "new.pdf", byte_size: 1.megabyte }.to_json,
        headers: headers

      expect(response).to have_http_status(:created)
    end

    it "counts Active Storage attachments toward the user's saved total" do
      user_file = user.user_files.build
      user_file.file.attach(io: StringIO.new("existing file"), filename: "existing.txt", content_type: "text/plain")
      user_file.save!
      user_file.file.blob.update_column(:byte_size, 1.gigabyte - 1.megabyte)

      post "/api/v1/files/direct_upload",
        params: { filename: "new.pdf", byte_size: 2.megabytes }.to_json,
        headers: headers

      expect(response).to have_http_status(:content_too_large)
      expect(JSON.parse(response.body)["error"]).to eq("保存容量またはファイル数の上限に達しました")
    end

    it "rejects a file above the per-file 1 GB limit" do
      post "/api/v1/files/direct_upload",
        params: { filename: "large.pdf", byte_size: 1.gigabyte + 1 }.to_json,
        headers: headers

      expect(response).to have_http_status(:content_too_large)
      expect(JSON.parse(response.body)["error"]).to eq("ファイルは1GB以下にしてください")
    end

    it "rejects an S3 object above the per-file 1 GB limit at completion" do
      upload_key = "pending/#{user.id}/#{SecureRandom.uuid}"
      s3_client = double("S3 client")
      allow_any_instance_of(Api::V1::FilesController).to receive(:s3_client).and_return(s3_client)
      allow(s3_client).to receive(:head_object).with(bucket: "lifehub-test-bucket", key: upload_key)
        .and_return(double(content_length: 1.gigabyte + 1, content_type: "application/pdf"))
      allow(s3_client).to receive(:delete_object).with(bucket: "lifehub-test-bucket", key: upload_key)

      post "/api/v1/files/complete",
        params: { key: upload_key, original_name: "large.pdf" }.to_json,
        headers: headers

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)["error"]).to eq("アップロード内容を確認できませんでした")
      expect(s3_client).to have_received(:delete_object).with(bucket: "lifehub-test-bucket", key: upload_key)
    end
  end
end
