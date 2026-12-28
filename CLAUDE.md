# CLAUDE.md

Rules for this repo. History and reasoning live in `README.md` / `docs/`.

## What this repo is

Everything for one phone, the Duoqin Qin F22 Pro, in two parts: the **tools** (a diagnostics multitool, `scripts/qin.sh`)
and the **games** (Ultimate Java Gaming Machine, `scripts/games.sh`, `docs/GAMES.md`). Docs, shell scripts, config templates.
`install.sh` runs both, or one with `--tools` / `--games`. It is public and MIT.
The showcase (README, docs) is in English, with a Russian twin (`*.ru.md`).

## Never commit

This repo must never carry anything device-unique or redistributed:

- firmware images / partition dumps (`*.bin`, `*.img`), flashing logs (`*.log`);
- device identifiers (IMEI, MEID, SoC ID, CID) — e.g. `.state`, `hwparam.json`;
- app binaries (`*.apk`) — source + SHA-256 go into `config/apps.tsv` and `docs/APPS.md`;
- games (`*.jar`, `*.jad`) and saves;
- third-party IR databases (GPL-3.0) — record source + commit in `docs/IR.md`;
- binary launcher DBs, acceptance screenshots, or anything identifying a handset.

`.gitignore` enforces this; CI runs a gitleaks secret scan on every push/PR.

## What it creates outside the repo

No bots, servers, API keys, DNS records, or cloud projects. On the phone `install.sh`
leaves apps, `qt`, `qin-remote`, `qin-usb`, `qin-router`, `qin-start` and `qin-root.sh` in Termux, a line in `~/.bashrc`,
`/data/adb/qin-start`, four start-up scripts, `/data/adb/qin-router` and the disk of the USB stick (`/data/adb/qin-usb`); `mac-remote/build.sh`, run separately, adds our app *Mac*;
the games leave what the table in `docs/GAMES.md` names;
`qin.sh home`, run separately, adds Tailscale (`/data/adb/qin-router/home`, with its key) and the machine `qin` in the owner's tailnet; `docs/ROLLBACK.md` says how to remove
them. Tearing it down is `gh repo delete`.

## Conventions

- Every change goes through a branch and a PR; merged head branches auto-delete.
- CI must be green before merge: `secrets` (gitleaks) and `shellcheck` (which also runs `tests/run.sh`).
- Keep `README.md` and `README.ru.md` in step; same for `docs/ROLLBACK*.md` and `docs/GAMES*.md`.
- Each part works without the other. What both do is in `scripts/qin-host.sh` (the computer's side), `qin-root.sh`,
  `qin-screen.sh`, `qin-start`, `qin-start-boot.sh`. A change in what these leave on the phone: raise `QIN_SHARED` in
  `qin-root.sh`, so that an older copy of the installer, or of the former games repo, does not put its own files back.
- Settings of games are decided only in `scripts/j2me-set.sh`; the menu and `games.sh set` both call it.
- The version of J2ME Loader changes only after a check on the phone.
- The installer never touches games and saves.
- Scripts are POSIX/bash, dependency-free (bash 3.2 of macOS on the computer; `jq`, `unzip`, `dialog` in Termux); `scripts/qin.sh` never flashes,
  resets, uninstalls apps of others, changes security settings, or copies secrets.
