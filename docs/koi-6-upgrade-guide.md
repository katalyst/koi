# Koi 6 Upgrade Guide

## Purpose

Changes in Koi 6 that were not announced as deprecations in Koi 5.14, or that deprecation warnings may not catch.

## Preflight checklist

- Upgrade to the latest Koi 5.14.x before upgrading to Koi 6, and resolve its deprecation warnings.
- Install required engine migrations and migrate.
- Create a baseline checkpoint commit.

## Changed behaviour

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
