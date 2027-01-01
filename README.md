# ViceShift

Manual gears, a drift camera and an in-car view for cars in GTA VI story mode, with a drift score. You turn the key, hear
the starter and shift for yourself. Motorbikes and quads get manual gears too, and bikes and boats get cameras of their own.

> [!TIP]
> **Want everything in one mod?** [ViceUnleashed](https://github.com/Claus-GS/ViceUnleashed) has this built in, together with my
> other Vice mods. If it is installed, ViceShift does nothing and says so, so pick one of the two.

<p align="center"><b><a href="https://libertycity.net/files/gta-6/250846-vice-shift-manual-gearbox-drift-chase.html">Download ViceShift on LibertyCity</a></b>, where the clips play with sound.</p>

<p align="center">
  <img src="docs/media/chase-cam.webp" width="800"
       alt="Gameplay: the drift chase camera swings out as the car slides under a hotel canopy, with the gear panel in the corner">
</p>
<p align="center">
  <em>The drift chase camera swings out with the slide. It is worked out anew on every frame the game draws,
  and it never cuts.</em>
</p>

<p align="center">
  <img src="docs/media/in-car-bumper.jpg" width="32%"
       alt="The in-car view from the bumper, with its page of the menu">
  <img src="docs/media/in-car-hood.jpg" width="32%"
       alt="The in-car view from the hood, with its page of the menu">
  <img src="docs/media/in-car-seat.jpg" width="32%"
       alt="The in-car view from the driver's seat, with the head and position sliders">
</p>
<p align="center">
  <em>The in-car view from the bumper, from the hood and from the driver's seat, each set in the menu.</em>
</p>

<p align="center">
  <img src="docs/media/in-car-view.webp" width="800"
       alt="Gameplay: the in-car view from the driver's seat, the head leaning into a drift under the same canopy">
</p>
<p align="center">
  <em>In the driver's seat your head leans and looks into the slide.</em>
</p>

<p align="center"><sub>Filmed on an earlier version: 1.8.0 has a new menu and gear panel.</sub></p>

## What it does

- **Your own gears.** Circle shifts up, Square shifts down, 2 to 10 gears, with sliders for length, spread and shift time. Every
  gear has a real rev limiter that you feel in the controller, and the car's speed is never set for you.
- **A key to turn**, stalling, rev-matched downshifts, launch control, and a clutch on L1 or neutral under first if you want them.
- **Automatic or manual at any time**: hold R1, then press L1.
- **A drift camera** that swings out with the slide, worked out anew on every frame the game draws. It sits further back on a
  truck, keeps out of walls, and the right stick turns it all the way round.
- **An in-car view** from the driver's seat, the hood or the bumper. Your head moves with the car and looks into the slide.
- **Cameras on bikes and in boats**: the drift camera and a rider's view on a bike, a boat camera and the bow in a boat.
- **One view glides into the next** instead of cutting, also as you get in and out.
- **Guns from every view**, with the clutch off: L1 takes one out, the right stick aims.
- **Drifting**: drift torque, a handbrake that helps you turn in, left-foot braking, and a score with a combo. Race mode is there
  for grip and none of that.
- **Motorbikes and quads** have five gears of their own. Bicycles, boats, aircraft and trains stay automatic.

## Versions

| Version | What's new |
|---|---|
| [1.9.0](CHANGELOG.md) | Smooth switching between views, cameras that keep out of walls and fit what you drive, guns in every view, cameras on bikes and in boats, a simpler menu |
| [1.8.1](CHANGELOG.md) | The name is one word now, nothing else |
| [1.8.0](CHANGELOG.md) | A new menu, R1 + R3 goes through all the cameras, the phone shows from every camera, works next to my other mods |
| [1.7.0](CHANGELOG.md) | Buttons and keys set in the menu, a quick switch to automatic, neutral, a smooth look behind |

1.9.0's cameras are the same code as in ViceUnleashed, where they have been driven. This build by itself has passed its offline
tests and has not been driven in the game yet, so tell me if something's off. The full history is in [CHANGELOG.md](CHANGELOG.md).

## Help wanted: test it, improve it

**Testers and contributors are very welcome.**

- **Test it** and say what feels wrong or breaks: [open an issue](../../issues/new/choose) with the car, your runner and pad,
  and the `ViceShift` lines from `ViceHook.log`. A short clip says the most.
- **Improve it**: pull requests of any size are welcome: fixes, tuning, features, docs. [CONTRIBUTING.md](CONTRIBUTING.md) says
  how to build it and run the tests without the game.

Where I'd like it to go is full simulator support: steering wheels, pedals, H-pattern shifters, force feedback, and the game's own
gearbox found in memory so the engine sound follows your gear. If you can help with any of that, open an issue.

## Requirements

- GTA VI (PC build 1.0.2.1) under a runner that ViceHook supports: VODKA, larp, VIctory or darner.
- [ViceHook](https://github.com/0x000NULL/vicehook/releases) **0.24.0 or newer**, with `ViceLua.asi` or ViceMenu.
- **SDL3, if you play with a PlayStation controller under VODKA. This is required.**
  1. In VODKA's launcher, install **SDL3** under *System > Runtimes*.
  2. Set *Controls > Controller > PlayStation controller input* to **SDL**.
  3. Start the game again.

  Without it the mod can't keep your shift buttons from the game, and every shift with Circle or Square also does what that
  button normally does.

## Install

Close the game first. With ViceHook's installer:

```
install.bat -Mod path\to\ViceShift-1.9.0.zip
```

By hand: copy `asi\ViceShift.asi` into the mods folder (the one with `ViceHook.dll`) and the `scripts\vice-shift` folder into that
mods folder's `scripts` folder. `install.bat -RemoveMod vice-shift` takes it out again.

An update keeps what you set in the menu. `config.lua` is replaced, so copy any edits you made to it first.

## Controls

| Pad | Keyboard | |
|---|---|---|
| R1 + D-pad right, held half a second | F12 | The menu |
| Circle / Square | Page Up / Page Down | Shift up / down |
| Left stick round half a circle | `key_ignition` | Turn the key (cars) |
| Standing, pedals out: left stick round a full circle | `key_ignition` | Switch the engine off |
| R1 held, then L1 | `key_toggle` | Automatic or manual |
| L1, held (when it is on) | `key_clutch` | Clutch |
| Standing in first: brake + throttle held, then the brake let go | the same | Launch control |
| R1 held, then R3 | `key_view` | Next camera. Cars: the game's own, drift, driver's seat, hood, bumper. Bikes and boats have their own |
| R3 held, right stick | | Look behind, back as you let go; turn the view all the way round (drift camera) |
| L1, with the clutch off | | Take a weapon out. The right stick aims |
| L1 + D-pad down / up, held | | Set a spawn point / go back to it |

The keys in `this type` have none until you give them one. Every button and key can be changed in the menu, under
**Options > Buttons**, or in `config.lua`.

## With my other mods

You can run ViceShift next to the other Vice mods, in any mix. They work out between them who does what:

- **[ViceRally](https://github.com/Claus-GS/ViceRally)**: ViceShift does the gears, the key and the cameras, also in a stage.
- **[ViceManual](https://github.com/Claus-GS/ViceManual)**: you don't need it. ViceShift has the same gears, so ViceManual rests.
- **[ViceDriftCam](https://github.com/Claus-GS/ViceDriftCam)**: you don't need it. ViceShift has these cameras, so ViceDriftCam switches itself off.
- **[ViceWheelie](https://github.com/Claus-GS/ViceWheelie)**: the bike waits for its kick, and the gears leave its engine alone.
- **[ViceDrag](https://github.com/Claus-GS/ViceDrag)**: ViceShift shows its wheelie camera.
- **[ViceUnleashed](https://github.com/Claus-GS/ViceUnleashed)** has everything in one mod. With it installed, ViceShift does nothing and says so.

Only one of their menus is open at a time. If ViceDriftCam's menu is open, close it before you open another.

## Known limits

- **Story mode only**, and the cameras need game build 1.0.2.1.
- **You still hear the game's own gear changes** in the engine sound. Its automatic keeps shifting underneath.
- **With the clutch on L1** you can't take a weapon out while you drive, and one in your hand is put away after a moment.
- **The cameras keep out of walls with ViceHook 0.32 or newer.** Lamp posts, signs and people pass through the picture on
  purpose, and a view that glides into the next isn't checked on its way.
- **The shortcuts start with R1**, so your character shows the middle finger if you use them with no weapon out.

## If something's off

| You see | It means |
|---|---|
| *ViceShift.asi missing* | `ViceShift.asi` isn't next to `ViceHook.dll`, or the game wasn't restarted since it was copied in. |
| *ViceShift.asi is old: update it* | Copy in the plugin from the same zip as the scripts. |
| A car is taken for a bike, or the other way round | Put its name from `ViceHook.log` under `car_models` or `bike_models` in `config.lua`. |
| The menu's key does nothing | Another window has the keyboard: click into the game. |

If you report a problem, please add the `ViceShift` lines from `ViceHook.log`, your runner, and the car or bike.

## Building from source

On Linux, WSL or MSYS2, with Lua 5.4, luacheck, g++, MinGW-w64 and zip, `scripts/build.sh` lints, tests, builds
`ViceShift.asi` and writes `dist/ViceShift-1.9.0.zip`.

More on how it works inside: [docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md). GitHub Actions runs the same build on every push
and pull request, and its Release workflow (Actions tab) publishes the zip.

## Credits and licence

Made by Claus. Built on [ViceHook](https://github.com/0x000NULL/vicehook) by Ethan Aldrich. MIT, see [LICENSE](LICENSE); third-party
material is listed in [NOTICE.md](NOTICE.md). ViceShift is a fan-made mod, not made by, endorsed by or affiliated with Rockstar Games or
Take-Two Interactive.
