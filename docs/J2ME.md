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

- **OpenGL.** The only mode that held 30 frames in the 3D scene. Modes 0 and 2
  were not measured in the 3D scene.
- **30 frames per second.** Half the load of no limit. Stalker's text scrolled
  at the same speed with and without it. A game that counts time in frames would
  run slower: give it `FpsLimit=0` in `config/j2me-games.tsv`.
- **Full screen** (`ScreenScaleType` 2). Few games are 2:3 like this screen, so
  most are stretched: 240×320 by 12%, 320×240 held upright twice as tall.
- **Doom RPG** adapts to any size, but only its menu: the game itself keeps black
  bands on a tall screen. 240×240 left the smallest ones of the four sizes tried
  (176×208, 240×240, 240×320, 240×360).

- **Upright** is `Orientation` 2. The value 0 follows the phone: turn it on its
  side and the game turns too, away from the keypad.

Not measured: battery life.

## Games that were run

2026-12-24, all at 240×320 with the settings above, keys pressed for 120 ms by a
script. Frames differ because most games set their own pace: Metal Slug 3 gives
8–10 with and without the limit.

| Genre | Game | Reached | Frames/s | Load |
|---|---|---|---|---|
| Racing | Need for Speed Shift (3D) | race | 24–30 | 75–94% |
| Racing | Asphalt 6 | race | not measured | not measured |
| Action | Gangstar 2 | first mission | 24 | 80% |
| Action | Modern Combat 2: Black Pegasus | first level | 16 | 45% |
| Action | Metal Slug 3 | first level | 8 | 35% |
| Action | Zombie Infection | first level | 21 | 80% |
| Platformer | Assassin's Creed Revelations | first level | 15 | 47% |
| Platformer | Prince of Persia: The Two Thrones | first level | 12 | 26% |
| Platformer | Soul of Darkness | first level | 19 | 72% |
| Platformer | Bounce Tales | first level | 30 | 58% |
| Puzzle | Diamond Rush | first level | 19 | 23% |
| Arcade | Block Breaker 2 Deluxe | first level | 30 | 67% |
| Fighting | Ultimate Mortal Kombat 3 | fight | 30 | 80% |
| Sport | Real Football 2012 | match | 21 | 130% |
| RPG | Dungeon Hunter 3 | first level | 24 | 62% |
| RPG, first person | Wolfenstein RPG | first level | 30 | 74% |
| RPG | Heroes Lore | character selection only | 19 | 27% |
| Space | Galaxy on Fire 2 | flight | 29 | 86% |
| Strategy | Civilization V | map | 24 | 62% |
| Strategy | Worms 2011: Armageddon | battle | 19 | 58% |
| Strategy | Townsmen 6 | map | 12 | 28% |
| Strategy | Ancient Empires II | map | 15 | 22% |

Need for Speed Shift ran for ten minutes without closing; the battery went from
30.9 to 31.5 °C while charging over USB. Saved games were not checked.

What to know about builds and keys:

- A build "by jonny" of Mortal Kombat 3 crashed at the start, the plain 4.3.75
  one works. A Russian Galaxy on Fire 2 had no `MIDlet-Name` in its manifest and
  did not install. If a game fails, try another build before other settings.
- After a crash the emulator offers to send a report, and shows it again over
  the next game too. Press Cancel once.
- Gangstar 2 takes the digit 5 at «Press any key», not the centre key.
- J2ME Loader has no access to the storage, so a game opened by a direct file
  path must lie in its own folder,
  `/sdcard/Android/data/ru.playsoftware.j2meloader/files/`.

## Your own values for a game

`config/j2me-games.tsv`: the game's name as in its `MIDlet-Name`, the size, and
any other settings from its `config.json`, separated by tabs:

```
Some Game	240x320	FpsLimit=0,ScreenScaleType=1
```
