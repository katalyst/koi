# Koi Setup Guide

Use this guide to get a Koi-backed Rails application running locally with an admin account and a passing test suite. It favours the `koi-template` generator (recommended for new projects) and includes a manual path for existing apps. Follow every "Verify" checkpoint to ensure the environment is ready for development.

## Prerequisites

- macOS or Linux with Homebrew/apt tooling.
- Ruby 3.2+ (managed via `rbenv` or `ruby-install`), Bundler, and Rails 7.1 or newer (`gem install rails`).
- SQLite 3 (ships with macOS; `brew install sqlite` or `sudo apt install sqlite3` on Linux).
- Optional: Foreman (`gem install foreman`) for the `bin/dev` workflow.
- Optional (engine contributors only): Node.js 18+ and Yarn for rebuilding Koi’s bundled admin JavaScript.

**Verify**

```sh
ruby -v       # expect 3.2.x
rails -v      # expect 7.1.x or newer
sqlite3 -version
# Optional for engine contributors
# node -v && yarn -v
```

## Standard Path: Bootstrap with koi-template (Recommended)

### 1. Generate a new Rails app that targets SQLite

Run `rails new` with the template and the SQLite adapter (swap `<app-name>` and the template path if you cloned `koi-template` elsewhere).

```sh
rails new <app-name> -d sqlite3 \
  --skip-action-cable --skip-action-mailbox --skip-action-mailer \
  --skip-ci --skip-dev-gems --skip-docker --skip-git \
  --skip-jbuilder --skip-kamal --skip-keeps --skip-solid \
  --skip-system-test --skip-test --skip-thruster \
  -a propshaft \
  -m <path-to-koi-template>/template.rb
```

If you prefer to run it from GitHub, swap the `-m` argument for `https://raw.githubusercontent.com/katalyst/koi-template/main/template.rb`.

If the generator stops part-way (for example, because Bundler could not reach the network), delete the partially created directory (`rm -rf <app-name>`) before retrying. This avoids the follow-up run prompting to overwrite files mid-generation.

The template installs dependencies, copies initialisers, runs migrations (including Koi), and commits the result.

**Verify**

```sh
cd <app-name>
bin/rails about
```

You should see the application banner without errors.

### 2. Install gems and prepare the database

The generated project ships with a `bin/setup` script that installs Bundler, resolves gems, prepares the SQLite database, clears logs, and restarts the app server.

```sh
bin/setup
```

**Verify**

```sh
bin/rails db:version     # prints the latest schema version
sqlite3 db/development.sqlite3 '.tables'  # lists Koi's tables among others
```

Seeing tables such as `admins`, `admin_credentials`, and `url_rewrites` confirms migrations ran.

### 3. Seed Koi defaults and create an admin user

The template already appends `Koi::Engine.load_seed` to `db/seeds.rb`. Run the seeds; in development this creates the default Katalyst admin (name from `id -F`, email `<user>@katalyst.com.au`). You can use that seed account immediately or create additional admins as needed. See `user-management.md` for detailed guidance on how the seeded account works and how to adjust it safely.

```sh
bin/rails db:seed
```

Create a working admin account with `bin/koi`:

```sh
bin/koi admin create
```

- **Katalyst employees**: in development, with no options, `bin/koi admin create` creates `<your-login-name>@katalyst.com.au` with your account's full name.
- **Explicit creation**: pass a name and email when you are onboarding someone else.

```sh
bin/koi admin create -n "Casey Client" -e "casey@example.com"
```

If the seed already created your account, `bin/koi admin create` fails because the admin exists. Run `bin/koi admin invite <email>` to print an invitation link for the existing account instead. `user-management.md` covers `bin/koi` and additional workflows, including changing the seeded email and avoiding redirect loops during logout.

`bin/koi` prints either a full invitation link or a `/admin/session/invitations/<token>` path; open it in your browser to sign in and add a passkey.

**Verify**

- `bin/koi admin list` shows at least one admin.
- An invitation link (URL or path) appears in the output.

### 4. Start the application and confirm the UI

Use `bin/dev` (Foreman) to launch Rails, CSS, and JS watchers. Fallback: `bin/rails server` if you do not have Foreman installed.

```sh
bin/dev
```

Visit these URLs in your browser:

- `https://localhost/` – shows the scaffolded homepage from the template.
- `https://localhost/admin` – loads the Koi admin shell.

Sign in with the invitation link from the previous step. In development, `Koi.config.authenticate_local_admins` signs you in automatically when an `Admin::User` exists with your shell email. To exercise the full sign-in flow, disable it by setting `authenticate_local_admins: false` under `development:` in `config/koi.yml` and restarting Rails.

**Verify**

- The admin header, navigation dialog, and default dashboard widgets render without exceptions.
- You can visit `/admin/admin_users` and see the account you created.

### 5. Run the test suite

Koi projects generated by the template use RSpec with system specs that assert the admin login flow works.

```sh
bundle exec rspec
```

**Verify**

- Command exits with status `0`.
- The summary reports `0 failures` (a fresh template run typically shows ~10–20 examples).

At this point you have a working development environment, an accessible admin UI, and green tests—ready for feature work.

## Alternative Path: Add Koi to an Existing Rails App

Follow this track when you cannot regenerate the app from the template (e.g. retrofitting Koi into a legacy project).

### 1. Add dependencies and generators

1. Add the gem to your `Gemfile`:
   ```ruby
   gem "katalyst-koi"
   ```
2. Run `bundle install`.
3. Ensure Rails generators align with Koi expectations (no assets/helpers, RSpec enabled) and that Koi loads immediately after the main app. Add the following to `config/application.rb` inside the application class if it is not present:
   ```ruby
   config.generators do |g|
     g.assets false
     g.helper false
     g.stylesheets false
     g.test_framework :rspec
   end

   config.railties_order = [:main_app, Koi::Engine, :all]
   ```

**Verify**

```sh
bundle exec rails about
```

The command should report versions without raising load errors.

### 2. Install Koi assets, routes, and migrations

Run the engine installers and generators from your app root:

```sh
bin/rails koi:install
bin/rails db:migrate
bin/rails g koi:admin_route
```

- `koi:install` copies Koi's migrations, writes `bin/koi` and schedules `Koi::HousekeepingJob` daily in
  `config/recurring.yml`. Without that file it schedules nothing and says so; schedule the job daily yourself.
- Add `draw(:admin)` to `config/routes.rb` if the generator did not append it:
  ```ruby
  Rails.application.routes.draw do
    draw(:admin)
    # ...your existing routes...
  end
  ```
- Review `config/initializers/koi.rb` and keep the default menu buckets unless you have a bespoke navigation setup.

**Verify**

```sh
bin/rails routes | grep '^admin'
```

You should see entries such as `admin_root` and `admin_session`.

### 3. Configure seeds and create an admin

Append the engine seeds so core data (default admin, cache tools, well-known entries) loads in development:

```ruby
# db/seeds.rb
Koi::Engine.load_seed
```

Then run the seeds and create an admin for each person who manages the site, never a shared account. Admins sign in with a passkey, so `bin/koi` prints an invitation link for the new admin to sign in with and add one:

```sh
bin/rails db:seed
bin/koi admin create -n "Casey Client" -e "casey@example.com"
```

**Verify**

```sh
bin/koi admin list
```

Confirm the expected email(s) appear.

### 4. Boot the app and validate the admin shell

Start the server (`bin/dev` or `bin/rails server`), visit `/admin`, and sign in with the invitation link `bin/koi` printed.

**Verify**

- `/admin` redirects unauthenticated users to `/admin/session/new`.
- After logging in, `/admin` renders the dashboard without errors.

### 5. Run your test suite

Execute the project's standard tests (RSpec or Minitest) to ensure Koi integrations did not break existing behaviour.

```sh
bundle exec rspec           # or bin/rails test if you use Minitest
```

Confirm the suite passes; investigate any failures related to fixtures or authentication before continuing.

## Verification Checklist

- `bin/rails about` succeeds.
- `bin/rails db:version` reports the latest migration and SQLite tables include `admins`.
- You can create an admin with `bin/koi admin create`, or print an invitation link for an existing admin with `bin/koi admin invite <email>`.
- Visiting `/admin` in the browser presents the Koi UI and allows navigation between default sections.
- `bundle exec rspec` (or your equivalent test command) finishes with `0 failures`.

## Troubleshooting

- **Invitation link prints as a path:** Prefix it with `https://localhost` in development. Configure `Rails.application.routes.default_url_options = { host: "localhost", protocol: "https" }` for a persistent fix.
- **Auto-login hides the sign-in form:** Set `authenticate_local_admins: false` under `development:` in `config/koi.yml` and restart Rails to test the sign-in flow manually.
- **Missing migrations or tables:** Re-run `bin/rails db:prepare` followed by `bin/rails db:migrate`. If you added Koi to an existing app, ensure fixtures/factories load `Admin::User` records as needed for specs.

With these steps finished you have a reproducible workflow for standing up Koi locally—either via the purpose-built template or by hand—complete with an admin account, a browsable UI, and passing tests.
