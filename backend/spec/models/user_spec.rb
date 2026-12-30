require "rails_helper"

RSpec.describe User, type: :model do
  it { should validate_presence_of(:name) }
  it { should validate_presence_of(:email) }
  it { should have_many(:asset_items).dependent(:destroy) }
  it { should have_many(:transactions).dependent(:destroy) }
  it { should have_many(:memos).dependent(:destroy) }
  it { should have_many(:user_files).dependent(:destroy) }

  it "assigns the fixed admin email the super admin role" do
    user = build(:user, email: " ADMIN@LifeHubs.jp ")

    expect(user).to be_valid
    expect(user.role).to eq("super_admin")
  end

  it "does not assign super admin to the previous fixed email" do
    user = build(:user, email: "admin@lifehubs.com")

    expect(user).to be_valid
    expect(user.role).to eq("member")
  end

  it "rejects authentication for a suspended account" do
    user = build(:user, suspended_at: Time.current)

    expect(user.active_for_authentication?).to be(false)
  end
end
