# Vice Shift

A Forza-style **sequential manual gearbox**, a **drift chase camera** and an **in-car view** for GTA VI story mode
on PC, as a [ViceHook](https://github.com/0x000NULL/vicehook) mod.

> [!IMPORTANT]
> **Vice Shift is now part of [ViceUnleashed](https://github.com/Claus-GS/ViceUnleashed)**, with wheelies and a kickstart for bikes, rally stages, and a camera for helicopters and planes, all in one mod with one
> menu. Get [ViceUnleashed](https://github.com/Claus-GS/ViceUnleashed/releases/latest) instead, and take Vice Shift out before
> you install it (`ViceShift.asi` and `scripts\vice-shift` in the mods folder): the two can't run together.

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

<p align="center">
  <b><a href="https://libertycity.net/files/gta-6/250846-vice-shift-manual-gearbox-drift-chase.html">Download Vice Shift on LibertyCity</a></b>,
  where the full clips play with sound.
</p>

Circle shifts up, Square shifts down, and L1 can be a clutch. Each gear has a real rev limiter, which buzzes the
pad: on it the car gains no more speed, and the game's own physics are otherwise left alone, so slides and drifts
behave as they should. In drift mode short gears pull harder than the game's automatic would, so you can hold 2nd or 3rd and
keep the rear wheels spinning through a drift; race mode keeps the game's own grip. The drift camera swings out with
the slide, like the chase cams in Assetto Corsa or Forza, and is worked out anew on every frame the game draws, so it
is as smooth as your frame rate.

- Real rev limiter through the car's own physics speed cap. Nothing ever sets the car's speed.
- Refuses a downshift that would over-rev (the gear flashes red), or lets you take it, with no drive until the car is
  back under that gear's limit.
- Too high a gear bogs, and far too high a gear stalls the engine; each shift up has a short gap in drive, as a
  real one does.
- Rev-matched downshifts (or, turned off, a gap and a jolt), and engine braking off the throttle, most in a low gear.
- Launch control: standing in first, hold the brake and full throttle, then let the brake go.
- A handbrake drift assist: with the steering over, the handbrake turns the car in a little more, and letting it go
  with the throttle in gives a short kick.
- Left-foot braking: in a slide with the throttle held, the brake slows the car gently without ending the slide.
- A drift score and combo counter above the gear panel: angle and speed score, changing sides and long chains
  multiply, a hit loses the chain.
- Drift mode or race mode: extra pull in low gears and wheels that keep spinning on the limiter in a slide, or the
  game's own grip with wheelspin held at the limiter. The drift camera works in both.
- An optional clutch on L1, as in Forza: hold it to rev with no drive and shift without a gap, let it out with the
  revs up for a clutch kick.
- The pad taps once at the shift point and throbs on the limiter, so you feel when to shift.
- Circle and Square (and L1 with the clutch on) are kept from the game while you drive in manual, so they don't flash
  the headlights or open the door. Menus, the phone and the pause menu get them back.
- The drift camera steps aside while the phone is open. R3 looks behind, the right stick looks left or right, and
  backing up from a stop the view turns to where the car goes: each is swung round the car, never a cut. (The game
  doesn't get R3 then: its own look behind is one.)
- An in-car view: the game's own first person with your head leaning and looking into the slide, as Assetto Corsa's
  NeckFX does, from the driver's seat, the hood or the bumper.
- Every car feels the same: the same gears (6th to 247 km/h) whatever the car's own top speed, and the same drift
  camera, the same height above the road on a low car as on a tall one.
- Gear panel with a rev bar that shows where the shift point is and flashes shift lights when you reach it (yellow
  at the ends, red, blue in the middle), in km/h or mph.
- In-game menu (F12) for everything, the buttons and keys too, kept between sessions.
- Automatic and back to your own gears with R1 and L1, and a Neutral under first for those who want one.
- Cars get 6 gears and motorbikes and quads 5, or set your own per model. Bicycles, boats, aircraft, trains and EVs
  stay automatic.
- About 0.3 ms a frame.

## Help wanted: test it, improve it

Vice Shift is young, and it's built on a game whose insides are still being mapped. It needs more people driving it
in more cars and on more setups, and people making it better. **Testers and contributors are very welcome.**

- **Test it** and say what feels wrong or breaks: [open an issue](../../issues/new/choose) with the car, your runner
  and pad, and the `Vice Shift` / `ViceShift.asi` lines from `ViceHook.log`. For a camera problem, a short clip
  says the most.
- **Tune the drift camera**: *Developer >* in the menu (`dev.lua`) has its inner numbers as sliders, live while
  you drive. Numbers that feel better are welcome.
- **Game's own gearbox** (a switch on the menu's Developer page) can cost frame rate on some PCs, and we have not found why yet. A
  fix or a report of what you see would help a lot.
- **Improve it**: pull requests of any size are welcome: fixes, tuning, features, docs.
  [CONTRIBUTING.md](CONTRIBUTING.md) says how to build it and run the tests without the game.

**Where it's going: full simulator support.** The goal is to drive GTA VI like a sim:

- steering wheels, pedals (a real clutch pedal), H-pattern and sequential shifters and handbrakes;
- force feedback;
- the game's own gearbox found in memory, so the engine sound follows your gear and the automatic stops shifting
  underneath;
- per-car gearing and tuning, and a camera that keeps clear of walls.

If you can help with any of these, open an issue or a pull request.

## Requirements

- GTA VI (PC build 1.0.2.1) under a runner that ViceHook supports: VODKA, larp, VIctory or darner.
- [ViceHook](https://github.com/0x000NULL/vicehook/releases) **0.24.0 or newer**, with `ViceLua.asi` (installed by
  ViceHook's `install.bat`) or ViceMenu.
- The drift camera and the in-car view are the work of the plugin, `ViceShift.asi` (in the zip), and need game build
  1.0.2.1. Without the plugin or on another build the gears still work, the game's own camera shows, and
  `ViceHook.log` says why.
- Hiding Circle and Square from the game needs a runner that reads the pad through SDL 3 (VODKA and larp do). On
  other runners everything else works, and those buttons still do their usual job as well.
- **A DualSense under VODKA:** set VODKA's *Controls → Controller → PlayStation controller input* to **SDL**. On
  *Auto* or *Native* VODKA reads the pad from its raw reports and nothing can keep Circle and Square from the game.
  (SDL mode turns off the adaptive triggers and the light bar; rumble still works over USB.)

## Install

Close the game first.

**With ViceHook's installer** (recommended): download `ViceShift-<version>.zip` from
[LibertyCity](https://libertycity.net/files/gta-6/250846-vice-shift-manual-gearbox-drift-chase.html), which has the
newest version, or from [Releases](../../releases), then from a command prompt in ViceHook's folder:

```
install.bat -Mod path\to\ViceShift-1.7.0.zip
```

It installs into every mods folder it finds, and `install.bat -RemoveMod vice-shift` takes it out again. An
update keeps what you set in the menu; `config.lua` is replaced, so copy any edits you made to it first.

**By hand:** open the zip and copy

- `asi\ViceShift.asi` into the mods folder, the one with `ViceHook.dll` in it (for VODKA, `mods` next to
  `vodka.exe`);
- the `scripts\vice-shift` folder into that mods folder's `scripts` folder, so you end up with
  `mods\scripts\vice-shift\main.lua`.

Start the game. `ViceHook.log` in the mods folder should say, within a few seconds:

```
ViceShift.asi: 1.7.0 loaded, under ViceHook 0.24.0
ViceShift.asi: the shift buttons are kept from the game while manual is on (...)
Vice Shift 1.7.0 loaded: manual, 6 gears (bikes 5), Circle up / Square down, F12 opens the menu
Vice Shift: ViceShift.asi 1.7.0 is there, the shift buttons are kept from the game
```

## Controls

| Pad | Keyboard | |
|---|---|---|
| Circle (Xbox B) | Page Up | Shift up |
| Square (Xbox X) | Page Down | Shift down |
| L1 (Xbox LB), held | `key_clutch` | Clutch, when it's turned on |
| L2 + R2 held, standing in 1st | brake + throttle | Launch control: let the brake go to launch |
| R1 + D-pad right held half a second | F12 | Menu: on/off and every setting |
| R1 held, then R3 (click the right stick) | `key_view` | In-car view on and off (first person and back), while you drive |
| R1 held, then L1 | `key_toggle` | Automatic, and back to your own gears |
| Square, stopped in 1st | Page Down | Neutral, when it's turned on (*Neutral under 1st*); a shift up is 1st again |
| Left stick turned half a circle | `key_ignition` | The key: starts the engine when it is off |
| Left stick turned a full circle, standing still | `key_ignition` | Switches the engine off |
| Right stick, pushed left or right | | Look to that side (drift camera) |
| R3, held | | Look behind (drift camera) |
| L1, then D-pad down, held a second | | Set a spawn point where the car is |
| L1 + D-pad up held half a second | | Back to the spawn point, at the speed and gear it had (repaired with *Fix car on respawn*) |

While the D-pad's down, left or right arrow is held (the game's Quick Navigation and its other held menus) the
right stick, L1, R1 and R3 are the game's: no look, no clutch, no spawn point, and they aren't kept from the game.
L1 held before the arrow stays the mod's: the clutch, and with the down arrow the spawn point.
Nothing of the mod's is on screen under those menus: the gear panel, the key's dial and the drift score go the
moment the arrow is pressed and are back a moment after it is let go, and the mod's menu doesn't open over them.
For the mod's menu press R1 first or together with the arrow: the game doesn't get that arrow then.
The two quick buttons take R1 first. With R1 held R3 is kept from the game and looks nowhere, and its click
switches the view; L1 is kept from it too, and a press goes from your own gears to the game's automatic or back. R3
on its own looks behind, L1 on its own is what it always was, and while you aim or have a weapon out L1 is the
game's. R1 with a D-pad arrow or with L3 is left to other mods' menus, and L3 with R3 to the game.

Every button and key above can be changed on the menu's **Buttons** page.

The key (*Ignition start* on the Gearing page). After a stall, and in a standing car you have just got into, the
engine is off: the panel says so and a small dial shows the left stick. Turn the stick half a circle, either way,
and the game's starter turns. A full circle of the stick switches a running engine off (*Engine off by hand*),
where nothing else can be meant by it: the car standing still on its wheels, both pedals out for half a second,
and the stick let go before the turn. Past the half the dial comes up with its dots lit, and they go out as the
stick goes on round. Steering never does it, through the middle or round the rim, nor does a slide's end, rocking
a car back onto its wheels, or a turn with a menu or the phone up. Let the stick go before you turn it again to
start. A car you take from its driver is running, and stays on. Motorbikes and quads have no key: their engine is
the game's, or a kickstart mod's.

A look swings the view round the car and changes no camera. Backing up from a stop with the brake held, the view turns to where you're going by itself and turns back when you drive off (*Reverse view* on the drift camera's page turns that off; R3 then looks back). Holding L1 for the game's wheel stands the drift camera aside (unless L1 is your clutch). All of these can be changed in `config.lua`. The headlights stay on your runner's own key (H under VODKA).

## The menu

F12 opens it, or R1 and D-pad right held together for half a second on the pad (R1 and an arrow, like Vice Bike's menu); Up/Down and Left/Right (or the d-pad and the mouse) work it; F12, Esc or Circle closes it. While it's
open, the d-pad and face buttons steer it and are kept from the game, so they don't open the phone or work the
lights. What you change there is kept and survives updates. **Reset to config.lua** drops it again, at a second
press.

It's a short main page and a page each for the gears, the brakes, the buttons, the drift camera and the in-car view
(a button opens each; **Back**, Esc or Circle goes back, with the cursor on the row that opened the page):

- main page: everything on/off, manual gears on/off, **Each car's own gear count** (as many gears as the car has in
  the game), whether the plugin's limiter and button hiding are working and each gear's top speed, race mode, the
  drift camera on/off, the in-car view on/off, the pad's shift rumble, the gear panel, the drift score, fixing the car on respawn;
- **Gearing**: the number of gears, gear spread (lower = shorter, punchier low gears), gear length,
  drift torque, shift time, the bog and the stall, the ignition start (turn the key after a stall) on/off,
  its starter sound (the game's own starter turns; off: the engine is on at once) and engine off by hand (a
  full circle of the stick, with the car standing, switches the engine off),
  rev-matched downshifts, **Neutral under 1st** (stopped in first, a shift down is N), the clutch and its kick;
- **Braking**: brake strength, engine braking, the handbrake drift assist;
- **Buttons**: the pad's buttons, and on **Keyboard** under it the keys. Press a row, then the new button; where it
  takes two, hold the first and press the second. Triangle (Delete on the keyboard) is none. A button with other work
  in the game or in the mod is refused, and the line at the foot says why;
- **Drift camera settings**: swing, swing speed, distance, height, field of view, and the reverse view on/off (the
  camera works in drift mode and in race mode);
- **In-car view settings**: the game's own first person while you drive a car, with your head leaning and looking
  into the slide as Assetto Corsa's NeckFX does (off as the mod comes; the drift camera waits while it's on). The
  view (driver's seat, hood or bumper), a preset (Steady, Race, Standard, Rally, Drift, Drift sharp), and two pages
  under it: **Following** (slide following with its amount, speed and start; track following, into the bend you're
  on, with its amount, speed and distance; steering following, for when track following is off) and **Head and
  position** (lean, tilt, braking and power, bumps, and each view's height and forward).

The bikes' gears, mph, the panel's size and position, hiding the buttons, over-rev protection, launch control and
left-foot braking are set in `config.lua`.

## Settings file

`scripts\vice-shift\config.lua` holds the starting values, with a comment on each. It also has what the menu
doesn't: gears per model (`gears_by_model = { banshee = 7 }`, by the names ViceHook.log gives as you get in),
models to leave automatic (`skip_models`), and `power` (more engine on top).
Save it while the game runs and the mod reloads. A line you edit here wins over a value the menu kept for that
setting before; change it in the menu afterwards and the menu's value wins again.

## How it works

GTA VI has no native for its gearbox, and its driving ignores a script's control blocks and any engine power below
normal. So Vice Shift simulates the gearbox on top of the game's automatic and enforces it through the one thing
the physics does obey: the car's own speed cap, which ViceHook can set per car. Each frame the Lua mod works out
the cap for the gear, the revs and what you're doing, and the small native plugin `ViceShift.asi` applies it. The
plugin also filters Circle and Square out of what the game reads from the pad, after ViceHook's own hook, so ViceHook
and the mod still see them.

The drift camera is the game's own third-person camera. `ViceShift.asi` places it on every frame the game draws,
from where the car is on that very frame, by the mod's rule: behind where the car is going in a slide, trailing the
nose through a turn, and holding still while the car only swivels in the picture, up to 8 degrees. The looks (R3,
the right stick, the view behind while backing up) are swung round the car the same way, a little further on every
frame. There is no script camera, and nothing is blended or cut: a camera that a script moves makes the picture
grainy under DLSS, and one that a script blends runs on the script's frames, which are fewer and less even than the
game's. The plugin's work for it is about a hundredth of a millisecond a frame.

The in-car view is made the same way: the plugin asks the game for its own first person and adds the head's
movement to the game's camera on every frame it draws.

[docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md) has the details, for anyone building on it.

## Known limits

- **The engine sound, and the game's own gear changes underneath, are still the game's.** The game's automatic
  keeps shifting under the simulated gearbox, so the engine note doesn't follow your gear, and now and then you can
  feel the game's own shift as a short dip in drive.
- **You can't aim or shoot from the car with the drift camera on.** Aiming needs the game's own camera, and the drift
  camera keeps it off screen. So keep the police out of it, or turn the drift camera off before trouble starts.
  A weapon left out is put away, before the drift camera starts if you get in with it out (`put_gun_away = false`
  in `config.lua` leaves it out). New in 1.4.0 and not yet confirmed in the game.
- **The drift camera doesn't avoid walls**, so it can clip through them in tight spots.
- **The drift camera and the in-car view work in game build 1.0.2.1 only**, and not beside another mod that moves the
  same camera of the game's (for first person: fp-drivecam, FirstPersonRealism). Then the game's own camera shows,
  and `ViceHook.log` says why.
- **Story mode only.**

## If something's off

| You see | It means |
|---|---|
| The menu says *ViceShift.asi missing: no limiter* | `ViceShift.asi` isn't next to `ViceHook.dll`, or ViceHook is older than 0.24.0. The gears still shift, but nothing limits the speed, and there is no drift camera or in-car view. |
| The menu's row says *Drift camera (restart the game)* | After an update the game still has the older `ViceShift.asi` in memory. Close the game and start it again. |
| The menu's row says *Drift camera (needs ViceShift.asi)* | The plugin isn't there: see the first row. |
| *Shift buttons not hidden* | ViceHook.log says why. Usually the runner doesn't read the pad through SDL 3. |
| *Limiter: can't cap this car* | ViceHook couldn't set that car's speed cap. ViceHook.log says why. |
| *Limiter on; this pad's buttons can't be hidden* | The game reads the pad some other way. A DualSense under VODKA: set *PlayStation controller input* to *SDL* (see Requirements). |
| *ViceShift.asi is old* | Copy in the `ViceShift.asi` from the same release as the scripts. |
| The mod stopped | ViceHook.log has the error. Save `config.lua` (or reload Lua mods) to start it again. |
| F12 does nothing | Another window has the keyboard (the pad still reaches the game, so it's easy to miss): click into the game. If the runner's own keys (VODKA's F10) don't work either, that's it. |
| Another mod uses F12 | ViceHook.log names it. Give the menu another key: *This menu* on its Keyboard page (*Buttons >*, *Keyboard >*), or `key_menu` in `config.lua`. |

When reporting a problem, please include the `Vice Shift` and `ViceShift.asi` lines from `ViceHook.log`, your
ViceHook version and your runner.

## Building from source

On Linux, WSL or MSYS2, with Lua 5.4, luacheck, MinGW-w64 and zip:

```
scripts/build.sh
```

It checks the versions agree, lints, runs the offline tests (`lua5.4 tools/test.lua`, no game needed, using
ViceHook's stand-in game) and the plugin's hook test, builds `ViceShift.asi`, and writes
`dist/ViceShift-<version>.zip`. GitHub Actions runs the same on every push and pull request; its Release workflow
(run from the Actions tab, or for a pushed `v*` tag) publishes the zip. [CONTRIBUTING.md](CONTRIBUTING.md) has more.

The plugin is one file, `plugin/ViceShift.cpp`, with no dependencies beyond Windows. Releases are built with
MinGW-w64; MSVC is untested but should work with `cl /std:c++17 /O2 /LD /EHsc plugin\ViceShift.cpp
/Fe:ViceShift.asi`.

## Credits

Made by Claus. Built on [ViceHook](https://github.com/0x000NULL/vicehook) by Ethan Aldrich, whose per-car speed cap
makes the limiter possible. Where the game finishes its cameras, which the drift camera and the in-car view use,
was found in [FirstPersonRealism](https://github.com/watafoki/FirstPersonRealism) by watafoki and
[fp-drivecam](https://github.com/reqlay/fp-drivecam) by reqlay (both MIT). The in-car view's head movement follows
Assetto Corsa's NeckFX; the code is our own.

## Licence

MIT, see [LICENSE](LICENSE). Third-party material in the repository is listed in [NOTICE.md](NOTICE.md).

Vice Shift is a fan-made mod, not made by, endorsed by or affiliated with Rockstar Games or Take-Two Interactive.
