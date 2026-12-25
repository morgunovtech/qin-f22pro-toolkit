# Apps — where to get them and how to verify

This repository ships **no app binaries**. Each app below is free/open-source
(except the system Chrome, which is proprietary — link only, never bundled).
Download every APK **from the source listed here**, then check its SHA-256
against the value in the table before installing. If a hash does not match,
do not install the file.

```sh
shasum -a 256 the-file-you-downloaded.apk   # macOS / Linux
# compare the output to the "SHA-256" column below
```

The hashes are the exact builds this setup was verified with (Qin F22 Pro,
`arm64-v8a`, Android 12). Newer upstream releases will have different hashes —
when you update, re-verify against the project's own published checksum and
update your own records.

| App | Version | Package | Source | License | SHA-256 |
|---|---|---|---|---|---|
| Termux | 0.118.3 (github-debug, arm64-v8a) | `com.termux` | [github.com/termux/termux-app](https://github.com/termux/termux-app/releases) | GPL-3.0 / Apache-2.0 | `72fdb596045116bf5ba1b5bdf5b26fddb9acc0bd074ad9f2da9eb0ae85e83a4e` |
| Termux:Widget | 0.15.0 (github-debug) | `com.termux.widget` | [github.com/termux/termux-widget](https://github.com/termux/termux-widget/releases) | GPL-3.0 | `780ae459be479bedef2146eb00f7bc79f2a4f89dba2bffa7b55c470165bc66ed` |
| WiFiAnalyzer | 3.3.1 | `com.vrem.wifianalyzer` | [github.com/VREM-Software-Development/WiFiAnalyzer](https://github.com/VREM-Software-Development/WiFiAnalyzer) | GPL-3.0 | `b3917f510a8658e0279efdde33adc22bc14bd40a6c068e74ea187dc385370739` |
| Binary Eye | 1.77.4 | `de.markusfisch.android.binaryeye` | [github.com/markusfisch/BinaryEye](https://github.com/markusfisch/BinaryEye) | see project | `0f7f77b6a04154180ccfe35b72cd926edb4f271ee3a987810bf70fcd847d36c2` |
| Markor | 2026.10.0 | `net.gsantner.markor` | [github.com/gsantner/markor](https://github.com/gsantner/markor) | see project | `c105bf5cc9530f7486b984323a185c17086b459a56ec936a5990ceb8da3d8440` |
| Syncthing-Fork | 2.2.0.2 | `com.github.catfriend1.syncthingfork` | [github.com/researchxxl/syncthing-android](https://github.com/researchxxl/syncthing-android) | MPL-2.0 | `8eebab610dfd6c3428aa7f1e8996c47e49c2006a8dd5782d6d3b9987ca0605b1` |
| GPSTest | 3.11.0 | `com.android.gpstest` | [github.com/barbeau/gpstest](https://github.com/barbeau/gpstest) | GPL-3.0 | `d58e10d903e1cbf82375ef4383ec05ebb7867481d1c9f76e8002cc8c64545e8e` |
| AndrOBD | 3.0.2 (vc 30002) | `com.fr3ts0n.ecu.gui.androbd` | [F-Droid](https://f-droid.org/packages/com.fr3ts0n.ecu.gui.androbd/) · [github.com/fr3ts0n/AndrOBD](https://github.com/fr3ts0n/AndrOBD) | GPL-3.0 | `9157d4e78a10b8b6c61e04ceda13c00fe48b6e2475b7457c9c00135ccb5d3618` |
| PCAPdroid | 2.0.5 | `com.emanuelef.remote_capture` | [github.com/emanuele-f/PCAPdroid](https://github.com/emanuele-f/PCAPdroid) | GPL-3.0 | `3568ed4b172269e23f0e22930ef49f15bb98816c1411cceddfae5765a1b383b7` |
| AirGuard | 3.1.4 (vc 70) | `de.seemoo.at_tracking_detection` | [F-Droid](https://f-droid.org/packages/de.seemoo.at_tracking_detection/) · [github.com/seemoo-lab/AirGuard](https://github.com/seemoo-lab/AirGuard) | GPL-3.0 | `857369a0e4cb1c0f840a66fa5ff920af05a6d096c1fdb94272051e986fbe10ea` |
| BLE Radar | 0.32.1-beta (vc 1708536381) | `f.cking.software` | [F-Droid](https://f-droid.org/packages/f.cking.software/) | GPL-3.0 | `6a5b554983b3a10394ff772b3b5d370ddadb869d7230b89393ce749239db288d` |

Termux:Widget is optional: only for an icon of the games menu, and the start screen
does without it (README, "The start screen"). It must come from the same
place as Termux (both from GitHub, or both from F-Droid): with another signing key
it does not install. Google Play Protect may stop it as made for an older Android;
whether to install it anyway is your decision.

### Built from source

- **Simple USB Terminal** `de.kai_morich.simple_usb_terminal` — MIT,
  [github.com/kai-morich/SimpleUsbTerminal](https://github.com/kai-morich/SimpleUsbTerminal).
  The Play Store build ("Serial USB Terminal") is a different package and is
  not available in every region, so this is built from source (commit
  `7710eb7`, debug-signed). The debug APK this setup used hashes to
  `d289af86e0852fe44fc8d5b08efc14378d5a7dcf9751758fef9a457e14f4cb28`, but a
  debug build is reproducible only on the same toolchain — prefer building it
  yourself and trusting your own build.

### Already on the device / not from this list

- **J2ME Loader** `ru.playsoftware.j2meloader` — GPL-3.0,
  [github.com/nikita36078/J2ME-Loader](https://github.com/nikita36078/J2ME-Loader).
  The stock `1.9.1-open` is enough; the Qin-specific key mapping lives in the
  [profiles](../config/j2me-templates) in this repo, so no fork is needed.
- **IR Blaster** `org.nslabs.ir_blaster` — install from its own store/project page.
- **Magisk** `com.topjohnwu.magisk` — GPL-3.0,
  [github.com/topjohnwu/Magisk](https://github.com/topjohnwu/Magisk). Root is a
  prerequisite for the USB-mass-storage module and for the J2ME commands
  (`qin.sh games`, `menu`, `start`, `saves`); the rest of the toolkit works without root.
- **Google Chrome** `com.android.chrome` — **proprietary**. It ships with the
  device; enable it through the Play Store. Never redistribute it.

License notes are a convenience, not legal advice — confirm each project's
current license on its own page. The APK signer certificate fingerprints the
setup recorded (so you can confirm the F-Droid builds came from the expected
key) are kept with the owner's private records, not here.
