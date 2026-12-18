# frozen_string_literal: true

# Builds the Koi 6 schema on any database, creating only what is missing.
# Rolling back removes Koi: it drops every Koi table and its data.
class CreateKoi6Schema < ActiveRecord::Migration[8.1]
  def up
    create_admins
    create_admin_roles
    create_admin_credentials
    create_admin_sessions
    create_admin_device_authorizations
    create_admin_invitations
    create_url_rewrites
    create_well_knowns
  end

  def down
    drop_table :admin_invitations, if_exists: true
    drop_table :admin_device_authorizations, if_exists: true
    drop_table :admin_sessions, if_exists: true
    drop_table :admin_credentials, if_exists: true
    drop_table :admin_roles, if_exists: true
    drop_table :admins, if_exists: true
    drop_table :url_rewrites, if_exists: true
    drop_table :well_knowns, if_exists: true
  end

  private

  def create_admins
    create_table :admins, if_not_exists: true do |t|
      t.string :email, null: false
      t.integer :sign_in_count, null: false, default: 0
      t.datetime :last_sign_in_at
      t.string :last_sign_in_ip
      t.timestamps
      t.string :webauthn_id
      t.string :name
      t.datetime :archived_at
      t.datetime :last_sign_out_at
      t.integer :device_authorizations_count, null: false, default: 0
      t.integer :sessions_count, null: false, default: 0
    end

    # Guarded by hand: SQLite ignores remove_column's if_exists and rebuilds the table anyway.
    if column_exists?(:admins, :password_digest)
      remove_column :admins, :password_digest, :string, null: false, default: ""
    end
    remove_column :admins, :otp_secret, :string if column_exists?(:admins, :otp_secret)

    add_index :admins, :email, unique: true, if_not_exists: true
  end

  def create_admin_roles
    create_table :admin_roles, if_not_exists: true do |t|
      t.string :slug, null: false
      t.datetime :tokens_revoked_at
      t.timestamps
    end

    add_index :admin_roles, :slug, unique: true, if_not_exists: true
  end

  def create_admin_credentials
    create_table :admin_credentials, if_not_exists: true do |t|
      t.string :external_id
      t.references :admin, null: false, index: false, foreign_key: true
      t.string :public_key
      t.string :nickname
      t.bigint :sign_count, null: false, default: 0
      t.timestamps
    end

    add_index :admin_credentials, :admin_id, if_not_exists: true
    add_index :admin_credentials, :external_id, unique: true, if_not_exists: true
  end

  def create_admin_sessions
    create_table :admin_sessions, if_not_exists: true do |t|
      t.references :admin, null: false, index: false, foreign_key: true
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    add_index :admin_sessions, :admin_id, if_not_exists: true
  end

  def create_admin_device_authorizations
    create_table :admin_device_authorizations, if_not_exists: true do |t|
      t.string :device_code_digest
      t.string :user_code
      t.string :status, null: false, default: "pending"
      t.datetime :request_expires_at
      t.datetime :approved_at
      t.datetime :consumed_at
      t.datetime :token_expires_at
      t.references :admin_user, index: false, foreign_key: { to_table: :admins }
      t.string :requested_ip
      t.string :user_agent
      t.timestamps
      t.references :admin_role, index: false, foreign_key: true
      t.text :principal

      t.check_constraint "admin_user_id IS NULL OR admin_role_id IS NULL",
                         name: "admin_device_authorizations_single_actor"
    end

    add_index :admin_device_authorizations, :admin_role_id, if_not_exists: true
    add_index :admin_device_authorizations, :admin_user_id, if_not_exists: true
    add_index :admin_device_authorizations, :device_code_digest,
              unique: true, where: "device_code_digest IS NOT NULL", if_not_exists: true
    add_index :admin_device_authorizations, :user_code,
              unique: true, where: "user_code IS NOT NULL", if_not_exists: true
  end

  def create_admin_invitations
    create_table :admin_invitations, if_not_exists: true do |t|
      t.references :admin_user, null: false, index: false, foreign_key: { to_table: :admins }
      t.references :created_by, index: false, foreign_key: { to_table: :admins }
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.timestamps
    end

    add_index :admin_invitations, :admin_user_id, if_not_exists: true
    add_index :admin_invitations, :created_by_id, if_not_exists: true
  end

  def create_url_rewrites
    create_table :url_rewrites, if_not_exists: true do |t|
      t.text :from
      t.text :to
      t.boolean :active, null: false, default: true
      t.timestamps
      t.integer :status_code, null: false, default: 303
    end
  end

  def create_well_knowns
    create_table :well_knowns, if_not_exists: true do |t|
      t.string :name
      t.string :purpose
      t.string :content_type
      t.string :content
      t.timestamps
    end

    add_index :well_knowns, :name, unique: true, if_not_exists: true
  end
end
