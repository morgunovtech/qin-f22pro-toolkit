# Rollback — undo every change

Everything this setup does is reversible. Run the `adb` commands from a
computer with the phone connected (USB debugging on).

## One command

`./uninstall.sh` takes off [the games](#games), then removes `qt`, `qin-remote`, `qin-usb`, `qin-router`, the app *Mac*, the start screen and its script in `/data/adb`, and
puts back the settings of Termux, the rotation and Private DNS as they were before the
first install. With `--tools` the games stay, and the start screen with them, if they were installed with it.
The other apps and the Termux packages stay; the command names those the installer added.

If the start screen came from version 1.5.0 or older, no record of earlier Termux
settings exists: the two lines it had added are removed.

## Apps

Each app is a normal install; remove with `adb uninstall <package>`:

| App | Package |
|---|---|
| Termux | `com.termux` |
| WiFiAnalyzer | `com.vrem.wifianalyzer` |
| Binary Eye | `de.markusfisch.android.binaryeye` |
| Markor | `net.gsantner.markor` |
| Syncthing-Fork | `com.github.catfriend1.syncthingfork` |
| Simple USB Terminal | `de.kai_morich.simple_usb_terminal` |
| GPSTest | `com.android.gpstest` |
| AndrOBD | `com.fr3ts0n.ecu.gui.androbd` |
| PCAPdroid | `com.emanuelef.remote_capture` |
| AirGuard | `de.seemoo.at_tracking_detection` |
| BLE Radar | `f.cking.software` |
| J2ME Loader: **your games and saves go with it** | `ru.playsoftware.j2meloader` |

IR Blaster (`org.nslabs.ir_blaster`) and Magisk may have been there before — remove only if you added them.

## Termux packages and the `qt` menu

- Packages added: `openssh dnsutils jq traceroute zip unzip nmap`, and `dialog` for the games. Remove in
  Termux: `pkg uninstall openssh dnsutils jq traceroute zip unzip nmap dialog`.
- `qt` lives at `$PREFIX/bin/qt`. Remove: `rm $PREFIX/bin/qt` and delete the
  `qt — …` line (and `export QT_LANG=…`, if you added it) from `~/.bashrc`.
- No `sshd` is ever started or enabled by this setup.

## Home-screen layout

The tools were moved into the first two rows of a 4×4 launcher. To restore your
own layout, re-apply a launcher database you exported earlier:

```sh
# with your own saved launcher DB copied to config/launcher_4_by_4.db
# (scripts/qin.sh backup saves it as backup/<date>/launcher_4_by_4.db)
scripts/qin.sh restore-launcher --apply
```

The script stops the launcher, writes the file, and fixes owner and SELinux
label. (The launcher database is device-/owner-specific and is **not** shipped
in this repo — export your own before changing the layout.)

## USB stick

`uninstall.sh` takes the line and its script off the phone and leaves the disk, because your files
are on it: until the phone restarts they are in the folder `USB`. Copy what you need.

**The folder `USB` is empty, or `uninstall.sh` said that your files are only on the disk?** Do not delete it
yet: run `install.sh` again, choose *USB stick* and copy the files on a computer.

Only when you have the files, delete the disk:

```sh
adb shell su -c 'rm -r /data/adb/qin-usb'
```

The space is free after a restart of the phone. A disk of another size: copy the files off it, delete it with
the line above, restart the phone and choose *USB stick* again.

The usual USB (files, adb) does not come back: restart the phone. The mode does not outlive a restart.

## Wi-Fi router

`uninstall.sh` switches it off and takes it away. Switched off, it leaves nothing: airplane mode, mobile data
and the rules of the network are as before, and the name and the password in Android's settings were never
changed. By hand:

```sh
adb shell "su -c 'sh /data/adb/service.d/qin-router.sh off; rm -r /data/adb/service.d/qin-router.sh /data/adb/qin-router'"
```

With Tailscale on it (`qin.sh home`), both commands take it off the phone too, with its key. On Tailscale's site the machine `qin`
stays in the list: remove it there. To keep the router and stop using home, choose *Share without home* on its screen.

## Digits held down

`uninstall.sh` takes them away. By hand:

```sh
adb shell "su -c 'rm -f /data/adb/service.d/qin-keys.sh /data/adb/qin-start/keys; reboot'"
```

## IR remotes and macros

Remotes and macros live in the IR Blaster app's own data. Remove a remote
("More → Delete") or a macro ("Macros → Actions → delete") in the app, or
uninstall IR Blaster. IR code sources are in [IR.md](IR.md).

## Start screen by hand

- `adb shell "su -c 'cd /data/adb && rm -rf qin-start/state/open && sh qin-start/qin-screen.sh as-was && rm -r service.d/qin-start-boot.sh qin-start'"`:
  the screen turns as before, and Termux no longer opens after a reboot. Close Termux first.
- In Termux: `rm -f $PREFIX/bin/qin-start $PREFIX/bin/qin-remote $PREFIX/bin/qin-usb $PREFIX/bin/qin-router $PREFIX/bin/qin-root.sh ~/.hushlogin` (the last one
  brings back Termux's greeting; keep it if it was yours), and delete the line that ends
  with `# qin-start` from `~/.bashrc`.
- In `~/.termux/termux.properties` delete `hide-soft-keyboard-on-startup = true`,
  `disable-terminal-session-change-toast = true`, `back-key = escape` and `extra-keys = []`, unless you
  had set them yourself. What was there before is in the files `termux.properties`,
  `back-key` and `extra-keys` of `~/.config/qin-f22pro`: put those lines back.
- The size of letters: pinch the terminal.
- In Magisk → Superuser switch Termux off.

## Games

`./uninstall.sh --games` takes off the games alone and leaves the tools; without the option it does this first:

1. puts today's settings of the games, and those they replaced, into
   `Documents/j2me-settings-<date>.tar.gz`;
2. gives every game the settings it had before the first change, without our filters. A
   game first set up by the menu keeps its settings;
3. removes the filters `shaders/qin*`, and the four profiles, if you did not change them;
4. stops and removes the copies of saves. Those made stay in `Documents/j2me-saves`;
5. stops the games mode, gives back the settings it had changed, and switches the
   emulator's reports on again;
6. removes the menu, and the start screen with its settings of Termux and rotation,
   unless the tools still use it.

Without root it removes the profiles only. With root it needs `jq` in Termux, so do not remove Termux first. J2ME Loader, games and
saves stay. **Removing J2ME Loader deletes your games and saves.** `scripts/games.sh backup`
copies saves and settings, not the games: keep your `.jar` files yourself.

By hand:

- `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm /data/adb/service.d/j2me-save?.sh; ls -d /data/adb/j2me-saves/kept-* /data/adb/j2me-saves/restore/old/*'"`:
  the copies of saves. Folders it names hold saved games of an unfinished restore: move those out first. "No such file"
  means there are none. Then `adb shell "su -c 'rm -r /data/adb/j2me-saves'"`.
- `adb shell "su -c 'sh /data/adb/service.d/j2me-mode.sh off && rm -r /data/adb/service.d/j2me-mode.sh /data/adb/j2me-mode'"`:
  the games mode; its settings come back first.
- `adb shell "su -c 'sh /data/adb/j2me-menu/scripts/j2me-set.sh undo && rm -r /data/adb/j2me-menu'"`: steps 1–3, the
  emulator's reports, and then the menu's own files. If it stops, nothing is deleted: do what it says and run it again.
- In Termux: `rm $PREFIX/bin/games ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- In `/sdcard/Android/data/ru.playsoftware.j2meloader/files/` `shaders/qin*` are gone by now;
  `templates/Qin*` that are left are those you changed.

## Settings touched during setup

- **Private DNS** with `--dns` is set to `hostname` / `dns.adguard-dns.com`. Turn off:
  `adb shell settings put global private_dns_mode off && adb shell settings delete global private_dns_specifier`.
- **`stay_on_while_plugged_in`** was returned to `0`.
- **USB debugging** — turn it off yourself: Settings → Developer options → USB
  debugging.
