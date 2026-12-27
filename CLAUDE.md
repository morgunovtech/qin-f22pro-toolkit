# CLAUDE.md

Rules for this repo. History and reasoning live in `README.md` / `docs/`.

## What this repo is

The **toolkit** for turning a Duoqin Qin F22 Pro into a diagnostics multitool:
docs, shell scripts, config templates. Java games live in https://github.com/morgunovtech/ultimate-java-gaming-machine. It is public and MIT.
The showcase (README, docs) is in English, with a Russian twin (`*.ru.md`).

## Never commit

This repo must never carry anything device-unique or redistributed:

- firmware images / partition dumps (`*.bin`, `*.img`), flashing logs (`*.log`);
- device identifiers (IMEI, MEID, SoC ID, CID) — e.g. `.state`, `hwparam.json`;
- app binaries (`*.apk`) — source + SHA-256 go into `config/apps.tsv` and `docs/APPS.md`;
- third-party IR databases (GPL-3.0) — record source + commit in `docs/IR.md`;
- binary launcher DBs, acceptance screenshots, or anything identifying a handset.

`.gitignore` enforces this; CI runs a gitleaks secret scan on every push/PR.

## What it creates outside the repo

No bots, servers, API keys, DNS records, or cloud projects. On the phone `install.sh`
leaves apps, `qt`, `qin-remote`, `qin-usb`, `qin-router`, `qin-start` and `qin-root.sh` in Termux, a line in `~/.bashrc`,
`/data/adb/qin-start`, four start-up scripts, `/data/adb/qin-router` and the disk of the USB stick (`/data/adb/qin-usb`); `mac-remote/build.sh`, run separately, adds our app *Mac*;
`qin.sh home`, run separately, adds Tailscale (`/data/adb/qin-router/home`, with its key) and the machine `qin` in the owner's tailnet; `docs/ROLLBACK.md` says how to remove
them. Tearing it down is `gh repo delete`.

## Conventions

- Every change goes through a branch and a PR; merged head branches auto-delete.
- CI must be green before merge: `secrets` (gitleaks) and `shellcheck` (which also runs `tests/run.sh`).
- Keep `README.md` and `README.ru.md` in step; same for `docs/ROLLBACK*.md`.
- `scripts/qin-host.sh`, `qin-root.sh`, `qin-screen.sh`, `qin-start`, `qin-start-boot.sh`
  and `config/apps.tsv` are used by the games project too, pinned by commit in its
  `config/toolkit.pin`. A change in them that both must have: raise `QIN_SHARED` in
  `qin-root.sh`, release here, then move the pin there.
- Scripts are POSIX/bash, dependency-free ; `scripts/qin.sh` never flashes,
  resets, uninstalls apps of others, changes security settings, or copies secrets.
