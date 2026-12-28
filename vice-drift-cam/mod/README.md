# Vice Drift Cam 1.0.0

A drift chase camera and an in-car view for GTA VI story mode. Only cameras: nothing here changes how a car drives.
They are the cameras of [Vice Shift](https://github.com/Claus-GS/ViceShift). If you use Vice Shift you have them
already, and so you do with ViceUnleashed: beside either of them this mod switches itself off.

Needs ViceHook 0.24.0 or newer, game build 1.0.2.1, and `ViceDriftCam.asi` in the mods folder beside `ViceHook.dll`.

| Pad | Keyboard | |
|---|---|---|
| D-pad up, held about half a second | F11 | The next camera, while you drive: the game's own, drift chase, in-car |
| D-pad up, tapped | | The game's own (the phone), as you let go |
| Right stick, pushed left or right | | Look to that side (chase camera) |
| R3, held | | Look behind (chase camera). It turns round by itself when you back up from a stop |
| R1 + D-pad right, held half a second | F12 | The menu |

- The chase camera swings with the slide. It is the game's own camera, placed on every frame the game draws, so it is
  as smooth as your frame rate.
- The in-car view is the game's first person, with your head leaning and looking into the slide like Assetto Corsa's
  NeckFX: driver's seat, hood or bumper, with presets from Steady to Drift sharp. Cars only: motorbikes and quads have
  the chase camera.
- The cameras step aside for the phone, the weapon wheel, cutscenes, shops and garages.
- On foot, with L1 or R1 held, and with the phone or a menu open, D-pad up is the game's at once.
- A DualSense under VODKA needs Controls, Controller, PlayStation controller input: SDL.

The menu's changes are kept. `config.lua` has the starting values, the keys and the buttons. If something is off,
`ViceHook.log` in the mods folder has a line from `Vice Drift Cam` saying why.

MIT licence (LICENSE). A fan-made mod, not affiliated with Rockstar Games or Take-Two Interactive.
