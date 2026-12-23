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
0.2 s after the half turn, which has taken its time already). The brake alone is left to
the game while stalled, since that is also how the car is put into reverse.

**Launch control** (`launch_control`). Standing in first with the brake over half and the throttle over 90 % for
0.4 s arms it: the cap holds the car, the needle holds at 62 % and the panel says LAUNCH. The brake let go, the power
goes to `launch_boost` times and fades out over 1.5 s. Lifting the throttle lets go without a launch.

**Standing aside** (a shop, a garage). The game has no "in a shop" for a mod to ask, so `standAside` goes by what
it can see: the car has stood still (under 0.5 m/s) for 0.7 s inside a building (`GET_INTERIOR_FROM_ENTITY` not 0),
or stands within 4 s of a fade to black. Then the drift camera is off, the panel isn't drawn, the gearbox takes no
shifts and no button is kept from the game. It ends above 2.5 m/s (1.25 with the throttle in). Apart from that, a car
standing still for a second with the throttle out has its shift buttons given to the game as well (the mod still
shifts by them), so a menu the mod can't tell of still gets its Circle. With `cam_debug` on, a standing car logs the
building's id and whether the game's camera shows, up to eight times, to learn what a shop looks like.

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

**Low-gear torque.** The game's automatic would be in a higher gear at most speeds, so holding a short gear would
otherwise feel weak. The mod raises the car's power (`SET_VEHICLE_CHEAT_POWER_INCREASE`) by how much shorter the
chosen gear is than the one the automatic would use, up to `low_gear_torque`. Race mode leaves the game's own power.

**The camera is carried with the car in donuts and spins only**, and steady in the world everywhere else
(`cam_ride_with_car`, true by default; false keeps it steady in the world always, with no spare camera, and nothing
below runs). For three hours on Dec 22 it changed no kind at all, at his word (1:12 AM): "Make sure there's the
least amount of switches possible, like zero. Apart from like the look back one", after a build whose donut rule
(130 degrees a second all the way round) had left some donuts on the steady camera and changed others late, in the
middle of the spin: "the donuts are terrible". But steady in the world a donut is turned in straight pieces, each
at another speed, and twitched (3:08 AM: "the donuts are twitching still"; 3:35 AM: "I just need the one that would
stop the [twitching]. And would make donuts better. The least amount of camera switches possible."). Carried in
donuts again from 4 AM: "the [donut] camera is perfect, but the transition into it seems like it's a little
twitchy", "I just think we just added too many switches. Is there a way to smooth these switches out?"

**Changing between riding with the car and steady in the world.** How it is now, in short; how it got there
follows, in the order it was found.

- The camera is steady in the world wherever it can be: at speed, once the car goes straight, while weaving,
  and through ordinary corners and U-turns, a half turn on the handbrake, and round a slow circle however long it
  goes on. Which kind is wanted is `HAND.kind`'s to say. A change of kind bows by two thirds of the nose's turning
  speed and nothing softens that, so the rule makes the change where the nose turns slowly, and seldom:
  - onto the car at a standstill, as a donut is started: the stick on lock and the throttle down with the car
    slower than 3 m/s (the game's steering control answers for the keys). Nothing turns yet, nothing shows;
  - or early in a spin: sideways by 50 degrees or more under 8 m/s, tail out, on the throttle, the handbrake not
    held, for 0.2 s; with the stick on lock into the turn and the throttle down as soon as the tail is 14 degrees
    out (a donut begun on the roll). At once while the nose is speeding up, in the lull where it is slowing down;
  - or once the nose's turn, summed and fading, says donut (`HAND.ROUND`), for a donut with little slide;
  - off the car only going straight, with the nose turning slowly for half a second, standing, or above 16 m/s.
    A donut that changes direction stays on the car.
- Where the nose turns slower than 30 degrees a second the change of kind is an ordinary blend of three or four
  frames (`soft`). Where it turns faster the change is the hand-over: a spare camera of the other kind is placed
  where the view will be, stands for two frames, and the view goes over to it in three frames (`HAND.FRAMES`).
- A blend carried with the car doesn't hurry to make up what the nose turned otherwise than expected
  (`HAND.behindBy`), and is no longer than the nose's turn stays foreseeable (`HAND.ACC_ERR`): short while a spin
  swells or ebbs.
- No change of kind is ever shorter than three frames, and where the frame rate has just dropped (a frame 1.3
  times the usual or longer) those are frames of the slowest of the last half dozen (`HAND.len`, `HAND.per`,
  `S.frameSlow`), so the drop doesn't squeeze it into fewer. The game
  draws a change made in one frame as a camera cut: a razor-sharp frame, the picture held, "grain".
- The camera the view has just left isn't touched for six frames (`HAND.REST`), and no camera shows in full
  sooner than three frames after it was attached.
- There is no setting for any of this, at the owner's word.

How it got there. A recording (Dec 20, 10:35) showed what each change did: the camera that shows is seldom just
where the aim is (the end of a blend carried with the car is a
guess at where the nose will be a fifth of a second on, 1 to 2.5 degrees out when the nose's turning changes), and
the change went straight to the aim in the other kind of camera within a frame: the view jumped by that much, once
backwards against a turn of 90 degrees a second, and by 0.08 to 0.19 m in height. Now the change is a hand-over in
place: a camera of the other kind stands where the view is, as high and as far off (through the game's own reading
of how the car stands: `GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS`, for the world's three directions when going
from the car's axes to the world's), the view goes over to it (in one frame then, in three now: see below), and
the next blend starts from there.

The first version attached the ring's other camera there and went over to it on the same tick. In the game the
picture then went grainy for a moment at every change (Dec 20, 10:56): a camera shown in full within a frame of
being attached counts as a camera cut, as moving a showing camera does. So the ring has a spare camera
(`HAND.ready`, `HAND.over`). While the other kind is wanted, the blends go on in the kind that shows (three frames
at a time), and on the last two ticks before one ends the spare is attached, in the other kind, where the view will
be the frame after that blend's end: the blend's end, turned on by what the blend turned the view in a frame, for
a car turned on by what the nose turns until then (from where the nose pointed on the last eight ticks: the smoothed
turning speed is a tenth of a second behind). On the tick the blend ends the view goes over to the spare, and the
camera left over is the next spare. A tick late (a frame the mod wasn't run on), the spare is no longer where the
view is: the blends go on and it is got ready again. The spare's first showing is as an ordinary blend's end, like
the other two's. The spare has stood two frames, counted, before it shows (attached a tick before, a little grain
was still seen, 1:36 PM).

His word then (Dec 20, 1:45 PM): the start of the swivel and the self-centring after a drift must be smooth, with
no grain, as one behaviour with no setting. The stand-in showed where the twitch at a slide's start came from:
while the camera rode with the car, a slide's start dragged the view round with the nose by up to 7 degrees (a
long blend aimed by where the nose was going before, which the change had to wait out), and the blends in the
world's axes snapped it back within four frames (steps of 150 to 170 degrees a second in the view's turning).
So now:

- Once the car goes straight (the nose and the view both turning under 3 degrees a second for a quarter of a
  second) the camera is steady in the world, where the two kinds are one. A slide that starts from a straight
  changes no camera at all.
- Where the nose turns slower than 14 degrees a second (looking three frames ahead too), the change of kind is an
  ordinary blend of three or four frames to the aim (`soft`): nothing for the game to take for a cut. The rule
  asks for the change early for that (a turn's start, a slide's start, the car straightening after a drift).
- Only where the nose turns faster (a slide started in the middle of a slow corner, a corner taken up briskly)
  is the change the hand-over to the spare.
- A change starts from where the view is and at the speed it is turning at: what lies between the view and the
  swing, and between their turning speeds, is taken up over 0.4 s on a curve without a step at either end
  (`S.handEase`). Frames the mod isn't run on leave a short blend standing or let the nose carry the view off;
  the change used to snap that back in three frames.
- Blends of a camera carried with the car are short while the view turns slowly round the car, as they are in the
  world's axes, so a slide's start isn't kept waiting.
- The swing's own clock takes frames up to a quarter of a second for what they are (it was capped at a tenth: a
  run of frames the mod wasn't run on made a resting camera wobble).

His word on that (2:14 PM): better, the grain subtler, but still there at the very start of a swing, and the
lighting blinks there, mostly on bridges. Not explained for sure. What the hand-over still did that no ordinary
blend does: a tick after the view went over to the spare, the next blend moved the camera the view had just left
(in a frame, on the game's clock, which may not have finished with it). Now that camera becomes the spare and is
left alone (`R.overAt`, `HAND.REST`: three frames then, six now), and the next blend goes to the camera left over from the
blend before. With `cam_debug` on, the five ticks after each change of kind go to the log (`HAND.spy`: where the
game's final camera is from the car, which cameras render and blend), for the next report of grain.

His clip of 2:30 PM settled it (measured frame by frame: sharpness, and the change from frame to frame). At the
times the log has a going over, one frame is far sharper than those round it (no motion blur, no softening from the
frames before: two to three times the fine detail) and the picture is held for two or three frames: the game draws
a change of camera made in one frame as a camera cut, however long the camera has stood. So the going over takes
three frames now (`HAND.FRAMES`), the shortest ordinary blend, to the spare placed where the view will be when it
ends. Such a blend bows by a quarter of what the nose turns meanwhile (0.5 degrees at 30 degrees a second): the
price of no cut. The log also showed eight changes in 3.6 s while weaving at 10 to 30 km/h (to the world's axes as
the nose reversed, back to the car's 0.4 s later): the rule must now ask for the camera carried with the car for
0.6 s on end (`HAND.ENTER_MS`) before it is given; weaving, the camera stays steady in the world. The log lines of
`HAND.spy` are kept and written once the car stands, not while driving.

Two more, found in the stand-in the same afternoon. He had said the grain came "in certain FPSs": with the frame
rate jumping between 48 and 32 frames a second, seven changes in thirty-two were spread over one frame fewer than
meant, because the change's length went by the usual frame's length, which follows a drop only after ten frames
or so. It goes by the longest of the last half dozen frames now (`S.frameSlow`), and none were. And where the game
won't say how the car stands (so no spare can be placed), the blend straight to the other kind could be cut down
to one frame to keep its bow small: three is the least now. Neither is confirmed in the game yet.

His word that evening (7 PM), with all of that loaded: "super smooth", but "in that first initial transition,
there's still a little bit of twitchiness". His clip (the scenery's shift from frame to frame, measured) had no
sharp frames any more, but at four moments in 18 s the view stood for a frame, moved on, then made up the ground
in one frame; the log had 39 changes of kind in a minute and a half of driving, one of them with the view turning
62, -4, 42, 103, 62 degrees a second from tick to tick at a nose turning 92. That is the three-frame change
itself: a straight blend between a camera carried round with the car and one that isn't runs slow by two thirds
of the nose's turning speed on its first frame and fast by as much on its last, wherever the spare is put (three
frames is the best length: two or four are worse). It can't be blended away, so there are fewer changes: carried
with the car, the camera saves a frame's stand-still each time a blend's end falls on a frame the mod isn't run
on, and a change costs about one such stand-still, so it pays only where the turn goes on. Now the camera is
carried with the car in spins and donuts (0.6 s in, the nose turning 60 degrees a second or more) and in slow
circles (once half round), and not in an ordinary corner or a U-turn. A slide that starts in a corner changes no
camera at all: in the stand-in the view's turning there steps by 3.9 degrees a second from frame to frame (rms,
one frame in ten missed) where it was 7.6, the biggest step 34 where it was 85. What is left: the change into a
donut and out of it, and where a fast swing stops or turns back, the step between one blend and the next.

His word an hour later (7:55 PM), on that: "still a little twitchy on the starts". His recording of the drive had
no change of kind and no missed frame at its four slides. At the worst start (5 m/s, the nose turning 90 to 125
degrees a second) the swing's speed rose smoothly from 23 to 77 degrees a second in 0.3 s, and the view went 20,
42, 80 in two jumps: each blend turns the view at one speed, and above 30 degrees a second blends are at their
full length (these were 170 and 190 ms). **Tried and taken out again:** blends only as long as the swing's own
speed stayed within 8 degrees a second (never under three frames). In the stand-in the start's biggest step went
from 37 to 19; in the game (8:09 PM) he found it "way twitchier", "everywhere". That verdict isn't clean (the
clock, below, was wrong in the same drives), but more blends mean more ends, and every end that falls on a frame
the mod isn't run on is a stand-still: don't shorten blends while the view turns fast without a recording that
says so. The two jumps at a hard start are still there.

**The clock after a hitch** (found in his recording of 9:03 PM). The camera went by ViceHook's clock, in steps of
16 and 31 ms, for the first eleven seconds of that drive, and for a third to a half of the two recordings before
it, though the game's frame time kept time to within 0.7 % all along: blends timed wrong and a usual frame of 29 ms
where it was 25 ("twitchy everywhere"; none of it in the recordings he called super smooth). The check that
compares the game's frame time with ViceHook's clock over 240 ticks counted a hitch in: for a long frame the game
shows only a capped frame time and timer step, so half a second of hitches in a window looked like a clock running
8 % slow, and the exact clock was dropped for the next 240 ticks. A tick of over a tenth of a second isn't judged
by any more. In the stand-in, with a hitch of two seconds every 200 frames, the view in a steady circle stepped by
16.5 degrees a second from frame to frame (rms) on the fallback clock and by 6.3 with the exact one kept.
It was dropped once more in his next drive (9:23 PM, after the menu and the mod switched off and on: 240 ticks of
driving in which the frame time was right to half a percent; what upset the check isn't known). So the check now
only guards the start: once the game's frame time has kept time over one stretch of 240 ticks it is trusted for
good (it is the time the game's blends run on, in slow motion too); before that, two bad stretches in a row are
needed to drop it, and off the exact clock it is judged again every 60 ticks.

**No sway under a certain angle** (his idea, 9:24 PM: "get rid of the sway until it reaches a certain angle ...
then it'll be known which direction the car is going"). Under 6 degrees of slide the aim is the nose; from there
the swing comes in on a smoothstep, all of it by 18 degrees (`HAND.SWAY_FROM`, `HAND.SWAY_FULL`, in
`swingTarget`), so a drift looks as before. While it comes in the aim turns by up to twice what the slide does,
and against the nose: the view goes with the nose for the first degrees of a slide and back toward the travel.
In the stand-in slide starts step about as before (biggest step 9.8 for 10.0 at 10 m/s, 4.2 for 4.9 at 16 m/s),
a weave of under 6 degrees now carries the view with the nose from side to side. A shape that takes ten degrees
off every slide (no turning back, but less swing in every drift) measured worse at slide starts (13.2 and 8.1).
His word on it (9:34 PM): "a lot better" (the clock was put right in the same install).
TAKEN OUT AGAIN at 10:42 PM, at his word (10:36 PM: "I still kind of feel that dead zone in the center"): going
from one slide to the other the view stood still through the 12 degrees round the middle. The swing is in
proportion to the slide from the first degree again; the dead point below does the job at a slide's start.

**The camera holds still up to a dead point** (his next idea, 9:34 PM: "the camera is fixed and the car just swivels
until a certain dead point and then it goes to whatever the current one is"). `HAND.dead`, between `swingTarget`
and the easing: while the aim stays within 8 degrees of where the camera last rested, the camera is aimed there
still, so a wobble, a lane change or the first degrees of a turn swivel the car in the picture and move no camera
(on a straight a slide moves the aim by a tenth of its angle: the camera doesn't move at all there). Past the dead
point the camera goes with the aim from that moment and makes up the angle it is behind by over 0.8 s; once the
aim has turned by under 2 degrees a second for half a second, the camera is at rest again where it is. In the
stand-in it is about level with before (slide starts step by 13 for 10 at 10 m/s and 7 for 4 at 16 m/s, a hard
turn-in at 5 m/s 36 for 34): the stand-in has misjudged what he sees before, so his word decides. Not yet
confirmed in the game.

His drives with that (10:02 to 10:14 PM, an Elegy and a Sultan): the camera came to rest on only 6 to 7 % of the
ticks. It waited for the aim to turn by under two degrees a second, and the aim's own unrest from tick to tick is
more than that, so he had the old sway nearly all the time. It is at rest again now once the aim has stayed within
2.5 degrees of one direction for 0.4 s.

**Fewer changes of kind still** (his words that evening: "How many times is it switching cameras?", told 24 in
twelve minutes: "That's what I'm saying. So lower the camera", "The least amount of possible for smoothness"). One
of his recordings had a step of 65 degrees a second in the view right after a change to the camera carried with
the car, 0.6 s into a slide that began at 7 m/s: the two thirds of the nose's turning that every such change
costs. The camera is carried with the car only once the nose has come half round in one go now (a donut, a
roundabout: `HAND.ROUND`); the lane that gave it 0.6 s into any turn of 60 degrees a second or more is gone, so a
slide's start, a spin of under half a turn and a U-turn change no camera. In the stand-in a hard turn-in of a
second and a half steps by 5.7 degrees a second (rms; 13.9 before) at 5 m/s and 4.6 (10.4) at 7 m/s; a donut is
carried half a second later than before (with a quarter of the frames missed its first seconds step by 8.7 for
5.7). Never carrying it at all would make a donut with missed frames far worse (31.6), so that stays.

His next drive (10:21 to 10:24 PM; "definitely feels a little smoother", "Feels great"): six changes in three
minutes still. Two were his looking behind (a cut there and back, by design; probably two more the same), two a
slow turn that had come half round just as it ended: the camera was given and taken back 0.8 s later. So it is
given only once the nose has come a full round in one go (`HAND.ROUND`): a real donut.

And only where that round is a spin (Dec 22): the nose turning at least 130 degrees a second all the way
(`HAND.SPIN`). His word after a test round with the recorder on (Dec 21, 11:52 PM), of slow tight turns: "on
donuts, it is good", "not good. Under like 10. And then once you get over 10, it gets better and smooth". The
recording had three changes to the carried camera in 85 seconds, one of them after a slow round at 78 degrees a
second and 7 km/h: at the change the view turned 0.9 degrees in a frame instead of 1.8, then 2.8 (the stand-in
does the same: a blend of three frames from a camera that stands to one that is carried round turns the view by a
third, one and five thirds of a frame's turn, and no placing of the carried camera evens that out). And a carried
camera shows every waver of the car's turning, where one steady in the world shows the swing's smoothed turn: in a
slow circle whose turning wavers, as a foot and a hand make it, the view's turning speed stepped from frame to
frame by 2.8 degrees a second as a rule and 110 at worst carried, 0.3 and 43 steady (stand-in, no frames missed, as
in all three of his recordings that night). A donut's nose turns steadily and two or three times as fast, and
there the carried camera is the even one (steps of 14 degrees a second at the 90th percentile against 27). So a
slow circle changes no camera now, however long it goes on. What it costs: a circle of 100 to 130 degrees a second
kept up for more than a round, with frames the mod isn't run on, is as uneven after its first round as it was
during it (it was carried from there on). What is left in a slow tight turn is the frame's own timing: each blend
ends a few milliseconds before or after the frame it is handed over on, and the view shows that as a slow or a
quick frame, by the view's turning speed times those milliseconds (0.3 to 0.7 degrees in his recording); it can't
be taken out without starting a blend from a camera placed where the view is, which hasn't been tried in his game.

And his word on the dead point (10:26 PM): "once you're transitioning, it goes back to that less than 8 degrees.
So then there is that dead point. So that is a little weird": the camera came to rest wherever the aim paused for
0.4 s, in the middle of a slide too, and then stood until the aim was 8 degrees off again. It is at rest again
only once the car has settled now: under 6 degrees of slide, the nose turning by under 8 degrees a second and the
aim within 2.5 degrees of one direction, for 0.7 s on end.

In the stand-in (a slow corner, a straight, a kick into a drift, the drift's end; six runs each) the view's
turning steps from frame to frame by 1.7, 3.2 and 5.0 degrees a second (rms) with 0, 10 and 25 % of frames
missed (10.2, 10.8 and 12.6 before), the biggest step 19, 34 and 42 (167 to 184 before). With the slide started in
the corner: 4.0 and 5.3 (5.5 and 6.8), biggest 49 and 97 (81 and 104).

**Looking with the right stick** (his word, 10:34 PM: "robotic-y or like kind of like vibrate-y. Maybe even twitchy
when we look left and right ... decrease them to the least amount of cameras activated"). His recording showed no
change of camera kind while looking, about nine blends a second, the view's speed stepping by 152, 80 and 20
degrees a second at a look's start, and a flick from full left to full right going round the FRONT of the car at
600 to 1000 degrees a second: the stick's angle was added to the aim as it came, so the look started and ended at
whatever speed the thumb moved, and from -126 to +126 degrees the short way round is past the nose. Now the look
is an angle of its own that is never wrapped (`S.lookAt`), going toward the stick's at 200 degrees a second
(`HAND.LOOK_RATE`), so a flick passes behind the car; `swingAhead` is told how far the look has still to go, so a
blend foresees the look's end instead of running past it, and the reach limit follows the look back in
(`S.lookReach`). In the stand-in the view's speed steps by 9.8 degrees a second (rms) for 28.0 before, the biggest
step 113 for 410; with a tenth of the frames missed 15.0 for 29.7 and 193 for 421. The blends are as many as
before (about 8.5 a second: each turns the view at one speed, so fewer of them means bigger steps). One glide per
look would need the game's own easing of a blend, the last two arguments of SET_CAM_ACTIVE_WITH_INTERP, never
tried with anything but 0, 0. Not yet confirmed in the game.

**The dead point re-centres** (his words, Dec 21: 1:13 AM "when you're driving straight and you're not drifting,
it feels a little weird ... maybe not centering at low speeds or like the direction"). The aim is nine tenths the
car's way (`cam_swing`), so after a bend of under 8 degrees the camera rested that far off behind the car for good.
For twenty minutes (1:24 to 1:45 AM) the hold was for slides only: the camera then went with every small turn of
the wheel again, about eleven blends a second, and he found it "significantly" twitchier. So the hold is for
everything again, and `HAND.dead` re-centres: at rest more than a degree off, the car settled and the aim steady
within a degree for 0.7 s, the camera goes behind the car over the same 0.8 s ease.

**Slow motion** (a crash). The game's frame time and timer go at a share of real time then, and so do its blends.
A frame time of under 2 ms was thrown away as none, the clock fell back on `vh.ticks()`, real time, and at a tenth
speed every blend was handed over a tenth of the way through: in the stand-in the view's turning stepped by 170 to
320 degrees a second from frame to frame (2 to 5 otherwise); his log at a crash said "the game's frame time doesn't
keep time here". `frameClock` now sees slow motion on the tick (frame time and timer step both under 0.45 of the
tick, or under 0.55 over six ticks for high frame rates), keeps to the game's time through it (frames counted by
the game's frame counter, the timer's whole milliseconds being too rough), takes `S.frameMs` down to the game-time
frame and back, and stays in that state until the timer has kept up with real time for three ticks. Stand-in: 1 to
7 degrees a second in slow motion at 5 to 40 % speed with up to a quarter of the frames missed. Still rough: game
frames of under a millisecond (a tenth speed at 144 fps), a blend's length being whole milliseconds. With
`cam_debug` the log says when slow motion begins and ends. Not yet confirmed in the game: whether the game's timer
and blends do slow down together is taken from that one log line.

**The slope is not forgotten on a long frame at speed.** `gradeTick` took a step of over 5 m for the car having
been put somewhere else and forgot the slope; at 60 m/s a frame of a tenth of a second is 6 m, and the camera rose
or fell by all the road's rise at once (0.9 m in half a second in his recording of 1:26 AM; his "when you pass a
big vehicle" may be traffic loading). The mark is now 5 m plus a second of the car's speed.

**No reversing view** (`HAND.AUTO_BACK = false`, put in on his PC at 1:34 AM at his word: "when you crash and like
you reverse, it does some kind of twitch"): the cut to the reversing view, then a rigid camera nodding with the
rocking body. Reversing, the camera stays behind the nose; R3 looks behind.

**The handbrake carries a slide on** (`HAND.hbCarry`; his word, 1:11 AM: "like the real car with the handbrake only
engages kind of like the rear tires ... I just wanted to help it extend the drift"). The game has no native for
grip or for braking one axle, so it is done with pushes, as the other add-ons are: held in a slide of 8 degrees or
more above 8 m/s, half the speed lost from frame to frame is given back along the car's way, and while the slide is
shallower than when the handbrake went on the car is turned back toward it (0.8 m/s a second at each end, in full
from ten degrees short). Not yet confirmed in the game; `handbrake_assist` switches it with the rest.

**Side looks are a cut, like looking behind** (his word, Dec 21, 1:08 AM: "the side views are like too slow and too
choppy ... can we just make like a right or a left with no gradual transition? ... The same way that it's like a
backwards where you just click and it's back"). The right stick pushed past 0.6 looks straight to that side (90
degrees from the nose, `HAND.SIDE`), with a cut there, a cut to the other side on a flick, and a cut back once the
stick is under 0.35; R3 looking behind wins over it. The gradual look above is gone with it (`S.lookAt` stays 0).

**A look is a flip of the view** (his word, Dec 21, 1:51 AM: "the default cam view that comes with the game ...
there's no switches from the camera even when you look in reverse ... We need to flip views. We need to no switches at
any point"). Till then a look cut to a camera carried rigid on the car (the car's kind) and cut back: two changes of
kind a look (his log had 26 changes in five minutes, most of them looks), a view that nodded with the body, and on
letting go the swing started again from behind the nose. Now the look is an angle (`snap`: 180 or 90 degrees) added
to where the camera looks from, after everything else: the swing, the hold and the camera's kind go on as in
driving. The cut there and the cut back are between the ring's own two cameras, in the kind that shows; while a look
is held no change of kind is started (`rigid = kind`). After a cut the camera the view left isn't used for
`HAND.CUT_REST` frames, and the ring forgets that there was a blend between the two (`R.yaw[from]`), so nothing
that asks how fast the last blend turned the view sees 180 degrees in a frame. `R.look` is the look the showing
camera was placed with. The only changes of kind left are into and out of a donut; each `cam change` line in the
log (with `cam_debug`) says why (`S.kindWhy`).

**No hurrying** (`HAND.behindBy`; his words, 1:43 and 1:45 AM: "on the reverse, there's still a tiny bit of
twitchiness", "slow turns have twitches"). His recording and the stand-in agree on what is left in slow, tight
turns in the world's axes: (1) where the mod isn't run on the frame a blend ends on, the view stands for a frame
(a step of the whole turning speed down and up again); (2) the blend after it made the lost angle up at once,
turning faster than the swing for its whole length and stepping back after (72, 1, 99 degrees a second with the
nose at a steady 63, in his recording); (3) each blend has one speed, so where the swing speeds up or slows the
view does so in steps of the swing's acceleration times a blend's length. (2) is gone: a blend ends where the
swing will be plus what the view is off the swing by now, less the share taken up meanwhile (all of it within about
`HAND.OFF_S` = 0.6 s; past `HAND.OFF_MAX` = 12 degrees the rest at once). Only for a camera steady in the world, and
not while a change of kind is eased (`S.handEase` does the same there). In the stand-in (5 m/s, 60 degrees a
second, a tenth and a quarter of the frames missed) the frames running over 1.15 times the turn fell from 3.6 and
8.8 % to 1.4 and 1.9 %; slide starts got a little better too (the worst step 166 to 123 at a hard low-speed start).
(1) and (3) are as they were: 1.5 to 3.8 % of the frames in such a turn stand still. Nothing in the world's axes
can help (1) (see *Frames the mod isn't run on*); carrying the camera with the car in slow turns would, at the price
of a change of kind into and out of every turn, which he ruled out ("no more switches ... throughout any point").
Shorter blends make (3) smaller and (1) more frequent: he found them twitchier (8:09 PM, Dec 20). Still to find out
from a recording: whether the frames the mod misses in slow turns come at regular times (then blends could be made
to end on a frame the mod will be run on).

**The camera on hills.** The camera's place is worked out level in the world. On a hill that is wrong: a recording
on a 6 to 10 degree slope (Dec 20) showed the camera a metre too high over the road behind a climbing car for as
long as the climb lasted, and its height swinging between 1.37 and 2.06 m within three seconds while the car turned
slowly on the slope (a camera carried with the car was levelled against a lean that changed with every degree of
the turn). So the height goes with the road (`cam_follow_road`): the mod learns the road's rise per metre east and
north from where the car's own position goes, each step correcting the slope along the way driven over about four
metres (no quicker than a third of a second), what it knows across the way fading over thirty metres, nothing learnt
with a wheel off the ground. The body's lean has no part in it, so it is the same on every car and a bump, a squat
or a dive doesn't reach the view. In the stand-in the camera stays within 4 cm of its place over the road on
slopes of 5 to 8 degrees, climbing, descending, across, in a slow turn, a donut and a drift (level: 0.4 to 0.8 m
off).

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
| `viceshift:plugin` | plugin, at start, when hooked, and on hello | `{"version": 2, "build": "1.5.0", "hooked": bool, "native": true, "inside": true}` |
| `viceshift:cap_refused` | plugin | `{}` |
| `viceshift:neck` | Lua, five times a second while the in-car view is wanted, once more when it isn't | `{"in": 1 or 0, "look": 0 while the player aims or has the phone out, "slide", "track", "steer": how much the head follows each, 0 = off, "far": metres ahead, "sspeed", "tspeed", "stspeed": how fast each follows (1 = NeckFX's own), "from": the slide's dead zone (1 = NeckFX's own, 0 = none), "lean", "tilt", "push", "bumps": the head's shares, "view": 0 driver's seat, 1 hood, 2 bumper, "up", "fwd": that view's height and forward in metres}` |
| `viceshift:chase` | Lua, on every frame while the one camera is wanted, once with `"on": 0` when it isn't | `{"on": 1, "rule": 1 (the plugin works the view out), "yaw": the mod's own swing plus the look, world radians, "rate": how fast it turns, "look": a held look's angle, "anew": counts the times the mod began its swing anew, "tvx", "tvy": the car's travel as the mod has it, "dist", "height", "aim": metres, "gx", "gy": the road's slope, "fov", and the rule's numbers: "swing", "lag", "ease", "dead", "din", "still", "quiet", "turn", "dslide", "straight", "doff", "far"}` |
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
moved to the swing's next place; then `SET_CAM_ACTIVE_WITH_INTERP` has the game blend to it over about 200 ms. The
offsets are in the world's axes (`ATTACH_CAM_TO_ENTITY` with `isRelative` false): the cameras follow the car's
position but not its turning, pitch or roll, so the view holds steady while the car swings in it. A check after the
first blends compares where the camera is with both readings and goes over to the car's axes if the game reads it
that way. The look direction follows a critically damped spring (stiffness `cam_lag`, solved exactly, so it can't
overshoot), aimed at the travel direction; each blend aims where the spring will be when the blend ends. The swing
(`cam_swing` times the slide, at most 80 degrees) fades in between 4 and 12 m/s and out between 80 and 150 degrees of
slide, so a spin or backing up turns the aim smoothly back behind the nose.

**When one blend hands over to the next.** The game blends in a straight line, from the place of the camera it is
told to blend from, over the time asked, on its own clock. So a blend asked for before the last one has ended makes
the view jump to that one's end first, by as much of a frame's turn as it had frames left; asked for late, the view
stands still meanwhile. Either shows as a twitch a few times a second. So each blend lasts a whole number of the
game's frames (about 200 ms; fewer while the view turns fast, so that no blend's straight line cuts more than 16
degrees off the circle round the car), and the next is asked for on the frame nearest its end (`blendDue`).

*How long a blend is.* A blend turns the view at one speed from end to end, and nothing new shows until it has
ended. With every blend 200 ms long, a swing that started while the view was nearly still waited out that blend
and then jumped to speed in two or three big steps: a start that felt robotic, and the same in reverse as the view
settled back behind the car. So a camera steady in the world's axes now takes short blends while the view turns
slowly (three frames at a standstill, the full length from 30 degrees a second: a late handover's hiccup grows
with the view's turning speed, so at speed there are as few as before), and a swing starts within a few frames and
builds up in small steps. A camera carried with the car keeps the long blends: the car turns that view itself.

*Where a blend aims.* At where the spring will be when the blend ends, and the spring's own aim moves on
meanwhile: with the nose, as far as the aim goes with the nose (all of it at a crawl, a tenth in a drift:
`swingTarget`'s third value). The blends used to aim as if the aim stood still, so at low speed, where the aim is
the nose, the view ran behind in steps. A camera carried with the car is attached for where the nose will be at
the blend's end, and that now allows for the nose's turning speeding up or slowing (`S.noseAcc`, with a dead band
of 0.3 rad/s2 for its own noise, and the tenth of a second the smoothed turning speed runs behind).

*Changing between riding with the car and steady in the world.* That blend runs between a camera that turns with
the car and one that doesn't, so over its length the view's turning swept from the nose's speed too fast to as
much too slow, and snapped back at its end: in his recordings a sweep of 56 degrees a second over a fifth of a
second, each time a swing started or ended at low speed (ten to fifteen times in thirty seconds). The blend bows
out by the nose's turn over a quarter of its length, so it is now as short as keeps that under 0.3 degrees: one
frame at a usual turn, which is a plain step to the right place. In the stand-in, through slow S-bends with one
frame in twenty missed, the view's unevenness (95th percentile) fell from 70 to 80 % to 12 to 25 %; donuts and
drift speeds measure as before.

**The frame clock.** That needs the game's time to a millisecond or two, and `vh.ticks()` moves in steps of Windows'
clock: 15.6 ms, so by it a 23 ms frame is 15, 16, 31 or 32 ms long. `frameClock` adds up the game's own frame time
(`GET_FRAME_TIME`) instead, and checks the sum against `vh.ticks()` over every 240 frames. If the frame time isn't
there or is over 8 % out, it goes by the game's timer (whole milliseconds), and failing that by `vh.ticks()` alone;
ViceHook.log says when. The mod's speeds, the spring and the nose's turning rate all run on this clock too.

*Frames the mod isn't run on.* The game draws frames without running the mod: one in twenty in the recordings, one
in three in a donut (the frame counter steps by two or three between ticks). The frame time is only the last
frame's, so counted alone the clock lost each of those frames, the next blend was handed over a frame late and the
view stood still for a frame. The clock now counts the frames since the last tick (the game's timer against the
frame time, or without the timer the game's frame counter) and takes the timer's step for a tick that spans more
than one. In the stand-in, with one frame in twenty missed, the handovers that came late for no reason fell from 29
in a hundred to 1, and the view's unevenness from 19 % to 8 to 12 %. A handover whose own frame is missed is
still a frame late: nothing in the world's axes can help that, which is why slow turns and donuts are carried with
the car (below).

**The same view on every car.** Three things used to differ from car to car, and no longer do:

- *The height.* An attached camera's offset is from the car's middle, which sits 0.29 m above the road on a low car
  and 0.46 m on a tall one. The car's ride height is measured (the median of sixty frames on its wheels under 8 m/s,
  to the nearest 5 cm), and the camera and the point it looks at are both moved by the difference from 0.45 m, so
  they are the same height above the road on every car. It is remembered for each model (`store.json`, `ride`), so a
  car known already has its camera in place from the first frame.
- *The body.* Below about 30 km/h the camera is carried in the car's own axes where its aim turns with the car
  (through slow turns and donuts): the game then carries it every frame it draws, whether the mod ran on that frame
  or not, which a blend in the world's axes can't match when a donut's blends are three frames long and one frame in
  three is missed (in the stand-in: 0.2 % uneven carried, 25 % in the world's axes). But the car's axes lean with its
  body, about a centimetre of height at the camera for every tenth of a degree, and bodies lean differently from car
  to car. So a camera riding with the car is attached where the same offset would be in a level car turned the same
  way (`levelOffset`): the mod works that point out in the world and asks the game for it in the car's axes
  (`GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS`, the game's own reading of the lean), a little ahead of the lean's
  movement. A camera that shows can't be touched, so this happens as a camera is attached, before the blend to it;
  a resting camera's lean is looked at ten times a second, and once it has moved the camera 1.5 cm the view is
  blended over to the other camera, attached afresh. In the stand-in a slow two-degree lean moves the view seven to
  nine times less than unlevelled. What a body shakes quicker than that still reaches the view, as much as it did
  (it can't be taken out without moving the showing camera every frame, which grains the picture).
  `cam_ride_with_car = false` (config.lua only) keeps the camera in the world's axes at every speed, where nothing
  of the body reaches it.
- *The gears* (above).

**What the recordings show.** `cam_debug = true` writes the last two minutes driven in a car to
`camdebug-<car>.csv` (every ten seconds for the first two minutes, after that whenever the car stands): the car, the
camera, the view the game drew, the clock and each blend's start. From six of them (three cars, GTA VI 1.0.2.1 under
VODKA): the mod runs about once a game frame, about 23 ms (later ones showed the frames it misses); the blend is
linear; over 219 handovers the view's extra turn
was 0.65 to 1.0 of a frame's turn for each frame the next blend was asked early, with nothing left over at zero,
which is the jump described above; and a third of the handovers were half a frame to a frame and a half early.
`tests/support/camsim.lua` is a stand-in for the game's cameras built on those numbers, and `tests/test_smooth.lua`
measures on it how evenly the view turns.

**`cam_third` (config.lua only, an experiment).** A third camera is put where the view is at the moment of the
handover (between the two cameras of the blend under way, as far along as the blend is), and the next blend starts
from it. Then nothing jumps however early the next blend is asked for, and the frame clock hardly matters. In the
stand-in it is all but perfect; it is untried in the game, so it is off.

**Looking behind.** R3 held cuts to the view from in front of the car, looking back, and cuts back on release (a
blend between the two would pass through the car); see *A look is a flip of the view* above for how. Backing up on
purpose did the same until Dec 21 (`HAND.AUTO_BACK`, now false):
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
makes it again once the game's own camera is back. It also never starts while another camera is showing. Right
after a reload the game hasn't yet said that its own camera shows (the mod's old camera has only just gone): the
mod asks again for up to a second and a half, once, before it starts the camera, or it would take the game for one
that can't say and not stand aside for cutscenes until the next car.

**Reloads.** When the mod's files change, ViceHook runs its unload function, where natives can be refused. A camera
left behind is recorded with `vh.keep` and removed at the next start; the prop is tagged with `vh.entity_owner` and
found with `vh.entities_owned`.

## The one camera

Since the build after 1.5.0 the drift camera is shown with one camera when `ViceShift.asi` is there: the game's own
third-person camera, placed by the plugin on every frame the game draws, the view worked out by the plugin on each
of those frames. Everything above about blends, camera kinds and hand-overs is what is used without the plugin
(`cam_one = false`, the Developer page's *Frame-by-frame chase cam* switch off, another game build, another mod on
that camera); the rule itself (the swing's spring, the hold, the ease, the looks) is the same in both.

Why: every chase camera looked at in other games moves one camera every drawn frame, and none blends. The mod's
script cameras are blended by the game, each blend a straight line that ends a few milliseconds off its frame, and
that was the twitch left in slow driving (the view's turning speed jumped by 17 to 42 degrees a second in slow
drives on the stand-in, 1 to 5 with one camera).

How: the game's two follow cameras finish through the same function as the first-person one (`+0x00FBCF70`), called
at `+0x00FBCEB5` and `+0x03223153` with the camera in `rsi` and its pose at `+0x20`. Both calls go through a thunk
(the in-car view's), which hands the camera to the plugin first. The plugin writes only the camera the gameplay
director shows (`[+0x099FECE8] + 0x238`), in third person, while the player drives and the mod's last word is under
0.4 s of game time old. The camera goes `dist` behind the view's direction in the world's axes from the car's place
on that very frame, `height` up plus the road's rise, and looks at the car's middle `aim` up, with no roll: where
`ringOffset` and `POINT_CAM_AT_ENTITY` put a script camera. Starting and stopping is eased over 0.35 s between the
game's own pose and ours. The field of view is set where the game stores it for the frame (`+0x053AFAC5`), eased the same way. The
bytes at all three places are checked before anything is changed, and put back on unload. A call that lies across
two 8-byte cells is changed in three atomic writes, with a two-byte wait in between, so that no thread can run half
of the old bytes and half of the new.

**The rule, frame by frame.** The view's direction is worked out in the plugin (`plugin/chasefx.h`), which is
`main.lua`'s rule again, number for number: `swingTarget` (behind where the car goes in a slide), `HAND.dead` (the
view rests while the car only swivels), the eased aim, the critically damped spring of stiffness `cam_lag`, and
`HAND.FAR`. It runs once per drawn frame on the car's nose and on how far the car moved since the frame before, with
the game's own frame length. The reason is the one that makes the in-car view smooth: the mod's script is run on
fewer and less even frames than the game draws (and not at all on some), so a view worked out there has to be
carried over the frames in between, and is a little off when the next word comes. The mod still works its own swing
out as ever and says it with every word: the plugin's begins there on its first frame, after a break (another
camera showed), and when the mod began its own anew (`anew` counts: a respawn, the camera back after the phone).
From then on nothing of the mod's frames is in the view but the rule's numbers and a held look, which is added on
top at once, as a cut.

Checked on the stand-in with 29 drives (slow circles, donuts, corners, drifts from side to side, lane changes,
parking; `scratch` tools `rule-dump.lua` and `rule-replay.cpp`): with the mod run on every frame of an even 60 a
second, the plugin's view and the mod's own are the same to a hundredth of a degree on every frame. With frames as
the game has them (uneven, the mod's clock in steps of 15.6 ms, the mod not run on three frames in ten) they stay
within a degree on average and 3.2 at worst (in a donut turned the other way), and the view's turning speed steps
by 1 to 9 degrees a second from frame to frame at worst, against 5 to 24 for the mod's own swing shown on its own
frames.

The first one camera (Dec 23) had the mod's own swing carried on by the plugin between the mod's frames at its
turning speed (`yaw` and `rate`, a tenth of a second at most). The plugin still does that for a word without
`"rule"`; the mod no longer asks for it.

The mod falls back to the script cameras when the plugin says it can't, doesn't answer for two seconds, or says for
two seconds that it placed no frame while the game's own camera shows.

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

## Testing without the game

`tools/fake-game.lua` is ViceHook's stand-in for its whole Lua API. `tests/support/sim.lua` adds a car with simple
physics, a stand-in for the plugin that applies the cap a frame later, and cameras that follow the rules above. The
tests drive it frame by frame: `lua5.4 tools/test.lua`.
