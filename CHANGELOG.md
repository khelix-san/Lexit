# Changelog

All notable changes to Lexit are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html):

- **MAJOR** (`1.0.0`): changes that break how you run the scripts (renamed options, removed features).
- **MINOR** (`0.3.0`): new packages, options, platforms or documented features.
- **PATCH** (`0.3.1`): fixes and small corrections.

While the version is `0.x`, Lexit is still being tested on real devices and things may change.

## [Unreleased]

## [0.3.0] - 2026-12-05

### Added
- `CHANGELOG.md` with Semantic Versioning.
- Version number in both scripts, shown in the banner, plus a `-Version` / `--version` option.
- README: **Set your own lock screen wallpaper** section. On ad-supported devices the Settings option stays locked, so use the Wallpaper & style (*Sfondi*) app or Google Photos.
- README: version and license badges.
- README troubleshooting: locked wallpaper setting.
- README: **Setup notification comes back** section. A "Tap to finish setting up your device" notification can reappear after the cleanup. It was fixed on the tested device by choosing *Continue setup offline* at the Wi-Fi step, reconnecting, and picking a default browser (your mileage may vary).
- Issue reports now ask for the Lexit version.

## [0.2.0] - 2026-12-04

### Added
- MIT `LICENSE`.
- README: **Legal notice** (no affiliation with Amazon, official ad-removal option, warranty and takedown contact) and a trademark notice.
- "Not affiliated with Amazon" notice printed by both scripts at startup.
- GitHub issue templates: **Bug report** and **Device report**.
- README: **Before you report a problem** section.

## [0.1.0] - 2026-12-04

### Added
- `Lexit.ps1` for Windows and `lexit.sh` for macOS / Linux, with identical behavior.
- Uninstalls Amazon Kids, Silk, Amazon Music, Prime Video, Amazon Photos, tips, customer service, Alexa calendar, Kindle, Audible, YouTube Kids, YouTube Music and Google Meet for the active user.
- Disables special offers (`kso`), the advertising ID, telemetry, log upload and the Fire OS → Play migration tool. Telemetry is also disabled for system user 0.
- Turns off lock screen ads via `LOCKSCREEN_AD_ENABLED` and `com.amazon.systemui.kso.mode`.
- Disables the Amazon keyboard only when Gboard is already the default.
- Options: `-DryRun`, `-Extra`, `-Revert`, `-Serial` (bash: `--dry-run`, `--extra`, `--revert`, `--serial`).
- Detects the active Android user automatically.
- `.gitattributes` for correct line endings on every OS.

[Unreleased]: https://github.com/khelix-san/Lexit/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/khelix-san/Lexit/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/khelix-san/Lexit/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/khelix-san/Lexit/releases/tag/v0.1.0
