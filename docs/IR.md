# IR remotes and the "office mute" macro

This repository does **not** bundle the `.ir` code files. They come from
third-party databases under **GPL-3.0**, and bundling GPL-3.0 data inside this
MIT repo would be a licensing tangle; the air-conditioner codes are also tied
to specific household units. Instead, this page records exactly where each file
comes from and the upstream git commit it was taken at, so you can fetch and
verify the same bytes yourself.

## Universal TV codes (the "mute all TVs" macro)

The office-annoyance macros ("mute every TV in the room", "turn every TV's
volume down") are built from the **universal TV remote** that ships in Flipper
Zero's firmware:

- File: `applications/main/infrared/resources/infrared/assets/tv.ir`
- Repo: [github.com/flipperdevices/flipperzero-firmware](https://github.com/flipperdevices/flipperzero-firmware)
- Commit: `2305c4eeeffb92b3362db42c2fc11737213b17da`
- License: **GPL-3.0**

The macro simply replays the `Mute` entries (or the `Vol_dn` entries) from that
file one after another with a short delay. The macro **format** — how a macro
is stored for the IR Blaster app — is shown in
[`config/irblaster-macros.sample.json`](../config/irblaster-macros.sample.json).
To rebuild the macros, extract the `Mute` / `Vol_dn` buttons from `tv.ir` and
list them as steps in that format.

## Air-conditioner codes

The Midea AC codes come from the Flipper-IRDB community database:

- Repo: [github.com/Lucaslhm/Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB), folder `ACs/Midea`
- Files and the commit each was taken at:

| File | Upstream commit |
|---|---|
| `Midea_silent_cool_26_pro.ir` | `1878e1879ed47e760ade8779c810eb97be86dce6` |
| `Midea_MP12SVKBA3RCM.ir` | `9864374db5e06fb22cc5e356eb092e5050b0e877` |
| `Midea_AC_MAW05R1WBL.ir` | `f1629f02dcde6b5de7ea7093883a1125d4c4754a` |
| `Midea_WWK08CR81N.ir` | `9a43134796054af794fbd2fea4c919d11c177856` |

Pick the file that matches your own unit (the model is on the sticker). TV
remotes (LG, TCL, …) are easiest to add straight from the IR Blaster app's
built-in database by the model number on the back of the set.

## Remotes on the phone's own keys

*Remote* on the start screen (`qin-remote`, needs root) reads the remotes you have in IR
Blaster and sends their codes itself. It shows a remote when it finds these buttons in it:

| Kind | Buttons it needs | Signals it can send |
|---|---|---|
| TV | `UP`, `DOWN`, `OK` | NEC (`code` without a protocol, or `nec`), Sony 12, 15 and 20 bits, recorded (raw) |
| receiver | `VOL+`, `VOL-` and three or more of `TV`, `BD/DVD`, `SAT/CATV`, `GAME`, `VIDEO`, `SA-CD/CD` | the same |
| air conditioner | `TEMP+`, `TEMP-` | the same |

`Vol_up`, `Vol_dn` and `_` in place of a space, as in Flipper files, are understood too.
Other buttons it uses, when they are there: `POWER`, `MUTE`, `BACK`, `HOME`, `MENU`, `AV/SOURCE`
or `INPUT`, `PLAY`, `CH+`, `CH-`, `MODE`, `FAN_SPEED`, `SWING`, `SLEEP`, `TIMER`, `LED`.

**Sony receivers.** Take the `.ir` file of your model from Flipper-IRDB, folder
`Audio_and_Video_Receivers/Sony`; for the STR-DH750 it is `Sony_STR-DH550.ir`, both came with
the same remote, RM-AAU190. IR Blaster 3.5.0 has the STR-DH750 in its built-in database too, but
turns the bits of its Sony codes round on import, so by its source code such a remote sends
something else.

**TCL televisions with Google TV** (43P635 and others) listen to RCA signals, address `0F`, not to
the NEC codes of older TCL sets or of TCL Roku TV. IR Blaster has no such buttons for them by
itself; take them from `TVs/TCL/TCL_65C635K.ir` in Flipper-IRDB and add them as raw signals.

`7` goes to the next remote at once; hold it for the whole list. The list is made of the names that the
remotes have in IR Blaster:

- *TV: Bedroom* and *TV: Living room* are one line, *TV*, with the rooms behind it;
- remotes of the same name are one remote: a key sends the codes of all of them, 0.3 s apart, and the
  one the phone is aimed at obeys. Good for two air conditioners; do not do it with televisions: a key
  held down is slow then, and one of ours missed presses;
- a television and an air conditioner of the same name stay apart: *Bedroom* and *Bedroom (air)*.

**Midea air conditioners** with a 48-bit remote get the whole state with most buttons: on or off,
degrees, mode, speed. A recorded `TEMP+` is always the same degrees, and a recorded `POWER` always
turns it off. *Remote* knows such a recording by its checksum and builds the signals itself. It keeps
the state on the phone and shows it at the bottom. `1` always turns on and `9` always turns off; a
conditioner with a plain on / off button is switched over by either of them. If the conditioner was changed by
another remote, press `1`: it turns on with everything the phone shows. Up, down, OK, `2`, `3`, `5` and
`9` send the whole state too; `4`, `6`, `8` and `#` only switch one thing over.

## A Mac by the phone's keys

A Mac has no infrared, so for it the phone is a Bluetooth keyboard. The app *Mac* does that
(`mac-remote/`, one screen, no internet permission). Install it with the phone on the cable:

```bash
./mac-remote/build.sh
```

Pair the phone with the Mac once. After that *Remote* → *Mac* is all: it turns Bluetooth on, connects by
itself in a few seconds and tries again when it fails; nothing is touched on the Mac. With several computers
paired it takes the one connected last; to change it, connect to the phone from the other one. *Remote* opens it at
once when it was the last one used. It is connected only while it is on the screen. When another app has been the keyboard before, it turns Bluetooth off and on once by itself.

Point the phone's IR transmitter at your own equipment only.
