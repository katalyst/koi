# frozen_string_literal: true

require "rails_helper"

# Requiring the commands starts them with ARGV, as bin/koi does, so they are required with "help" as ARGV.
original_argv   = ARGV.dup
original_stdout = $stdout
begin
  ARGV.replace(%w[help])
  $stdout = StringIO.new
  require "koi/commands"
ensure
  $stdout = original_stdout
  ARGV.replace(original_argv)
end

RSpec.describe Koi::Commands do
  include ActiveSupport::Testing::TimeHelpers

  def koi(*args)
    out     = StringIO.new
    err     = StringIO.new
    status  = 0
    stdout  = $stdout
    stderr  = $stderr
    $stdout = out
    $stderr = err
    begin
      described_class.start(args)
    rescue SystemExit => e
      status = e.status
    ensure
      $stdout = stdout
      $stderr = stderr
    end
    Data.define(:out, :err, :status).new(out.string, err.string, status)
  end

  def admin(name: "Ada Lovelace", email: "ada@example.com", **)
    create(:admin, name:, email:, **)
  end

  def invitation_from(output)
    token = output[%r{Invitation link: \S*/admin/session/invitations/(\S+)$}, 1]
    Admin::Invitation.find_by_token_for(:sign_in, token)
  end

  def with_default_url_host(host = "www.example.com")
    original                                     = Rails.application.routes.default_url_options
    Rails.application.routes.default_url_options = { host: }
    yield
  ensure
    Rails.application.routes.default_url_options = original
  end

  describe "help" do
    it "lists the admin commands", :aggregate_failures do
      result = koi("admin", "help")

      expect(result.out).to include("admin create", "admin invite EMAIL", "admin list")
      expect(result.status).to eq(0)
    end

    it "lists admin among the commands" do
      expect(koi("help").out).to include("admin COMMAND")
    end
  end

  describe "admin create" do
    it "creates the admin and prints their first invitation link", :aggregate_failures do
      freeze_time

      result = koi("admin", "create", "-n", "Grace Hopper", "-e", "grace@example.com")

      created = Admin::User.find_by!(email: "grace@example.com")
      expect(created.name).to eq("Grace Hopper")
      expect(result.out).to include("Created admin user Grace Hopper <grace@example.com>")
      expect(result.out).to include("Works once, until #{2.hours.from_now.to_fs(:short)}")
      expect(invitation_from(result.out)).to have_attributes(admin_user: created, created_by: nil)
      expect(result.status).to eq(0)
    end

    it "defaults to the developer outside production", :aggregate_failures do
      allow(Etc).to receive(:getpwuid).and_return(Etc::Passwd.new("ada", nil, nil, nil, "Ada Lovelace"))

      result = koi("admin", "create")

      expect(result.out).to include("Created admin user Ada Lovelace <ada@katalyst.com.au>")
      expect(Admin::User.find_by(email: "ada@katalyst.com.au")).to be_present
    end

    it "requires a name", :aggregate_failures do
      result = koi("admin", "create", "-e", "grace@example.com")

      expect(result.err).to include("Name is required")
      expect(result.status).to eq(1)
      expect(Admin::User.count).to eq(0)
    end

    it "requires an email", :aggregate_failures do
      result = koi("admin", "create", "-n", "Grace Hopper")

      expect(result.err).to include("Email is required")
      expect(result.status).to eq(1)
    end

    it "refuses an email an admin already has", :aggregate_failures do
      admin(email: "grace@example.com")

      result = koi("admin", "create", "-n", "Grace Hopper", "-e", "grace@example.com")

      expect(result.err).to include("Admin grace@example.com already exists")
      expect(result.status).to eq(1)
      expect(Admin::Invitation.count).to eq(0)
    end

    it "refuses an invalid admin", :aggregate_failures do
      result = koi("admin", "create", "-n", "Grace Hopper", "-e", "not-an-email")

      reason = Admin::User.new(email: "not-an-email").tap(&:validate).errors.full_messages_for(:email).first
      expect(result.err).to include(reason)
      expect(result.status).to eq(1)
      expect(Admin::User.count).to eq(0)
    end
  end

  describe "admin invite" do
    it "records an invitation with no sender and prints its link", :aggregate_failures do
      freeze_time
      invited = admin

      result = koi("admin", "invite", "ada@example.com")

      expect(invitation_from(result.out)).to have_attributes(admin_user: invited, created_by: nil)
      expect(result.out).to include("Works once, until #{2.hours.from_now.to_fs(:short)}")
      expect(result.status).to eq(0)
    end

    it "prints a path when the app has no default URL host" do
      admin

      expect(koi("admin", "invite", "ada@example.com").out).to include("Invitation link: /admin/session/invitations/")
    end

    it "prints a full URL when the app has a default URL host" do
      admin

      result = with_default_url_host { koi("admin", "invite", "ada@example.com") }

      expect(result.out).to include("Invitation link: http://www.example.com/admin/session/invitations/")
    end

    it "refuses an email no admin has", :aggregate_failures do
      result = koi("admin", "invite", "nobody@example.com")

      expect(result.err).to include("No admin with email nobody@example.com")
      expect(result.status).to eq(1)
    end

    it "refuses an archived admin", :aggregate_failures do
      admin(archived_at: 1.day.ago)

      result = koi("admin", "invite", "ada@example.com")

      expect(result.err).to include("ada@example.com can't sign in")
      expect(result.status).to eq(1)
      expect(Admin::Invitation.count).to eq(0)
    end

    it "requires an email" do
      expect(koi("admin", "invite").status).to eq(1)
    end
  end

  describe "admin list" do
    it "prints each active admin's passkeys and last sign-in", :aggregate_failures do
      signed_in_at = Time.zone.local(2026, 12, 1, 9, 30)
      admin(name: "Ada Lovelace", email: "ada@example.com", last_sign_in_at: signed_in_at)
      admin(name: "Grace Hopper", email: "grace@example.com")

      lines = koi("admin", "list").out.lines(chomp: true)

      expect(lines).to eq(
        [
          "Ada Lovelace <ada@example.com>, 0 passkeys, last signed in #{signed_in_at.to_fs(:short)}",
          "Grace Hopper <grace@example.com>, 0 passkeys, last signed in never",
        ],
      )
    end

    it "counts passkeys" do
      admin.credentials.create!(external_id: "id", public_key: "key", nickname: "Laptop", sign_count: 0)

      expect(koi("admin", "list").out).to include("1 passkey,")
    end

    it "leaves out archived admins" do
      admin(name: "Ada Lovelace", email: "ada@example.com", archived_at: 1.day.ago)

      expect(koi("admin", "list").out).not_to include("Ada Lovelace")
    end
  end
end
