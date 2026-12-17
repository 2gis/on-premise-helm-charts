# PRO Breaking-Changes

## [2.7.0]

### pro-api

- Added required parameter `s3.reportBucket`: S3 bucket for storing published report files. Create the bucket and set its name before upgrading; report publishing fails without it.

## [2.6.0]

### pro-api

- `api.settings.corsOrigins`: The `*` value is not supported.
- If CORS is configured in the ingress or proxy, make sure `cors-allow-credentials` is enabled and `cors-allow-origin` passes the request origin.

## [2.5.0]

### pro-api

- If CityLens filter synchronization is used, the synchronization token must be granted the `edit` permission on the `asset` resource type.
- `permissions.settings.auth.enabled` and `authProvider.enabled` can now be disabled. Both parameters must be set consistently: either both `true` or both `false`.

## [2.4.0]

### pro-api
- Renamed `permissions.settings.default_permissions` to `permissions.settings.defaultPermissions`
- Renamed `permissions.settings.defaultPermissions.new_user_expiration_days` to `permissions.settings.defaultPermissions.newUserExpirationDays`
- Renamed `permissions.settings.defaultPermissions.open_pro_ui` to `permissions.settings.defaultPermissions.openProUi`
- Renamed `permissions.settings.defaultPermissions.add_user_assets` to `permissions.settings.defaultPermissions.addUserAssets`
- Renamed `permissions.settings.defaultPermissions.addUserAssets.file_size` to `permissions.settings.defaultPermissions.addUserAssets.fileSize`

## [2.3.0]

### pro-api
- Added required `authProvider.*` configuration: `authProvider.host`, `authProvider.schema` and `permissions.settings.auth.uiRequiredRoles` must be set. `tasks.settings.auth.adminRequiredRoles` is required if `tasks.settings.auth.enabled: true`. In the simplest case, set `authProvider.schema: Basic` and define users with arbitrary usernames, passwords and roles under `authProvider.basic.users` — roles are arbitrary strings, but must match the values set in `permissions.settings.auth.uiRequiredRoles` and (if applicable) `tasks.settings.auth.adminRequiredRoles`. Alternatively, if an OIDC provider is available, set `authProvider.schema: Oidc` and configure `authProvider.oidc.*`
- Removed parameters `tasks.settings.admin.auth.*` (schema, basic, oidc) and added replacement parameters `tasks.settings.auth.*` (enabled, apiKey, adminRequiredRoles)
- Removed feature `tasks.settings.features.removeExpiredSmbDashboards`
- Removed parameter `pagerenderer.settings.auth.apiKey`

## [2.1.0]

### pro-api
- `kafka.eventsTopic.readerGroupId` is now required for tasks-worker deployment
- `keys` service is completely removed from values
