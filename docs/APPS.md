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
| WiFiAnalyzer | 3.3.1 | `com.vrem.wifianalyzer` | [github.com/VREM-Software-Development/WiFiAnalyzer](https://github.com/VREM-Software-Development/WiFiAnalyzer) | GPL-3.0 | `b3917f510a8658e0279efdde33adc22bc14bd40a6c068e74ea187dc385370739` |
| Binary Eye | 1.77.1 | `de.markusfisch.android.binaryeye` | [github.com/markusfisch/BinaryEye](https://github.com/markusfisch/BinaryEye) | see project | `da8f97a4f49b331ac46e15df5d6df2341bf7bf088f283ace4b24cb8b22b86e9e` |
| Markor | 2026.10.0 | `net.gsantner.markor` | [github.com/gsantner/markor](https://github.com/gsantner/markor) | see project | `c105bf5cc9530f7486b984323a185c17086b459a56ec936a5990ceb8da3d8440` |
| Syncthing-Fork | 2.2.0.0 | `com.github.catfriend1.syncthingfork` | [github.com/Catfriend1/syncthing-android](https://github.com/Catfriend1/syncthing-android) | MPL-2.0 | `844db134b16a98e339fdb09409dbdfa5055008a347dcdfdb89f99a4d35d76637` |
| GPSTest | 3.10.6 | `com.android.gpstest` | [github.com/barbeau/gpstest](https://github.com/barbeau/gpstest) | GPL-3.0 | `b83abdb1194d618637f4bba5e2e1900df80403e06f11aba444d4cfae84f167ae` |
| AndrOBD | 2.7.10 (vc 20710) | `com.fr3ts0n.ecu.gui.androbd` | [F-Droid](https://f-droid.org/packages/com.fr3ts0n.ecu.gui.androbd/) · [github.com/fr3ts0n/AndrOBD](https://github.com/fr3ts0n/AndrOBD) | GPL-3.0 | `71d3cecd69b644da81682d95fd0030caad4ce90227859236486250d885f2d67e` |
| PCAPdroid | 2.0.5 | `com.emanuelef.remote_capture` | [github.com/emanuele-f/PCAPdroid](https://github.com/emanuele-f/PCAPdroid) | GPL-3.0 | `3568ed4b172269e23f0e22930ef49f15bb98816c1411cceddfae5765a1b383b7` |
| AirGuard | 3.1.3 (vc 69) | `de.seemoo.at_tracking_detection` | [F-Droid](https://f-droid.org/packages/de.seemoo.at_tracking_detection/) · [github.com/seemoo-lab/AirGuard](https://github.com/seemoo-lab/AirGuard) | GPL-3.0 | `13d78bf688ccf3c79846608417fb6a74153a4e9e1d02552ccc8133168681f545` |
| BLE Radar | 0.32.1-beta (vc 1708536381) | `f.cking.software` | [F-Droid](https://f-droid.org/packages/f.cking.software/) | GPL-3.0 | `6a5b554983b3a10394ff772b3b5d370ddadb869d7230b89393ce749239db288d` |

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
  prerequisite only for the optional USB-mass-storage module; the rest of the
  toolkit works without root.
- **Google Chrome** `com.android.chrome` — **proprietary**. It ships with the
  device; enable it through the Play Store. Never redistribute it.

License notes are a convenience, not legal advice — confirm each project's
current license on its own page. The APK signer certificate fingerprints the
setup recorded (so you can confirm the F-Droid builds came from the expected
key) are kept with the owner's private records, not here.
