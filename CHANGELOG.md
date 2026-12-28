# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

## [3.0.1] — 2026-12-28

### Fixed
- Two games menus, the first closing while the second opens: the phone's settings no longer come back under the second, and one that waits for the other in vain leaves its work alone instead of doing it in the middle of somebody else's.
- Control characters in the name of a game do not reach the terminal, on the phone and on the computer.
- A game is said to have ended with an error only when its report has been put away, so one report is not told twice.
- `./install.sh` says so if a setting changed for a game has not come back before the games mode is replaced. It comes back later by itself.

## [3.0.0] — 2026-12-28

### Changed
- The menu and the settings for Java games are here again: Ultimate Java Gaming Machine is a part of this project, described in
  [docs/GAMES.md](docs/GAMES.md). The games themselves are not: you bring your own. Its own repository no longer changes; what changed there between 2026-12-25 and now, versions
  1.0.0–1.2.3, is in [its changelog](https://github.com/morgunovtech/ultimate-java-gaming-machine/blob/main/CHANGELOG.md).
- **`./install.sh` installs the games too.** `--tools` is what it did before, `--games` is the games alone; `./uninstall.sh`
  takes the same words, and without them it takes off both. On a phone that has both already nothing changes: menus, settings, games and saves stay.

### Added
- `scripts/games.sh`: check, copies, settings and frame rates of the games, as in the former repository.

### Fixed
- Taking off the games after `start remove` broke the remote, the USB stick and the Wi-Fi router: files they read went too.
- `scripts/games.sh set` without `--apply` changed nothing in the games, but replaced the files the menu reads. Now it leaves them alone.
- Taking off the games that stopped half-way let the emulator ask about sending reports again, though the menu stayed.
- On a phone that has lost its root, taking off said "0 failed" and left most of it behind. Now it takes nothing off and says why.
- Taking off one part made the other forget which apps and packages the installer had added.
- `scripts/qin.sh home` run again and failed, for instance with a misspelt name of the computer, left the hotspot without internet:
  Tailscale forgot the computer at home that worked. Now it keeps it.

## [2.9.0] — 2026-12-28

### Added
- *Wi-Fi router* through home, by Tailscale (`scripts/qin.sh home`): every device on the hotspot goes to the internet through your
  computer at home, asks it about names, and reaches the services on it whose ports you opened; the rest of that computer, your
  other Tailscale devices and the home network are closed to them. The devices themselves need nothing.
- When home is silent nothing goes past it, and the screen says so; *Share without home* and *Share through home* switch by your key.
  Tailscale that died is started again.

### Fixed
- The Wi-Fi router could hang for good when one of its processes ended just while it was looked at, for instance after a restart.

## [2.8.0] — 2026-12-28

### Added
- Digits held down on Android's home screen: 1 the torch, 2 the remote, 3 the Wi-Fi router, without opening Termux first.
  The file `/data/adb/qin-start/keys` changes them.

## [2.7.0] — 2026-12-27

### Added
- *Wi-Fi router* in a hotel: switched on in somebody's Wi-Fi, it shares Wi-Fi and never the SIM card. Mobile data is off
  meanwhile, airplane mode is left as it is, and a Wi-Fi that is gone is waited for, looked for and joined again.
- A Wi-Fi that asks to sign in, at first or again later, is named on the screen, with a line that opens the page. Without a VPN the page
  opens on the devices of the hotspot too.
- The screen says whose internet it shares: of the Wi-Fi or of the SIM card.

### Fixed
- The hotspot no longer goes off for a moment after every ten minutes with nobody on it: it is started the way Android's own
  switch does it. If it does not start, the next try is in 2.4 GHz.
- Switched off, the router gives back Wi-Fi that was on in airplane mode; it used to stay off.
- With several tunnels in AmneziaWG and a silent one the screen said "connecting", though the router leaves that one alone:
  now it asks to choose another.

### Changed
- Docs of the USB stick: tried with Windows 10 and Linux too; what to do when a computer does not see it;
  when not to delete its disk.

## [2.6.0] — 2026-12-27

### Added
- *Wi-Fi router* on the start screen (`qin-router`): the phone gives its internet to other devices by Wi-Fi, with
  the name and the password from Android's settings. A watch looks after it: the hotspot and mobile data that fell are put up
  again, and *Breaks* on its screen says when and for how long. It does not switch itself off with nobody on it, comes back after
  a restart if it was on, and gives airplane mode and mobile data back when it is switched off. Needs root.
- With a tunnel in the app AmneziaWG the hotspot goes out only through it, never past it. Not tried on a phone yet.

### Changed
- `QIN_SHARED` is 6: the start screen has one more line, and the digit `7`.

## [2.5.0] — 2026-12-27

### Added
- *USB stick* on the start screen (`qin-usb`): the phone is a disk that a computer reads and
  writes, without a driver. The files are in the folder `USB` on the phone. The disk has one side at a
  time, and the screen says which; ejected on the computer, or with the cable out, it comes back to the phone by itself,
  is checked, and the usual USB returns. Needs root.
- *Boot image* there: an `.iso` or `.img` from the folder `ISO`, read-only, to start a computer from.

### Changed
- `QIN_SHARED` is 5: the start screen has one more line.

### Removed
- The notes about a separate Magisk module for USB mass storage: the line above does its work.

## [2.4.0] — 2026-12-27

### Added
- *Remote* on the start screen (`qin-remote`): TVs, receivers and air conditioners by the
  phone's own keys. The arrows and OK are the TV's, the receiver's volume or the air
  conditioner's temperature; the volume runs while its key is held. It uses the remotes already
  set up in IR Blaster. Needs root.
- `7` goes to the next remote at once, held down it shows the list. Remotes of the same
  name are one remote, and *TV: Bedroom* and *TV: Living room* are one line of the list.
- *Remote* keeps the state of a Midea air conditioner and shows it: degrees, mode, speed. Such a
  conditioner is told its whole state every time, so recorded buttons only repeat one state.
- *Mac* in the same list: a Mac over Bluetooth by the phone's keys (arrows, Enter, Esc, volume, play,
  brightness). Paired once, it turns Bluetooth on and connects by itself. It is a small app of this
  project, built from source by `mac-remote/build.sh`.

### Changed
- `QIN_SHARED` is 4: the start screen has one more line.

## [2.3.0] — 2026-12-27

### Changed
- `QIN_SHARED` is 3: the start screen, its script for the start of the phone and the
  installer's size of letters have changed.

### Fixed
- The start screen fits above the T9 keyboard, which stays open when Termux has no root:
  its first lines were out of sight.
- Letters made smaller by an accidental pinch are 32 again after an install, and with
  root after a restart of the phone. A larger size, or one chosen before the first install, stays.

## [2.2.0] — 2026-12-27

### Changed
- `qt` is a list for arrows and OK, like the start screen. A digit still opens its line, now
  at once, and the T9 keyboard no longer stays over half of the screen after it. OK with
  nothing typed used to close the menu.
- Network check and scan ask for no address: the phone knows its own and the router's. The
  scan shows who is on the network as a list, and OK on a host shows its open ports.
- A file is chosen from a list, not typed as a path; `qt` asks Android for access to files itself.
- A dot in an address: `1` among letters, `*` among digits. There was no practical way to type an IP.
- Long text is read with the arrows, and Back stops a check that takes too long.

### Fixed
- JSON could not be left from the phone's keys: it waited for Ctrl+D.
- No network, a name that does not exist and a site that does not answer are said in words;
  DNS used to show four empty headings.
- A long redirect address pushed the status code of a website off the screen.
- Text that is not Base64 is said to be so; what was decoded cannot confuse the terminal.

## [2.1.2] — 2026-12-25

### Fixed
- `qt`: Base64 could not decode from the phone's keys: the T9 keyboard sends a letter for 2.
- `qt`: Back pressed twice in a row did nothing, and once it took a second.

## [2.1.1] — 2026-12-25

### Fixed
- `qt`: Back at a question leads to the menu everywhere, without one more Enter; in Base64 it went on to the next question.
- After an uninstall that leaves the games project, the note names all the settings of Termux that stay.

## [2.1.0] — 2026-12-25

### Changed
- The two rows of on-screen keys (ESC, CTRL, arrows) under the Termux terminal are gone:
  the phone has real keys, and the menus get the room. Rows you had set up yourself come
  back with `./uninstall.sh`; how to have them back without it is in the README.
- Bigger letters in Termux: 32 instead of 22 on this screen. A size you chose yourself stays.
- The Back key leads one step back in a menu. It used to close Termux and leave you on
  Android's home screen.

### Fixed
- `qt` did not know a digit when the T9 keyboard sent its letter twice ("no menu item ww").

## [2.0.0] — 2026-12-25

### Added
- `./install.sh`: one command checks the phone, downloads the apps from their own sources
  (a file with another SHA-256 is refused), installs them, `qt` and the start screen,
  and says what is left for you. `./uninstall.sh` takes it off and puts settings back.
- The start screen works without the games menu and without root, and lists only what
  is installed.

### Changed
- Java games moved to a project of their own,
  [ultimate-java-gaming-machine](https://github.com/morgunovtech/ultimate-java-gaming-machine):
  `games`, `menu`, `saves` and `bench` of `qin.sh`, the profiles, filters and
  `docs/J2ME.md`. If you use them, run `install.sh` there too: the games menu of 1.5.0
  does not work with the new start screen.
- `restore` and the `apk/` folder are gone: `install` does their work.
- Private DNS is turned on only with `install --dns`.

### Fixed
- `check` no longer counts Termux:Widget, Private DNS and other options as missing.
- The link to WiFiAnalyzer led nowhere.
- The menus did not hold the screen upright: Android refused the command when it came
  through the menu's own root shell.

## [1.5.0] — 2026-12-25

### Added
- A start screen: `qin.sh start install`. After a reboot Termux opens by itself and
  one key picks games, tools (`qt`), plain Android or the command line. The usual
  launcher stays; `start remove` undoes it.
- A games menu on the phone: `qin.sh menu install`, then `games` in Termux.
  Pick a game, Classic or Neoclassic, and play, with no computer. It also makes
  copies of saved games and brings them back.

### Changed
- The settings of J2ME games are decided in one script, `scripts/j2me-set.sh`, for
  the menu and for `qin.sh games`. It runs on the phone, so `qin.sh games` now needs
  root, and `jq` and `unzip` in Termux.

### Fixed
- `qt` takes a short press of a digit key: the T9 keyboard sends the first letter on
  it (`a` for 2), and the menu answered that there is no such item.
- `saves restore`: saves left by a restore that was cut off are kept and named
  instead of being deleted, and it stops at the first game that fails.

## [1.4.0] — 2026-12-24

### Added
- `qin.sh games --neo --apply`: neoclassic mode, a smoother picture at no
  cost in speed; `--classic --apply` takes it away.
- `qin.sh saves`: `install` puts a script on the phone that copies game saves by
  itself a minute or two after a game; `now`, a list of copies, and `restore`
  for all games or one.
- `docs/J2ME.md`: what the filters cost, why the music stays standard, and 30 more
  games run.

## [1.3.0] — 2026-12-24

### Added
- `docs/J2ME.md`: 22 more games of different genres run on the phone, with how far
  each was played, frames and load; two builds that do not work.

### Changed
- `qin.sh games` reads the size from Sony Ericsson's `SEMC-Screen-Size` too, and
  gives a new game of unknown size 240×320 instead of leaving it without
  settings. Of 22 new games only one used to be recognised.
- App versions and hashes: AndrOBD 3.0.2, GPSTest 3.11.0, Binary Eye 1.77.4,
  AirGuard 3.1.4, Syncthing-Fork 2.2.0.2 (its source is now
  `researchxxl/syncthing-android`, as F-Droid lists it).

### Fixed
- `qin.sh games` did not keep games upright: they turned with the phone, away
  from the keypad. Run `scripts/qin.sh games --apply` again to fix yours.
- `docs/J2ME.md` said that Stalker missed key presses in the other drawing modes.
  The test pressed keys for an instant, shorter than a frame; the claim is gone.

## [1.2.0] — 2026-12-24

### Added
- `qin.sh games [--apply]`: sets up J2ME Loader for each installed game — the size
  from the game's own files or `config/j2me-games.tsv`, full screen, upright
  unless the game asks for landscape, OpenGL, at most 30 frames per second. The
  previous settings are saved in `backup/`.
- `qin.sh bench [seconds]`: frames per second and processor load of the J2ME game
  on the screen.
- `docs/J2ME.md`: the measurements behind these settings.

### Changed
- J2ME Loader profiles limit games to 30 frames per second: half the processor
  load of no limit in a 3D game.

## [1.1.1] — 2026-12-19

### Fixed
- `qt`: the «-- who is on …» and «-- open ports on …» lines of the network
  scan were never printed (`printf` read the leading `--` as an option).
- `qt`: a network scan whose `nmap` is missing or runs out of time says so
  instead of «no open ports among the top 100», and a host that did not answer
  is named as such instead of having no open ports.
- `qin.sh backup`: a copy that fails (no root, `run-as` refused, `adb pull`
  failed) is reported and counted instead of passing in silence, and its empty
  file is no longer left in the backup and in `SHA256SUMS`.
- `qin.sh restore-launcher` refuses an empty `config/launcher_4_by_4.db` (as
  an older failed backup could leave) instead of writing it over the home
  screen.
- `qin.sh restore --apply`: a failed command is reported and counted; a failed
  `adb install` no longer reads «no APK here».
- `qin.sh restore`: the folder owner read from the phone goes into the root
  shell only as `uid:gid` digits, and comes from the app's `files/` folder when
  `templates/` is not there yet (it used to be an empty `chown`).
- `qin.sh check`, `backup`, `restore` and `restore-launcher` exit non-zero when
  something is missing or failed; the usage text no longer ends in `set -u` and
  prints when the script is called from another folder.
- Docs: `docs/ROLLBACK*.md` name the file `restore-launcher` reads
  (`config/launcher_4_by_4.db`, not `.orig.db`) and where `backup` saves it;
  README and README.ru list `restore-launcher` and `LC_MESSAGES`; README.ru
  links the Russian rollback page.
- CI: the workflow's token is read-only by default (`permissions: contents: read`).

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
