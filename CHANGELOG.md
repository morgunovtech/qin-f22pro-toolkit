# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Fixed
- README: the `qt` menu keys in the «Using it» table match the script (6 hash, 7 base64/hex, 8 JSON, 9 device, s SSH); the menu's prompts are in Russian, and the README says so.

## [1.0.0] — 2026-12-13

### Added
- First public release of the Qin F22 Pro toolkit.
- `README.md` and its Russian twin `README.ru.md`: overview, usage, device
  inventory, J2ME profiles, and the scripts.
- `docs/APPS.md` — every app with its source link and SHA-256 to verify before
  installing (no binaries bundled).
- `docs/IR.md` — provenance (source repo + upstream commit) of the IR code
  files, which are not bundled.
- `docs/ROLLBACK.md` + `docs/ROLLBACK.ru.md` — how to undo every change.
- `SECURITY.md` — scope (own devices only) and what is deliberately excluded.
- `scripts/qin.sh` (check / backup / restore over adb) and `scripts/qt` (the
  on-phone Termux quick-tools menu).
- `config/j2me-templates/` — four J2ME Loader profiles; `irblaster-macros.sample.json`.
- CI: gitleaks secret scan and shellcheck; Dependabot for the GitHub Actions.
