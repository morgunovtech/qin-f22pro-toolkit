# Rollback — undo every change

Everything this setup does is reversible. Run the `adb` commands from a
computer with the phone connected (USB debugging on).

## One command

`./uninstall.sh` removes `qt`, `qin-remote`, `qin-usb`, `qin-router`, the app *Mac*, the start screen and its script in `/data/adb`, and
puts back the settings of Termux, the rotation and Private DNS as they were before the
first install. If the games project is installed too, the start screen stays with it.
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

IR Blaster (`org.nslabs.ir_blaster`) and Magisk may have been there before — remove only if you added them.

## Termux packages and the `qt` menu

- Packages added: `openssh dnsutils jq traceroute zip unzip nmap`. Remove in
  Termux: `pkg uninstall openssh dnsutils jq traceroute zip unzip nmap`.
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

Games: `docs/ROLLBACK.md` of
[ultimate-java-gaming-machine](https://github.com/morgunovtech/ultimate-java-gaming-machine).

## Settings touched during setup

- **Private DNS** with `--dns` is set to `hostname` / `dns.adguard-dns.com`. Turn off:
  `adb shell settings put global private_dns_mode off && adb shell settings delete global private_dns_specifier`.
- **`stay_on_while_plugged_in`** was returned to `0`.
- **USB debugging** — turn it off yourself: Settings → Developer options → USB
  debugging.
