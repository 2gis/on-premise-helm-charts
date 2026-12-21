## [UNRELEASED]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.14.0  |
| api-platform | 2.62.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Breaking changes
- Environment values files are now a flat map of values: `$HELMFILE_VALUES/environments/<env>.yaml(.gotmpl)`;
  the `environments:/values:` wrapper is no longer supported (migration: unwrap the file)
- The navi traffic-proxy release selector changed: `service=traffic-proxy` → `service=traffic-proxy-navi`.
  Migration: `--selector family=traffic-proxy` (both releases) or `--selector service=traffic-proxy-navi`
  (navi only). Release names, manifests and values are unchanged - no action required for upgrades,
  except external automation that used the old selector

#### Changes
- **Parallel deploys via helmfile layers** — layer directories merge into one state (releases
  run in parallel), sequential tracks and service-directory references order dependencies
  (docs/deployment.md, "Порядок и параллельность деплоя (слои и треки)"; пример —
  `installer/helmfile/example/deploy/layered.yaml.gotmpl` + `.../deploy/layers/`)
- **Universal per-release values/set slots** — shared and per-env set/values files
  (docs/configuration.md, "Слои values и set-записи")
- Environments are file-driven: a new environment = a new `$HELMFILE_VALUES/environments/<env>.yaml(.gotmpl)`,
  no helmfile edits (missing env file fails with the expected path)
- Optional shared layers: `environments/_common.yaml.gotmpl`, `environments/_common.secrets.yaml`,
  `values/{group}/{svc}/_common.yaml.gotmpl`
- **Release name prefix** (`releasePrefix`, default empty): set `- releasePrefix: '{{ .Environment.Name }}-'`
  in the env file or `environments/_common.yaml.gotmpl`; release names become `{prefix}keys`,
  `{prefix}catalog-api`, etc (docs/configuration.md, "Префикс имён релизов")
- **Ingress host prefix** (`ingressHostPrefix`, default empty): prepended to all `{service}.{domain}`
  ingress hostnames (docs/configuration.md, "Префикс ingress-хостов")
- Ingress `vpn` annotation group (source IP whitelist) can be disabled per environment:
  `ingressVpnEnabled: false` in the env file (default: enabled)
- Per-environment `helmDefaults` override: optional `environments/<env>.helmdefaults.yaml.gotmpl`
  (helmDefaults fields only, e.g. `forceConflicts: true`); the sandbox example enables `forceConflicts`
- Manifest pinning via `dgctlManifests` in the env file, resolved centrally in `values/dgctl.yaml.gotmpl`;
  `dgctlStorage.region` is now read from values (default `US`)
- navi-back releases carry a `family: navi-back` label (whole-family selector)
- traffic-proxy releases carry a `family: traffic-proxy` label (whole-family selector)
- Documented how to add custom releases outside the installer: `installer/helmfile/example/services/README.md`
- Documented migration from a manual per-service helm installation to the installer (adopt existing
  releases in place, no data loss): `installer/docs/migration.md`
- **Default namespace = environment name**
- Fixed traefik middleware annotation prefixes to use the release namespace instead of the environment name

## [2026-12-02]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.14.0  |
| api-platform | 2.62.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported core version to 2.14.0
- Bumped supported api-platform version to 2.62.0

## [2026-11-18]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.13.0  |
| api-platform | 2.61.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported core version to 2.13.0

## [2026-11-16]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.12.0  |
| api-platform | 2.61.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported api-platform version to 2.61.0

## [2026-10-29]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.12.0  |
| api-platform | 2.60.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported api-platform version to 2.60.0

## [2026-10-28]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.12.0  |
| api-platform | 2.59.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Breaking changes
- Installer values key `keycloakIngress` renamed to `platformIdIngress` — update environment values that override it (an old override would be silently ignored).
- Core group extended: `--selector group=core` now installs 6 releases (license, platform-id, keys, platform,
  styles-api, update-manager) instead of 2 — check selectors, namespaces and resource quotas in automation.
- Keys admin ingress is no longer deployed (`keysAdminIngress` value removed) — manage keys via Platform Manager.

#### Changes
- **Keycloak replaced by Platform ID** — details in [Core Breaking-Changes 2.12.0](../changelogs/core/CORE-Breaking-Changes.md#2120).
- **Mandatory OIDC**: installer defaults ship OIDC enabled for keys (`api.oidc`) and OAuth for Platform Manager
  (`ui.oauth`) pointing to the platform-id realm `Platform`. For a third-party SSO provider, reconfigure
  `api.oidc.url` and `ui.oauth.wellknownUrl`/`clientId`/`clientSecret` and disable the platform-id release.
- Bumped supported core version to 2.12.0

## [2026-10-12]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.1  |
| api-platform | 2.59.0  |
| pro          | 2.6.1   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported pro version to 2.6.1

## [2026-10-06]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.1  |
| api-platform | 2.59.0  |
| pro          | 2.6.0   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported pro version to 2.6.0

## [2026-09-29]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.1  |
| api-platform | 2.59.0  |
| pro          | 2.5.0   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported api-platform version to 2.59.0

## [2026-09-17]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.1  |
| api-platform | 2.58.0  |
| pro          | 2.5.0   |
| citylens     | 2.3.0   |

#### Changes
- Secret encryption: sops + helm-secrets support - secrets are stored in `*.secrets.yaml`(migration notes: README, "Secrets")
- vals alternative: `ref+vault://` refs in regular values files, no encryption step (README, "Vault (vals)")
- dgctl configs moved to `example/dgctl/`
- Sandbox guide: deployment without `HELMFILE_BASE`/`HELMFILE_VALUES` variables
- Playgrounds for platform added
- Bumped supported core version to 2.11.1

## [2026-09-09]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.0  |
| api-platform | 2.58.0  |
| pro          | 2.5.0   |
| citylens     | 2.3.0   |

#### Changes
- Bumped supported api-platform version to 2.58.0

## [2026-09-08]

#### Supported versions

| Component    | Version |
| ------------ | ------- |
| core         | 2.11.0  |
| api-platform | 2.57.0  |
| pro          | 2.5.0   |
| citylens     | 2.3.0   |

#### Changes
- Initial release of the helmfile installer: example environments
  (sandbox, staging), dgctl artifact pull scripts, helper scripts
  (`kind-up.sh`, `sandbox-hosts.sh`, `create_sandbox_key.sh`)
