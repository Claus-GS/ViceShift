# How Vice Shift works

Notes for anyone reading the code or building something like it. What's here was found on GTA VI build 1.0.2.1 under
VODKA and larp with ViceHook 0.24.0.

## What the game gives a script, and what it doesn't

- **No gearbox natives.** GTA VI's native list has nothing to read or set a car's gear, revs or clutch.
- **Control blocks are ignored while driving.** `DISABLE_CONTROL_ACTION` on `INPUT_VEH_ACCELERATE` or the vehicle
  actions has no effect on GTA VI's driving, so a script can't cut the throttle or stop Circle working the
  headlights. `IS_CONTROL_PRESSED` still reads them correctly.
- **Power can only go up.** `SET_VEHICLE_CHEAT_POWER_INCREASE` below 1 is ignored; above 1 it works.
- **Setting the speed fights the physics.** `SET_VEHICLE_FORWARD_SPEED` every frame holds a limit, but it overwrites
  the car's velocity along its nose, which kills slides. Vice Shift 1.0 did this. Don't.
- **The car's own speed cap works.** ViceHook 0.24.0's `vehicleHandlingSet(car, VH_HANDLING_SPEED_CAP, m/s)` sets the
  cap the physics applies to the car's whole speed, every frame. A car at its cap simply stops gaining speed, its
  grip, slides and suspension untouched. That's the whole limiter.

## The gearbox

`mod/main.lua`, `gearbox()`. Each gear's top speed is `vmax * (gear / gears) ^ spacing`, where `vmax` is
`GET_VEHICLE_ESTIMATED_MAX_SPEED` (times `top_speed_scale`). Each frame the mod works out one number, the cap:

1. **The limiter**: the gear's top speed. In a slide the revs run ahead of the road speed (`spin`: with the throttle
   in and the car sliding, the driven wheels turn faster than the car moves), so the rev bar and the limiter's buzz
   come sooner; the cap stays, so the wheels keep spinning. In race mode the cap in a slide is the gear's
   top divided by `spin`, but never below the current speed: wheelspin on the limiter gains nothing, and isn't braked.
2. **A downshift past the limit** (when over-rev protection is off): the cap comes down from the current speed at
   `downshift_braking` m/s per second, never all at once.
3. **The bog**: in too high a gear the cap sits just above the current speed and lets it rise only as fast as the
   gear would pull, a share of how quickly this car speeds up in a good gear (measured as you drive).
4. **The shift gap**: for `shift_time` after a shift the cap holds the speed.
5. **Engine braking** (off by default, config only, experimental): off the throttle the cap sits just below the
   current speed. GTA VI's cap stops the car's drive rather than slowing it, so with the throttle off this does little.
6. **The clutch** (when on and held) overrides the rest: the cap comes down from where it was as a coasting car slows,
   so the game's own drive, still pushing while the throttle is in, gains nothing.

The smallest wins and goes to the plugin. Reversing and standing still on the brake have no cap (unless the clutch is
held).

**The clutch.** While it's held the rev bar follows the throttle alone, up to the limiter, and a shift has no gap of
its own. When it's let out, the gap between the engine's revs and the wheels' (the road speed over the gear's top) sets
a kick: the power goes up by `clutch_kick` times that gap and fades out over 0.4 s.

**Low-gear torque.** The game's automatic would be in a higher gear at most speeds, so holding a short gear would
otherwise feel weak. The mod raises the car's power (`SET_VEHICLE_CHEAT_POWER_INCREASE`) by how much shorter the
chosen gear is than the one the automatic would use, up to `low_gear_torque`. Race mode leaves the game's own power.

**The limiter's buzz.** At full strength through `PAD::SET_CONTROL_SHAKE`: one 140 ms tap when the needle reaches the
shift point (where the bar blinks) with the throttle in and a gear left to go up to, then, on the limiter, 60 ms pulses
eight times a second, on and off, which the hand feels better than a steady hum.

**What's left.** The game's automatic still runs underneath. Its shifts are short dips in drive, and the engine sound
follows its gear, not yours. Fixing that needs the gearbox's fields in the vehicle's memory, which nobody has mapped
for GTA VI yet.

## The plugin and its messages

`plugin/ViceShift.cpp`. The Lua mod and the plugin talk over ViceHook's event bus:

| Event | From | Value |
|---|---|---|
| `viceshift:state` | Lua, on every change and at least every 200 ms | `{"cap": m/s or 0, "hide": SDL button bits}` |
| `viceshift:hello` | Lua, every 2 s until answered (30 s) | `{}` |
| `viceshift:plugin` | plugin, at start, when hooked, and on hello | `{"version": 2, "build": "1.4.0", "hooked": bool}` |
| `viceshift:cap_refused` | plugin | `{}` |

The plugin applies the cap to the player's car while the player drives it and the last state is under 1 s old, and
resets it otherwise. Hidden buttons come back 0.4 s after the last state. So when the Lua mod stops (an error, a
reload) nothing stays stuck.

**The pause menu.** GTA VI has no native that says the game is paused, and the Lua mod may keep running then, so
Circle (back, in the menus) would stay hidden. The game's clock (`vh.game_time`, `GET_GAME_TIMER`) stops while it is
paused, so when it hasn't moved for 150 ms the mod sends no cap and no hidden buttons. It only trusts the clock once
it has seen it move.

## Keeping Circle and Square from the game

Under VODKA and larp the game reads the pad through SDL 3, and ViceHook hooks `SDL_GetGamepadButton` with MinHook,
which leaves a 5-byte jump (`E9 rel32`) at the function's start. The plugin points that jump at a small relay page of
its own within 2 GB, which jumps to its filter; the filter calls where the jump went before (ViceHook's detour) and
answers "not pressed" for the hidden buttons. ViceHook, and so the Lua mod, still see every button.

The change is one atomic 8-byte compare-and-swap of the function's first 8 bytes, so a game thread running through
the jump at that moment takes either the old route or the new one. Every 2 s the plugin checks the jump is still its
own; when ViceHook hooks a newly loaded SDL3.dll or moves its hook, the plugin hooks again. Before a plugin reload,
ViceHook's unload handler puts the original jump back (only if it is still the plugin's). `plugin/test/hook_test.cpp`
runs this code on real machine code under Linux.

## The drift camera

A script camera that is moved, re-attached or has its field of view set every frame makes the game treat each frame
as a camera cut. DLSS then throws away its history every frame: the picture goes grainy and stutters. A camera that is
attached once and left alone is clean.

**"blend" (the default).** Two cameras are attached to the car and pointed at it, and the one that isn't showing is
moved to the swing's next place; then `SET_CAM_ACTIVE_WITH_INTERP` has the game blend to it over 200 ms. The next
blend starts a frame before this one ends, so the swing never pauses. The offsets are in the world's axes
(`ATTACH_CAM_TO_ENTITY` with `isRelative` false): the cameras follow the car's position but not its turning, so the
view holds steady while the car swings in it. A check after the first blends compares where the camera is with both
readings and goes over to the car's axes if the game reads it that way. The look direction follows a critically
damped spring (stiffness `cam_lag`, solved exactly, so it can't overshoot), aimed at the travel direction; each blend
aims where the spring will be when the blend ends. The swing (`cam_swing` times the slide, at most 80 degrees) fades
in between 4 and 12 m/s and out between 80 and 150 degrees of slide, so a spin or backing up turns the aim smoothly
back behind the nose.

**Which frame carries it.** Following a turn with 200 ms blends in the world's frame is a string of visible steps,
worst in a donut, where the aim turns as fast as the car. But there the aim hardly moves against the car. So each
blend's camera is attached in whichever frame the aim moves least in: the car's (`isRelative`, the game turns it with
the car every frame it draws) when the spring turns with the nose, as through a steady turn, a donut or at a crawl;
the world's when the car turns under the aim, as in a flick. With hysteresis: over to the car's frame when the aim's
turn against the car is under 0.8 times its turn in the world (less 0.15 rad/s), back when it is over 1.25 times (plus
0.15). The swing is the same spring either way.

**Looking behind.** R3 held cuts to a camera riding in front of the car, looking back, and cuts back on release (a
blend between the two would pass through the car). Backing up on purpose does the same until the car drives forwards:
within 45 degrees of straight back, between 1 and 11 m/s, turning slower than 1 rad/s, within 2.5 s of a real stop
(under 1 m/s for a quarter second; a hit passes through 0 far quicker), with the brake / reverse held, for 0.3 s.
R3 then looks the other way.

**"prop".** The camera is made once, attached to a small prop (`prop_am_bag_clutch_01a`, made invisible and without
collision), and pointed at the car with `POINT_CAM_AT_ENTITY`. To swing it, the mod attaches the prop to the car at a
new offset (in the car's own axes) when it has moved more than 2 cm. Re-attaching the prop doesn't count as a camera
cut, and the game carries both with the car on every frame it draws, between the mod's ticks too. Field of view,
distance and height changes from the menu are applied once.

The swing aims the camera along where the car is going rather than where it points: the travel direction comes from
how the car's position moved between ticks (ticks come unevenly, so only the direction is used, at the game's own
speed), blended with the nose by `cam_swing` and smoothed by `cam_lag`. The game moves an attached prop one physics
step after the car, so a camera on a prop trails the car by about 24 ms, and with uneven frames the car shakes in the
picture; that is why "blend" is the default.

**Race mode** has no drift camera: the game's own camera shows, and the drift camera comes back with drift mode if it
was on.

**The phone and the wheel.** While `vh.phone.is_open()` says the phone is open (its map and camera too), or L1 is
held for the game's wheel (unless L1 is the clutch), the drift camera is removed and the game's own camera shows; it
comes back as soon as they close.

**Other cameras.** 1.5 s after it starts, the mod checks that `IS_CAM_RENDERING` says its camera is showing and that
`IS_GAMEPLAY_CAM_RENDERING` said the game's camera was showing before and isn't now. If both hold, the mod can trust
them: when its camera stops showing (a cutscene took the screen), it removes it without touching the rendering, and
makes it again once the game's own camera is back. It also never starts while another camera is showing.

**Reloads.** When the mod's files change, ViceHook runs its unload function, where natives can be refused. A camera
left behind is recorded with `vh.keep` and removed at the next start; the prop is tagged with `vh.entity_owner` and
found with `vh.entities_owned`.

## Testing without the game

`tools/fake-game.lua` is ViceHook's stand-in for its whole Lua API. `tests/support/sim.lua` adds a car with simple
physics, a stand-in for the plugin that applies the cap a frame later, and cameras that follow the rules above. The
tests drive it frame by frame: `lua5.4 tools/test.lua`.
