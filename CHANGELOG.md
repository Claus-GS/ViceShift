# Changelog

## 1.9.0

The cameras of ViceUnleashed 1.7.0, for cars, bikes and boats.

- **Smooth switching.** From one view to the next the picture glides instead of cutting: the game's own camera, the drift
  camera, the seat, the hood, the bumper, and as you get in and out. On the way into first person the camera moves in to
  your head first and then switches. **Camera, Smooth switching** sets how long it takes. 0 is a cut, as before.
- **The drift camera comes in as softly as it leaves.** It begins looking the way the picture already looks and swings
  round the car to its own place, where it used to turn there in a third of a second.
- **The cameras keep out of walls, roofs and the ground.** With a wall behind you the camera slides forward at its own
  height, under a low ceiling it comes down, and a wall beside it nudges it away. It goes in quickly and back out gently.
  Lamp posts and people don't move it. **Camera, Avoid walls** switches it off. Needs ViceHook 0.32 or newer.
- **The drift camera fits what you drive.** On a truck or a van it sits further back and higher, on a tiny car a little
  nearer. On a normal car it is as it was. **Fit to vehicle** on the car camera's page switches it off.
- **Turn the drift camera all the way round.** The right stick used to snap the view to the left or the right. Now it turns
  the camera round the car, up and down, as far and as slowly as you push it, and a moment after you let go the view comes
  back behind the car. R3 still looks behind.
- **The look behind is smooth.** R3 swung the drift camera half a turn round the car in half a second, with all its force
  from the first frame. It takes a little longer now, sets off softly and comes in softly, and the view when backing up
  does the same. It starts back the moment you let go of R3 and goes all the way, also with your thumb still on the stick.
  From the seat, the hood and the bumper the game cut to its view behind and back; the picture turns round to it now.
  **Smooth switching** sets the pace of both.
- **Guns in every view.** With **Clutch** off L1 is the game's own: take a gun out and the camera stays. The view moves up
  over the roof, the right stick turns slower, and while you fire it stays where you aim. It works from the seat, the hood
  and the bumper too. With the clutch on L1, L1 is the clutch and a gun left out is put away, as before. **Camera, Swing
  and field of view** has **Look speed** and **Aim speed**.
- **Cameras on bikes and in boats.** R1 + R3 goes through them there too, and each kind of vehicle remembers its own. On a
  bike: the game's own, the drift camera, and first person as a rider's view, with the horizon taking a third of the bike's
  lean. In a boat: the game's own, a boat camera, first person, and the bow.
- **The in-car view moves by inertia.** A new preset, **Inertia**, and the one the mod comes with now. Your head is a weight
  on your neck: it comes round after the car, leans out of a corner, goes forward under braking and dips over bumps, and in
  a slide the view swings to where the car goes. The presets from before (Assetto Corsa's NeckFX) are still there, with your
  own values in them. If you had picked one of those, Inertia is picked for you once, and yours is a few steps along.
- **The in-car view is smoother.** A new **Smoothing** slider, in every preset. 0 is as it was.
- **The hood and bumper cameras are fixed to the car.** Nothing swings there.
- **A simpler menu: every setting is in one place.** Everything about a camera is under **Camera**, with a page each for cars,
  bikes and boats. A switch and its slider are one row, and all the way left is off: **Rumble**, for every rumble of the mod,
  and **Number of gears**, where all the way left is each car's own. **Screen** is two rows, **Dial** and **Score**. km/h or
  mph and the rumble are under **Options**. Your saved settings stay as they are.

## 1.8.1

- **ViceShift is one word now**, in the menu and everywhere else, like my other mods. Nothing else has changed.

## 1.8.0

- **A new menu**, still on F12 or R1 + D-pad right. Cars, bikes, camera, screen and options each have their own page. What
  you set in the old one is kept.
- **R1 + R3 goes through all the cameras**: the game's own, drift, driver's seat, hood, bumper. It used to switch only the
  in-car view.
- **Your phone can be seen from every camera.** While it is out the game's own camera shows.
- **Circle and Square work on the game's own screens**, like the card before a race. When the car has stood for three seconds
  with nothing pressed they are the game's; press the clutch or touch a pedal and you shift again.
- **Side-by-sides are cars, and the Nimbe and Aphid scooters are motorbikes.**
- **Less work on every frame** for the gear panel, the drift camera and the key.
- **It works next to my other mods**: ViceWheelie, ViceRally, ViceManual, ViceDrag and ViceDriftCam, in any mix. Only one
  of them does the gears, one has the camera, and one menu is open at a time.

## 1.7.0 (2026-12-25)

- **R3's look behind is no camera cut any more.** The game has a look behind of its own on R3, and it cut its camera
  round at the press, out of sight under the drift camera's view, at a cost in frames. While the drift camera shows,
  R3 is now kept from the game, and holding it swings the view round just as backing up does, in half a second. It
  stays the game's everywhere else: on foot, in the in-car view, with the drift camera off or out of the way, under
  the menus of a held D-pad arrow, and clicked together with L3. (What else the game does with R3 alone in a car
  waits for that too.)
- **Buttons and keys are changed in the menu.** *Buttons >* on the main page has a row for each of the pad's
  buttons: shift up, shift down, the clutch, the menu, the in-car view and automatic/manual. Press a row, then the
  new button; where it takes two, hold the first and press the second. *Keyboard >* under it does the same for the
  keys. A button with other work in the game or in the mod (the handbrake, a pair's own) is refused, and the line at
  the foot says why; one that another mod uses as well is taken, and the line says whose it is. Shift up, shift down
  and the clutch trade places when one is given another's. Triangle (Delete on the keyboard) sets none, and *Reset
  buttons* goes back to `config.lua`'s. VODKA's F5 to F10, ViceMenu's F4 and ViceHook's Insert can't be taken.
- **A quick switch between automatic and manual.** Hold R1 and press L1 (`pad_toggle`; `key_toggle` for a key): the
  game shifts, and the same again gives you your own gears, in the gear for your speed. L1 on its own is what it
  always was, and while you aim or have a weapon out R1 and L1 are the game's.
- **Neutral.** *Neutral under 1st* on the Gearing page (`neutral`, off as the mod comes): stopped in first, a shift
  down is N. The engine revs freely, the held brake only holds the car, and with the pedals out it can roll. A shift
  up is first again, with a kick if the revs are up. It never comes while you drive, nor by a shift down too many as
  you brake to a stop.
- **Ten motorbikes and quads were taken for cars** where the game itself didn't say they were bikes, and got a car's
  gears: the motorbikes `alvinov1`, `nightblade2`, `pulsebike`, `ragno`, `sfb1000` and `sovereign107`, and the quads
  `blazer`, `blazer2`, `blazer3` and `blazer5`.
- **No key to turn on motorbikes and quads.** *Ignition start* is for cars. A bike's engine is the game's, or that of
  a mod with a kickstart (ViceWheelie): ViceShift doesn't switch it off when you get on or when it stalls, and
  there is no second starter on top of the kickstart.
- **Other mods can tell when ViceShift's menu is open.** It says `menu_opened` and `menu_closed`, as ViceMenu does,
  with `{"by": "vice-shift"}`, and `viceshift:menu` with `{"open": true or false}`. It listens to ViceRally's in the
  same way, so no gear is shifted while another mod's menu has the buttons.
- **A car taken from its driver keeps its engine.** With *Ignition start* on, a standing car you get into has its
  engine off and the key to turn. A car you pulled someone out of was switched off the same way, though its engine
  was running: it now stays on, with no key to turn, and so does one whose driver has just run off. The mod watches
  you get in for it: who sits at the wheel, whether you pull somebody out, who sat there last. The log says which.
- **The key doesn't start a dead engine.** A destroyed engine, a wreck or a car under water has no key to turn, and
  a half turn of the stick starts nothing: the engine is the game's there. What the game says of a car's engine is
  read once, on a car that runs and drives, and believed only where it reads sound there; the log line that names
  the readings is `a car that runs reads engine health ...`.
- **Launch control waits for the starter.** It no longer arms during the second the starter turns.
- **A slide is not reverse.** A slide or a spin past about 107 degrees, where the car travels against its nose, was
  taken for reversing: the panel showed R, the gear's speed limit lifted, drift torque stopped and the score's
  chain was lost. Reversing is now a car that backs up from rest, or travels backwards with the brake in and the
  throttle out; it stays reverse until the car no longer goes backwards. A slide on the throttle scores to 120
  degrees and keeps its chain to 150, as the score's own rule says.
- **The spawn point waits for the map.** Going back (L1 + D-pad up) to a spawn point far away, the game is asked to
  load the ground there, and the car is kept at the spot, standing, until the ground is loaded: then it is let go
  as it was, with its speed. Near by, where the ground is loaded, nothing waits and the car arrives at once as
  before. The wait ends by itself after five seconds, and where the game tells nothing of the ground there is none.
- **An edited line of `config.lua` wins over the menu's older value.** A setting changed once in the menu used to
  beat every later edit of its line in `config.lua`, silently. Now a line edited after the menu's change wins: the
  menu's value for it is let go, a note says so and `ViceHook.log` names the setting and both values. A value
  changed in the menu afterwards wins again, as ever. Nothing is taken for an edit on the first run of a new
  version, whose zip brings its own `config.lua`.
- **"Reset to config.lua" asks first.** The button wipes every setting and every in-car preset you changed, at one
  press. It now asks *Sure? Reset everything*, and a second press within three seconds does it, as *Reset presets*
  always has.
- **The key switches the engine off too.** With the car standing still and both pedals out, let the left stick go
  and turn it a full circle: the engine is off, the panel says ENGINE OFF and the key's dial is up. Past the half
  the dial comes up lit and its dots go out as the stick goes on round. A half turn starts the engine again, once
  the stick has been let go in between. It takes a full circle, with the car on its wheels and at rest for half a
  second, so steering, the end of a slide, rocking a car off its roof or a turn with a menu or the phone up never
  switch the engine off; `key_ignition` does the same from the keyboard. *Engine off by hand* under *Ignition
  start* on the Gearing page (`ignition_off`) switches it.
- **A quick button for the in-car view.** Hold R1 and click the right stick (R3) while you drive: first person,
  and the same again for the chase camera. It switches the menu's *In-car view* setting and is kept like it. With
  R1 held R3 is kept from the game and is no look behind; R3 on its own looks behind as ever. R1 with a D-pad
  arrow or with L3 is left alone: other mods open their menus with those. The menu's Buttons page (`pad_view` and
  `key_view` in `config.lua`) sets other buttons, a key or none. The menu's *In-car view* row names the button.
- **The starter is heard.** Turning the key (the left stick's half turn) asks the game for its own start: the
  starter turns, and the engine runs when the game has it running, about a second. The key's start was "at once",
  which skips the game's starter and was silent. *Starter sound* on the Gearing page (`starter_sound`) switches it:
  off, the engine is on at once as before.
- **Nothing of the mod's over the game's held menus.** Holding the D-pad's down, right or left arrow opens a menu of
  the game's (down is its Quick Navigation). From the moment one of them goes down the gear panel, the key's dial
  and the drift score's box leave the screen and the mod's menu can't be opened. They are back once the arrow is
  let go, after as long again as it was held, half a second at most, while the game's menu closes; a quick tap
  blinks the panel. With the phone up the arrows are the phone's and nothing is hidden.
- **Opening the mod's menu from the pad doesn't bring up the game's held menu.** With R1 held the D-pad's right
  arrow is the mod's: `ViceShift.asi` keeps it from the game until it is let go, so the game's own menu doesn't
  come up under the mod's as it opens, nor after it is closed with the arrow still down. Press R1 first or both
  together. The arrow held on its own for over a third of a second is the game's: R1 added then opens nothing over
  the game's menu.

## 1.6.0 (2026-12-23)

**The drift camera is reworked.** It is one camera now, worked out and placed anew on every frame the game draws:
as smooth as your frame rate at every speed, with no cut anywhere and no frame rate lost. An in-car view joins it.
Both are the work of `ViceShift.asi`, so copy in the new one with the scripts and restart the game.

- **One drift camera, frame by frame.** The drift camera is the game's own third-person camera, which
  `ViceShift.asi` places on every frame the game draws, from where the car is on that very frame. The rule is the
  one you know, number for number (the swing into a slide, the dead point, the lag behind the nose), with the same
  angle, distance, height and field of view, and the menu's settings apply as before. There are no script cameras
  and no blends any more, which is where the small twitches in slow driving, in donuts and at a slide's start came
  from: the mod's script is run on fewer and less even frames than the game draws, and every blend between two
  cameras ended a few milliseconds off its frame. Coming and going (the phone, getting in and out) is eased over a
  third of a second.
- **No camera cuts.** Looking behind (R3) and to the sides (the right stick) swings the view round the car in about
  a third of a second, and back the way it came, instead of cutting. From one side to the other it passes behind
  the car.
- **The reverse view is back, as a swing.** Backing up from a stop with the brake held, the view turns round to
  where the car goes in half a second, and back once you drive off. It doesn't come after a hit or in a spin. R3
  looks the other way meanwhile. *Reverse view* on the Drift camera settings page turns it off (`cam_reverse`).
- **No frame rate lost.** The plugin's work for the drift camera is about a hundredth of a millisecond a frame. The
  in-car view and the game's own gearbox read the game's memory the same quick way now: asked through ViceHook's
  guarded read on every frame, which is slow in ViceHook up to 0.30, the in-car view cost about 5 ms a frame.
- **Race mode keeps the drift camera.** Race mode is the game's own grip without the drift torque, as before; the
  drift camera and its settings now work there too.
- **The two blended cameras are gone.** 1.5.0's drift camera, its donut camera and their settings
  (`cam_ride_with_car`, `cam_method`, `cam_third`) have left the mod; a `config.lua` kept from before may still
  have those lines, and they do nothing. The drift camera needs `ViceShift.asi` and game build 1.0.2.1: without
  the plugin, on another build or with another mod on that camera, the game's own camera shows, the menu's row
  says why (*Drift camera (restart the game)*, *Drift camera (needs ViceShift.asi)*) and `ViceHook.log` says it in
  full. The follow camera's addresses are from [FirstPersonRealism](https://github.com/watafoki/FirstPersonRealism)
  by watafoki (MIT).
- **An in-car view that swings with the slide, like Assetto Corsa's NeckFX.** *In-car view* on the main page (off
  as the mod comes) puts you in the game's own first person while you drive a car: your head turns to where the
  car slides, leans with the push of the corner, and is left behind a little under power and braking. The view
  starts straight ahead. The right stick looks round as always, and your head waits while you do, while you aim
  and while the phone is out. The drift camera waits meanwhile. *In-car view settings >* under it has:
  - **View**: driver's seat, hood or bumper (the hood and bumper views are the game's own first person moved onto
    the car's middle line, fixed to the car);
  - **Preset**: Steady, Race, Standard, Rally, Drift, Drift sharp, from a fixed view to the fastest look into a
    slide. Standard is NeckFX's own. What you change is kept as that preset's own, marked "(yours)", and is there
    again when you come back to it; *Reset presets to default*, pressed twice, puts every preset back as it came;
  - *Following >*: slide, track and steering following, each with its amount and its speed, and from how small a
    slide the look starts. Track following looks into the bend you are on: GTA VI has no racing line to look
    along. NeckFX's own look is about half a second behind a fast change of direction: slide speed 250 % or 400 %
    (the Drift presets) keeps up with it;
  - *Head and position >*: lean in corners, head tilt, braking and power, bumps (each from 0 to 200 % of NeckFX's
    own), and each view's height and forward.

  Cars only, game build 1.0.2.1; `ViceHook.log` says why if it can't.
- **Nothing of the mod's stays over the pause menu or the map.** The menu, from any page, the gear panel, the key's
  dial and the drift score's box leave the screen the moment Options (pause) or Share (map) is pressed, and come
  back when you are in the game again; the menu stays shut. The game stops running mods while those screens are up
  and the mod loader keeps showing a mod's last picture, so the fix in 1.5.0 could never act. `ViceShift.asi` now
  holds the press back for a frame or two until the picture is gone.
- **Back keeps your place in the menu.** Back, Circle or Escape out of a page leaves the cursor on the row that
  opened it, instead of the page's top row. Opening a page still starts on its first row.
- **Ignition start is a switch.** *Ignition start* on the Gearing page turns the key start on and off (`ignition`):
  off, a stall bogs the engine as before and nothing has to be turned; an engine that was off is running again
  at once.
- **Each car's own gear count** is a switch on the main page, under Manual gears (it was on the Gearing page), and
  **Game's own gearbox** moved to the Developer page. That switch could cost frame rate on some PCs (*Help wanted*
  in 1.5.0). Its reads of the game's memory are the quick ones now, which may well have been the cause: not yet
  confirmed, so reports are welcome.
- **The Developer page** has the camera rule's numbers: the aim's ease, the dead point with its catch-up and settle
  times, and how long a look and the reverse view take to swing round. The sliders for blends are gone with the
  blends.
- **Lighter on slow PCs.** The first seconds in a car no longer freeze for about half a second (and the mod loader
  no longer warns "takes 15 ms a frame" there): the loader's one-time set-up for the phone now runs while the game
  loads. Each frame asks the loader for the pad, the phone, the game's clock and the screen's size once instead of
  two to four times.
- **No recorder in the release.** `cam_debug` (the camera's recording for bug reports) is a developer's tool now and
  does nothing in a release. For a camera problem a short clip says the most.

## 1.5.0 (2026-12-22)

**Help wanted.** The **Game's own gearbox** switch can cost frame rate on some PCs, and we have not found why yet.
The **Developer** page is in the menu so you can tune the drift camera's inner numbers yourself. A fix, a better
set of numbers or a report of what you see is very welcome: see *Help wanted* in the README.

- **A Developer page in the menu.** *Developer >* on the main page opens the drift camera's inner numbers as
  sliders: how long its blends are, how far the view may fall behind, how fast it eases. What you set is kept and
  comes back with the game; *Back to built-in* puts the mod's own numbers back. It lives in `dev.lua` beside
  `main.lua`: take the file out and the row is gone. It also has a switch to try *Look back when reversing*.
- **A short description of each row.** The foot of every menu page says in a line what the row under the cursor
  does.
- **Donuts and spins don't twitch.** In a donut or a spin the drift camera turns with the car (the game carries it
  on every frame); everywhere else it stays steady in the world and never changes. The change into it is made
  where nothing shows: at a standstill as a donut is started (the stick on lock, the throttle down), early in a
  spin while the car still turns slowly, or in a lull; and out of it only once the car goes straight, turns
  slowly, stands or is fast. A donut that changes direction keeps its camera. A half turn on the handbrake, slow
  circles, corners and U-turns change no camera. `cam_ride_with_car = false` in `config.lua` keeps it steady in
  the world in donuts too.
- **The key's dial shows on light ground.** Every white mark on it has a dark rim: it was lost on a pale road,
  on sand and against the sky.
- **The menu is a short main page now**, with a page each for **Gearing**, **Braking** and the **Drift camera
  settings** (a button opens each; Back, Esc or Circle goes back). Engine braking has a slider again, on the
  brakes' page.
- **A very fast spin no longer flips the drift camera to the car's other side.** Past about 400 degrees a second
  the view fell half a turn behind the nose and came round the other way, through the car. Slower spins and
  everything else look as they did.
- **The menu leaves the screen when the game is paused or the map is open**, from any page, and its key and the
  pad's combo don't open it over them. What it had changed is kept.
- **Game's own gearbox** is a switch on the menu's main page, under Manual gears, and is kept like the rest.
- **Each car's own gear count.** A new switch on the Gearing page (`car_gears`, off by default): the mod's own gears,
  with their limiter, bog, clutch and drift torque as before, but as many of them as the car has in the game. The
  count is read through ViceShift.asi as you sit down (game build 1.0.2.1), once for each model; a car it can't be
  read for keeps the number on the Gears slider, and ViceHook.log says why. A count set in `gears_by_model` comes
  first.
- The game's Quick Navigation (the D-pad's down arrow held) works with the mod on: while the arrow is held the right
  stick and R3 cut to no look, L1 is no clutch and sets no spawn point, and L1, R1 and R3 are never kept from the
  game. (L1 pressed after the arrow used to take the arrows from the game, which closed Quick Navigation, and a second
  later set a spawn point.) For the spawn point press L1 first, then the arrow, as before. The left and the right
  arrow held block the looks in the same way.
- Circle and Square (the shift buttons) are kept from the game for as long as you drive: standing still and with the
  engine stalled too. They were the game's again after a second at a standstill, so a stalled car did the game's
  things as you shifted down to start it. The phone, the menus, the pause menu and a shop or garage still get them.
- After the key's start the engine is held on for a second and a half (with the throttle held it could go, cut out
  and start again). A stall and each turn of the key say a line in ViceHook.log.
- With the key (`ignition`), the engine catches 0.2 s after the half turn instead of 0.6 s.
- All six gear panels: the status word (CLUTCH, LEFT FOOT, LIMITER, ENGINE OFF, LAUNCH, REV LIMIT) has a place of
  its own in each, where nothing else is drawn: under the sun (Sunset), on a tag under the dial (Analog), in a foot
  under the arc (Rev arc), on a row under the speed (Minimal), beside the gear (Retro LCD), under the speed on two
  lines (Rally bar). A two-digit gear has room in each.
- Gear panel 3 (Rev arc): the scale's numbers stand outside the arc; the gear stood on the 4 before.
- Closing the menu with the pad (R1 + D-pad right) no longer moves the slider under the cursor a step up when the
  arrow lands a frame before R1. Every slider of the menu is now walked by a test: one step a press, down as well
  as up, over its whole range, and again from every saved value (`tests/test_sliders.lua`).
- **Test: the game's own gearbox.** `native_gears = true` in config.lua (off by default) keeps each car's own gearbox, with its own gear count, ratios, shifts and sound, and you pick the gear by hand. Reverse is from first, as in the game, and braking to a stop in a higher gear drops to first (held in a high gear the game's gearbox keeps pulling and the car never quite stops). ViceShift.asi hooks the game's gearbox update (game build 1.0.2.1 only, checked by the executable's timestamp or name and the function's first bytes; on any other build, or when another gearbox mod has that hook, it refuses and the mod's own gears carry on). Thanks to Manual 6 (github.com/jackonick/Manual-6) for finding how the game's gearbox works.
- **Turn the key.** With `ignition` on (the default), a stall really turns the engine off, and so does getting into a standing car (the panel says ENGINE OFF, and a small white dial like Vice Bike's kickstart, with no words, shows the left stick and an arrow beside the car, lower right of the middle). Turn the left stick half a circle, either way, like a key: the dial's arc lights up, then it cranks and catches in first or second, or with the clutch in. `key_ignition` sets a keyboard key for it; with no pad and no key set, the engine stays the game's own. Only a car you get into: a reload or a pause never turns a running engine off. Get out with the engine off and it stays off.
- **Six gear indicators to pick from.** The menu's "Gear panel" row now picks Off or one of six styles: Sunset (the panel so far), Analog speedometer, Rev arc, Minimal, Retro LCD and Rally bar. Each is drawn from a cached layer plus a few live calls, as light as the old panel.
- **The handbrake is the game's own control**, whatever button or key it is on (Cross / A on a pad). R1 was taken
  for it as well, so R1 alone gave the drift assist's turn and kick with no handbrake on: fixed.
- Motorbikes the game itself calls no bike (a Sanchez, a Manchez) are bikes here by name: the bikes' gears, no key
  to turn, and Vice Bike's when it runs.
- Drift camera, as it starts: with the right stick held over as the camera comes on (getting in, or back from the
  phone or the weapon wheel) the side view was 11 degrees off and crept back over a second; it is straight from the
  side at once now. Driving is unchanged.
- A spawn point brings the engine back as it was there, running or off (a stall on the way isn't brought along).
- While R1 and D-pad right are held for the menu, the handbrake's assist stays out.
- ViceShift.asi 1.5.0 is the plugin that holds the game's own gearbox and reads a car's gear count. It still speaks
  plugin protocol 2: with a 1.4.0 plugin the mod runs as before, without those two switches.

## 1.4.0 (2026-12-20)

**Manual Gears is now ViceShift.** The plugin is `ViceShift.asi` and the Lua mod lives in `scripts\vice-shift`. From
an older Manual Gears install, take out `ManualGears.asi` and `scripts\manual-gears` first, and copy
`scripts\manual-gears\store.json` into `scripts\vice-shift` to keep your menu settings.

**Testers and contributors wanted.** Drive it in your cars and say how it feels, or send a pull request: see
*Help wanted* in the README. The goal is full simulator support (wheels, pedals, shifters, force feedback).

- **Brake strength** in the menu (0.5 to 2, 1.0 is the game's own): above 1 a push slows the car more while the
  brake is down, below 1 it takes some of the braking away; the same on every car. Its row was *Block over-rev
  downshift*, which stays in config.lua (`protect_downshift`).
- A slider left on a whole number (Drift torque at 1.0) could no longer be moved: fixed.
- **A spawn point, for trying a drift line again and again.** Hold L1 and D-pad down for a second to set it where
  the car is; hold L1 and D-pad up for half a second to go back there, facing the same way, at the speed and in the
  gear it had. **Fix car on respawn** in the menu (on as it comes) repairs the car each time. While L1 and an arrow
  are held the game doesn't get the pad's buttons (D-pad up is the phone). The drift camera cuts to behind the car:
  no other camera. The point is kept through a reload. `spawn_point = false` in config.lua turns it off.
- **A new look: a Vice City sunset.** The gear panel no longer looks like Vice Bike's meter: plum glass, a low striped
  sun between two palms, a violet-to-pink rev bar with slanted gaps, and a rim that glows pink with the revs. The
  shift lights blink yellow, red and white. The gear, speed, status words and drift score are in heavy GTA-style
  lettering with a black outline, and the menu uses the same lettering and colours under a yellow **VICE SHIFT**
  title. All the art is drawn once and kept, so a frame costs about the same as before.
- **The menu from the pad**: hold R1 and D-pad right together for half a second to open the menu (R1 and an arrow,
  like Vice Bike's menu; VISE's menu never uses this pair), and again to close it; no keyboard needed. R1 held for
  it doesn't pull the handbrake, and closing the menu this way puts back anything the arrow moved meanwhile.
  `pad_menu` in `config.lua` names other buttons (`ls+rs`: both sticks clicked in), or `""` for none.
- **Race mode** (menu, or `race = true`): for grip driving. No extra pull in low gears, wheelspin that reaches the
  limiter gains no more speed (without braking the car), and the game's own camera: the drift camera is for drift
  mode only.
- **In drift mode a slide no longer pulls the limiter down.** The revs still run ahead of the road speed in a slide,
  so the limiter shows and buzzes sooner, but its cap stays at the gear's top speed, so the rear wheels keep spinning
  instead of the drift dying on the limiter.
- **A clutch**, off unless turned on (menu, or `clutch = true`), on L1 like Forza's (`pad_clutch`; `key_clutch` for
  a keyboard). Held, the engine is out of gear: no drive (the car coasts), the revs follow the throttle up to the
  limiter, and a shift is instant. Let out with the revs above the wheels', it kicks: a moment of extra power,
  stronger the bigger the gap (`clutch_kick`). L1 is kept from the game while the clutch is on.
- **The pad tells you when to shift** (`limiter_buzz`): from the shift point, with the throttle in and a gear left
  to go up to, the pad rumbles without a break until you shift up (or lift). One held rumble, not pulses, on the
  pad's heavy left motor (`buzz_peak = 180`, config only: the game's rumble number at full strength). **Shift
  rumble** in the menu (`buzz_strength`, 3 as it comes, the strongest; 0 is off) sets how strong.
- **Engine braking that slows the car** (`engine_braking`, 1.5 m/s per second at the top of first; less in higher
  gears and at lower revs, none in a deep slide; 0 = off). GTA VI's speed cap stops a car's drive but doesn't slow
  it, so engine braking is now a small push against the car each frame instead. `ViceHook.log` says what it asked
  for and what the car did.
- **Rev-matched downshifts** (menu, `rev_match`): the throttle is blipped up to the new gear's revs, so a downshift
  has no gap in the drive and no jolt; the needle flicks and the pad ticks. Turned off, a downshift has its gap and
  then a short jolt as the wheels drag the engine up to speed, harder the further the revs had to rise.
- **Launch control** (`launch_control`): standing in first, hold the brake and full throttle. After a moment the
  revs hold and the panel says LAUNCH; let the brake go and the car launches with extra power that fades out over a
  second and a half (`launch_boost`).
- **The engine stalls in far too high a gear** (menu, `stall`; goes with the bog): third or higher with the car
  almost standing and the clutch out, for half a second. The panel says STALLED and there is no drive. It cranks
  and starts again in first or second, or with the clutch in.
- **A handbrake drift assist** (menu, `handbrake_assist`; drift mode): with the steering over, the handbrake turns
  the car in a little more for the first half second (less the further it already slides), and letting it go with
  the throttle in gives a short kick of power to carry the slide.
- **A drift score and combo counter** (menu, `drift_score`; drift mode): a small box above the gear panel. Points
  run up while the car slides, faster with more angle and more speed. Changing the slide's side, and each five
  seconds of drifting, raise a multiplier (up to x9). When the slide ends the chain waits a little over a second
  for the next one, then banks with a grade (NICE, GREAT, SUPERB, LEGENDARY) and BEST when it beats your best,
  which is kept. A hit, a spin or reversing loses the chain.
- **Left-foot braking** (`left_foot_brake`, 3.5 m/s per second at the full pedal; drift mode; 0 = off): in a slide
  with the throttle held, the brake no longer brakes as hard as it can and ends the slide. It is kept from the game
  and slows the car gently instead, against the way it travels and the same on every car, so a drift can be trimmed
  and carried further. The panel says LEFT FOOT. Lift the throttle and the brake is the game's full brake again.
- The pushes (engine braking, the jolt, left-foot braking, the handbrake's turn) are small, and each is checked on
  the next frame: if the car's speed or turning jumped far more than asked with nothing hit, twice within a second,
  that kind of push stays off until the mod is loaded again, and the log says so.
- **The mod stands aside in a shop or a garage.** With the car standing still inside a building, or standing after
  the screen faded to black, the drift camera, the gear panel and shifting are off and the shift buttons are the
  game's again, so Circle backs out of a repair, paint or mod shop's menu. The car is on the game's own gears
  meanwhile, and it all comes back when the car drives off, in the gear for its speed. After a fade alone (a
  respawn in a race puts the car back standing, behind a fade) the throttle brings it back at once, in first. And
  wherever the car stands still for a second with the throttle out, the game gets the shift buttons too.
- **After a respawn you're in first.** A respawn in a race put the car back on the road in the gear it crashed in,
  a high one that bogs. Not every respawn fades the screen, so the mod now also sees the car being put somewhere it
  couldn't have driven to (or turned round on the spot) and picks the gear for its speed: first, from a standstill.
- **One switch for everything.** The menu's top row, "ViceShift (everything)" (`mod_on`), turns the whole mod off
  at once: the gears, the drift camera, the gear panel, the rumble and the score, with the buttons back with the
  game. The menu still opens (F12, or R1 + D-pad right) to turn it on again, as it was. "Manual gears" and
  "Drift camera" keep their own switches. To make room, the plugin's line under them shows only when something is wrong.
- **The camera keeps its height over the road on hills** (`cam_follow_road`, config only). It used to sit level
  in the world: behind a car that climbs it ended up a metre too high over the road, looking down on the roof, for
  as long as the hill lasted, and too low behind one that descends; and turning slowly on a slope its height swung
  by a third of a metre either way. Now it learns the road's slope from where the car drives (not from the body's
  lean, so it is the same on every car, and a bump or a squat doesn't reach the view) and sits where it would on
  the flat.
- Each time the menu opens, the cursor is on its top row.
- **No twitch where the camera changes between riding with the car and steady in the world.** At each change the
  view went straight to the aim in the other kind of camera: a jump of a degree or two in one frame, sometimes
  backwards, and up to 0.2 m in height (recorded). The change is now a hand-over in place: the other camera is put
  exactly where the view is (as high and as far off, turned on by what the view turns in a frame), and the blends
  that follow ease it to the aim. That camera is a spare one, attached a tick or two ahead: going over to a camera
  attached on the same frame made the picture grainy for a moment at each change (the game counts it as a cut).
- **The swivel starts and self-centres smoothly.** A slide's start used to drag the view round with the nose and
  snap it back. Driving straight, the camera is now steady in the world already, so a slide that starts there
  changes nothing; where the car hardly turns the change of camera is an ordinary soft blend; and every change
  starts from where the view is, at the speed it is turning at. One behaviour, no setting.
  After the view has gone over to the spare camera, the camera it left isn't moved for six frames (the next
  blend goes to the camera that was already out of the picture): a little grain and a blink of the lighting were
  still seen as a swing began.
  The change itself takes three frames, never one: a clip showed the game drawing a change made in one frame as a
  camera cut (a frame razor sharp without motion blur, the picture held for two or three frames: the "grain").
  Where the frame rate has just dropped, the change is three frames of the slower frames (it went by the usual
  frame's length and could be squeezed into fewer), and no change of camera kind can be shorter than three frames
  any more.
- **A hitch no longer makes the camera twitchy for the next seconds.** After a long frame (a loading hitch, a
  menu, the game losing the window) the camera's clock was dropped for a rough one for six seconds or more, with
  the view twitching everywhere meanwhile. A long frame isn't taken for a clock running wrong any more, and once the
  game's frame time has kept time it is trusted for good. Not yet confirmed in the game.
- **The right stick looks straight left or right** at once, with a cut, the way R3 looks behind, and straight back
  when it is let go: no slow swing round. Not yet confirmed in the game.
- **A look is a flip of the view, not another camera.** Looking behind or to a side used to go over to a camera
  fixed on the car and back: two camera changes a look, and a view that nodded with the body on rough ground. Now
  the camera that shows just looks from the other side, and lets go to exactly where the view had got to (swung
  out in a drift, not snapped behind the nose). No look changes a camera any more; the only change left is into
  and out of a donut. Not yet confirmed in the game.
- **No hurrying in slow turns and in reverse.** When a frame is lost as one camera move hands over to the next,
  the view stands for a frame. It used to make that up at once by running faster for a whole move and then
  stepping back, which showed as a twitch in slow, tight turns and when backing up. It now carries on at the
  right speed and takes the lost angle up little by little. The frame it stands for is still there. Not yet
  confirmed in the game.
- **The camera holds still while the car swivels, up to a dead point.** Until its aim has moved 8 degrees from
  where the camera rested, the camera doesn't move: a wobble or the first degrees of a turn or a slide only swivel
  the car in the picture. Past that it goes with the aim and makes up the angle softly, and it comes to rest again
  only once the car is straight and settled, never in the middle of a slide. Going straight a little off from
  where it rests, the camera goes back behind the car by itself after a moment.
- **The handbrake carries a slide on.** Held in a slide (drift mode, with the handbrake drift assist on), half the
  speed the handbrake costs is given back along the way the car goes and the tail is kept out as the car tries to
  straighten, the way locked rear wheels extend a drift. Not yet confirmed in the game.
- **At high speed the camera no longer bobs over dips in the road**: above 110 km/h it follows the road's slope
  more slowly. And a long frame at speed (a hitch as traffic loads) no longer makes it forget the slope and jump
  up or down by up to a metre. Not yet confirmed in the game.
- **The camera stays smooth in slow motion** (a crash). Its clock ran on real time there, ten times too fast for
  the game's blends at a tenth speed, and the view juddered. It keeps to the game's time now. Not yet confirmed in
  the game.
- **Reversing no longer turns the camera round by itself.** The cut after a crash felt like a twitch; R3 looks
  behind.
- **The shift rumble shakes the whole pad** at the top of the slider: the heavy and the light motor are driven in
  turn, a frame each, so both keep spinning. Below the top it is the heavy motor alone, as before. Not yet confirmed
  in the game.
- `cam_debug` keeps the **last** two minutes driven in `camdebug-<car>.csv` (it used to stop after the first two):
  written every ten seconds at first, afterwards whenever the car stands. Each camera change in the log says why it
  happened.
- **Fewer camera changes.** The camera is carried round with the car only in a donut (once the nose has come a
  full round in one go), no longer in every quick turn or low-speed weave: a slide's start, a spin, a U-turn and
  looking around change no camera.
- **Bikes, quads and bicycles are left to Vice Bike** while that mod says it is there: ViceShift's gears and camera
  stand aside for them.
- **After the mod reloads, the drift camera still stands aside for cutscenes.** It used to start before the game
  said its own camera was showing again, took the game for one that can't say, and stayed over cutscenes until you
  next got in a car. It now waits for the game's camera first (a second and a half at most, once).
- **With the drift camera on, a weapon left out is put away** (`put_gun_away = false` in config.lua leaves it out).
  Getting in with a weapon out, it is put away first and the drift camera starts after (it waits 2.5 s at most);
  taken out while driving, it goes after half a second, or a second and a half after it was last aimed or fired.
  The mod asks for bare hands, then taps L1 for you, then hides the weapons. While a weapon is out the game gets
  L1 even where L1 is the clutch. Not yet confirmed in the game.
- **Working the menu with a pad no longer reaches the game.** While the F12 menu is open the d-pad and the face
  buttons steer it but are kept from the game, so the d-pad doesn't open the phone and Circle doesn't work the lights
  (with a runner that reads the pad through SDL; the sticks and triggers stay the game's).
- **The drift camera stands aside while the phone is open** (the phone's map and camera included), and comes back
  when it closes. Its buttons go back to the game then too.
- **The drift camera swings with the game's own smoothness.** Two cameras on the car, and the game blends from one to
  the other for each step of the swing (`cam_method = "blend"`, the new default): nothing is moved while it shows, so
  there's no grain and no stutter, and it doesn't trail the car the way a camera on a prop does (the game moves
  attached props a physics step late). The cameras follow the car's position but not its turning, so the view holds
  steady while the car swings in it. The swing follows a critically damped spring: smooth, quick (`cam_lag` 5) and
  never past its aim; at drift speeds its aim is eased in over an eighth of a second, so a swing into, out of or across
  a slide starts and ends softly. It follows where the car is going more than its nose (`cam_swing` 0.9), so a flick
  from one side to the other turns the car in the view rather than the view itself. The swing fades in with speed and out over a wide band as the car turns past sideways, so a spin
  never makes it jump. Each blend lasts a whole number of the game's frames and the next starts on the frame it ends
  on, timed by the game's own frame time, so one runs on into the next without a jump or a pause. The right stick has
  a deadzone, so its noise doesn't shake the view.
- **Every car feels the same.** Every car gets the same gears (6th to 247 km/h: 64, 108, 147, 182, 215, 247), not
  gears spread over its own top speed; a faster car runs on in top gear. The drift camera sits the same height above
  the road on a low car as on a tall one (each model's ride height is measured once and remembered). In slow turns
  and donuts it is carried turning with the car, as before, but with the body's lean taken out as it is attached, so
  a soft car and a stiff one give the same view.
  There are no settings for any of this.
- **A swing starts and ends smoothly at low speed.** Going from straight into a slide, the camera waited out a
  fifth of a second and then jumped to speed in big steps, and each time it changed between riding with the car
  and holding steady in the world its turning swept one way and snapped back. Now the camera's steps are short
  while the view turns slowly, so a swing starts at once and builds up; that change-over takes one frame; and
  each step aims where the nose will be, not where it was. Donuts and drift speeds are as they were.
- **The drift camera keeps time through frames the mod isn't run on.** The game draws about one frame in twenty
  without running the mod (one in three in a donut). The camera's clock lost those frames, so the next swing was
  handed over a frame late and the view stood still for a frame: a twitch, most at low speed where swings are
  short. The clock now counts them. Slow turns and donuts are carried by the game itself, every frame, so they are
  smooth however many frames the mod misses.
- **The gear panel**: the rev bar's track is tinted where amber and red begin, so the shift point is in sight before
  the needle gets there; the gear's number swells for a moment on a shift; the bar no longer blinks in the top gear
  (there is nothing to shift to); a thin outline. The menu lists each gear's top speed, so the gear sliders show what
  they do as they move. At the shift point the bar flashes as shift lights across its whole width: yellow at the
  ends, red inside them, blue in the middle.
- **R3 looks behind with the drift camera**, from in front of the car, as the game's own camera does (a cut there and
  back, so the camera never passes through the car).
- **Reversing turns the drift camera round**: backing up on purpose (from a stop, with the brake / reverse held, the car
  not spinning), it looks the way the car is going, and turns back once the car drives forwards. Knocked backwards by
  a hit, rolling back, or spinning, it doesn't. R3 then looks the other way.
- **Holding L1 for the game's wheel** (weapons, healing, outfits) stands the drift camera aside, so the wheel works
  as usual, unless L1 is the clutch.
- **The menu is one column on one page**, worked the same with a pad, the keyboard or the mouse. The bikes' gears,
  mph, the panel's size and hiding the buttons are set in `config.lua` only.
- **A DualSense under VODKA:** VODKA reads it from its HID reports unless *Controls → Controller → PlayStation
  controller input* is set to *SDL*, and then nothing can keep Circle and Square from the game. The mod notices when
  the plugin kept none of a few shifts, and the menu and ViceHook.log say so.
- The drift camera no longer turns itself off right after it's made (the game says a new camera isn't showing for its
  first few frames).
- Input claims are given back on unload, so a reload doesn't clash with itself.
- ViceShift.asi 1.4.0 changes only its version: it still speaks plugin protocol 2, so a 1.3.0 plugin works with this
  script (and the menu no longer warns about hidden buttons when the plugin's first hello came before it hooked).
- `cam_debug = true` writes thirty seconds of the drift camera for each car to `camdebug-<car>.csv`, for bug
  reports.
- `fallback_top_speed` is gone from `config.lua` (the gears no longer come from the car's top speed); a line for it
  in an old `config.lua` is ignored.

## 1.3.0 (2026-12-20)

The first public release.

- **The menu fits on the screen.** With the drift camera's sliders showing, the old single page ran past the bottom of
  a 16:9 screen. It now has two pages, *Driving* and *Camera, panel*, with the on/off switch and the status on both.
- **Opening the menu never changes a setting.** The sliders snap to their steps and ranges, so opening the menu used
  to rewrite a `config.lua` value that sat between two steps or outside the slider. Now only a value you move is kept,
  and the sliders cover each setting's whole range.
- **The pause menu gets Circle and Square back.** GTA VI has no native that says the game is paused, but its clock
  (`vh.game_time`) stops then: while it does, the buttons go back to the game and the cap comes off.
- **The drift camera stands aside for cutscenes.** When another camera takes the screen (a cutscene, the phone's
  camera), the drift camera goes and comes back once the game's own camera is back. It doesn't start while another
  camera is showing. Where the game can't say which camera is showing, the camera behaves as in 1.2.
- **The drift camera is only ever the smooth kind.** The camera ways that moved the camera every frame ("attach",
  "free", "still_fov"), which made the picture grainy under DLSS, are gone. `cam_method` is `"prop"` (the default,
  swings with the slide) or `"fixed"` (straight behind). Field of view, distance and height changes from the menu
  apply once, not every frame.
- **Reloads clean up after themselves.** A camera or prop that a reload couldn't remove is removed at the next start.
  The camera's prop is tagged as this mod's (`vh.entity_owner`), so cleanup tools leave it alone.
- **Keyboard throttle counts.** The bog, the rev needle and engine braking read the game's own accelerate control when
  the pad's trigger isn't pressed, so they work when you drive with the keyboard.
- **Key clashes are named.** The menu key, the keyboard shift keys and the pad buttons are claimed with
  `vh.input_claim`, so ViceHook.log names any other mod using the same key.
- **Settings are checked.** Wrong pad button names, the same button for up and down, choices that don't exist, NaN and
  out-of-range values are named in ViceHook.log and fall back safely. `pad_up` / `pad_down` can be `""` for no pad
  shifting.
- **ManualGears.asi 1.3.0** (plugin protocol 2):
  - It sees when ViceHook hooks `SDL_GetGamepadButton` again (SDL3.dll loaded again, or the hook moved) and hooks
    the new one, instead of silently stopping.
  - It resets the car's speed cap and unhooks in ViceHook's unload handler, on the script thread, before a plugin
    reload.
  - It reuses one relay page instead of making a new one per attempt, keeps its shared state in atomics, and exports
    nothing.
  - It reports its version; the Lua mod names a plugin older than itself in ViceHook.log.
  - It has a Windows version resource.
- The release is a ViceHook mod package: `install.bat -Mod ManualGears-1.3.0.zip` installs it into every mods folder,
  and `install.bat -RemoveMod manual-gears` takes it out.
- `perf_log` is off by default. `probe_controls` (a development tool) is gone; an old `config.lua` with it still
  loads.
- 60 offline tests for the Lua mod and a machine-code test of the plugin's hook; lint; CI.

## 1.2.0 (2026-12-19)

- **ManualGears.asi**, a native plugin beside the Lua mod:
  - A real rev limiter through the car's own physics speed cap (ViceHook's `VH_HANDLING_SPEED_CAP`). On the limiter
    the car gains no speed, and nothing sets its speed directly.
  - Circle and Square are kept from the game while manual is on, so they don't work the headlights or the door.
- **Low-gear torque** for drifting: a short gear pulls harder than the game's automatic would.
- **The drift camera**: a chase camera that swings with the slide, on a hidden prop the mod moves round the car.
- Quads get the bike gears. Turning manual on at speed picks the gear that fits.

## 1.1.0 (2026-12-19)

- The limiter no longer sets the car's speed every frame, which broke slides; it cuts the throttle instead.
- The panel is drawn from layers, and the mod takes about 0.3 ms a frame.
- F12 opens an in-game menu.

## 1.0.0 (2026-12-19)

- A sequential gearbox simulated on top of GTA VI's automatic: Circle up, Square down, a gear panel with a rev bar.
