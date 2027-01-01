require "rails_helper"
require "stringio"

RSpec.describe "Api::V1::Admin", type: :request do
  let!(:super_admin) { create(:user, email: "admin@lifehubs.jp") }
  let!(:admin) { create(:user, role: "admin") }
  let!(:member) { create(:user, name: "一般利用者", email: "member@example.com") }

  def admin_headers(user = admin)
    sign_in_headers(user)
  end

  describe "GET /api/v1/admin/overview" do
    it "returns aggregate counts only to admins" do
      asset = create(:asset_item, user: member)
      create(:asset_snapshot, asset_item: asset)
      create(:transaction, user: member)
      create(:memo, user: member, content: "private memo body")

      get "/api/v1/admin/overview", headers: admin_headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body).to include(
        "user_count" => 3,
        "asset_item_count" => 1,
        "asset_snapshot_count" => 1,
        "transaction_count" => 1,
        "memo_count" => 1,
        "file_count" => 0,
        "file_storage_bytes" => 0,
      )
      expect(response.body).not_to include("private memo body")
    end

    it "rejects members" do
      get "/api/v1/admin/overview", headers: admin_headers(member)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "GET /api/v1/admin/users" do
    it "searches by name and email and paginates newest first" do
      get "/api/v1/admin/users?q=member%40example.com", headers: admin_headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.fetch("users").map { |user| user.fetch("id") }).to eq([member.id])
      expect(body.dig("users", 0, "role")).to eq("member")
      expect(body.dig("meta", "per_page")).to eq(20)
    end

    it "returns each account's online state and last connection time" do
      online_user = create(:user, email: "online@example.com")
      offline_user = create(:user, email: "offline@example.com")
      online_user.update_column(:last_seen_at, 4.minutes.ago)
      offline_user.update_column(:last_seen_at, 6.minutes.ago)

      get "/api/v1/admin/users", headers: admin_headers

      expect(response).to have_http_status(:ok)
      users = JSON.parse(response.body).fetch("users").index_by { |user| user.fetch("email") }
      expect(users.dig(online_user.email, "online")).to be(true)
      expect(users.dig(online_user.email, "last_seen_at")).to be_present
      expect(users.dig(offline_user.email, "online")).to be(false)
      expect(users.dig(offline_user.email, "last_seen_at")).to be_present
    end
  end

  describe "GET /api/v1/admin/users/:id" do
    it "returns per-user counts and file storage without private contents" do
      create(:asset_item, user: member)
      create(:transaction, user: member)
      create(:memo, user: member, content: "private memo body")

      get "/api/v1/admin/users/#{member.id}", headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to include(
        "asset_item_count" => 1,
        "asset_snapshot_count" => 0,
        "transaction_count" => 1,
        "memo_count" => 1,
        "file_count" => 0,
        "file_storage_bytes" => 0,
      )
      expect(response.body).not_to include("private memo body")
    end
  end

  describe "account lifecycle" do
    it "suspends a member and rejects their existing JWT" do
      member_headers = admin_headers(member)
      original_jti = member.reload.jti

      post "/api/v1/admin/users/#{member.id}/suspend", headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(member.reload).to be_suspended
      expect(member.jti).not_to eq(original_jti)

      get "/api/v1/me", headers: member_headers
      expect(response).to have_http_status(:unauthorized)
    end

    it "reactivates a member" do
      member.update!(suspended_at: Time.current)

      post "/api/v1/admin/users/#{member.id}/reactivate", headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(member.reload).not_to be_suspended
    end

    it "does not let admins suspend another admin" do
      post "/api/v1/admin/users/#{super_admin.id}/suspend", headers: admin_headers

      expect(response).to have_http_status(:forbidden)
      expect(super_admin.reload).not_to be_suspended
    end

    it "does not let an admin suspend or delete themselves" do
      post "/api/v1/admin/users/#{admin.id}/suspend", headers: admin_headers
      expect(response).to have_http_status(:forbidden)

      delete "/api/v1/admin/users/#{admin.id}", headers: admin_headers
      expect(response).to have_http_status(:forbidden)
      expect(User.exists?(admin.id)).to be(true)
    end

    it "deletes a member and their attached files" do
      user_file = member.user_files.build
      user_file.file.attach(
        io: StringIO.new("member file"),
        filename: "member.txt",
        content_type: "text/plain",
      )
      user_file.save!

      expect do
        delete "/api/v1/admin/users/#{member.id}", headers: admin_headers(super_admin)
      end.to change(User, :count).by(-1)
        .and change(UserFile, :count).by(-1)

      expect(response).to have_http_status(:ok)
    end

    it "protects the super admin from suspension, role changes, and deletion" do
      post "/api/v1/admin/users/#{super_admin.id}/suspend", headers: admin_headers(super_admin)
      expect(response).to have_http_status(:forbidden)

      patch "/api/v1/admin/users/#{super_admin.id}/role",
        params: { user: { role: "member" } }.to_json,
        headers: admin_headers(super_admin)
      expect(response).to have_http_status(:forbidden)

      delete "/api/v1/admin/users/#{super_admin.id}", headers: admin_headers(super_admin)
      expect(response).to have_http_status(:forbidden)
      expect(User.exists?(super_admin.id)).to be(true)
    end
  end

  describe "PATCH /api/v1/admin/users/:id/role" do
    it "allows only the super admin to change member and admin roles" do
      patch "/api/v1/admin/users/#{member.id}/role",
        params: { user: { role: "admin" } }.to_json,
        headers: admin_headers(super_admin)

      expect(response).to have_http_status(:ok)
      expect(member.reload.role).to eq("admin")

      patch "/api/v1/admin/users/#{admin.id}/role",
        params: { user: { role: "member" } }.to_json,
        headers: admin_headers

      expect(response).to have_http_status(:forbidden)
      expect(admin.reload.role).to eq("admin")
    end

    it "never assigns super admin through role management" do
      patch "/api/v1/admin/users/#{member.id}/role",
        params: { user: { role: "super_admin" } }.to_json,
        headers: admin_headers(super_admin)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(member.reload.role).to eq("member")
    end
  end

  describe "GET /api/v1/admin/user_operation_logs and access_counts" do
    it "shows mutation logs separately from GET-inclusive access counters" do
      headers = admin_headers
      post "/api/v1/memos",
        params: { memo: { title: "管理者のメモ操作", content: "本文" } }.to_json,
        headers: headers
      operation_count = UserOperationLog.count

      post "/api/v1/admin/users/#{member.id}/suspend", headers: headers
      get "/api/v1/admin/overview", headers: headers
      get "/api/v1/admin/user_operation_logs", headers: headers
      get "/api/v1/admin/access_counts?days=30", headers: headers

      expect(response).to have_http_status(:ok)
      counts = JSON.parse(response.body)
      expect(counts.fetch("total_count")).to be >= 3
      expect(counts.fetch("by_endpoint")).to include(
        include("http_method" => "GET", "endpoint" => "api/v1/admin/overview#show"),
      )
      expect(UserOperationLog.count).to eq(operation_count)
      expect(UserOperationLog.order(:id).last.endpoint).to eq("api/v1/memos#create")
    end

    it "records the acting user for mutation requests without request payloads" do
      post "/api/v1/memos",
        params: { memo: { title: "ユーザー操作", content: "本文" } }.to_json,
        headers: admin_headers

      log = UserOperationLog.order(:id).last
      expect(log.user).to eq(admin)
      expect(log.user_email).to eq(admin.email)
      expect(log.endpoint).to eq("api/v1/memos#create")
      expect(log.http_method).to eq("POST")
      expect(log.status).to eq(201)
    end

    it "does not write admin account management actions to the user operation log" do
      headers = admin_headers
      operation_count = UserOperationLog.count

      post "/api/v1/admin/users/#{member.id}/suspend", headers: headers

      expect(response).to have_http_status(:ok)
      expect(UserOperationLog.count).to eq(operation_count)
      expect(AccessCountLog.where(http_method: "POST", endpoint: "api/v1/admin/users#suspend").sum(:request_count)).to be >= 1
    end
  end

  describe "GET /api/v1/admin/visitors" do
    it "counts each account once per day and groups its API requests" do
      member_headers = admin_headers(member)
      visitor_admin_headers = admin_headers
      UserAccessCountLog.delete_all
      2.times { get "/api/v1/me", headers: member_headers }
      get "/api/v1/memos", headers: member_headers

      get "/api/v1/admin/visitors?date=#{Date.current.iso8601}", headers: visitor_admin_headers

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.fetch("by_day").length).to eq((Date.current - 3.years + 1.day..Date.current).count)
      expect(body.dig("selected_day", "visitor_count")).to eq(1)
      account = body.dig("selected_day", "accounts").sole
      expect(account).to include(
        "user_id" => member.id,
        "user_email" => member.email,
        "user_name" => member.name,
        "request_count" => 3,
      )
      expect(account.fetch("requests")).to include(
        include("http_method" => "GET", "endpoint" => "api/v1/users#me", "status" => 200, "count" => 2),
        include("http_method" => "GET", "endpoint" => "api/v1/memos#index", "status" => 200, "count" => 1),
      )
    end

    it "rejects members and dates outside the three-year window" do
      get "/api/v1/admin/visitors", headers: admin_headers(member)
      expect(response).to have_http_status(:forbidden)

      get "/api/v1/admin/visitors?date=#{(Date.current - 3.years).iso8601}", headers: admin_headers
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
