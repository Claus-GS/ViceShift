# Vice Shift 1.7.0

A sequential manual gearbox and a drift camera for GTA VI story mode. Needs ViceHook 0.24.0 or newer and
`ViceShift.asi` in the mods folder beside `ViceHook.dll`. https://github.com/Claus-GS/ViceShift

| Pad | Keyboard | |
|---|---|---|
| Circle (Xbox B) | Page Up | Shift up |
| Square (Xbox X) | Page Down | Shift down |
| L1 (Xbox LB), held | `key_clutch` | Clutch, when it's turned on in the menu |
| R1 + D-pad right held half a second | F12 | Menu: on/off and every setting |
| R1 held, then R3 (click the right stick) | `key_view` | In-car view on and off, while you drive (R1 first: R3 alone looks behind) |
| R1 held, then L1 | `key_toggle` | Automatic, and back to your own gears (R1 first) |
| Square, stopped in 1st | Page Down | Neutral, when it's turned on in the menu; a shift up is 1st again |
| Left stick turned half a circle | `key_ignition` | The key: starts the engine when it is off (after a stall, or in a car you just got into) |
| Left stick turned a full circle | `key_ignition` | Switches the engine off: standing still, both pedals out, the stick let go first |
| Right stick, pushed left or right | | Look to that side (drift camera) |
| R3, held | | Look behind (drift camera; it turns round by itself when you back up from a stop). L3 and R3 together are the game's |

- Each gear has a real rev limiter: on it the car gains no more speed, its physics otherwise untouched. It buzzes
  the pad.
- A downshift that would over-rev is refused (the gear flashes red). Too high a gear bogs, and far too high a gear
  (third or higher, almost standing) stalls: back to first or second to start again. A shift up has a short gap.
- Downshifts are rev-matched (no gap, no jolt; the menu turns that off), and the engine brakes off the throttle.
- Launch control: standing in first, hold the brake and full throttle until the panel says LAUNCH, then let the
  brake go.
- Drift mode's handbrake assist: with the steering over, the handbrake turns the car in a little more, and letting it
  go with the throttle in gives a short kick.
- Drift mode's left-foot braking: in a slide with the throttle held, the brake slows the car gently without ending
  the slide (the panel says LEFT FOOT). Lift the throttle for the full brake. `left_foot_brake` in `config.lua`
  sets how gently; 0 turns it off.
- Drift mode's score: a box above the gear panel counts points while the car slides (more angle and speed, more
  points), with a multiplier for changing sides and for long chains. A chain banks a moment after the slide ends; a
  hit, a spin or reversing loses it. Your best is kept.
- Drift mode: short gears pull harder than the game's automatic (drift torque), and the wheels keep spinning on the
  limiter in a slide. Race mode: the game's own grip, no drift torque, and wheelspin is held at the limiter. The drift
  camera works in both.
- The clutch (optional): hold it to rev with no drive and shift without a gap; let it out with the revs up to kick.
- Neutral (optional, *Neutral under 1st* on the Gearing page): stopped in first, a shift down is N, where the engine
  revs and nothing drives the car. Never while you drive, nor by a shift down too many as you brake to a stop.
- Every button and key can be changed in the menu: *Buttons >*, and *Keyboard >* under it. Press a row, then the new
  button.
- Motorbikes and quads get their own gears and no key to turn: their engine is the game's, or a kickstart mod's.
- While manual is on, Circle and Square (and L1 with the clutch on) are kept from the game, so they don't work the
  headlights or the door. A DualSense under VODKA needs Controls, Controller, PlayStation controller input: SDL.
- The drift camera swings with the slide. It is the game's own camera, placed by `ViceShift.asi` on every frame the
  game draws, so it is as smooth as your frame rate; looks behind and to the sides are swung round the car, not cut.
  It steps aside while the phone is open, and for cutscenes. It needs `ViceShift.asi` and game build 1.0.2.1.
- The in-car view (*In-car view* in the menu, off as the mod comes; *In-car view settings >* under it): the game's
  own first person while you drive a car, with your head leaning and looking into the slide like Assetto Corsa's
  NeckFX. Driver's seat, hood or bumper view; presets from Steady to Drift sharp; NeckFX's options and more.
- Every car gets the same gears (6th to 247 km/h) and the same camera, the same height above the road.
- The engine sound still follows the game's own automatic gearbox.

The menu's changes are kept, also through updates. `config.lua` has the starting values and what the menu doesn't:
gears per model and models to leave automatic. Save it while the game runs and the mod reloads.
A line you edit there wins over a value the menu kept for that setting before.

**Developer page.** *Developer >* in the menu opens the drift camera's inner numbers as sliders, to try while you
drive. What you set is kept; *Back to built-in* puts the mod's own numbers back. The page is `dev.lua` beside
`main.lua`: take the file out and the row is gone. Found numbers that feel better? Tell us on GitHub.

**Game's own gearbox** (a switch on the Developer page) can cost frame rate on some PCs. We have not found why yet: a fix or a
report is very welcome.

If something's off, `ViceHook.log` in the mods folder has a line from `Vice Shift` or `ViceShift.asi` saying why.

MIT licence (LICENSE). A fan-made mod, not affiliated with Rockstar Games or Take-Two Interactive.
