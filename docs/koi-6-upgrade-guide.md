# Koi 6 Upgrade Guide

## Purpose

Changes in Koi 6 that were not announced as deprecations in Koi 5.14.

## Preflight checklist

- Upgrade to the latest Koi 5.14.x before upgrading to Koi 6, and resolve its deprecation warnings.
- Install required engine migrations and migrate.
- Create a baseline checkpoint commit.

## Removed features

### Pagination

`Koi::Pagy::Frontend` is removed. Koi's pagination component now adds the `pagy-nav` controller itself, so apps that
included the module for keyboard page shortcuts can drop it.

## Done criteria

- No references to removed features.
- Full suite passes on Koi 6.
