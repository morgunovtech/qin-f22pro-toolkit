# J2ME Loader settings: what was measured

`qin.sh games` sets the values below. They were chosen by measuring on a Qin F22
Pro (Android 12, 640×960, J2ME Loader 1.9.1) on 2026-12-24, with frames counted
by SurfaceFlinger and processor time taken from `/proc`. Load is in % of one
core; the phone has eight. Each figure is one run of 5–6 seconds, so a
difference of a few per cent means nothing.

| Scene | Drawing (`GraphicsMode`) | Limit | Frames/s | Load |
|---|---|---|---|---|
| Stalker, 3D scene | OpenGL (1) | 30 | 30 | 61% |
| Stalker, 3D scene | OpenGL (1) | none | 59 | 123% |
| Stalker, 3D scene | hardware canvas (3) | 30 | 24 | 114% |
| 3D Car Parking, menu | OpenGL (1) | 30 | 30 | 25% |
| 3D Car Parking, menu | hardware canvas (3) | 30 | 30 | 28% |

- **OpenGL.** The only mode that held 30 frames in the 3D scene. With modes 0, 2
  and 3 Stalker also missed key presses that it took with OpenGL. Modes 0 and 2
  were not measured in the 3D scene.
- **30 frames per second.** Half the load of no limit. Stalker's text scrolled
  at the same speed with and without it. A game that counts time in frames would
  run slower: give it `FpsLimit=0` in `config/j2me-games.tsv`.
- **Full screen** (`ScreenScaleType` 2). Few games are 2:3 like this screen, so
  most are stretched: 240×320 by 12%, 320×240 held upright twice as tall.
- **Doom RPG** adapts to any size, but only its menu: the game itself keeps black
  bands on a tall screen. 240×240 left the smallest ones of the four sizes tried
  (176×208, 240×240, 240×320, 240×360).

Not measured: battery life, and long play for crashes.

## Your own values for a game

`config/j2me-games.tsv`: the game's name as in its `MIDlet-Name`, the size, and
any other settings from its `config.json`, separated by tabs:

```
Some Game	240x320	FpsLimit=0,ScreenScaleType=1
```
