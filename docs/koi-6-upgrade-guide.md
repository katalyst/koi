# Koi 6 Upgrade Guide

## Purpose

Changes in Koi 6 that were not announced as deprecations in Koi 5.14, or that deprecation warnings may not catch.

## Preflight checklist

- Upgrade to the latest Koi 5.14.x before upgrading to Koi 6, and resolve its deprecation warnings.
- Install Koi's migrations with `bin/rails koi:install:migrations` and run them with `bin/rails db:migrate`.
- Create a baseline checkpoint commit.

## Changed behaviour

### Migrations

Koi 6 replaces Koi 5's migrations with a single migration, `CreateKoi6Schema`. Install it after upgrading the gem:

```sh
bin/rails koi:install:migrations
bin/rails db:migrate
```

The migration upgrades a database at the Koi 5.14 schema to the Koi 6 schema, and builds the Koi 6 schema on a new
install. Apps that squashed some Koi migrations away upgrade the same way, and the install task no longer copies removed
migrations back.

The Koi 5 migrations already copied into `db/migrate` need nothing done to them. They have run and will not run again,
and can be removed if desired.

Do not roll the upgrade back with `db:rollback`. Rolling back `CreateKoi6Schema` removes Koi: it drops every Koi table
and its data, including admins and their passkeys, and does not restore the Koi 5.14 schema. Roll back a bad deploy in
code instead. On PostgreSQL, if any of your app's tables have a foreign key to `admins`, the rollback fails and changes
nothing.

### Admin authentication

Koi now only authenticates `/admin` and paths under `/admin/`. Routes that merely start with `/admin` (eg
`/administrator`, `/admin-reports`) are no longer protected and become publicly accessible.

Koi 5.14 warns about these paths, but only when a request hits them, so inspect the routes rather than relying on the
warning:

```sh
bin/rails routes | grep -E ' /admin[^/(]'
```

Move any matches under `/admin/`.

### Test setup

Koi now ships its RSpec helpers, so apps no longer copy them from koi-template. Require them in `spec/rails_helper.rb`,
after `rspec/rails`:

```ruby
require "koi/rspec"
```

This provides:

- `sign_in_admin(admin = create(:admin))` and `sign_out_admin` in request specs (signed session cookie) and system
  specs (passkey sign-in through the browser).
- `admin_bearer_token_headers(admin = create(:admin))` in request specs.
- The `"requires admin"` shared examples, which expect the group to define `action`.
- The admin view spec setup (Koi's form builder and table components) for specs under `spec/views/admin`.

Delete the copies from koi-template, which `koi/rspec` replaces. Support files load after `rails_helper`'s requires, so
copies left in place override Koi's definitions:

- `spec/support/requests/admin_examples.rb`
- `spec/support/views/admin_helpers.rb`

Update specs that used the koi-template helpers:

- `include_context "with admin session"` still works but is deprecated. Replace it with `before { sign_in_admin }`, or
  `before { sign_in_admin(admin) }` when the spec defines `admin`.
- `session_for` and `create_admin_session` are removed. Pass the admin to `sign_in_admin` instead, and replace
  `def create_admin_session(_) = nil` overrides with `before { sign_out_admin }`.
- The `"with bearer token authentication"` shared context is removed. Use
  `let(:headers) { admin_bearer_token_headers(admin) }` with `before { sign_out_admin }`, because requests fall back to
  the session cookie when one is present.

Find specs that need changes with:

```sh
grep -rnE 'session_for|create_admin_session|with bearer token authentication|with admin session' spec
```

Passkey sign-in in system specs needs a hostname, because WebAuthn rejects IP addresses such as Capybara's default
`127.0.0.1`. Set the app host in your Capybara configuration, and visit paths rather than `_url` helpers, which point at
`www.example.com`:

```ruby
Capybara.app_host = "http://localhost"
```

### Passkey registration

Koi now requires new passkeys to be discoverable (`resident_key: "required"`), because "Sign in with a passkey" does not
ask for an email address. Platform authenticators and password managers already create discoverable passkeys. Security
keys that can't store a passkey now fail to register, instead of registering a passkey that can't be used to sign in.

## Removed features

### Pagination

`Koi::Pagy::Frontend` is removed. Koi's pagination component now adds the `pagy-nav` controller itself, so apps that
included the module for keyboard page shortcuts can drop it.

## Done criteria

- No references to removed features.
- No routes match `/admin` outside `/admin/`.
- `spec/rails_helper.rb` requires `koi/rspec`, and the koi-template admin spec support files are deleted.
- Full suite passes on Koi 6.
