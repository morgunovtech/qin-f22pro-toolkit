# Apps — where to get them and how to verify

This repository ships **no app binaries**. Each app below is free/open-source
(except the system Chrome, which is proprietary — link only, never bundled).
`install.sh` downloads each from its source and refuses a file whose SHA-256 is not
the one below ([config/apps.tsv](../config/apps.tsv) and [config/apps-games.tsv](../config/apps-games.tsv) hold the
same values and the exact addresses). By hand:

```sh
shasum -a 256 the-file-you-downloaded.apk   # macOS / Linux
adb install the-file-you-downloaded.apk     # only if the hash matches
```

The hashes are the exact builds this setup was verified with (Qin F22 Pro,
`arm64-v8a`, Android 12), not newer releases. For Termux, AndrOBD, AirGuard and BLE
Radar there was no second published hash to compare with: the value is that of the file
downloaded for this setup.

| App | Version | Package | Source | License | SHA-256 |
|---|---|---|---|---|---|
| Termux | 0.118.3 (github-debug, arm64-v8a) | `com.termux` | [github.com/termux/termux-app](https://github.com/termux/termux-app/releases) | GPL-3.0 / Apache-2.0 | `72fdb596045116bf5ba1b5bdf5b26fddb9acc0bd074ad9f2da9eb0ae85e83a4e` |
| WiFiAnalyzer | 3.3.1 | `com.vrem.wifianalyzer` | [github.com/VREMSoftwareDevelopment/WiFiAnalyzer](https://github.com/VREMSoftwareDevelopment/WiFiAnalyzer) | GPL-3.0 | `b3917f510a8658e0279efdde33adc22bc14bd40a6c068e74ea187dc385370739` |
| Binary Eye | 1.77.4 | `de.markusfisch.android.binaryeye` | [github.com/markusfisch/BinaryEye](https://github.com/markusfisch/BinaryEye) | see project | `0f7f77b6a04154180ccfe35b72cd926edb4f271ee3a987810bf70fcd847d36c2` |
| Markor | 2026.10.0 | `net.gsantner.markor` | [github.com/gsantner/markor](https://github.com/gsantner/markor) | see project | `c105bf5cc9530f7486b984323a185c17086b459a56ec936a5990ceb8da3d8440` |
| Syncthing-Fork | 2.2.0.2 | `com.github.catfriend1.syncthingfork` | [github.com/researchxxl/syncthing-android](https://github.com/researchxxl/syncthing-android) | MPL-2.0 | `8eebab610dfd6c3428aa7f1e8996c47e49c2006a8dd5782d6d3b9987ca0605b1` |
| IR Blaster | 3.5.0 (arm64-v8a) | `org.nslabs.ir_blaster` | [github.com/iodn/android-ir-blaster](https://github.com/iodn/android-ir-blaster) | see project | `4485db6f8f9aa7b38463336afd0291880efdcfb1be592807d4f3e27d0a7e38dd` |
| GPSTest | 3.11.0 | `com.android.gpstest` | [github.com/barbeau/gpstest](https://github.com/barbeau/gpstest) | GPL-3.0 | `d58e10d903e1cbf82375ef4383ec05ebb7867481d1c9f76e8002cc8c64545e8e` |
| AndrOBD | 3.0.2 (vc 30002) | `com.fr3ts0n.ecu.gui.androbd` | [F-Droid](https://f-droid.org/packages/com.fr3ts0n.ecu.gui.androbd/) · [github.com/fr3ts0n/AndrOBD](https://github.com/fr3ts0n/AndrOBD) | GPL-3.0 | `9157d4e78a10b8b6c61e04ceda13c00fe48b6e2475b7457c9c00135ccb5d3618` |
| PCAPdroid | 2.0.5 | `com.emanuelef.remote_capture` | [github.com/emanuele-f/PCAPdroid](https://github.com/emanuele-f/PCAPdroid) | GPL-3.0 | `3568ed4b172269e23f0e22930ef49f15bb98816c1411cceddfae5765a1b383b7` |
| AirGuard | 3.1.4 (vc 70) | `de.seemoo.at_tracking_detection` | [F-Droid](https://f-droid.org/packages/de.seemoo.at_tracking_detection/) · [github.com/seemoo-lab/AirGuard](https://github.com/seemoo-lab/AirGuard) | GPL-3.0 | `857369a0e4cb1c0f840a66fa5ff920af05a6d096c1fdb94272051e986fbe10ea` |
| BLE Radar | 0.32.1-beta (vc 1708536381) | `f.cking.software` | [F-Droid](https://f-droid.org/packages/f.cking.software/) | GPL-3.0 | `6a5b554983b3a10394ff772b3b5d370ddadb869d7230b89393ce749239db288d` |
| J2ME Loader (the games) | 1.9.1-open | `ru.playsoftware.j2meloader` | [github.com/nikita36078/J2ME-Loader](https://github.com/nikita36078/J2ME-Loader) | Apache-2.0 | `e6ee43371bf05fdca7bbe88ae0ffc3d0d9a2ebd4a0312fea2b85d10568fabbc9` |

Termux must be the build from GitHub: the one from F-Droid cannot be set up from a
computer. Google Play Protect may stop it as made for an older Android; whether to
install it anyway is your decision.

### Not an app, only after `qin.sh home`

- **Tailscale** 1.106.6, its own build for Linux (arm64), for the Wi-Fi router — BSD-3-Clause,
  [github.com/tailscale/tailscale](https://github.com/tailscale/tailscale), from
  `https://pkgs.tailscale.com/stable/tailscale_1.106.6_arm64.tgz`, SHA-256
  `76acc25127c51ea02241030e996e986144d8b9e1097140bba84bd37853ed0c28`.

### Built from source

- **Simple USB Terminal** `de.kai_morich.simple_usb_terminal` — MIT,
  [github.com/kai-morich/SimpleUsbTerminal](https://github.com/kai-morich/SimpleUsbTerminal).
  The Play Store build ("Serial USB Terminal") is a different package and is
  not available in every region, so this is built from source (commit
  `7710eb7`, debug-signed). The debug APK this setup used hashes to
  `d289af86e0852fe44fc8d5b08efc14378d5a7dcf9751758fef9a457e14f4cb28`, but a
  debug build is reproducible only on the same toolchain — prefer building it
  yourself and trusting your own build.

### Not installed by this project

- **Magisk** `com.topjohnwu.magisk` — GPL-3.0,
  [github.com/topjohnwu/Magisk](https://github.com/topjohnwu/Magisk). Root is a
  prerequisite for the USB stick, for the Wi-Fi router, for Termux opening after a reboot and
  for an upright start screen; the rest works without root.
- **Google Chrome** `com.android.chrome` — **proprietary**. It ships with the
  device; enable it through the Play Store. Never redistribute it.

License notes are a convenience, not legal advice — confirm each project's
current license on its own page. The APK signer certificate fingerprints the
setup recorded (so you can confirm the F-Droid builds came from the expected
key) are kept with the owner's private records, not here.
