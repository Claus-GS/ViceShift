# ViceShift

Manual gears, a drift camera and an in-car view for cars in GTA VI story mode, with a drift score. You turn the key, hear
the starter and shift for yourself. Motorbikes and quads get manual gears too, and bikes and boats get cameras of their own.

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

- **ViceRally**: ViceShift does the gears, the key and the cameras, also in a stage.
- **ViceManual**: you don't need it. ViceShift has the same gears, so ViceManual rests.
- **ViceDriftCam**: you don't need it. ViceShift has these cameras, so ViceDriftCam switches itself off.
- **ViceWheelie**: the bike waits for its kick, and the gears leave its engine alone.
- **ViceDrag**: ViceShift shows its wheelie camera.
- **ViceUnleashed** has everything in one mod. With it installed, ViceShift does nothing and says so.

Only one of their menus is open at a time. If ViceDriftCam's menu is open, close it before you open another.

## If something's off

| You see | It means |
|---|---|
| *ViceShift.asi missing* | `ViceShift.asi` isn't next to `ViceHook.dll`, or the game wasn't restarted since it was copied in. |
| *ViceShift.asi is old: update it* | Copy in the plugin from the same zip as the scripts. |
| A car is taken for a bike, or the other way round | Put its name from `ViceHook.log` under `car_models` or `bike_models` in `config.lua`. |
| The menu's key does nothing | Another window has the keyboard: click into the game. |

If you report a problem, please add the `ViceShift` lines from `ViceHook.log`, your runner, and the car or bike.

## Credits and licence

Made by Claus. Built on [ViceHook](https://github.com/0x000NULL/vicehook) by Ethan Aldrich. MIT, see `LICENSE`; third-party
material is listed in `NOTICE.md`. ViceShift is a fan-made mod, not made by, endorsed by or affiliated with Rockstar Games or
Take-Two Interactive.
