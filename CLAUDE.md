# CLAUDE.md

Rules for this repo. History and reasoning live in `README.md` / `docs/`.

## What this repo is

The **toolkit** for turning a Duoqin Qin F22 Pro into a diagnostics multitool /
J2ME console: docs, shell scripts, config templates. It is public and MIT.
The showcase (README, docs) is in English, with a Russian twin (`*.ru.md`).

## Never commit

This repo must never carry anything device-unique or redistributed:

- firmware images / partition dumps (`*.bin`, `*.img`), flashing logs (`*.log`);
- device identifiers (IMEI, MEID, SoC ID, CID) — e.g. `.state`, `hwparam.json`;
- app binaries (`*.apk`) — link the source + SHA-256 in `docs/APPS.md` instead;
- third-party IR databases (GPL-3.0) — record source + commit in `docs/IR.md`;
- binary launcher DBs, acceptance screenshots, or anything identifying a handset.

`.gitignore` enforces this; CI runs a gitleaks secret scan on every push/PR.

## What it creates outside the repo

No bots, servers, API keys, DNS records, or cloud projects. On the phone,
`qin.sh saves install` leaves a start-up script, and `games --neo` leaves filters;
`docs/ROLLBACK.md` says how to remove them. Tearing it
down is `gh repo delete`.

## Conventions

- Every change goes through a branch and a PR; merged head branches auto-delete.
- CI must be green before merge: `secrets` (gitleaks) and `shellcheck`.
- Keep `README.md` and `README.ru.md` in step; same for `docs/ROLLBACK*.md`.
- Scripts are POSIX/bash, dependency-free; `scripts/qin.sh` never flashes,
  resets, uninstalls, changes security settings, or copies secrets.
