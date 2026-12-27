# Changelog


## v1.5.1 - 2026-12-27


### Features

- Add explicit Linux, macOS, iPhone, iPad, Android Phone, and Android Tablet cards on `/downloads`
- Add in-app Check for Updates action and dialog for desktop macOS and Linux builds
- Aggregate tasks across all accessible workspaces by default while preserving workspace switcher filtering

### Bug Fixes

- Regenerate all native platform launcher icons (Android, iOS, macOS, Linux, and Web) from the locked Tasks L1 logo
- Package macOS universal (`arm64` + `x86_64`) builds with deep ad-hoc signing and HFS+ UDZO `.dmg` output for macOS Monterey 12+ compatibility


## v1.5.0 - 2026-12-27


### Features

- Upgrade `asodya_ui` to v0.6.0 with unified mobile, tablet, and desktop chrome matrix
- Add EN, PT, and TH language selection and localized copy across public and workspace views
- Add deep-link routing for `/tasks/<task_id>`, `/drafts/<draft_id>`, and `/workspace?task=<task_id>`
- Enter workspace automatically on `/` when a valid session is active

### Bug Fixes

- Preserve `/sync?auth_exchange_token=...` and deep links across Flutter Web startup via `Uri.base` and `onGenerateRoute`
- Replace technical storage jargon on `/downloads` with plain user-facing copy


## v1.4.2 - 2026-12-27


### Bug Fixes

- Replace opaque JPG hero scene assets with transparent RGBA WebP assets (`AS3.ASSETS.ALPHA.01`)
- Add configurable Apple runner selection defaulting to `macos-15-intel` in `.github/workflows/apple-release.yml`


## v1.4.1 - 2026-12-27


### Bug Fixes

- Rename iOS manual release artifact in Apple CI workflow to `tasks-ios-universal-manual.ipa`


## v1.4.0 - 2026-12-27


### Features

- Apply AS3.LAWS.v1 editorial restraint across Tasks workspace, sheets, and downloads
- Replace Tasks hero with Task-native kinetic flow and theme-paired scenes
- Adopt asodya_ui v0.5.0 with L1 Extruded Asodya Cube web icons and chrome controls
- Add canonical web/install.sh Linux one-line installer (AS3.LINUX.INSTALL.01)
- Add GitHub Actions macOS-15 Apple release workflow (.github/workflows/apple-release.yml)


## v1.3.0 - 2026-12-27


### Bug Fixes

- Rebuild Tasks landing and overview in airy editorial layout


### Chores

- Back-merge v1.2.0 into development

- Back-merge v1.2.0 into feature/main


## v1.2.0 - 2026-12-27


### Chores

- Synchronize development with v1.1.0

- Synchronize feature line with v1.1.0


### Features

- Align Downloads view with Annotations and add packaging scripts


## v1.1.0 - 2026-12-27


### Chores

- Synchronize development with v1.0.0

- Synchronize feature line with v1.0.0

- Prepare Tasks v1.1.0

- Promote Tasks v1.1.0 to development

- Publish Tasks v1.1.0


### Features

- Rebuild tasks landing visuals and align workspace to AS3.DASHBOARD.v2


## v1.0.0 - 2026-12-26


### Bug Fixes

- Isolate pure Dart core layer, encrypt auth_apps app_context with Fernet, and pin asodya_ui v0.1.0


### Chores

- Initialize tasks Flutter scaffold with DDD layout

- Promote tasks v1.0.0 features to development

- Prepare Tasks v1.0.0

- Publish Tasks v1.0.0


### Features

- Implement Tasks core, DAL, domain layer, wildcard SSO, and locked icons

- Build Tasks web portfolio, native onboarding, and multi-platform workspace


