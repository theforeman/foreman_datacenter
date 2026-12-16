# Changelog

## 3.0.0 (unreleased)

Requires Foreman 5.0 or later (tested on Foreman 5.0.2, Ruby 3.0, Rails 7.0). Older Foreman versions stay on 2.3.0.

### Upgrade notes

- There are new permissions. Run `foreman-rake db:migrate`, then `foreman-rake db:seed` **with Foreman stopped**, then start Foreman. If Foreman starts with several workers while the permission rows are missing, they race to create them and duplicate rows result.
- The passwords of management devices are encrypted by a migration. It refuses to run when Foreman has no encryption key.

### Added

- The REST API for all resources (only sites could be reached before).
- Permissions for non-admin users: the API actions are registered under the existing permissions, the sub-resources get `view_*` permissions (so that the built-in Viewer role can read them), and console ports get a connection permission.
- Encryption of the console passwords of management devices. The API never returns the password.
- Tests that run on Foreman 5.0, and new tests for the models, the permissions (including a check that every routed action is granted by a permission) and the API.
- CI.

### Changed

- All models inherit from `ForemanDatacenter::ApplicationRecord`, which is built on Foreman's `ApplicationRecord`.
- The delete dialog is a standard Bootstrap modal with the CSRF token. Deleting a device never deletes its Foreman host.
- A device installed in the bay of a parent device is no longer listed as unpositioned in the rack view.
- API: `sync_interfaces_with_host` is a `PUT`.

### Fixed

- Saving a rack raised `NoMethodError`.
- Showing or creating a device without a rack position (blades, PDUs, API-created devices) crashed.
- Every page failed under Ruby 3 because of the `documentation_url` helper.
- Importing a host into a device lost the link to the host.
- Custom actions (connect, planned, move, populate, ...) were refused or not found for everyone but admins.
- Several views and API controllers referred to templates that do not exist or ignored errors.

## 2.3.0 and earlier

See the git history and tags.
