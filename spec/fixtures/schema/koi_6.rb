ActiveRecord::Schema[8.1].define do
  create_table "admin_credentials", force: :cascade do |t|
    t.string "external_id"
    t.integer "admin_id", null: false
    t.string "public_key"
    t.string "nickname"
    t.bigint "sign_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_id"], name: "index_admin_credentials_on_admin_id"
    t.index ["external_id"], name: "index_admin_credentials_on_external_id", unique: true
  end

  create_table "admin_device_authorizations", force: :cascade do |t|
    t.string "device_code_digest"
    t.string "user_code"
    t.string "status", default: "pending", null: false
    t.datetime "request_expires_at"
    t.datetime "approved_at"
    t.datetime "consumed_at"
    t.datetime "token_expires_at"
    t.integer "admin_user_id"
    t.string "requested_ip"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "admin_role_id"
    t.text "principal"
    t.index ["admin_role_id"], name: "index_admin_device_authorizations_on_admin_role_id"
    t.index ["admin_user_id"], name: "index_admin_device_authorizations_on_admin_user_id"
    t.index ["device_code_digest"], name: "index_admin_device_authorizations_on_device_code_digest", unique: true, where: "device_code_digest IS NOT NULL"
    t.index ["user_code"], name: "index_admin_device_authorizations_on_user_code", unique: true, where: "user_code IS NOT NULL"
    t.check_constraint "admin_user_id IS NULL OR admin_role_id IS NULL", name: "admin_device_authorizations_single_actor"
  end

  create_table "admin_invitations", force: :cascade do |t|
    t.integer "admin_user_id", null: false
    t.integer "created_by_id"
    t.datetime "expires_at", null: false
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_admin_invitations_on_admin_user_id"
    t.index ["created_by_id"], name: "index_admin_invitations_on_created_by_id"
  end

  create_table "admin_roles", force: :cascade do |t|
    t.string "slug", null: false
    t.datetime "tokens_revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_admin_roles_on_slug", unique: true
  end

  create_table "admin_sessions", force: :cascade do |t|
    t.integer "admin_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_id"], name: "index_admin_sessions_on_admin_id"
  end

  create_table "admins", force: :cascade do |t|
    t.string "email", null: false
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "webauthn_id"
    t.string "name"
    t.datetime "archived_at"
    t.datetime "last_sign_out_at"
    t.integer "device_authorizations_count", default: 0, null: false
    t.integer "sessions_count", default: 0, null: false
    t.index ["email"], name: "index_admins_on_email", unique: true
  end

  create_table "url_rewrites", force: :cascade do |t|
    t.text "from"
    t.text "to"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status_code", default: 303, null: false
  end

  create_table "well_knowns", force: :cascade do |t|
    t.string "name"
    t.string "purpose"
    t.string "content_type"
    t.string "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_well_knowns_on_name", unique: true
  end

  add_foreign_key "admin_credentials", "admins"
  add_foreign_key "admin_device_authorizations", "admin_roles"
  add_foreign_key "admin_device_authorizations", "admins", column: "admin_user_id"
  add_foreign_key "admin_invitations", "admins", column: "admin_user_id"
  add_foreign_key "admin_invitations", "admins", column: "created_by_id"
  add_foreign_key "admin_sessions", "admins"
end
