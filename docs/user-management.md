# Koi User Management

Use this guide to understand how the Koi engine models admin users, which authentication features ship out of the box, and how to provision, invite, and maintain users in a Koi-backed application. Treat it as the companion to the setup guide—reference it whenever you add new administrators or write code that depends on the current admin.

## Overview: How Koi Handles Admin Users

- **Model**: `Admin::User` (`app/models/admin/user.rb`) stores names, emails, and sign-in timestamps on the `admins` table. It mixes in `Koi::Model::Archivable` so records can be archived instead of deleted.
- **Session enforcement**: `Koi::Middleware::AdminAuthentication` intercepts all `/admin` requests and redirects unauthenticated visitors to `/admin/session/new`, preserving the original path in `flash[:redirect]` for post-login return.
- **Session lifetime**: An `Admin::Session` lasts until its admin signs out or it goes unused for 30 days (`Admin::Session::IDLE_TIMEOUT`). Using it records the time in `updated_at`, at most once an hour. `Koi::HousekeepingJob` deletes unused sessions and every session of an archived admin.
- **Controller helpers**: Every admin controller includes `Koi::Controller`, which exposes `current_admin_user`, `current_admin`, and `admin_signed_in?` to controllers and views (`app/controllers/concerns/koi/controller.rb`). Use these helpers for scoping queries or rendering personalised UI.
- **Authentication features**: Admins sign in with WebAuthn passkeys. Koi also supports invitation links, for inviting admins and for admins who can't use their passkey, and a development-only auto-login (`Koi.config.authenticate_local_admins`). Sign-in/out events update `sign_in_count` and timestamps via `Koi::Controller::RecordsAuthentication`.
- **No authorisation layer**: Koi does not ship with policies or role-based access. Projects must layer their own Pundit, CanCan, or bespoke authorisation checks on top of the authenticated admin.

## Authentication Options

### Passkeys (WebAuthn)

Admins register WebAuthn credentials from their profile (`/admin/profile`). `Admin::CredentialsController` issues a challenge, stores it in the session, and captures device metadata when the OS completes attestation. Subsequent logins call `webauthn_authenticate!`, which verifies the assertion, updates the credential `sign_count`, and signs the admin in passwordlessly. Registration requires `https://` in production; browsers only permit WebAuthn on HTTPS origins or `http://localhost`.

### Invitation Links

An invitation link signs in as one admin without a passkey. Each link is an `Admin::Invitation` record (`app/models/admin/invitation.rb`), and the link's URL, `/admin/session/invitations/<token>`, carries a signed token naming it. A link:

- **Lasts 2 hours** from when it was made (`Admin::Invitation::LIFETIME`).
- **Works once.** Signing in with it marks the invitation used.
- **Ends when the admin signs in another way**, for example with a passkey, after the link was made.
- **Doesn't work for archived admins.**
- **Is kept 30 days.** `Koi::HousekeepingJob` deletes older records, so the admin user page and profile list only the last 30 days of links.

Opening a link that no longer works redirects to the sign-in page with an error. Make links from the admin user page's *Create an invitation link* button, which records the admin who made it, or with `bin/koi admin invite` (see [`bin/koi`](#binkoi)). Use them to invite new admins or when someone loses access to their passkey (see [Recovering Access Without a Passkey](#recovering-access-without-a-passkey)). Koi shows the link; projects are responsible for delivering it (email, chat, etc.).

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

### `bin/koi`

`bin/rails koi:install` writes `bin/koi` into the app, alongside Koi's migrations. Commit it. It manages admins from the command line:

- **`bin/koi admin create -n NAME -e EMAIL`** creates an admin and prints their first invitation link. In development, with neither option, it creates an admin for you: `<your login name>@katalyst.com.au`, with your account's full name. It fails if the admin already exists; use `invite` for them instead.
- **`bin/koi admin invite EMAIL`** prints an invitation link for an existing, active admin.
- **`bin/koi admin list`** lists active admins with their number of passkeys and when they last signed in.
- **`bin/koi help`** lists the commands, and `bin/koi admin help COMMAND` describes one.

`create` and `invite` print the link and when it stops working:

```text
Created admin user Casey Client <casey@example.com>
Invitation link: /admin/session/invitations/eyJfcmFpbHMiOnsi...
Works once, until 18 Dec 17:22
```

The link is a full URL when the app sets a default URL host (`Rails.application.routes.default_url_options`), otherwise a path: prefix it with the site's admin host.

On a deployed app, run `bin/koi` on the server through the shell access you already use for a Rails console there (for example `bin/ecs-ssh` in apps from `koi-template`). It runs in that server's Rails environment.

**Verify**

```sh
bin/koi admin create -n "Casey Client" -e "casey@example.com"
# open the printed /admin/session/invitations/... link in a browser and confirm it signs you in
```

### Admin UI Workflows

Navigate to `/admin/admin_users` to manage accounts:

- **Create**: Click *New admin user*, supply name and email, and submit. Koi creates the record with no way to sign in yet; use *Create an invitation link* to send them an invitation link.
- **Edit**: Admins can update each other’s names/emails.
- **Archive / Restore / Delete**: First archive an admin to revoke access (sets `archived_at`). Archived admins are hidden from default queries; use the *Archived* tab to restore or permanently delete them (hard delete only works from the archived list).
- **Audit**: The show view surfaces `last_sign_in_at`, passkey status, and whether the account is archived.

**Verify**

```sh
bin/rails runner 'admin = Admin::User.order(:created_at).first; puts({ email: admin.email, archived: admin.archived?, passkeys: admin.credentials.count })'
```

Expect `archived` to be `false` for active users and `passkeys` to reflect any registered credentials.

## Managing Passkeys

From an admin’s profile (accessible via the header avatar or `/admin/profile`):

- Choose *New passkey* to open the WebAuthn registration dialog. The browser prompts for a device, and Koi stores the resulting credential in `admin_credentials`. You can name each credential to track which device it belongs to and remove stale ones individually.

## Inviting Colleagues and Handling Approvals

There is no separate approval workflow. To onboard someone:

1. Create the admin with `/admin/admin_users/new`, or create them and print a link in one step with `bin/koi admin create`.
2. On the admin’s show page, click *Create an invitation link*. This hits `Admin::AdminUsers::InvitationsController#create`, records an invitation, and renders a copyable `/admin/session/invitations/<token>` URL.
3. Share the link over a secure channel. The recipient visits the link, reviews their details, and clicks *Sign in* to use it.
4. Once signed in, they add a passkey. Koi prompts them to create one if they don't have any yet.

Links work once, for 2 hours. If a link stops working before it is used, make a new one from the same page or with `bin/koi admin invite EMAIL`.

## Recovering Access Without a Passkey

Admins only sign in with a passkey, so an admin who has lost theirs needs an invitation link. Usually another admin creates one from the admin's show page. When nobody can, for example the site's only admin lost their passkey or every admin is locked out, the client asks Katalyst, and a Katalyst developer makes the link with `bin/koi` on the production app.

This is a break-glass step: the link signs in as that admin without a passkey. Before generating one:

- **Confirm the request is genuine.** Check it with a contact at the client you already know, through a channel you already trust. Don't rely on the message that asked for the link: anyone can claim to be locked out.
- **Confirm who should have access.** Generate the link for the person who will use it, not for a shared or departed admin's account.

Then, on the production app (see [`bin/koi`](#binkoi) for running it on a server), print a link:

```sh
bin/koi admin invite casey@example.com
```

If the person has no admin account yet, create one and print their link instead:

```sh
bin/koi admin create -n "Casey Client" -e "casey@example.com"
```

If the output is a path, prefix it with the site's admin host.

Archived admins can't use invitation links. Only restore an archived account if the client confirms it should have access again: `Admin::User.archived.find_by!(email: "casey@example.com").restore!`.

Send the link to the person directly over a secure channel. It works once, until the time `bin/koi` printed. When they open it and click *Sign in*:

- If they have no passkeys, Koi takes them straight to creating one.
- If they still have passkeys registered, Koi signs them in without asking for a new one. Ask them to add a passkey from their profile, and remove the one they lost.

Koi records the invitation but not who made it from the command line. Note in the support ticket who asked, how you confirmed the request, and when you sent the link.

## Automatic Login and Redirects in Development

With auto-login enabled, Koi tries to sign you in using the seeded email. If the admin record no longer matches, you will be redirected to `/admin/session/new` repeatedly.

### Avoiding the Redirect Loop

- **Add a matching account first**:
  ```sh
  bin/koi admin create
  ```
- **Or disable auto-login temporarily** by setting `authenticate_local_admins: false` under `development:` in `config/koi.yml` and restarting Rails. Re-enable it once emails are aligned.

### Recovering if You’re Already Stuck

1. Run `bin/koi admin create` to recreate the expected account.
2. Refresh `/admin`; auto-login should succeed again.
3. Archive or rename the extra account only after adjusting auto-login behaviour.

## Additional Gotchas

- **HTTPS for passkeys**: Browsers require HTTPS (or `localhost`) for WebAuthn. Use a reverse proxy such as `ngrok` when demonstrating passkeys over the public internet.
- **Link lifetime**: Invitation links work once, for 2 hours. Automations that email links should warn recipients about the short window.
- **Archiving keeps passkeys**: Archiving does not purge passkeys. Restoring an admin reactivates those credentials; delete them explicitly if you need them revoked.

## Verification Checklist

Run these checkpoints before handing control to someone else:

- `bin/rails runner 'puts Admin::User.count'` shows at least one active admin.
- Visiting `/admin` in development signs you in automatically **or** shows *Sign in with a passkey* when auto-login is disabled.
- `/admin/admin_users` lists your account, and the show page offers *Create an invitation link*.
- Clicking *New passkey* prompts the browser for a device (on HTTPS or localhost).
- `bin/koi admin create -n "Casey Client" -e "casey@example.com"` prints an invitation link that signs you in.
