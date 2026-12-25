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

`mod/main.lua`, `gearbox()`. Each gear's top speed is `vmax * (gear / gears) ^ spacing`, where `vmax` is 68.6 m/s
(247 km/h) times `top_speed_scale` on every car: 64, 108, 147, 182, 215 and 247 km/h with six gears. The gears don't
come from the car's own top speed, so every car shifts at the same speeds and feels alike; a faster car simply runs
on past 247 km/h in its top gear, which has no limiter.

**How many gears.** The `gears` setting, for every car; or, with `car_gears` (the main page's "Each car's own
gear count"), as many as the car has in the game. A Lua script on ViceHook 0.24 can't read that, the plugin can
(the game's gearbox in memory, as for `native_gears`): the plugin reads the player's car's gearbox while the state
it is sent says `"native": 1`, and with `"gear": 0` it holds no gear, it only looks. So as the player sits down in
a car whose count isn't known yet, the mod sends that for a moment (`HAND.OWN.ask`, at most 3 s), takes the count
from the plugin's `viceshift:gearbox` answer, keeps it by the model's name for the run and spreads its gears again
over that many (`HAND.ownGears`). An answer of "no" (an electric car, another game build) keeps the `gears` setting;
a reason that isn't the car's own stops the asking for the run. Only the count is the car's: the top gear's speed,
the spread and everything below are the mod's.

Each frame the mod works out one number, the cap:

1. **The limiter**: the gear's top speed. In a slide the revs run ahead of the road speed (`spin`: with the throttle
   in and the car sliding, the driven wheels turn faster than the car moves), so the rev bar and the limiter's buzz
   come sooner; the cap stays, so the wheels keep spinning. In race mode the cap in a slide is the gear's
   top divided by `spin`, but never below the current speed: wheelspin on the limiter gains nothing, and isn't braked.
2. **A downshift past the limit** (when over-rev protection is off): the cap comes down from the current speed at
   `downshift_braking` m/s per second, never all at once.
3. **The bog**: in too high a gear the cap sits just above the current speed and lets it rise only as fast as the
   gear would pull, a share of how quickly this car speeds up in a good gear (measured as you drive).
4. **The shift gap**: for `shift_time` after a shift the cap holds the speed.
5. **The clutch** (when on and held) overrides the rest: the cap comes down from where it was as a coasting car slows,
   so the game's own drive, still pushing while the throttle is in, gains nothing. **A stalled engine** does the
   same, coming down faster (a dead engine in gear drags the car to a stop), and **launch control** holds the cap at
   nothing while it is armed.

The smallest wins and goes to the plugin. Reversing and standing still on the brake have no cap (unless the clutch is
held).

**Pushes.** The cap stops a car's drive but doesn't slow it, so three things push the car instead, each a small
change of speed in the car's own axes (`push()` and `twist()`: an impulse scaled by the car's mass, so every car gets
the same), at most 0.2 m/s in a frame:

- *Engine braking*, off the throttle with the clutch out: `engine_braking` m/s per second at the top of first, by
  the share of the gear's range the car is at, a fifth of that in the top gear, fading to nothing as a slide passes
  about 60 degrees. `APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS`, backwards along the nose.
- *An unmatched downshift's jolt* (`rev_match` off): 4 m/s for a whole rev range that the engine had to gain, spread
  over a quarter of a second after the shift's gap. With `rev_match` on there is neither gap nor jolt: the needle
  flicks past the new gear's revs for 140 ms and the pad ticks.
- *Left-foot braking* (`left_foot_brake`, drift mode): the game's brake at any pedal ends a slide, so in a slide
  with the throttle held the mod takes the brake from the game (`DISABLE_CONTROL_ACTION` on `INPUT_VEH_BRAKE`, each
  frame) and pushes against the way the car travels instead: `left_foot_brake` m/s per second at the full pedal
  (3.5), in proportion to the pedal, the same on every car. It starts above 8 m/s, 12 degrees of slide and 20 %
  throttle with the brake pressed, and carries on above 5 m/s, 6 degrees and 10 %; the panel says LEFT FOOT. With
  the throttle lifted, in race mode, or once the pushes were turned off, the brake is the game's own. Untried in the
  game: the log says three times what it asked for and how much the car slowed.
- *The handbrake assist's turn* (drift mode): `APPLY_FORCE_TO_ENTITY` twice, the nose pushed one way and the tail
  the other 1.4 m out, so the car turns and doesn't move: 0.6 m/s per second at each end with full steering, fading
  out over 0.6 s from when the handbrake goes on, and to nothing as the slide passes 35 degrees. The handbrake is the
  game's own `INPUT_VEH_HANDBRAKE`, whatever it is on (Cross / A on a pad in GTA VI; R1 was taken for it too until
  Dec 21, as in GTA V, and gave the turn and the kick with no handbrake on). Letting it go after at least
  150 ms with the throttle in raises the power to 1.3 times, fading over half a second.

`pushCheck()` looks at each push on the next frame. A change of more than 3 m/s in the car's speed in one frame after
a push, or a jump of more than 2.5 rad/s in its turning after a turning push, with
`HAS_ENTITY_COLLIDED_WITH_ANYTHING` false, twice within a second, turns that kind of push off until the mod is loaded
again, with a line in the log. (Once is a hitch or a knock the game didn't report: in the game a single such frame
turned engine braking off after a push of next to nothing.) Three times a run the log also says what engine braking asked for over three seconds and how much the car
slowed (rolling and air included), which shows whether the game takes the numbers as meant.

**The stall** (`stall`, with `lug`). In third or higher, below 7 % of the gear's top speed with the clutch out for
half a second, the engine stalls: no drive, no extra power, the needle at nothing, STALLED on the panel. In first or
second, with the clutch in, in reverse or above 12 % it cranks for 0.6 s and runs again (with the key, `ignition`:
on the game's starter, below). The brake alone is left to
the game while stalled, since that is also how the car is put into reverse.

**The starter** (`starter_sound`, with `ignition`). The key's start asks the game for its own start
(`SET_VEHICLE_ENGINE_ON` with "at once" false): the starter turns and is heard, and the engine runs when the game has
it running, as when the game starts a car itself. "At once" is the game's way of skipping that, and was why the
key's start was silent. Nothing tells a mod when the engine has caught, so the mod's own engine counts as running
from the turn of the key (the gear is on the panel, the pedals are its own) and for a second and a half nothing
more is asked of the game's: an "at once" would cut its starter short. Then the engine is put on at once, in case
the game didn't, and held on for a second and a half more. With `starter_sound` off the engine is on at once, 0.2 s
after the half turn, with no starter.

**A car taken from its driver** (`HAND.TAKE`, `HAND.takeTick`, `HAND.taken`) runs, and gets no key. The game calls a
car the player's only once he sits in it, with the driver long out, so the player is watched on foot, with
`ignition` on only: ten times a second one question of three, turn about. Which car he is getting into
(`GET_VEHICLE_PED_IS_ENTERING`, asked both ways: its flag isn't documented) and whether he is pulling somebody out
(`IS_PED_JACKING`). Of the car he is getting into it is asked who is at the wheel, and once who was last; the last
one is asked after once more as he sits down. Another person at the wheel, pulled out, or last there and still
about, within ten seconds, and the car was taken: its engine is left alone. Which of these the game answers was not
known when this was written, so any one is enough and the log names it: `this car was taken from its driver (pulled
out): its engine stays on, with no key to turn`. Nothing of it is asked at the wheel.

**Off by hand** (`ignition_off`, with `ignition`; `HAND.keyOffTick`). The stick turned a full circle, one way,
within three seconds, switches a running engine off, where nothing else can be meant by it. The car has to stand
(under 0.5 m/s) on all its wheels with both pedals out, with no menu, phone or held menu of the game's up, for half
a second; then the stick has to be let go (inside 0.3 of its travel, and `key_ignition` up); only a turn begun
after that counts, and it is dropped the moment any of it stops being so. A full circle and not the start's half,
because a thumb rolled round the rim from one lock to the other is half a circle. So a turn begun while the car
still rolled, the turn that started the engine carried on round, steering (through the middle or round the rim),
a wobble at one side, and the stick whirled to rock a car off its roof all leave the engine alone. Past the half
the key's dial shows the turn (`HAND.keyDial`): all its dots lit, going out as the stick goes on round, so that
whoever tries the start's half turn sees there is more to it; up to the half nothing is drawn. Switched off, the
engine is exactly as it is in a car just got into: asked off on every frame, ENGINE OFF on the panel, the key's
dial up. A half turn starts it, once the stick has been let go in between, so one long turn isn't off and on
again; a stall or getting in afresh never waits for that. `key_ignition` does both from the keyboard, one press
each. Both gear paths call it, the mod's own gears and the game's gearbox. While the engine runs it asks nothing of
the game.

**Motorbikes and quads** have no key (`HAND.keyed`). On a bike the stick leans the rider, and a mod with a kickstart
(Vice Wheelie) switches the engine itself, each time the rider gets on; two mods asking the game for the opposite
about one engine is a bike that won't start. So nothing here asks the game about a bike's engine: no ENGINE OFF as
the rider gets on, and a stall is the mod's own (no drive for a moment, then it runs again). What is a bike is asked
of the game (`IS_PED_ON_ANY_BIKE`) and, because that says no for some, looked up by name: `HAND.MOTORBIKES` and
`QUADS`, the same lists as Vice Wheelie's.

**Launch control** (`launch_control`). Standing in first with the brake over half and the throttle over 90 % for
0.4 s arms it: the cap holds the car, the needle holds at 62 % and the panel says LAUNCH. The brake let go, the power
goes to `launch_boost` times and fades out over 1.5 s. Lifting the throttle lets go without a launch. It waits while
the starter turns.

**Standing aside** (a shop, a garage). The game has no "in a shop" for a mod to ask, so `standAside` goes by what
it can see: the car has stood still (under 0.5 m/s) for 0.7 s inside a building (`GET_INTERIOR_FROM_ENTITY` not 0),
or stands within 4 s of a fade to black. Then the drift camera is off, the panel isn't drawn, the gearbox takes no
shifts and no button is kept from the game. It ends above 2.5 m/s (1.25 with the throttle in). With the developer's
recorder on
(`cam_debug`, not in a release), a standing car logs the building's id and whether the game's camera shows, up to
eight times, to learn what a shop looks like.

**The drift score** (`drift_score`, drift mode). The slide's angle is the one between the way the car travels and the
way its nose points. Above 8 m/s and between 12 and 120 degrees it scores: 10 points a second at 15 degrees and
10 m/s, growing with both, times a multiplier. The multiplier goes up one for each change of side (after at least
0.4 s on a side) and one for each 5 s of drifting in the chain, up to x9. When the slide ends the chain waits 1.2 s
for the next; if none comes it is banked (a chain under 50 points is dropped without a word), shown for 2.5 s with a
grade (500 NICE, 1500 GREAT, 4000 SUPERB, 10000 LEGENDARY), and kept as the best in `store.json` when it is. Past
150 degrees, in reverse, or on a hit the chain is lost. A hit is a sudden loss of speed (more than the hardest
braking would take) with `HAS_ENTITY_COLLIDED_WITH_ANYTHING` true; the game is asked only when the speed has dropped
like that, so a kerb or a brush that doesn't slow the car costs nothing.

**The clutch.** While it's held the rev bar follows the throttle alone, up to the limiter, and a shift has no gap of
its own. When it's let out, the gap between the engine's revs and the wheels' (the road speed over the gear's top) sets
a kick: the power goes up by `clutch_kick` times that gap and fades out over 0.4 s. A launch and the handbrake's
kick use the same fade, with their own strength and length.

**Neutral** (`neutral`; `HAND.N`, `S.neutral`). A shift down in first, with the car stopped: under 0.5 m/s for 0.3 s
of frames, and not within 0.4 s of the shift down before it. So the presses of a driver who shifts down while he
brakes to a stop never end in it, however many there are. In it the gearbox is as it is with the clutch held in: the
rev bar follows the throttle and the cap takes the drive away. With both pedals out there is no cap, so the car rolls
down a hill and gives way to a push; with the brake in there is, because the game backs a standing car up on a held
brake. A shift up is first, or the gear for the speed if the car has rolled off, with the clutch's kick if the revs
are up. A pause keeps it; getting out, a respawn, the spawn point and the automatic are out of it. It needs the
plugin, whose cap is all that holds the car, and the game's own gearbox (`native_gears`) has none.

**Low-gear torque.** The game's automatic would be in a higher gear at most speeds, so holding a short gear would
otherwise feel weak. The mod raises the car's power (`SET_VEHICLE_CHEAT_POWER_INCREASE`) by how much shorter the
chosen gear is than the one the automatic would use, up to `low_gear_torque`. Race mode leaves the game's own power.

**The handbrake carries a slide on** (`HAND.hbCarry`; his word, 1:11 AM: "like the real car with the handbrake only
engages kind of like the rear tires ... I just wanted to help it extend the drift"). The game has no native for
grip or for braking one axle, so it is done with pushes, as the other add-ons are: held in a slide of 8 degrees or
more above 8 m/s, half the speed lost from frame to frame is given back along the car's way, and while the slide is
shallower than when the handbrake went on the car is turned back toward it (0.8 m/s a second at each end, in full
from ten degrees short). Not yet confirmed in the game; `handbrake_assist` switches it with the rest.

**The limiter's buzz.** One held rumble through `PAD::SET_CONTROL_SHAKE`, from the moment the needle reaches the
shift point (where the bar blinks) with the throttle in and a gear left to go up to, or the car is on the limiter,
until the shift: `PAD::STOP_CONTROL_SHAKE` ends it at once on a gear change or when the revs fall below 90 %, and
after 150 ms otherwise (so a flicker of the limiter leaves no gap). The game shakes the pad itself all the time (the
road, the engine), and each of its shakes takes the place of the mod's: one 3 s shake was barely felt, and 130 ms
shakes every 100 ms came through as pulses. So the mod asks again on every frame, for 250 ms each time. The number
is `buzz_peak` (180) at the top of the Shift rumble slider: on a DualSense 180 is the heavy motor in the left grip,
the one the hand feels, and 255 landed on the light right one. With the slider at the top (3) the two are asked for
in turn, one a tick (`HAND.buzz`, `HAND.BUZZ_LIGHT = 255`; put in on his PC at 2:27 AM, Dec 21, at his word: "I
personally don't think the rumble is strong enough. Maybe if everything was vibrating at the same time"), so both
motors keep spinning; below the top it is the heavy motor alone. Not yet judged by him: it may come through as a
flutter, or weaker in the left grip. Both motors at full at once would need the plugin (SDL's own rumble call).

**What's left.** The game's automatic still runs underneath. Its shifts are short dips in drive, and the engine sound
follows its gear, not yours. Fixing that needs the gearbox's fields in the vehicle's memory, which nobody has mapped
for GTA VI yet.

## The plugin and its messages

`plugin/ViceShift.cpp`. The Lua mod and the plugin talk over ViceHook's event bus:

| Event | From | Value |
|---|---|---|
| `viceshift:state` | Lua, on every change and at least every 200 ms | `{"cap": m/s or 0, "hide": SDL button bits, "gear": the gear to hold in the game's own gearbox or 0, "native": 1 to have that gearbox read}` |
| `viceshift:gearbox` | plugin, ten times a second while `native` is 1 | `{"ok": true, "count": forward gears, "gear": the one engaged, "rpm": 0..1}` or `{"ok": false, "why": "..."}` |
| `viceshift:hello` | Lua, every 2 s until answered (30 s) | `{}` |
| `viceshift:plugin` | plugin, at start, when hooked, and on hello | `{"version": 2, "build": "1.6.0", "hooked": bool, "native": true, "inside": true, "gate": true, "back": true, "chase": true, "rule": true, "looks": true}`: what this plugin can do, so that the script knows an older one that is still in the game's memory after an update |
| `viceshift:cap_refused` | plugin | `{}` |
| `viceshift:neck` | Lua, five times a second while the in-car view is wanted, once more when it isn't | `{"in": 1 or 0, "look": 0 while the player aims or has the phone out, "slide", "track", "steer": how much the head follows each, 0 = off, "far": metres ahead, "sspeed", "tspeed", "stspeed": how fast each follows (1 = NeckFX's own), "from": the slide's dead zone (1 = NeckFX's own, 0 = none), "lean", "tilt", "push", "bumps": the head's shares, "view": 0 driver's seat, 1 hood, 2 bumper, "up", "fwd": that view's height and forward in metres}` |
| `viceshift:chase` | Lua, on every frame of its own while the drift camera is wanted, once with `"on": 0` when it isn't | `{"on": 1, "rule": 1 (the plugin works the view out), "yaw": the script's own swing plus the look, world radians, "rate": how fast it turns, "look": a held look's angle (pi behind, half of it to a side, 0 none), "looks": seconds the view takes to swing round to a look or back, "anew": counts the times the script began its swing anew, "tvx", "tvy": the car's travel as the script has it, "dist", "height", "aim": metres, "gx", "gy": the road's slope, "fov", and the rule's numbers: "swing", "lag", "ease", "dead", "din", "still", "quiet", "turn", "dslide", "straight", "doff", "far"}` |
| `viceshift:chased` | plugin, twice a second meanwhile | `{"ok": true, "frames": camera frames placed since the last, "calls", "first": the game is in first person, "lens": the field of view is ours too, "far"}` or `{"ok": false, "why": "..."}` |
| `viceshift:shown` | Lua, on every change and five times a second or so while on | `{"on": 1 while the mod has something on screen}` |
| `viceshift:hold` | plugin, when it holds a pause or map press back | `{"buttons": SDL button bits}` |
| `viceshift:view` | plugin, five times a second meanwhile, and once with `"back": true` when the view has been given back (the drift camera waits for it) | `{"ok": true, "first": is the game in first person}` or `{"ok": false, "why": "..."}` |

The plugin applies the cap to the player's car while the player drives it and the last state is under 1 s old, and
resets it otherwise. Hidden buttons come back 0.4 s after the last state. So when the Lua mod stops (an error, a
reload) nothing stays stuck.

**The pause menu and the map.** They hold the game's scripts, and ViceHook runs its mods from one of them: "Nothing
in a mod runs while the pause menu is open" (its wiki), while its overlay goes on showing the last picture a mod
drew. So a menu or gear panel that is up when such a screen comes stays over it, and the mod can't take it away
then: the stopped clock (`vh.game_time`) is never seen from inside a pause. The picture has to be gone before the
screen comes. Options opens the pause menu and Share the map. From the frame the mod sees one of them down (or
Escape, with its menu shut) it shuts its menu and draws nothing, for 2 s after the button was last down
(`HAND.shy`). The plugin makes it certain: while the mod says it has something on screen (`viceshift:shown`), a
press of Options, Share or the touchpad is held back from the game until the mod says the picture is gone, a frame
or two and never more than 250 ms; a tap let go meanwhile still reaches the game for 100 ms; a button the game
already has is never taken away. Frames that stop for 0.4 s mean such a screen was up: the mod draws again at once,
and a button still held from closing it counts for nothing until it is let go. Hidden buttons and the cap come back
by themselves (0.4 s and 1 s after the last state).

**The game's held menus.** The D-pad's down, right and left arrows held open menus of the game's (down is Quick
Navigation). The game's scripts run on under them, so the mod sees the arrow in the frame it goes down, before the
menu comes: from that frame `HAND.shy` is true (`HAND.holdTick`), nothing is drawn and the mod's menu doesn't open,
for as long as the game is getting the arrow and, after it is let go, for as long again as it was held
(`HAND.HOLD.TAIL`, 0.5 s at most) while the game's menu closes. An arrow is the game's unless the mod has it: the
plugin is keeping it from the game (the mod's menu is open, L1 is held with it for the spawn point, it is a shift
button) or the menu's combo takes it. An arrow the mod has had stays hidden from the game until it is let go
(`S.arrowHide`, part of every button mask), so closing the mod's menu with the arrow still down doesn't hand the
game an arrow held. The combo: with its other buttons down (R1) its arrow is hidden before it is pressed, as the
spawn point's arrows are from L1 on, because an arrow hidden only once it is seen reaches the game for a frame; with
the arrow down first the combo takes it when the rest follows within `HAND.HOLD.GRACE` (350 ms, the game saw a tap),
and later than that the arrow stays the game's and the combo opens nothing. With the phone, another mod's menu or a
shop up the arrows work those: nothing is hidden for them and nothing taken.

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

## The mod's buttons

**The quick buttons** (`HAND.QUICK`, `HAND.quick`): two pad buttons, the first held and then the last one pressed,
that switch something while driving. `pad_view` (R1, then R3) switches `cam_inside`, the setting of the menu's
*In-car view* row, and `pad_toggle` (R1, then L1) `enabled`, that of its *Manual gears* row; each is kept as the menu
keeps it. At the press, with no hold. The game has work for the button pressed (R3 looks behind, L1 is the weapons'),
and does it at the press, so from the frame R1 is held the plugin keeps it from the game (the button mask, as for the
spawn point's arrows and the menu combo's), and a button pressed for one of them is nothing else of the mod's until
it is let go: it is taken out of that frame's `HAND.pad()`, so R3 is no look behind and L1 no clutch, no spawn point
and no wheel for the camera to stand aside for. Both in one frame, or R3 up to 0.2 s before R1, work too, but the
game has had the press by then; not so L1, whose tap takes out a weapon: an L1 the game has had is the game's, and so
is every L1 while the player aims or has a weapon out. They work only at the wheel, with the mod's menu shut, and not
over the pause menu, the map, a held menu of the game's, the phone, a shop, another mod's menu, or with L1 held for
the spawn point.

The pairs are ones no other mod of the same author's has: R1 with an arrow or with L3 opens ViceRally's and Vice
Wheelie's menus. `checkButtons` looks a pair over as the settings are read, and leaves it off with a word in the log
where its last button is a shift button, the menu's arrow or the other quick button's, where one pair lies within
another, or where it would be the spawn point's own.

**Changing them** (`HAND.BTN`; the menu's *Buttons* and *Keyboard* pages). A row that is pressed waits eight seconds
for the new button. Meanwhile the other rows are drawn as words, so the arrows and Cross move nothing in the menu;
Circle is a button like the others; the keys that are bound do nothing; and the game gets none of the buttons until
they are let go (`S.capHide`). A button with other work in the game is refused with the reason, and the row waits on.
What is taken goes into the store like any menu value and is bound again on the spot (`HAND.bindAll`, `vh.hotkey` with
nil taking the old key off), and `vh.input_claim`'s word on another mod that has the button is shown as a warning, not
a refusal.

**Whose menu is open.** While another menu has the pad, no gear may be shifted by its buttons. ViceMenu says
`menu_opened` and `menu_closed` with nothing in them, ViceRally the same with `{"by": "vice-rally"}`. Vice Shift
keeps who has said so (`HAND.MENUS`), and says it of its own menu as `{"by": "vice-shift"}`, and as `viceshift:menu`
with `{"open": true or false}`. The end is said once the buttons that shut the menu are let go, so the press is
nobody else's. `vh.emit` reaches the mod that sent it too, so its own word is passed over. A mod that stops with its
menu open never says that it is shut: so any other's `menu_closed` ends every open menu but ViceMenu's, and the gears
can't stay blocked.

## The drift camera

The drift camera is the game's own third-person camera, placed by `ViceShift.asi` on every frame the game draws.
There is no script camera, nothing is blended and nothing is cut. Where the plugin can't place it (it is missing, an
older one is still in the game's memory after an update, another game build, another mod on that camera) the game's
own camera shows as it is, the menu's row says why in two or three words and `ViceHook.log` in full. Nothing stands
in for it.

**Why no script camera.** Up to 1.5.0 the drift camera was two script cameras that the game blended between, and
most of what this file had on the camera was about making that smooth. What it taught:

- A script camera that is moved, attached anew or has its field of view set while it shows makes the game treat the
  frame as a camera cut. DLSS throws its history away at a cut: the picture goes grainy and stutters. A change from
  one camera to another made within a single frame counts as a cut as well.
- So the view could only be moved by having the game blend from one camera to the other
  (`SET_CAM_ACTIVE_WITH_INTERP`): a straight line at one speed, about eight of them a second. A blend is asked for
  on a frame the script is run on and ends a few milliseconds before or after a frame, so a few times a second the
  view stood for a frame or made one up. That was the twitch left in slow turns.
- The game draws frames without running the script: one in twenty in recordings, one in three in a donut. Nothing a
  script does reaches those frames.

Every chase camera looked at in other games moves one camera on every drawn frame and blends nothing. The game's own
follow camera can be moved that way without a cut, from inside the game's own camera update, and that is where the
plugin does it. This file as it stood in 1.5.0 has the two cameras' whole story.

**The hook.** The game's two follow cameras finish through the same function as the first-person one
(`+0x00FBCF70`), called at `+0x00FBCEB5` and `+0x03223153` with the camera in `rsi` and its pose at `+0x20`. Both
calls go through a thunk (the in-car view's), which hands the camera to the plugin first. The plugin writes only the
camera the gameplay director shows (`[+0x099FECE8] + 0x238`), in third person, while the player drives and the
script's last word is under 0.4 s of game time old. The camera goes `dist` behind the view's direction in the
world's axes from the car's place on that very frame, `height` up plus the road's rise, and looks at the car's
middle `aim` up, with no roll. Starting and stopping is eased over 0.35 s between the game's own pose and ours. The
field of view is set where the game stores it for the frame (`+0x053AFAC5`), eased the same way. The bytes at all
three places are checked before anything is changed, and put back on unload. A call that lies across two 8-byte
cells is changed in three atomic writes, with a two-byte wait in between, so that no thread can run half of the old
bytes and half of the new. The addresses are FirstPersonRealism's finds (MIT).

**The rule** (`plugin/chasefx.h`, and the same again in `main.lua`: `swingTarget`, `HAND.dead`, the eased aim, the
spring). Where the camera looks from:

- *The aim.* The camera aims along where the car is going rather than where it points: the nose plus `cam_swing`
  times the slide, at most 80 degrees. The swing fades in between 4 and 12 m/s (at a crawl the travel is no guide)
  and out between 80 and 150 degrees of slide, so a spin or backing up turns the aim smoothly back behind the nose.
  (For an hour there was no swing under 6 degrees of slide. Going from a slide one way to a slide the other the
  view then stood still through the middle: taken out. The dead point does that job at a slide's start.)
- *The dead point* (`HAND.dead`). While the aim stays within 8 degrees of where the camera last rested, the camera
  is aimed there still: a wobble, a lane change or the first degrees of a turn swivel the car in the picture and
  move no camera. Past it the camera goes with the aim and makes up the angle it is behind by over 0.8 s, softly at
  both ends. It is at rest again only once the car has settled: under 6 degrees of slide, the nose turning by under
  8 degrees a second and the aim within 2.5 degrees of one direction, for 0.7 s on end (never in the middle of a
  slide). At rest more than a degree off behind a car that goes straight, it goes back behind the car the same
  soft way.
- *The ease.* At drift speeds the aim is eased into the spring by a first-order lag of an eighth of a second
  (`HAND.EASE_AIM`), so a swing into, out of or across a slide starts and ends softly. Not at a crawl, where the aim
  is the nose itself.
- *The spring.* The view follows the aim on a critically damped spring of stiffness `cam_lag`, solved exactly for
  the frame's length, so it can't overshoot and is the same at every frame rate. It is never more than 120 degrees
  behind its aim (`HAND.FAR`): past half a turn the short way to the aim is the other way round, and the view would
  flip to the car's other side in a fast donut.

The plugin works that out once per drawn frame, from the car's nose and how far the car moved since the frame
before, with the game's own frame length. The script still works its own swing out on the frames it is run on and
says it with every word: the plugin's begins there on its first frame, after a break (another camera showed), and
when the script began its own anew (`anew` counts: a respawn, the camera back after the phone). From then on nothing
of the script's frames is in the view but the rule's numbers, the camera's place and a look. Checked on the stand-in
with 29 drives (slow circles, donuts, corners, drifts from side to side, lane changes, parking): with the script
run on every frame of an even 60 a second the plugin's view and the script's own are the same to a hundredth of a
degree on every frame. With frames as the game has them (uneven, the script's clock in steps of 15.6 ms, the script
not run on three frames in ten) they stay within a degree on average and 3.2 at worst, and the view's turning speed
steps by 1 to 9 degrees a second from frame to frame at worst, against 5 to 24 for the script's own swing shown on
its own frames.

**Looks** (`chasefx::Look`, `lookHere` in `ViceShift.cpp`). R3 held looks behind, the right stick pushed past 0.6
looks straight to that side (until it is back under 0.35, so a stick held near the line doesn't flicker), and
backing up the view turns to where the car goes. A look is no other camera: it is an angle (180 or 90 degrees) that
the script says with every word (`look`), with how long the view may take to get there (`looks`). The plugin adds
it to the rule's direction through a spring of its own, critically damped and solved exactly, that settles within
that time: 0.3 s for a look to a side, 0.5 s behind and back, held by hand or backing up (`HAND.LOOK_S`,
`HAND.BACK_S`, sliders on the Developer page; under 0.02 s it is a cut). So the camera is swung round the car, a
little further on every drawn frame, and the rule goes on underneath: letting go, the view comes back to where the
rule has got to meanwhile.

- The angle is never wrapped: back from behind, the view returns the way it came. To the view straight across
  (behind, from none) it goes on the way it is turning, else round the side the swing leans to, so that it passes
  the side of the car the slide shows.
- From one side to the other it passes behind the car, never across the nose.
- A look held as the camera comes on (out of the phone, after a cutscene) waits until the view is ours in full, so
  the ease from the game's own pose and the swing never run across each other. The game's own look behind is the
  exception: then ours begins looking that way.
- Standing aside with a look held (the mod switched off, the script silent), the view swings back first and only
  then eases to the game's own camera.

**R3 and the game** (`HAND.lookTick`, `HAND.LOOK`). The game looks behind on R3 too, and its camera cuts there at
the press. Our view is written over that camera, so nobody saw the cut, but it was one: "the camera switch only
happens when R3 is held down. If it's just from reverse, it doesn't seem like it's happening" (the owner, Dec 24,
with the frame rate falling at it). Backing up, no button is pressed and the game's camera stays where it is. So for
as long as the drift camera shows, the plugin keeps R3 from the game (its bit in the button mask, there before the
press), and R3 held is the same move as backing up. That a cut under the view costs frames because upscaling and
frame generation start anew at one is a guess; that the two looks differed in nothing else is not.

- A press is whose it was as it began, until it is let go. One that was kept stays kept when the camera steps aside
  (the phone opened over a look: the game's camera would cut at once); one the game has had (R3 held as the camera
  comes on, or out of the pause menu) stays the game's.
- It is the game's, and no look of ours, with an arrow of its hold menus down (R3 sets Quick Navigation's direction)
  and with L3: both sticks clicked are its Focus Mode, L3 first or up to 0.25 s after R3. L3 later than that is the
  horn, under a look that goes on.
- Where the drift camera doesn't show (off, on foot, first person, not to be placed) the game has R3 as if the mod
  weren't there. R3 as a shift button or the clutch is that in manual, and a look in automatic.

Until this the looks were cuts, at the owner's word of Dec 21 ("no gradual transition"): a gradual look through
blends had been slow and choppy. Swung on every drawn frame it is neither, which is what he asked for on Dec 23
("make sure there is no more camera switches ... using the new frame by frame method").

**The reverse view** (`cam_reverse`, *Reverse view* on the drift camera's page). It comes only when the car is
backed up on purpose: travelling within 45 degrees of straight back, between 1 and 11 m/s, the nose turning slower
than 1 rad/s, within 2.5 s of a real stop (under 1 m/s for a quarter of a second: a hit passes through 0 far
quicker), with the brake / reverse held, for 0.3 s. It ends once the car drives forwards again. R3 then looks the
other way. As a cut it had been taken out on Dec 21 ("when you crash and like you reverse, it does some kind of
twitch"); those conditions keep it out of a crash and a spin, and the swing takes the place of the cut.

**What it costs.** The plugin's camera work is about 0.01 ms a frame (measured in the game: 8 to 11 microseconds a
call), the script's about 0.04 ms a tick. It was not so at first: on every frame the plugin read the game's memory
six times through ViceHook's guarded read, which up to ViceHook 0.30 walks the whole memory region on each call
(about 1.75 ms each in that drive), and the frame rate fell from 47 to 35. Now each read first asks Windows whether
the one or two pages are in the working set and readable (`K32QueryWorkingSetEx`: about 2 microseconds) and then
copies. Where Windows can't say (a large page), ViceHook's read is used once and its yes stands for about two
seconds for that place. The car itself is read plainly only while the script thread vouched for it within 150 ms.

**The same view on every car.** The camera's height is from the car's middle, which sits 0.29 m above the road on a
low car and 0.46 m on a tall one. The car's ride height is measured (the median of sixty frames on its wheels under
8 m/s, to the nearest 5 cm), and the camera and the point it looks at are both moved by the difference from 0.45 m,
so they are the same height above the road on every car. It is remembered for each model (`store.json`, `ride`), so
a car known already has its camera in place from the first frame. The camera's place is worked out in the world's
axes: nothing of the body's lean, squat or dive reaches the view.

**The camera on hills** (`cam_follow_road`). Level in the world the camera would be a metre too high behind a car
climbing a 6 to 10 degree slope. So its height goes with the road: the script learns the road's rise per metre east
and north from where the car's own position goes, each step correcting the slope along the way driven over about
four metres (no quicker than a third of a second), what it knows across the way fading over thirty metres, nothing
learnt with a wheel off the ground. A step of over 5 m plus a second of the car's speed is the car having been put
somewhere else: the slope is forgotten. In the stand-in the camera stays within 4 cm of its place over the road on
slopes of 5 to 8 degrees, climbing, descending, across, in a slow turn, a donut and a drift (level: 0.4 to 0.8 m
off).

**The script's clock** (`frameClock`). The plugin has the game's own frame length on every drawn frame. The script
needs time to a millisecond or two for its own speeds and swing, and `vh.ticks()` moves in steps of Windows' clock:
15.6 ms, so by it a 23 ms frame is 15, 16, 31 or 32 ms long. `frameClock` adds up the game's own frame time
(`GET_FRAME_TIME`) instead and checks the sum against `vh.ticks()` over every 240 frames. A tick of over a tenth of
a second isn't judged by (for a long frame the game shows only a capped frame time, so a few hitches looked like a
clock running slow), and once the game's frame time has kept time over one stretch it is trusted for good. Frames
the script wasn't run on are counted in (the game's timer against the frame time, or the game's frame counter). In
slow motion (a crash) the game's frame time and timer go at a share of real time: the clock sees that on the tick
and keeps to the game's time through it. If the frame time isn't there or is over 8 % out, the clock goes by the
game's timer (whole milliseconds), and failing that by `vh.ticks()` alone; ViceHook.log says when.

**Race mode** keeps the drift camera (since 1.6.0; before, it had the game's own). What race mode leaves out is the
extra pull in low gears and the wheels spinning on the limiter.

**The phone and the wheel.** While `vh.phone.is_open()` says the phone is open (its map and camera too), or L1 is
held for the game's wheel (unless L1 is the clutch), the script says `"on": 0`: the plugin eases back to the game's
own camera, and to ours again once they close.

**Other cameras.** The plugin only ever writes the gameplay director's active camera, so a cutscene or another
script's camera is never touched. The script doesn't ask for the camera to start while `IS_GAMEPLAY_CAM_RENDERING`
says another camera is showing. When the plugin reports no frame placed for two seconds, the script asks the same:
another camera showing is no fault; otherwise the log says that the camera can't be placed and why, and says so
again when it is.

**The pause menu and the map.** The script isn't run there, or with the game out of front; the plugin hears nothing
then, lets go of the camera after 0.4 s and says nothing. So after a gap of 0.4 s in its own frames the script
waits for the plugin's answer anew (`HAND.ONE.GAP`) instead of taking the silence for a plugin that doesn't answer.

**Reloads and updates.** A camera that an older version's reload left behind is recorded with `vh.keep` and removed
at the next start, and its prop is found with `vh.entities_owned`. After an update the game still has the older
plugin in memory until it is started again; the plugin's hello says what it can do (`rule`, `looks`), and the
menu's row then reads *Drift camera (restart the game)*.

**The Developer page** (`mod/dev.lua`) has the rule's numbers as sliders (the aim's ease, the dead point and its
catch-up and settle times, the looks' swing times). **The developer's recorder** (`cam_debug = true` in
`config.lua`, in the code between `-- >>> dev` and `-- <<< dev`) writes the last two minutes driven to
`camdebug-<car>.csv`: the car, this side's swing and the view the game drew. `scripts/build.sh` cuts it out of the
release, where that line in a `config.lua` does nothing.

## The in-car view

Assetto Corsa's NeckFX for GTA VI (`cam_inside`), all of it in the plugin. There is no script camera, so nothing here
blends, switches or cuts: the game's own first-person camera is moved on each frame, as the game finishes it.

**First person.** GTA VI on PC doesn't let you pick it, but its view component takes a request (third person, first
person or none), as ViceHook's newer `cameraViewModeSet` uses it. The plugin writes that request while the mod asks for
the view and the player drives, and gives it back after: third person first, since the game's own "no request" never
switches back, then what was there before.

**The hook.** The last thing the game does with the first-person camera is one call. The 4 bytes that say where it goes
are pointed at a small thunk, in one atomic write; the thunk keeps every register, hands the finished camera to the
plugin and jumps on to the game's function. It goes in the first time the view is asked for, never before, and only if
the build and the bytes are the ones known; a call another mod has taken is left to it.

**The movement** (`plugin/neckfx.h`, `Head` in `ViceShift.cpp`). The car's speed, slide and push come from where the car
is on each drawn frame and the game's own frame time, so they are exact and stand still while the game is paused. From
them the head turns towards where the car goes once the slide is past a fifth of its amount, less so in the first two
seconds of it, and leans by a few millimetres against the push. NeckFX looks along the track's racing line too; GTA VI
has none, so the bend the car is on is carried on for the distance set. The front wheels' angle, for steering
following, is taken from the way the front axle goes over the ground. The player's own look, aiming and the phone fade
the head's look out in 0.15 s, and it comes back over 0.7 s.

**How close it is.** With the same numbers in, our code and NeckFX's script give the same view to within 0.0001 degrees.
From where the car is on each frame alone, a drift, a donut or a change of side stays within 0.2 degrees of NeckFX at
60 frames a second, and 0.8 on frames as uneven as the game's; NeckFX itself differs by up to 0.9 between 30 and 144.
Bends differ by up to 6 degrees as they begin (the racing line sees them coming), and steering following by up to 5
(the tyres' slip isn't known).

**When it can't.** The plugin says why, the drift camera carries on as if the switch were off, and the player is told
once. The same after four seconds in which the game stayed in third person.

**Its quick button** (`pad_view`, `key_view`): R1 held, then R3. See *The mod's buttons*.

**What it costs.** It reads the game's memory as the drift camera does (*What it costs* there), through the quick
question to Windows. Before that its seven guarded reads a frame cost about 5 ms a frame with ViceHook 0.24.0.

## Testing without the game

`tools/fake-game.lua` is ViceHook's stand-in for its whole Lua API. `tests/support/sim.lua` adds a car with simple
physics and a stand-in for the plugin: it applies the cap a frame later, takes the script's word for the drift
camera on every frame and answers as the plugin does. The tests drive it frame by frame: `lua5.4 tools/test.lua`.
What the plugin itself does with the camera (the rule on uneven frames, the looks' swing, the ease to and from the
game's own view) is tested by `plugin/test/hook_test.cpp`, which runs `ViceShift.cpp` against a stand-in for the
game's memory; `scripts/build.sh` runs both.
