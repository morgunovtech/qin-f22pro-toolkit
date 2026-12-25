# Rollback — undo every change

Everything this setup does is reversible. Run the `adb` commands from a
computer with the phone connected (USB debugging on).

## Apps

Each app is a normal install; remove with `adb uninstall <package>`:

| App | Package |
|---|---|
| Termux | `com.termux` |
| Termux:Widget | `com.termux.widget` |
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

IR Blaster (`org.nslabs.ir_blaster`), J2ME Loader (`ru.playsoftware.j2meloader`)
and Magisk may have been there before — remove only if you added them.

## Termux packages and the `qt` menu

- Packages added: `openssh dnsutils jq traceroute zip unzip nmap dialog`. Remove in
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

## USB mass-storage module (optional, Magisk)

If you installed the USB-tools module:

- Downgrade/replace: `magisk --install-module <your-module>.zip`, then reboot.
- Remove completely:
  `adb shell su -c 'touch /data/adb/modules/<module>/remove'`, reboot, then
  `adb shell su -c 'rm -rf /data/adb/usbtools /data/adb/usbmode.parked'`.

## IR remotes and macros

Remotes and macros live in the IR Blaster app's own data. Remove a remote
("More → Delete") or a macro ("Macros → Actions → delete") in the app, or
uninstall IR Blaster. IR code sources are in [IR.md](IR.md).

## J2ME profiles

- The default `QinQVGA` profile was tuned. To revert a profile, push your own
  saved `config.json` back to
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/templates/<Profile>/`.
- Added profiles `Qin128x160`, `Qin176x220`, `Qin320x240` — remove the folders:
  `adb shell rm -r /sdcard/Android/data/ru.playsoftware.j2meloader/files/templates/Qin128x160`
  (and the same for the other two).

## Neoclassic mode and copies of saved games

- `qin.sh games --neo` — `scripts/qin.sh games --classic --apply` takes the filter
  off every game. The settings each run replaced are in `backup/<date>-games/`.
  The files themselves: remove `qin*` from `shaders/` in
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/`.
- `qin.sh saves install` — stop the script and remove it:
  `adb shell "su -c 'pkill -f service.d/j2me-save[s].sh; rm -r /data/adb/service.d/j2me-save?.sh /data/adb/j2me-save?'"`.
  The copies stay in `Documents/j2me-saves`; delete them yourself if you do not
  need them.

## Start screen

`scripts/qin.sh start remove`, before you remove the games menu. By hand:

- `adb shell "su -c 'rm /data/adb/service.d/qin-start-boot.sh'"`: Termux no longer
  opens after a reboot.
- In Termux: `rm $PREFIX/bin/qin-start ~/.hushlogin` (the second one brings back
  Termux's greeting; keep it if it was yours), and delete the line that ends with
  `# qin-start` from `~/.bashrc`.

## Games menu on the phone

- In Termux: `rm $PREFIX/bin/games $PREFIX/bin/qin-root.sh ~/.shortcuts/Игры; rm -r ~/.config/j2me-menu`.
- From a computer: `adb shell "su -c 'rm -r /data/adb/j2me-menu'"`. This also
  removes the settings the menu had replaced (`state/previous`): copy them first if
  you want them back.
- In `~/.termux/termux.properties` delete the lines
  `hide-soft-keyboard-on-startup = true` and
  `disable-terminal-session-change-toast = true`, unless you had set them yourself.
- Take the icon off the home screen, if you made one, and in Magisk → Superuser switch Termux off.
- If `qin.sh games` was cut off half-way, `/data/adb/j2me-set.run*` may be left; it
  holds the settings that run replaced.

## Settings touched during setup

- **Private DNS** was set to `hostname` / `dns.adguard-dns.com`. Turn off:
  `adb shell settings put global private_dns_mode off && adb shell settings delete global private_dns_specifier`.
- **`stay_on_while_plugged_in`** was returned to `0`.
- **USB debugging** — turn it off yourself: Settings → Developer options → USB
  debugging.
