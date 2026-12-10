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

## Removed features

### Pagination

`Koi::Pagy::Frontend` is removed. Koi's pagination component now adds the `pagy-nav` controller itself, so apps that
included the module for keyboard page shortcuts can drop it.

## Done criteria

- No references to removed features.
- No routes match `/admin` outside `/admin/`.
- Full suite passes on Koi 6.
