# Qin F22 Pro — digital multitool

Turn a **Duoqin Qin F22 Pro** (a cheap Android-12 keypad phone with a real
infrared transmitter) into a pocket **diagnostics multitool** — offline-capable,
free and open-source apps, one command to install. IR remotes for your TVs and
ACs, network/DNS/HTTP diagnostics from a one-key Termux menu, Wi-Fi and BLE
scanning, GPS, OBD-II car diagnostics, QR scanning, Markdown notes, a USB
stick that any computer can write to, and a Wi-Fi router.

It is also a console for **Java games of the 2000s**, with a menu that needs no computer:
[Ultimate Java Gaming Machine](docs/GAMES.md). One command installs both parts, or only one of them;
one start screen offers games and tools.

**License:** [MIT](LICENSE) · 🔒 [Security & scope](SECURITY.md) · 🇷🇺 [По-русски](README.ru.md)

> **Scope:** this is for a phone **you own**, pointed at **your own** devices and
> networks. It is a defensive/diagnostic kit — no offensive use. See
> [SECURITY.md](SECURITY.md).

> **Not a firmware dump.** This repo is the *toolkit* — docs, scripts, config
> templates. It contains **no firmware images, no app binaries, no device
> identifiers**. You bring your own phone; the installer downloads each app from
> its own source and checks it (see [docs/APPS.md](docs/APPS.md)).

## The device

Qin F22 Pro: MediaTek MT6768 (Helio G85), Android 12 (SDK 31), ~3.7 GB RAM,
640×960 screen, D-pad + T9 keypad, **`/dev/irtx` IR transmitter**, USB host &
accessory, Bluetooth LE, GPS, camera with flash. No NFC, no IR receiver. The
bootloader is unlockable and the device runs Magisk, which is what makes the
USB stick and the Wi-Fi router possible.

The home screen is laid out so any tool is **2–3 key presses** away: navigate
with the D-pad, launch with OK.

## What's in this repo

```
install.sh          one command: apps, games, tools, the start screen; --games or --tools for one part
uninstall.sh        takes it off again; the apps stay, except our Mac
scripts/
  qin.sh            the tools: install / check / back up from a Mac or Linux box (adb)
  games.sh          the games: the same, and their settings and saves
  qin-host.sh       what the two installers do the same way
  qin-start         the start screen: games, tools, Android or the command line
  qin-root.sh       root for the menus, asked for once per visit
  qin-screen.sh     keeps the screen upright while a menu is open
  qin-keys.sh       digits held down on the home screen: torch, remote, router
  qin-start-boot.sh opens Termux after a reboot, for the start screen
  qin-remote        TVs, receivers, air conditioners and a Mac by the phone's own keys
  qin-usb           the screen of the USB stick; qin-usb.sh does the work, as root
  qin-router        the screen of the Wi-Fi router; qin-router.sh does the work, as root
  j2me-*            on the phone: the games menu, settings of a game, copies of saves, the games mode
  qt                Qin quick tools — a Termux menu for arrows and OK (no root, every net call times out)
config/
  apps.tsv          what the installer downloads: version, address, SHA-256; apps-games.tsv for the games
  j2me-*            screen profiles, filters and the sizes of games that do not tell their own
  irblaster-macros.sample.json   the macro file format for the IR Blaster app
docs/
  APPS.md           every app: source link, licence, SHA-256
  GAMES.md          the games: how to play, settings, saves; J2ME.md is what was measured
  IR.md             where the IR code files come from (and how the "mute" macro is built)
  ROLLBACK.md       how to undo every change this setup makes
```

## Install

You need a Mac or a Linux box with `adb`, and the phone connected with USB
debugging on (Settings → About phone → tap the build number seven times → Developer
options → USB debugging).

```sh
git clone https://github.com/morgunovtech/qin-f22pro-toolkit && qin-f22pro-toolkit/install.sh
```

It checks that this is a Qin F22 Pro with Android 12 and stops if it is not. Then it
downloads twelve apps, about 180 MB, each from its own source; a file whose SHA-256
is not the one in [config/apps.tsv](config/apps.tsv) or [config/apps-games.tsv](config/apps-games.tsv)
is refused. It installs them, puts `qt`, the games menu and the start screen into Termux, checks the result and prints what is
left for you to tap. An app you already have is left as it is. If something stops
half-way, run it again.

- `--tools` — only the tools, without the games and their emulator.
- `--games` — only the games: the emulator, Termux, the games menu and the start screen.
- `--no-start` — Termux opens with its command line, as before.
- `--dns` — also turn on Private DNS that blocks ads and trackers
  (`dns.adguard-dns.com`). Off by default: AdGuard then answers the phone's name lookups.

### The Wi-Fi router through home

You need a computer at home that is always on, runs Tailscale as an *exit node* and answers about names (port 53), for one
AdGuard Home: then ads are cut on every device of the hotspot. With the router switched off:

```sh
./scripts/qin.sh home --open 8096,8123
```

It puts Tailscale on the phone (38 MB) and prints a link; open it in a browser where you are signed in. The ports after `--open` are
the services of that computer that the hotspot may use, by its Tailscale address; everything else on it, your other Tailscale
devices and your home network stay closed. Each run sets the ports anew: without `--open` none is open.
If several computers offer themselves as an exit node, add the name of one: `home nas --open 8096`.
Then, on Tailscale's site, choose *Disable key expiry* for the machine `qin`: otherwise it asks to sign in again in half a year. If the phone is lost, remove `qin` there.

- When home does not answer, the hotspot has no internet, and the screen says that home is silent. Nothing goes past it by itself. *Share
  without home* does it by your key, and stays so until *Share through home*.
- Names are answered but no site opens? If that computer runs Docker, Docker drops what the exit node forwards. Allow it there
  (`eth0` is its way to the internet; the rules last until a reboot):
  `iptables -I DOCKER-USER -i tailscale0 -o eth0 -j ACCEPT` and
  `iptables -I DOCKER-USER -i eth0 -o tailscale0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT`.
- The phone itself does not go through home, only the devices on its hotspot.
- The speed is not above what your home line sends. The traffic is that of the phone, a little more than without it.

`./uninstall.sh` removes the menus and puts back the settings that were there. Apps
stay, because their data would go too; only our own *Mac*, which keeps none, is removed. Games and saves stay. `--tools` or `--games`
takes off one part and leaves the other.

### What one command cannot do

- **Root.** Unlocking the bootloader **wipes the phone**, may void the warranty and,
  done wrong, may leave it not starting. It is not part of this project and is at your
  own risk; do it first, or not at all.
- **Taps that are yours.** Magisk asks whether to give root to Shell and to Termux.
  Google Play Protect may stop Termux as an app made for an older Android. The
  installer turns neither off and waits for your choice.
- **Your devices.** IR remotes, permissions of each app, accounts.
- **Games.** None are here: you add your own `.jar` files ([docs/GAMES.md](docs/GAMES.md)).

### Without root

| Works | Needs root |
|---|---|
| all the apps, `qt`, Private DNS | Termux opening by itself after a reboot |
| the start screen when you open Termux | keeping the screen upright in it: on its side the keys may not reach it |
| IR remotes on the touch screen, in IR Blaster | IR remotes on the phone's own keys |
| | `backup` of IR remotes and the home screen, the USB stick, the Wi-Fi router |
| J2ME Loader and four screen profiles | the games menu, settings made for each game, copies of saves |

Tested on one phone, which has root. The installer has not been run on a phone
without it, nor on a second one.

## Using it

| Task | How |
|---|---|
| **TV / receiver / AC remote** | Start screen → *Remote* → aim at the device from 1–3 m. Arrows and OK are the TV's, the receiver's volume or the air conditioner's temperature; a digit is power, source, mute and so on, as the screen says; `7` is the next remote, held down it is the list. Works offline. The remotes themselves are added once, in IR Blaster → *Remotes*; how, and which kinds the keys can use: [docs/IR.md](docs/IR.md). |
| **Mac remote** | Start screen → *Remote* → *Mac*. Over Bluetooth: arrows, OK is Enter, Back is Esc, `*` and `#` are the volume. It needs the app from `mac-remote/`, see [docs/IR.md](docs/IR.md). |
| **"Mute every TV" (office)** | IR Blaster → *Macros* → run the mute macro; it replays dozens of brand mute codes in sequence. Built from a universal TV remote — see [docs/IR.md](docs/IR.md). |
| **Network / DNS / site check** | Termux → `qt` → `1` this phone's address, ping of the router and the internet, DNS — nothing to type; `2` DNS records, `3` HTTP status/time/IP/headers, `4` traceroute. Every request has a time limit: 2 s a ping reply, 1 s a hop, 5 s a DNS query, 10 s an HTTP request. |
| **Files & data** | `qt` → `6` SHA-256 + MD5 of a file, `7` base64 / hex, `8` pretty-print JSON (a file is picked from a list), `9` Android version, free space and memory, `s` SSH to your own host. Also `zip`, `jq`, `ssh`. |
| **Who's on my LAN / open ports** | `qt` → `5` nmap: choose this network, see who answers, then the top-100 ports of the host you pick. **Your own / work network only.** |
| **What my apps phone home to** | PCAPdroid — a local VPN on this phone only; shows which app talks to which host. |
| **Wi-Fi around me** | WiFiAnalyzer — channels, signal, congestion. |
| **QR / barcodes** | Binary Eye — offline, also generates codes. Does not auto-open links. |
| **Notes** | Markor — plain `.md` files, offline. |
| **USB stick for a computer** | Start screen → *USB stick* → connect the cable. The computer reads and writes; eject it there, and the files are on the phone in the folder `USB`. Needs root. |
| **Internet for other devices** | Start screen → *Wi-Fi router* → *Switch on*. The screen says how many devices are on it and whether there is internet. Needs root. |
| **Serial port (your boards)** | USB-UART adapter via OTG → Simple USB Terminal → pick device, set baud. 3.3/5 V TTL on your own hardware only. |
| **Find My / AirTag tracking** | AirGuard — scans for Apple Find My tags and warns if a stranger's tag follows you. |
| **BLE devices** | BLE Radar — nearby Bluetooth LE devices, signal, vendor. Your own devices only. |
| **Car diagnostics (OBD-II)** | Wi-Fi OBD adapter → AndrOBD → *Network* → adapter's address/port → read DTCs and live data. Don't clear codes without reason. |
| **GPS satellites** | GPSTest — visible satellites, accuracy, time to fix. Needs a view of the sky. |
| **Java games** | Start screen → *Games* → a game → OK. Settings, saves, the mode of a console: [docs/GAMES.md](docs/GAMES.md). The menu needs root. |

## The scripts

`qin.sh` runs on the computer (for the games it is `games.sh`: [docs/GAMES.md](docs/GAMES.md#from-the-computer)); it never flashes, resets, uninstalls others' apps or changes
security settings, and copies no secrets.

```sh
scripts/qin.sh check              # read-only: is everything in place?
scripts/qin.sh backup             # copy settings into backup/<date>/ (git-ignored)
scripts/qin.sh restore-launcher [--apply]  # home-screen layout from config/launcher_4_by_4.db (docs/ROLLBACK.md)
scripts/qin.sh home               # the Wi-Fi router goes through your home, by Tailscale
scripts/qin.sh start install      # the start screen alone (start remove)
```

### The start screen

The phone asks what it is for today. After a reboot (with root) Termux opens by
itself, one key for each line:

1. **Games**: the [games menu](docs/GAMES.md).
2. **Tools**: `qt`.
3. **Remote**: TVs, receivers and air conditioners by the phone's keys.
4. **USB stick**: a disk for any computer.
5. **Wi-Fi router**: the internet of the SIM card, or of a hotel's Wi-Fi, for other devices.
6. **Plain Android**: the usual home screen.
7. **Command line**: Termux as it was.

What is not installed is not in the list, and the digits move up. A digit is
enough, or arrows and OK. The same screen comes up whenever you open Termux. The
launcher is not replaced: the Home key always leads to it, and it is what you see if
anything here fails. With a screen lock, unlock the phone first. Waking the phone
from sleep changes nothing: you see what was open.

Arrows and OK are the quietest: after a digit the T9 keyboard shows up for about a
second. Root is asked for once each time the screen opens, and Magisk says so once;
to silence that too, switch the notice off in Magisk → Superuser → Termux. Root for
Termux is root for everything you run in it.

While the screen is open it stays upright; your rotation setting comes back when it
closes, or after five minutes without a key. The on-screen keyboard is put away: tap
the terminal to bring it up.

The rows of on-screen keys under the terminal (ESC, CTRL, arrows) are off: everything in
the menus is done with the phone's own keys. To have them back, for the command line for
example, delete the line `extra-keys = []` in `~/.termux/termux.properties` and run
`termux-reload-settings`; the installer will not take them away again.
Rows you had set up before are kept in `~/.config/qin-f22pro/extra-keys`.

The letters in Termux are bigger than its own: 32 instead of 22. Pinch the terminal to
make them larger still. Made smaller, they are 32 again after a restart of a phone with
root; without root, after another run of the installer, or pinch them back. The Back key
leads one step back in a menu; for that it is Escape in Termux.

**USB stick** (`qin-usb`, needs root). The first time it asks for a size, and the disk takes
that space from the phone at once. After that, choosing the line gives the disk to the
computer: connect the cable, and it is an ordinary USB stick, FAT32, for reading and writing.
Nothing is installed on the computer, and it sees neither the phone's other files nor adb.
Done, eject it there: the phone checks the disk, puts its usual USB back and shows the files in
the folder `USB` of its storage. To give the disk away again, choose the line again.

- The disk has one side at a time, and the screen says which: while the computer has it, the
  folder on the phone is empty and takes no files.
- It also comes back when the cable is out, when you switch it off on the phone, after a
  restart, and after five minutes in which no computer came. Eject first, as with any stick:
  otherwise a file that was still being written may be lost.
- The computer does not see it: try another cable first. Many only charge, and with one of those the phone
  vibrates and charges, and nothing else happens. Many computers have only USB-A ports.
- In Windows eject it from the right-click menu of the disk in Explorer.
- Tried with macOS, Windows 10 and Linux: files both ways, SHA-256 compared. Not tried: TVs, car radios,
  starting a computer from a boot image.
- One file is at most 4 GB: that is FAT32, which Windows, macOS, Linux and most TVs read.
- A computer that forbids USB sticks forbids this one too.
- An `.iso` or `.img` in the folder `ISO` of the phone's storage adds the line *Boot image*:
  the computer gets it read-only, to start or install a system from. An `.iso` that cannot start from a
  disk is shown as a CD; macOS does not read that one.

**Digits held down** (needs root). On Android's home screen hold a digit for a second: **1** the torch, **2** the
remote, **3** the Wi-Fi router. A short press dials, as before. The dialer flashes by when the digit is let go: the home
screen of the phone opens it itself. Other digits and actions go into the file `/data/adb/qin-start/keys`, one per line,
for example `5 org.telegram.messenger`, `4 qin-usb` or `1 -` (nothing on 1); no restart is needed.

**Wi-Fi router** (`qin-router`, needs root). It shares the internet of the phone: the SIM card's, or
that of the Wi-Fi the phone is in. The name and the password are those of Android's hotspot:
Settings → Network & internet → Hotspot & tethering. **Change the password there first**: the one
from the factory may be the same on other phones; the screen says so while it is in use.

- It stays on until you switch it off, also with nobody on it and with the screen dark, and comes back
  after a restart. The phone does not sleep meanwhile, so the battery goes faster.
- Every second it looks whether the hotspot is there, and with somebody on it, every five seconds whether the
  internet answers. A fallen hotspot is on the air again in two or three seconds; *Breaks* says what fell, when and for how long.
- A device may leave for another network it knows while the hotspot is down, and stay there: iPhones do. Switch *Auto-Join*
  off for that network on the device if it should not.
- **In a hotel**: join its Wi-Fi on the phone, then switch the router on. Your devices see the network they know. If
  that Wi-Fi asks to sign in, the screen says so and its first line opens the page; without a VPN the page opens
  on your other devices too. One sign-in is enough for all; when it runs out, the screen says it again.
- Whose internet it shares is decided when you switch it on, and is on the screen. In a Wi-Fi: only Wi-Fi, this
  one or another that the phone knows and joins later. Mobile data is off meanwhile, airplane mode stays as it is, and a
  Wi-Fi that is gone is waited for, so nothing is spent in roaming. To share the SIM card, switch the router off, leave the
  Wi-Fi and switch it on again: then airplane mode goes off and mobile data on.
  Switching the router off puts both back.
- **Through home**: with [Tailscale](https://tailscale.com) every device on the hotspot goes to the internet through a computer
  at home, though it has no Tailscale itself: a console, a TV, a guest's phone. Set it up below.
- It gives IPv4 only. The names of sites are asked from Cloudflare (`1.1.1.1`), whatever the device has set; through
  home, from that computer; in a Wi-Fi without a VPN, from the server of that Wi-Fi, because only that one knows the sign-in page. The watch pings `1.1.1.1`,
  and in a Wi-Fi asks Cloudflare for an empty page.
- With the app [AmneziaWG](https://github.com/amnezia-vpn/amneziawg-android), a tunnel in it and *Allow
  remote control apps* on in its settings, the devices go out only through that VPN; when it is down they have no
  internet, and nothing goes past it. Of several tunnels it takes the one that is up, or the first by name; a silent one is
  restarted only if it is the only one, otherwise the screen asks you to choose another in AmneziaWG. This part has been tested without a phone only.

**`qt`** lives on the phone at `$PREFIX/bin/qt` in Termux. Everything in it is done with
the phone's keys: arrows and OK, or the digit of a line; Back leads one step back and
stops a check that takes too long; long text is read with the arrows. Only names and
addresses are typed: `#` switches letters and digits of the T9 keyboard, and a dot is `1`
among letters and `*` among digits. For files Termux asks Android for access the first
time you need one.

No root, no listening services, every network call has a timeout.
It speaks English, or Russian when the locale is Russian (`LC_ALL`,
`LC_MESSAGES` or `LANG` starting with `ru`). To pick the language whatever the
locale:

```sh
QT_LANG=ru qt                           # this run only
echo 'export QT_LANG=ru' >> ~/.bashrc   # every run; QT_LANG=en forces English
```

## Rolling it back

Every change the setup makes is reversible and documented in
**[docs/ROLLBACK.md](docs/ROLLBACK.md)**: what `uninstall.sh` does, and by hand the
apps, the home-screen layout the USB stick and the Wi-Fi router.

Outside the phone and this repository there is one thing: the project
`morgunovtech_qin-f22pro-toolkit` in SonarQube Cloud (automatic analysis, no token
here) with its GitHub App. To remove it, delete the project on sonarcloud.io and take
the repository out of the app's installation.

## What is intentionally *not* here, and why

- **No firmware images / partition dumps.** They are device-unique and contain
  IMEI, calibration, and keys. Keep your own backup private.
- **No games.** You add your own `.jar` files.
- **No app binaries (APKs).** Not ours to redistribute — download from source
  and verify (see [docs/APPS.md](docs/APPS.md)).
- **No device identifiers, logs, or acceptance screenshots.** They identify a
  specific handset.
- **No IR code databases.** They are GPL-3.0 third-party data; sources and
  upstream commits are in [docs/IR.md](docs/IR.md).

## Credits

Built on the work of the Termux, WiFiAnalyzer, Binary Eye, Markor, Syncthing,
GPSTest, AndrOBD, PCAPdroid, AirGuard, BLE Radar, IR Blaster, Simple USB Terminal,
J2ME Loader, Magisk, Flipper Zero, and Flipper-IRDB projects. See
[docs/APPS.md](docs/APPS.md) and [docs/IR.md](docs/IR.md) for links and licenses.

---
Built by [Semyon Morgunov](https://s.morgunov.tech) with Claude Code as pair programmer. Not affiliated with Duoqin.
