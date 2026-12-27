# AGENTS.md

Guidance for coding agents in this repo. See [CLAUDE.md](CLAUDE.md) for the full
rules; the essentials:

- This is a public MIT toolkit (docs + shell scripts + config templates) for the
  Duoqin Qin F22 Pro: tools (`scripts/qin.sh`) and Java games (`scripts/games.sh`). No build step.
- **Never commit** firmware images, flashing logs, device identifiers (IMEI /
  MEID / SoC ID), app binaries (`*.apk`), games (`*.jar`, `*.jad`), saves, third-party IR databases, or anything
  that identifies a specific handset. `.gitignore` and the CI gitleaks scan
  enforce this.
- Apps are referenced by source link + SHA-256 in [docs/APPS.md](docs/APPS.md),
  never bundled.
- Keep the English docs and their Russian twins (`*.ru.md`) in step.
- Changes go through a branch and a PR; CI (`secrets` + `shellcheck`) must pass.
