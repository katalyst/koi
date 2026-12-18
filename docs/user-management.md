# Koi User Management

Use this guide to understand how the Koi engine models admin users, which authentication features ship out of the box, and how to provision, invite, and maintain users in a Koi-backed application. Treat it as the companion to the setup guide—reference it whenever you add new administrators or write code that depends on the current admin.

## Overview: How Koi Handles Admin Users

- **Model**: `Admin::User` (`app/models/admin/user.rb`) stores names, emails, and sign-in timestamps on the `admins` table. It mixes in `Koi::Model::Archivable` so records can be archived instead of deleted.
- **Session enforcement**: `Koi::Middleware::AdminAuthentication` intercepts all `/admin` requests and redirects unauthenticated visitors to `/admin/session/new`, preserving the original path in `flash[:redirect]` for post-login return.
- **Controller helpers**: Every admin controller includes `Koi::Controller`, which exposes `current_admin_user`, `current_admin`, and `admin_signed_in?` to controllers and views (`app/controllers/concerns/koi/controller.rb`). Use these helpers for scoping queries or rendering personalised UI.
- **Authentication features**: Admins sign in with WebAuthn passkeys. Koi also supports magic login links, for inviting admins and for admins who can't use their passkey, and a development-only auto-login (`Koi.config.authenticate_local_admins`). Sign-in/out events update `sign_in_count` and timestamps via `Koi::Controller::RecordsAuthentication`.
- **No authorisation layer**: Koi does not ship with policies or role-based access. Projects must layer their own Pundit, CanCan, or bespoke authorisation checks on top of the authenticated admin.

## Authentication Options

### Passkeys (WebAuthn)

Admins can register WebAuthn credentials from their profile (`/admin/admin_users/:id`). `Admin::CredentialsController` issues a challenge, stores it in the session, and captures device metadata when the OS completes attestation. Subsequent logins call `webauthn_authenticate!`, which verifies the assertion, updates the credential `sign_count`, and signs the admin in passwordlessly. Registration requires `https://` in production; browsers only permit WebAuthn on HTTPS origins or `http://localhost`.

### Magic Login Links

`Admin::TokensController` uses `generates_token_for(:sign_in, expires_in: 30.minutes)` to mint short-lived login links. Tokens expire after the first successful sign-in (because the generator ties validity to `last_sign_in_at`). Use these links when inviting new admins or when someone loses access to their passkey (see [Recovering Access Without a Passkey](#recovering-access-without-a-passkey)). Koi renders the link in the UI; projects are responsible for delivering it (email, chat, etc.).

### Development Auto-login

With `Koi.config.authenticate_local_admins` (true by default in development), reaching the login form looks up an admin by `ENV["EMAIL"]` or `#{ENV['USER']}@katalyst.com.au`, creates an `Admin::Session` (setting the signed `admin_session_id` cookie), and redirects straight to the dashboard. Disable this behaviour by setting `authenticate_local_admins: false` under `development:` in `config/koi.yml`.

## Working With Admin Users in Code

- In controllers, rely on `current_admin_user` for the signed-in admin. The deprecated alias `current_admin` still exists but should be avoided for new code.
- `admin_signed_in?` tells you whether the helper is present; use it to guard navigation elements or to short-circuit actions that require authentication.
- Because `Koi::Controller` is included globally, view components and cells rendered inside admin controllers have access to the same helpers.
- For service objects or background jobs, accept an `Admin::User` (or its `id`) explicitly—there is no global singleton. Persist IDs if you need to audit actions later.
- Specs can include `Koi::Controller::HasAdminUsers::Test::ViewHelper` to stub `current_admin_user` in view specs.
- Remember that Koi only authenticates admins. Front-end customer accounts (if your app has them) must be implemented separately.

## Provisioning Admin Accounts

### Seeded Default Admin

Running `rails db:seed` in a project generated from `koi-template` invokes `Koi::Engine.load_seed`, which creates a single development admin:

- **Email**: `#{ENV['USER']}@katalyst.com.au`
- **Name**: output of `id -F`

Combined with development auto-login, this means you can usually load `/admin` immediately after seeding.

**Verify**

```sh
bin/rails runner 'puts Admin::User.pluck(:email, :sign_in_count)'
```

Expect to see at least one record with the shell-derived email and `sign_in_count` of 0 or 1.

### CLI Helpers

Projects bootstrapped from `koi-template` ship with helper scripts in `bin/`:

- `bin/admin-adduser [-n "Full Name"] [-e email@example.com]` creates or reuses an admin, printing a login URL. When no `-e` is supplied, the script defaults to `<unix-user>@katalyst.com.au`.
- `bin/admin-login <email>` generates a login link for an existing admin.

Copy these scripts into existing apps or implement equivalent Rake tasks so onboarding is reproducible.

**Verify**

```sh
bin/admin-adduser -n "Test Admin" -e "test-admin@example.com"
# paste the emitted /admin/session/invitations/... URL into a browser and confirm it signs you in
```

### Admin UI Workflows

Navigate to `/admin/admin_users` to manage accounts:

- **Create**: Click *New admin user*, supply name and email, and submit. Koi creates the record with no way to sign in yet; use *Generate login link* to send them an activation URL.
- **Edit**: Admins can update each other’s names/emails.
- **Archive / Restore / Delete**: First archive an admin to revoke access (sets `archived_at`). Archived admins are hidden from default queries; use the *Archived* tab to restore or permanently delete them (hard delete only works from the archived list).
- **Audit**: The show view surfaces `last_sign_in_at`, passkey status, and whether the account is archived.

**Verify**

```sh
bin/rails runner 'admin = Admin::User.order(:created_at).first; puts({ email: admin.email, archived: admin.archived?, passkeys: admin.credentials.count })'
```

Expect `archived` to be `false` for active users and `passkeys` to reflect any registered credentials.

## Managing Passkeys

From an admin’s profile (accessible via the header avatar or `/admin/admin_users/:id`):

- Choose *New passkey* to open the WebAuthn registration dialog. The browser prompts for a device, and Koi stores the resulting credential in `admin_credentials`. You can name each credential to track which device it belongs to and remove stale ones individually.

## Inviting Colleagues and Handling Approvals

There is no separate approval workflow. To onboard someone:

1. Create the admin via the CLI or `/admin/admin_users/new`.
2. On the admin’s show page, click *Generate login link*. This hits `Admin::TokensController#create` and renders a copyable `/admin/session/invitations/<token>` URL.
3. Share the link over a secure channel. The recipient visits the link, reviews their details, and clicks *Sign in* to consume the token.
4. Once signed in, they add a passkey. Koi prompts them to create one if they don't have any yet.

Tokens expire 30 minutes after generation or immediately after use. If a token expires before it is consumed, issue a new one from the same page or by running `bin/admin-login`.

## Recovering Access Without a Passkey

Admins only sign in with a passkey, so an admin who has lost theirs needs a login link. Usually another admin generates one from the admin's show page. When nobody can, for example the site's only admin lost their passkey or every admin is locked out, the client asks Katalyst, and a Katalyst developer generates the link from a Rails console on the production app.

This is a break-glass step: the link signs in as that admin without a passkey. Before generating one:

- **Confirm the request is genuine.** Check it with a contact at the client you already know, through a channel you already trust. Don't rely on the message that asked for the link: anyone can claim to be locked out.
- **Confirm who should have access.** Generate the link for the person who will use it, not for a shared or departed admin's account.

Then, on the production app, run `bin/admin-login person@example.com` if the app has the script from `koi-template`. Otherwise, in a Rails console:

```ruby
admin = Admin::User.find_by!(email: "person@example.com")
token = admin.generate_token_for(:sign_in)
puts "https://example.com#{Rails.application.routes.url_helpers.admin_session_token_path(token)}"
```

Replace `example.com` with the site's admin host. If the person has no admin account yet, create one first with `Admin::User.create!(name: "Full Name", email: "person@example.com")`.

Archived admins can't use login links. Only restore an archived account if the client confirms it should have access again: `Admin::User.archived.find_by!(email: "person@example.com").restore!`.

Send the link to the person directly over a secure channel. It works once and expires after 30 minutes. When they open it and click *Sign in*:

- If they have no passkeys, Koi takes them straight to creating one.
- If they still have passkeys registered, Koi signs them in without asking for a new one. Ask them to add a passkey from their profile, and remove the one they lost.

Koi doesn't record links generated from the console. Note in the support ticket who asked, how you confirmed the request, and when you sent the link.

## Automatic Login and Redirects in Development

With auto-login enabled, Koi tries to sign you in using the seeded email. If the admin record no longer matches, you will be redirected to `/admin/session/new` repeatedly.

### Avoiding the Redirect Loop

- **Add a matching account first**:
  ```sh
  bin/admin-adduser -n "Your Name" -e "#{ENV['USER']}@katalyst.com.au"
  ```
- **Or disable auto-login temporarily** by setting `Koi.configure { |config| config.authenticate_local_admins = false }` in `config/initializers/koi.rb` and restarting Rails. Re-enable it once emails are aligned.

### Recovering if You’re Already Stuck

1. Run `bin/admin-adduser -n "Your Name" -e "#{ENV['USER']}@katalyst.com.au"` to recreate the expected account.
2. Refresh `/admin`; auto-login should succeed again.
3. Archive or rename the extra account only after adjusting auto-login behaviour.

## Additional Gotchas

- **HTTPS for passkeys**: Browsers require HTTPS (or `localhost`) for WebAuthn. Use a reverse proxy such as `ngrok` when demonstrating passkeys over the public internet.
- **Token longevity**: Login links expire after 30 minutes or once used. Automations that email links should warn recipients about the short window.
- **Archiving keeps passkeys**: Archiving does not purge passkeys. Restoring an admin reactivates those credentials; delete them explicitly if you need them revoked.

## Verification Checklist

Run these checkpoints before handing control to someone else:

- `bin/rails runner 'puts Admin::User.count'` shows at least one active admin.
- Visiting `/admin` in development signs you in automatically **or** shows *Sign in with a passkey* when auto-login is disabled.
- `/admin/admin_users` lists your account, and the show page offers *Generate login link*.
- Clicking *New passkey* prompts the browser for a device (on HTTPS or localhost).
- `bin/admin-adduser -e alternate@example.com` prints a usable magic-link URL.
