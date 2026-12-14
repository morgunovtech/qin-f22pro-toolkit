# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

## [1.1.0] — 2026-12-14

### Added
- `qt` in English: English by default, Russian when the locale is Russian
  (`LANG` / `LC_ALL` starting with `ru`); `QT_LANG=en` or `QT_LANG=ru` picks one
  whatever the locale. Every string sits in one table at the top of the script;
  the keys are unchanged. README and README.ru say how to switch, ROLLBACK how
  to undo it.

### Fixed
- `qt`: the notes after a failed command now show — «the router did not
  answer», «no answer» from 1.1.1.1, and «none» when `~/.ssh/config` lists no
  hosts (a pipe hid the failed command's exit status); that last note now says
  how to add a host instead of pointing to the README.
- README: the `qt` menu keys in the «Using it» table match the script (6 hash,
  7 base64/hex, 8 JSON, 9 device, s SSH).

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
