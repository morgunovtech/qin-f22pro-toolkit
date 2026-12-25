# Qin F22 Pro — digital multitool & J2ME console

Turn a **Duoqin Qin F22 Pro** (a cheap Android-12 keypad phone with a real
infrared transmitter) into a pocket **diagnostics multitool and J2ME game
console** — all offline-capable, all free/open-source apps, no app store lock-in.
IR remotes for your TVs and ACs, network/DNS/HTTP diagnostics from a one-key
Termux menu, Wi-Fi and BLE scanning, GPS, OBD-II car diagnostics, QR scanning,
Markdown notes, a USB mass-storage mode, and four tuned J2ME profiles for
D-pad gaming.

**License:** [MIT](LICENSE) · 🔒 [Security & scope](SECURITY.md) · 🇷🇺 [По-русски](README.ru.md)

> **Scope:** this is for a phone **you own**, pointed at **your own** devices and
> networks. It is a defensive/diagnostic kit — no offensive use. See
> [SECURITY.md](SECURITY.md).

> **Not a firmware dump.** This repo is the *toolkit* — docs, scripts, config
> templates. It contains **no firmware images, no app binaries, no device
> identifiers**. You bring your own phone; you download and verify the apps
> yourself (see [docs/APPS.md](docs/APPS.md)).

## The device

Qin F22 Pro: MediaTek MT6768 (Helio G85), Android 12 (SDK 31), ~3.7 GB RAM,
640×960 screen, D-pad + T9 keypad, **`/dev/irtx` IR transmitter**, USB host &
accessory, Bluetooth LE, GPS, camera with flash. No NFC, no IR receiver. The
bootloader is unlockable and the device runs Magisk, which is what makes the
optional USB-mass-storage module possible.

The home screen is laid out so any tool is **2–3 key presses** away: navigate
with the D-pad, launch with OK.

## What's in this repo

```
scripts/
  qin.sh            check / back up / restore the setup from a Mac or Linux box (adb)
  j2me-set.sh       runs on the phone: decides the settings of each J2ME game and starts it
  j2me-saves.sh     runs on the phone: copies of J2ME saved games (`qin.sh saves install`)
  j2me-menu         the games menu on the phone, no computer needed (`qin.sh menu install`)
  qin-start         the start screen: games, tools, Android or the command line (`qin.sh start install`)
  qin-root.sh       root for the two menus, asked for once per visit
  qin-start-boot.sh opens Termux after a reboot, for the start screen
  qt                Qin quick tools — a one-key Termux menu (no root, every net call times out)
config/
  j2me-templates/   four J2ME Loader profiles (QinQVGA, 128x160, 176x220, 320x240)
  j2me-shaders/     picture filters for J2ME Loader (`qin.sh games --neo`)
  j2me-games.tsv    games that need values of their own
  irblaster-macros.sample.json   the macro file format for the IR Blaster app
docs/
  APPS.md           every app: source link + SHA-256 to verify before installing
  IR.md             where the IR code files come from (and how the "mute" macro is built)
  ROLLBACK.md       how to undo every change this setup makes
```

## Install the apps

The toolkit uses a dozen open-source apps. This repo ships none of them —
download each from its source and **verify the SHA-256** before installing. The
full table (versions, packages, source links, hashes, licenses) is in
**[docs/APPS.md](docs/APPS.md)**.

```sh
shasum -a 256 downloaded.apk      # compare to the hash in docs/APPS.md
adb install downloaded.apk
```

## Using it

| Task | How |
|---|---|
| **TV / AC remote** | IR Blaster → *Remotes* → pick your set → aim at the device from 1–3 m. Works offline. |
| **"Mute every TV" (office)** | IR Blaster → *Macros* → run the mute macro; it replays dozens of brand mute codes in sequence. Built from a universal TV remote — see [docs/IR.md](docs/IR.md). |
| **Network / DNS / site check** | Termux → `qt` → `1` ping gateway/internet/DNS, `2` DNS records, `3` HTTP status/time/IP/headers, `4` traceroute. Every request has a time limit: 2 s a ping reply or a hop, 5 s a DNS query, 10 s an HTTP request. |
| **Files & data** | `qt` → `6` SHA-256 + MD5 of a file, `7` base64 / hex, `8` pretty-print JSON, `9` Android version, free space and memory, `s` SSH to your own host. Also `zip`, `jq`, `ssh`. |
| **Who's on my LAN / open ports** | `qt` → `5` nmap: type your gateway, see live hosts, then probe one host's top-100 ports. **Your own / work network only.** |
| **What my apps phone home to** | PCAPdroid — a local VPN on this phone only; shows which app talks to which host. |
| **Wi-Fi around me** | WiFiAnalyzer — channels, signal, congestion. |
| **QR / barcodes** | Binary Eye — offline, also generates codes. Does not auto-open links. |
| **Notes** | Markor — plain `.md` files, offline. |
| **USB stick for a computer** | Magisk → USB tools module → pick `docs` (read-only share) / `drive` (an image) / `off`. Optional, needs root. |
| **Serial port (your boards)** | USB-UART adapter via OTG → Simple USB Terminal → pick device, set baud. 3.3/5 V TTL on your own hardware only. |
| **Find My / AirTag tracking** | AirGuard — scans for Apple Find My tags and warns if a stranger's tag follows you. |
| **BLE devices** | BLE Radar — nearby Bluetooth LE devices, signal, vendor. Your own devices only. |
| **Car diagnostics (OBD-II)** | Wi-Fi OBD adapter → AndrOBD → *Network* → adapter's address/port → read DTCs and live data. Don't clear codes without reason. |
| **GPS satellites** | GPSTest — visible satellites, accuracy, time to fix. Needs a view of the sky. |
| **J2ME games** | Put your `.jar` in Download → J2ME Loader → **+** → pick the profile for its resolution (below). |
| **Play a J2ME game** | Turn the phone on → `1` (or `games` in Termux) → game → Classic or Neoclassic. See [the games menu](#the-games-menu-on-the-phone). |

### J2ME profiles

Same key layout in all four profiles: **OK** = fire, **left soft-key** = game
MENU, **right soft-key** = BACK, **CALL** = emulator menu, digits/`*`/`#` as-is.
Full screen and speed for each game: `qin.sh games` (below).

| Profile | For games | Screen |
|---|---|---|
| `QinQVGA` (default) | 240×320 | ×2, centered |
| `Qin176x220` | 176×220 (Nokia S40) | ×3 |
| `Qin128x160` | 128×160 | ×4 |
| `Qin320x240` | 320×240 landscape | ×2 |

## The scripts

All are plain shell; the ones on the phone use Termux's `jq`, `unzip` and `dialog`. **`qin.sh`** runs on a Mac/Linux host
with `adb` and the phone connected; it never flashes, resets, uninstalls, or
changes security settings, and copies no secrets.

```sh
scripts/qin.sh check              # read-only: are all apps, settings, profiles, qt in place?
scripts/qin.sh backup             # copy settings + J2ME saves into backup/<date>/ (git-ignored)
scripts/qin.sh restore [--apply]  # put back what's missing (dry-run unless --apply)
scripts/qin.sh restore-launcher [--apply]  # home-screen layout from config/launcher_4_by_4.db (docs/ROLLBACK.md)
scripts/qin.sh games [--apply]    # set up each J2ME game: size, full screen, speed (dry-run unless --apply)
scripts/qin.sh games --neo [--apply]  # the same plus a smoother picture; --classic takes it off
scripts/qin.sh menu install       # the games menu on the phone itself (needs root)
scripts/qin.sh start install      # after a reboot: games, tools or Android by one key (start remove)
scripts/qin.sh saves install      # the phone keeps copies of saved games by itself (needs root)
scripts/qin.sh saves              # list the copies; saves now | saves restore FILE [GAME]
scripts/qin.sh bench [seconds]    # frames per second and processor load of the game on screen now
```

`restore` puts back a missing app only from an APK you downloaded into `apk/`
(git-ignored) under the file name `apk_for` in `qin.sh` expects; otherwise it
names the app for you to install. It also puts back the J2ME profiles, `qt` and
Private DNS (`dns.adguard-dns.com`).

`games` sets up J2ME Loader for every installed game, so that you do not have
to: install the game, connect the phone and run it. It sets:

- **size** — from the game's manifest or its full-screen pictures, or from
  `config/j2me-games.tsv` for games whose files do not tell. If neither helps,
  a new game gets 240×320, the usual size of keypad games, and the command says
  so: look at the picture. A game that already has settings keeps its size;
- **full screen** — the picture fills the screen, even if that stretches it;
- **upright** — on its side only when the game's manifest asks for landscape,
  otherwise the keypad would be turned against the picture;
- **speed** — OpenGL drawing and at most 30 frames per second. Why:
  [docs/J2ME.md](docs/J2ME.md).

It overwrites these settings if you changed them by hand, so look at the dry run
first; the old file is saved in `backup/`. The work is done on the phone: it needs
root, and `jq` and `unzip` in Termux. To keep your own values for a game,
add a line to `config/j2me-games.tsv`. `bench` shows how a game really runs:
start it, run the command and keep playing.

`games --neo` keeps all that and adds what old phones could not do: a filter that
rounds the stair-steps of drawn games (3D games get plain smoothing). It does not
make games faster. `--classic` takes these filters off and turns smoothing off (unless
the game has its own `ScreenFilter` in `config/j2me-games.tsv`); the settings
each run replaced are in `backup/<date>-games/`. What it costs:
[docs/J2ME.md](docs/J2ME.md#neoclassic-mode).

`saves install` puts one script on the phone that Magisk starts at boot. When
saved games changed, it writes a copy to `Documents/j2me-saves` a minute or so
after you leave the game (ten at most, not counting the time the phone sleeps) and keeps the last 20. The copies stay on the phone unless
you sync that folder, for example with Syncthing. `saves restore` first copies
what is there now, so it can be undone; it never removes the saves of a game that
is not in the copy. To remove the script:
[docs/ROLLBACK.md](docs/ROLLBACK.md).

### The games menu on the phone

`menu install` puts a text menu on the phone: arrows and OK, no computer and no
network. Before it, in Termux: `pkg install dialog jq unzip`.

- Pick a game, then **Classic** (full screen, upright, set for speed) or
  **Neoclassic** (the same with a smoother picture). The phone writes the settings
  and starts the game. The last game and its mode are remembered: OK twice goes on.
- A newly installed game gets its size at the first start, by the same rules as
  `qin.sh games`. If the picture looks wrong, add a line to
  `config/j2me-games.tsv` and run `menu install` again.
- **Saved games**: make a copy, or bring back one game or all of them from a copy
  (needs `saves install`).

The menu needs root. In Magisk open Superuser, press **+** and tick Termux; this
gives root to everything you run in Termux, not only to the menu.

While the menu is open the screen stays upright, because on its side Termux loses
the keys; your rotation setting comes back when it closes, or after five minutes
without a key. `menu install` also sets `hide-soft-keyboard-on-startup` in
Termux, so that the on-screen keyboard does not cover the menu; tap the terminal to
bring it up. Settings of games it replaced are kept on the phone in
`/data/adb/j2me-menu/state/previous`.

Start it with `games` in Termux or from the start screen below. An icon of its own
is possible with Termux:Widget ([docs/APPS.md](docs/APPS.md)), but on this phone it
opened nothing until Termux may "display over other apps", and with Termux closed
it did not start at all (most likely DuraSpeed holds it back).

### The start screen

`start install` (after `menu install`) makes the phone ask what it is for today.
After a reboot Termux opens by itself with four lines, one key each:

1. **Games**: the menu above.
2. **Tools**: `qt`.
3. **Plain Android**: the usual home screen.
4. **Command line**: Termux as it was.

A digit is enough, or arrows and OK. The same screen comes up whenever you open
Termux. The launcher is not replaced: the Home key always leads to it, and it is
what you see if anything here fails. With a screen lock, unlock the phone first.
Waking the phone from sleep changes nothing: you see what was open.

Arrows and OK are the quietest: after a digit the T9 keyboard shows up for about a
second. Root is asked for once each time the screen opens, and Magisk says so once;
to silence that too, switch the notice off in Magisk → Superuser → Termux.
`start install` also puts the current `qt` on the phone; `start remove` undoes the
rest.

**`qt`** lives on the phone at `$PREFIX/bin/qt` in Termux and is the one-key
menu above. No root, no listening services, every network call has a timeout.
It speaks English, or Russian when the locale is Russian (`LC_ALL`,
`LC_MESSAGES` or `LANG` starting with `ru`). To pick the language whatever the
locale:

```sh
QT_LANG=ru qt                           # this run only
echo 'export QT_LANG=ru' >> ~/.bashrc   # every run; QT_LANG=en forces English
```

## Rolling it back

Every change the setup makes is reversible and documented in
**[docs/ROLLBACK.md](docs/ROLLBACK.md)** — uninstall commands per app, how to
restore the home-screen layout, Private DNS, and the J2ME profiles, and how to
remove the optional USB module.

## What is intentionally *not* here, and why

- **No firmware images / partition dumps.** They are device-unique and contain
  IMEI, calibration, and keys. Keep your own backup private.
- **No app binaries (APKs).** Not ours to redistribute — download from source
  and verify (see [docs/APPS.md](docs/APPS.md)).
- **No device identifiers, logs, or acceptance screenshots.** They identify a
  specific handset.
- **No IR code databases.** They are GPL-3.0 third-party data; sources and
  upstream commits are in [docs/IR.md](docs/IR.md).

## Credits

Built on the work of the Termux, WiFiAnalyzer, Binary Eye, Markor, Syncthing,
GPSTest, AndrOBD, PCAPdroid, AirGuard, BLE Radar, Simple USB Terminal, J2ME
Loader, Magisk, Flipper Zero, and Flipper-IRDB projects. See
[docs/APPS.md](docs/APPS.md) and [docs/IR.md](docs/IR.md) for links and licenses.

---
Built by [Semyon Morgunov](https://s.morgunov.tech) with Claude Code as pair programmer. Not affiliated with Duoqin.
