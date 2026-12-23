# Contributing to Vice Shift

Thanks for helping. Test reports and pull requests are both welcome, and so are ideas. The goal is full simulator
support for GTA VI (see the README): wheels, pedals, shifters and force feedback, the game's own gearbox, and more.

## Testing

Drive it, in as many cars and situations as you can, and [open an issue](../../issues/new/choose) for anything that
feels wrong or breaks. Please include:

- the car (ViceHook.log names each car you get in: `Vice Shift: elegy, car, 6 gears, ...`);
- your runner (VODKA, larp, ...) and its version, your ViceHook version, and your pad;
- the `Vice Shift` and `ViceShift.asi` lines from `ViceHook.log` in the mods folder;
- for the drift camera, a short clip, and what you were doing (speed, a slide, a look);
- for performance, `perf_log = true` prints the mod's time per frame to `ViceHook.log` every 30 s of driving.

"It feels twitchy at low speed in this car" is a useful report. Feel is the point.

## Changing the code

- `mod/main.lua` is the Lua mod (gearbox, clutch, panel, menu, and what the cameras are asked to do),
  `mod/config.lua` its settings, `mod/dev.lua` the menu's Developer page.
- `plugin/ViceShift.cpp` is the native plugin: it applies the speed cap, keeps buttons from the game, and places
  the drift camera (`plugin/chasefx.h` is its rule) and the in-car view (`plugin/neckfx.h`) on every frame the game
  draws.
- `tests/` holds the offline tests, which run the mod in ViceHook's stand-in game (`tools/fake-game.lua`) with a small
  car model (`tests/support/sim.lua`). No game needed.
- `docs/HOW-IT-WORKS.md` explains why things are done the way they are. Read its camera part before changing the
  drift camera: a camera that a script moves while it shows makes the picture grainy under DLSS, which is why the
  plugin places the game's own.
- Lines between `-- >>> dev` and `-- <<< dev` are the developer's measuring tools (a frame-rate meter, a recorder of
  the camera with `cam_debug = true`). `scripts/build.sh` cuts them out of the release.

Build and test with `scripts/build.sh` (Lua 5.4, luacheck, MinGW-w64, zip), or just the Lua tests with
`lua5.4 tools/test.lua`. GitHub Actions runs the same on every push and pull request.

When you send a pull request:

- add or change a test for what you change, and keep `scripts/build.sh` passing;
- keep the mod light: it runs every frame (about 0.3 ms now);
- say what you tested in the game, with which car and runner, if you could.

## Releases

The version is in `mod/manifest.ini`, `mod/main.lua`, `plugin/version.h` and `CHANGELOG.md` (the build checks they
agree). A maintainer runs the **Release** workflow in the Actions tab (or pushes a `v<version>` tag): it builds,
tests, and publishes the zip with the notes from `CHANGELOG.md`.
