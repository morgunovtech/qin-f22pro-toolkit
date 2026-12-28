# Ultimate Java Gaming Machine

Turn a **Duoqin Qin F22 Pro** (a cheap Android 12 phone with a keypad and a D-pad) into
a console for **Java games of the 2000s**: one command installs the emulator, a games
menu that needs no computer, settings that measured best for each game, and automatic
copies of saved games.

The games part of [Qin F22 Pro — digital multitool](../README.md) · 🇷🇺 [По-русски](GAMES.ru.md)

> **No games are here**, and none are downloaded. You add your own `.jar` files.

## Install

`./install.sh` of this project installs the games together with the tools; for the games alone:

```sh
git clone https://github.com/morgunovtech/qin-f22pro-toolkit && cd qin-f22pro-toolkit && ./install.sh --games
```

What you need and what the installer checks is in the [README](../README.md#install). This part
downloads J2ME Loader and Termux, adds four screen profiles, the games menu, the copies of saves
and the start screen. Profiles you already have are left as they are. With `--no-start` Termux
opens with its command line as before, and `games` starts the menu.

`./uninstall.sh --games` takes it off and leaves the tools. Every game gets back the settings it had
before; today's ones go into an archive in `Documents`. J2ME Loader, your games and your saves
are never removed.

- **Games are yours to add.** Put your `.jar` files into Download, then J2ME Loader → **+**.
- **Without root** you get J2ME Loader and the four profiles: pick one when you add a game. The
  menu, the settings made for each game, the smoother picture and the copies of saves need root.

## Playing

Turn the phone on → **1 Games** (or `games` in Termux) → a game → OK. The mode of the
game under the cursor stands below the title; `*` or `#` changes it:

- **Classic** — full screen, upright, set for speed.
- **Neoclassic** — the same with the stair-steps of drawn pictures rounded; 3D games get
  plain smoothing. It does not make games faster.

Every game keeps its mode. The first line of the list starts the last game again, or leads
back to the one that is still open. Another game closes the open one, so the phone asks
first. Leave a game, and you are back in the list. In the list a digit goes to the next game that begins with a letter of that
key, left and right turn pages, 0 leads to the top, Back leaves. **Saved games** in the
same menu makes a copy, or brings back one game or all of them.

The phone decides the settings when you start a game:

- **size** — from the game's manifest or its full-screen pictures, or from
  [config/j2me-games.tsv](../config/j2me-games.tsv) for games whose files do not tell. If
  neither helps, a new game gets 240×320, the usual one: look at the picture. A game
  that already has settings keeps its size;
- **full screen** — the picture fills the screen, even if that stretches it;
- **upright** — on its side only when the game's manifest asks for landscape;
- **speed** — OpenGL drawing and at most 30 frames per second.

What was measured, and 52 games that were run: [J2ME.md](J2ME.md). To keep your
own values for a game, change its line in `config/j2me-games.tsv`, or add one if it has none, and run
`./install.sh --games` again.
Settings the menu replaced are kept on the phone (`/data/adb/j2me-menu/state/previous`).

While the menu is open the screen stays upright, because on its side Termux loses the
keys; your rotation setting comes back when the menu closes, when another app is on the
screen, or after five minutes without a key.

### The games mode

While the list or a game is on the screen, the phone behaves like a console:

- no notification pops up over the game; it waits in the shade. Calls and alarms come
  through. "Do not disturb" is switched on only if yours lets every caller, alarms and
  media sound through;
- brightness stays as it was when you came in: the automatic one is off;
- T9 is off in the list, where digits are digits, and on in a game, where names are typed;
- in a game the screen stays on for half an hour without a key;
- a game that fails brings you back to the list, and the list says so. The emulator does
  not ask to send a report, and sends none; the last one is on the phone,
  `/data/adb/j2me-menu/state/last-error`.

Your settings come back about three seconds after you go elsewhere, at once when you leave
the menu, and after a reboot if the phone went down during a game. What you change yourself
meanwhile stays.

### Copies of saved games

When saved games changed, the phone writes a copy to `Documents/j2me-saves` a minute or so
after you leave the game (ten at most, not counting the time it sleeps) and keeps the last
20. They stay on the phone unless you sync that folder. A restore first copies what is
there now, so it can be undone; it never removes the saves of a game that is not in the
copy.

### Keys

The same in all four profiles: **OK** = fire, **left soft key** = the game's menu, **right
soft key** = back, **CALL** = the emulator's menu, digits, `*` and `#` as they are.

| Profile | For games | Screen |
|---|---|---|
| `QinQVGA` | 240×320 | ×2, centered |
| `Qin176x220` | 176×220 (Nokia S40) | ×3 |
| `Qin128x160` | 128×160 | ×4 |
| `Qin320x240` | 320×240 landscape | ×2 |

## From the computer

```sh
scripts/games.sh check                 # read-only: are the apps, profiles and menus in place? (copies of saves: games.sh saves)
scripts/games.sh backup                # settings and saved games into backup/<date>/ (git-ignored)
scripts/games.sh set [--neo] [--apply] # settings of every game at once (dry-run unless --apply); --classic takes the filters off
scripts/games.sh saves                 # list the copies; saves now | saves restore FILE [GAME]
scripts/games.sh bench [seconds]       # frames per second and processor load of the game on screen now
scripts/games.sh start remove          # Termux opens with its command line again
```

They never flash, reset, uninstall apps or change security settings.

## What it leaves on the phone

| Where | What it leaves |
|---|---|
| Termux | `games`, `qin-start`, `qin-root.sh` in `$PREFIX/bin`, a line in `~/.bashrc`, five settings |
| `/data/adb` | `j2me-menu`, `j2me-saves`, `j2me-mode`, `qin-start`, three scripts in `service.d` |
| J2ME Loader | profiles `Qin…`, filters `shaders/qin*`, settings of games; its window about errors and the sending of reports are off |

Nothing is created outside the phone: no accounts, servers or keys. By hand:
[ROLLBACK.md](ROLLBACK.md#games).

## Credits

[J2ME Loader](https://github.com/nikita36078/J2ME-Loader),
[Termux](https://github.com/termux/termux-app) and
[Magisk](https://github.com/topjohnwu/Magisk) do the real work.
