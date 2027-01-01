-- ViceShift: starting values. The menu (F12, or R1 + D-pad right held) changes most of these too, and what you
-- change there is kept on top of this file ("Reset all settings" in the menu goes back to it). Save this file while
-- the game runs and the mod reloads. Leave a line out to get its default. Speeds are in metres per second (km/h
-- divided by 3.6), lengths in metres, angles in degrees.
return {
  mod_on = true,             -- the whole mod: false is the game as it comes (the menu's top switch)

  -- ==== STARTING THE ENGINE =========================================================================================
  -- Cars only. (ViceWheelie, beside this mod, gives motorbikes a kickstart.)
  ignition = true,           -- the engine really turns off when it stalls, and when you get into a standing car
                             -- (the panel says ENGINE OFF). Turn the left stick half a circle, like a key, to start
                             -- it: it catches in first or second, or with the clutch in. false: as before
  key_ignition = "",         -- keyboard: a key that starts it too, e.g. "I". With no pad and no key set here there
                             -- is no key to turn: the engine stays the game's own
  starter_sound = true,      -- the key's start is the game's own start: the starter turns and is heard, and the
                             -- engine runs when the game has it running (about a second). false: on at once, silent
  ignition_off = true,       -- the left stick turned a full circle switches a running engine off (key_ignition
                             -- too), when the car stands still with both pedals out and the stick was let go
                             -- first. Not in a rally stage. false: never

  -- ==== GEARS (cars, motorbikes and quads) ==========================================================================
  manual_cars = true,        -- cars start in manual
  manual_bikes = true,       -- motorbikes and quads start in manual (bicycles have no gears)
  gears = 6,                 -- cars (2 to 10)
  bike_gears = 5,            -- motorbikes and quads (2 to 10)
  car_gears = false,         -- true: the mod's gears, but as many as each car has of its own in the game (also a
                             -- switch in the menu, on the Cars page). The count is read through ViceShift.asi
                             -- as you sit down (game build 1.0.2.1); a car it can't be read for gets the number
                             -- above. A count set for a model below comes first
  gears_by_model = {         -- per model, by its spawn-list name (ViceHook.log names each car you get in)
    -- banshee = 7,
  },
  spacing = 0.75,            -- gear spread: lower = shorter, punchier low gears (0.4 to 1.2)
  top_speed_scale = 1.0,     -- 0.9 makes every gear a bit shorter, 1.1 a bit longer (0.5 to 1.5); every car gets the
                             -- same gears (6th to 247 km/h at 1.0)
  race = false,              -- race mode, for grip driving: no extra pull below (no drift torque), and wheelspin
                             -- that reaches the limiter gains no more speed. The drift camera stays as it is
                             -- set. Off (drift): in a slide the limiter only comes sooner
  low_gear_torque = 1.4,     -- extra pull of a short gear over the game's automatic, for holding revs in a drift
                             -- (1.0 = none, up to 2.5; drift mode only)
  lug = true,                -- too high a gear for the speed bogs
  stall = true,              -- with lug: far too high a gear stalls the engine (third or higher, almost standing,
                             -- for half a second; the panel says STALLED). It starts again in first or second, or
                             -- with the clutch in, after a moment's cranking
  neutral = false,           -- Neutral under first (also in the menu): with the car stopped in first, a shift down is
                             -- N: the engine revs freely, the car stays. A shift up is first again. Never while
                             -- driving, nor as you brake to a stop. Needs ViceShift.asi
  native_gears = false,      -- the game's own gearbox instead of the mod's gears (only here, not in the menu). Each
                             -- car keeps its own gear count, ratios and shifts; you pick the gear by hand. Reverse
                             -- is from first, as in the game; braking to a stop in a higher gear drops to first.
                             -- Needs ViceShift.asi and game build 1.0.2.1 (anything else: the mod's own gears, and
                             -- ViceHook.log says why)
  protect_downshift = true,  -- refuse a downshift that would over-rev (the gear flashes red)
  rev_match = true,          -- a downshift blips the throttle up to the new gear's revs: no gap in the drive and no
                             -- jolt. Off: the shift has its gap, then a short jolt as the wheels drag the engine up
  downshift_braking = 7.0,   -- with that off: how fast the limit comes down after a downshift past it (m/s per s)
  shift_time = 0.12,         -- seconds without drive on each shift (0 = instant, up to 0.5)
  engine_braking = 1.5,      -- slowing off the throttle, most in a low gear near its top (m/s per s, up to 6);
                             -- 0 = off, and no jolt from an unmatched downshift either. A small push against the
                             -- car each frame; ViceHook.log says what it asked for and what the car did
  launch_control = true,     -- standing in first, hold the brake and full throttle: the revs hold and the panel says
                             -- LAUNCH; let the brake go and the car launches
  launch_boost = 1.6,        -- the launch's power at first, fading out over a second and a half (1 = no more than
                             -- usual, up to 3)
  power = 1.0,               -- engine power on top of that (1.0 = the game's own; only above 1 does anything)

  -- Clutch (also in the menu): held, the engine is out of gear (no drive, the revs follow the throttle, shifts are
  -- instant); let it out with the revs up and it kicks, for starting a drift or a launch
  clutch = false,
  clutch_kick = 1.5,         -- how hard the kick is (0 = none, up to 3)

  -- ==== DRIFTING AND BRAKES (cars only) =============================================================================
  handbrake_assist = true,   -- drift mode: with the steering over, the handbrake turns the car in a little more, and
                             -- letting it go with the throttle in gives a short kick (also in the menu)
  left_foot_brake = 3.5,     -- drift mode, left-foot braking: in a slide with the throttle held, the brake slows the
                             -- car gently (this many m/s per s at the full pedal, up to 8) without ending the
                             -- slide; the panel says LEFT FOOT. Lift the throttle for the full brake. 0 = off
  brake_strength = 1.0,      -- the brakes against the game's own (1.0), 0.5 to 2: above, a push slows the car more;
                             -- below, a push takes some braking away (in the menu too)
  drift_score = true,        -- a drift score and combo counter above the gear panel (drift mode only)
  spawn_point = true,        -- L1 + D-pad down held a second sets a spawn point, L1 + D-pad up held half a second
                             -- puts the car back there (for trying a drift line over and over)
  spawn_fix = true,          -- going back to the spawn point repairs the car (in the menu too)

  -- ==== THE DRIFT CAMERA (cars only; the menu's Camera page) ========================================================
  drift_cam = false,
  cam_swing = 0.9,           -- 0 = always behind the nose, 1 = always behind where the car is going
  cam_lag = 5.0,             -- how quickly it swings round (1 lazy to 12 tight)
  cam_distance = 5.5,        -- metres behind (2.5 to 12)
  cam_follow_road = true,    -- on a hill the camera keeps its height over the road, uphill, downhill and across
                             -- (false: level in the world, so high over the road behind a car that climbs)
  cam_height = 1.6,          -- metres up (0.5 to 4), kept the same above the road on low and high cars
  cam_fit = true,            -- the distance and the height go with the vehicle's size: further back and higher on a
                             -- truck, a little nearer on a tiny car. What is set is for a usual car. ViceDrag's
                             -- wheelie camera too. false: the same metres on everything
  cam_fov = 62.0,            -- field of view (40 to 100)
  cam_reverse = true,        -- backing up from a stop with the brake held, the view swings round to where the car
                             -- goes, and back when it drives off (not after a hit, in a spin or rolling back).
                             -- false: the view stays behind the nose; R3 looks back
  cam_look_speed = 1.0,      -- the right stick turns the drift camera all the way round, up and down, and a moment
                             -- after you let go it comes back behind the car. How fast it turns (0.3 to 2.5)
  cam_aim_speed = 1.0,       -- and how fast with a weapon out (0.3 to 2.5). Then the view is over the roof, and it
                             -- stays where you aim
  cam_look_invert = false,   -- true: the stick up looks down
  cam_orbit_tune = {},       -- numbers for that, for tuning it while the game runs: save this file and they are in.
                             -- What isn't named stays as built in. Degrees, seconds and metres:
                             --   yaw = 170, pitch = 95       the fastest it turns, looking round
                             --   gunyaw = 75, gunpitch = 45  and with a weapon out
                             --   boost = 65, boostin = 0.25  added with the stick held at its end for so long
                             --   curve = 1.8, guncurve = 2.2 how gently the stick begins (1: evenly)
                             --   dead = 0.12                 of the stick's way: nothing
                             --   up = 0.08, down = 0.05      how soon the turning follows the stick, and stops
                             --   wait = 1.2, gunwait = 3     let go for this long with the car moving, it goes back
                             --   back = 0.9                  in this, and as much again from the front
                             --   lift = 0.55, level = -3     a weapon out: metres over the roof, and looking up by
                             --   zoom = 0.9                  and this share of the field of view
                             -- Example: cam_orbit_tune = {gunyaw = 60, lift = 0.8},
  put_gun_away = true,       -- with the drift camera on and L1 the clutch, a weapon left out while driving is put away
                             -- after a second and a half (not while it is aimed or fired). false: left as the game
                             -- has it. With the clutch off L1 is the game's: the weapon stays out until you put it
                             -- away, and you aim with the right stick
  cam_smooth = 0.45,         -- smooth switching, in every vehicle: seconds a change of view takes (0 to 1.5). The views
                             -- glide into each other: drift camera, seat, hood, bumper, bow, and the game's
                             -- own as you get out. Into first person the camera goes to your
                             -- eyes first. 0: a cut, as before. Needs ViceShift.asi and game build 1.0.2.1
  cam_walls = true,          -- avoid walls: the drift camera (the bike's, the boat's and ViceDrag's wheelie's too)
                             -- keeps out of walls, the ground, roofs and big things. A wall behind you
                             -- slides the camera forward at its own height, a low ceiling brings it down, a wall
                             -- beside it nudges it away. Lamp posts and people don't move it. false: wherever its
                             -- place is, as before. Needs ViceShift.asi and ViceHook 0.32 or newer
  cam_walls_tune = {},       -- numbers for Avoid walls, for tuning it while the game runs: save this file and they
                             -- are in. What isn't named stays as built in. Metres and seconds:
                             --   skin = 0.35    the drift camera stays this far off what is in its way
                             --   clear = 0.45   and off what is beside it, over it and under it (0: not looked for)
                             --   thin = 0.6     what ends within this to both sides is a post, and is looked
                             --                  past (0: nothing is)
                             --   lead = 0.12    seconds it looks ahead: it comes in for what its place will be in
                             --                  by then, backing up or swinging at a wall (0 to 0.4; 0: only for
                             --                  what is in the way now)
                             --   tin = 0.06     seconds the camera takes to come in for a wall
                             --   thold = 0.25, tout = 0.9   it waits this long once the wall is gone, then takes this
                             --                  long to go out again
                             --   kinds = 0      which kinds of thing count, as the game's own number for its rays
                             --                  (0: all). 4294967039 leaves out bit 256: the plants, in the games
                             --                  before this one. ViceHook.log says whether that holds here
                             -- Example: cam_walls_tune = {skin = 0.5, tout = 0.6},
  cam_arrive_tune = {},      -- numbers for the drift camera as it comes in (as you get into a car, or come back to
                             -- it from the game's own camera), for tuning it while the game runs: save this file
                             -- and they are in. The drift camera begins looking the way the picture already looks
                             -- and swings round the car to its own place from there, and the picture glides
                             -- over to it in one move, as it does when you get out. Seconds, at the 0.45 s
                             -- Smooth switching comes with (a longer Smooth switching makes all of it longer):
                             --   base = 0.7     how long that swing takes at the least
                             --   turn = 1       and how much longer for half a turn round the car (a quarter
                             --                  turn takes base and half of this)
                             --   times = 2      as you get in, the picture's glide over to the drift camera
                             --                  takes this many of Smooth switching's lengths (0.5 to 4)
                             --   show = 1       0: while it comes in, the game's own picture is left as the
                             --                  game makes it (it may blend its own cameras under the drift
                             --                  camera, and that shows as a jump). 1: the drift camera's is put
                             --                  in on those frames
                             -- Example: cam_arrive_tune = {base = 0.5, turn = 0.6, times = 1.5},

  -- ==== THE IN-CAR VIEW (cars only) =================================================================================
  -- In-car view (also in the menu, on its own page): the game's own first person while you drive a car, with your
  -- head moved by the car. As set here it is the preset "Inertia": the head is a weight on your neck. It comes round
  -- after the car, further behind the harder the car is swung, leans out of a corner, goes forward under braking and
  -- dips over bumps, and in a slide the view swings to where the car goes, as the drift camera does. It never turns
  -- into a bend because the road bends. The menu's other presets are Assetto Corsa's NeckFX, whose options the rest
  -- of these are. The drift camera waits meanwhile. Needs ViceShift.asi and game build 1.0.2.1
  cam_inside = false,
  neck_inertia = 1,          -- the head by inertia: how far it is thrown (0 to 2). 0: none, NeckFX's own movement
  neck_smooth = 1,           -- how softly the head goes about it all (0 to 2). 0: as it was before 1.9.0
  neck_slide = true,         -- slide following: the view swings to where the car slides
  neck_slide_amount = 0.6,   -- how far (0.1 to 1)
  neck_track = false,        -- track following (NeckFX): the head turns into the bend you are on
  neck_track_amount = 0.7,   -- how far (0.3 to 1)
  neck_track_distance = 20,  -- how many metres ahead it looks (10 to 40)
  neck_steering = 0,         -- steering following (NeckFX): with the front wheels (0 to 2), when track following is
                             -- off
  neck_lean = 1,             -- how far the head is pushed sideways in a corner (0 to 2)
  neck_tilt = 1,             -- how much the view tilts with that lean (0 to 2)
  neck_push = 1,             -- how far the head goes forward and back under braking and power (0 to 2)
  neck_bumps = 1,            -- how much the head dips over bumps (0 to 2)
  neck_seat_height = 0,      -- the head higher (+) or lower (-) than the game's seat view, metres (-0.15 to 0.15)
  neck_seat_forward = 0,     -- the head forward (+) or back (-), metres (-0.2 to 0.3)
  neck_slide_speed = 1.5,    -- how fast the view follows a slide (0.25 to 4; 1 is NeckFX's own pace)
  neck_slide_from = 0.75,    -- how much slide before the view turns (0 to 2; 1 is NeckFX's own, 0 is at once)
  neck_track_speed = 1,      -- how fast it turns into a bend (0.25 to 4)
  neck_steer_speed = 1,      -- how fast it follows the front wheels (0.25 to 4)
  neck_view = 1,             -- where the camera sits: 1 the driver's seat, 2 over the hood, 3 ahead of the bumper.
                             -- The hood and bumper cameras are fixed to the car: nothing of the above moves them
  neck_hood_height = 0,      -- the hood camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_hood_forward = 0,     -- and forward (+) or back (-), metres (-1 to 1)
  neck_bumper_height = 0,    -- the bumper camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_bumper_forward = 0,   -- and forward (+) or back (-), metres (-1 to 1)
  neck_tune = {},            -- numbers for the head by inertia, for dialling it in while the game runs: save this
                             -- file and they are in. What isn't named stays as built in:
                             --   swing = 0.07   seconds the head is behind the car's turning (0 to 0.4): more is a
                             --                  heavier head and a bigger swing. 0: it turns with the car
                             --   hold = 0.3     the share of that kept while the car goes on turning (0 to 1)
                             --   rest = 0.8     seconds the rest takes to come back
                             --   lean = 0.015   metres the head leans out for one G in a corner
                             --   tilt = 0.017   and how far the view tilts with it (0.017 is 1 degree)
                             --   brake = 0.025  metres forward for one G of braking
                             --   power = 0.012  metres back for one G of pulling away
                             --   nod = 0.017    how far the view goes down for one G of braking
                             --   bob = 0.015    metres down for a knock of one G from below
                             --   neck = 0.07    seconds the neck takes to give: more is softer and later
                             --   spring = 0.09  the same for the dip over a bump
                             -- Example: neck_tune = {swing = 0.1, lean = 0.02},

  -- ==== THE CAMERAS ON BIKES AND IN BOATS (the menu's Camera page; R1 + R3 goes through them) =======================
  -- The swing, its speed, the field of view and the reverse view are the drift camera's, above
  bike_view = 1,             -- 1 the game's own, 2 the drift camera, 3 first person
  bike_cam_distance = 4.2,   -- metres behind the bike's middle (2 to 10)
  bike_cam_height = 1.3,     -- metres up (0.3 to 3)
  bike_neck_tune = {},       -- first person on a bike is the rider's view, built from the bike the way the racing
                             -- games do it: a horizon that takes a share of the lean, the view held on the nose,
                             -- little head movement. Its numbers, for dialling it in while the game runs: save
                             -- this file and they are in. What isn't named stays as built in:
                             --   rider = 1     how much of all that it is (0: the game's own first person)
                             --   level = 0.3   the share of the bike's lean the horizon takes (0: always level,
                             --                 1: it leans with the bike)
                             --   pitch = 0.3   the share of a wheelie, or a dive under braking, the view takes
                             --                 (a hill is followed in full)
                             --   calm = 0.2    seconds the horizon and the view's height are smoothed over
                             --   soft = 0.16   seconds the heading is smoothed over while the nose only wiggles
                             --                 (0: always on the nose)
                             --   firm = 0.035  radians off the nose from which the view follows faster (2 degrees)
                             --   drift = 0.5   when the tail steps out: the share of the way from where the nose
                             --                 points to where the bike is going that the view takes (0: the nose)
                             --   still = 0.25  seconds the place of the rider's head on the bike is smoothed over
                             --   hang = 0.3    the share of his head's sideways swing with the steering kept
                             --   reach = 0.3   metres the camera may be from where the game has his head
                             --   slide = 0     the share of the car's slide following kept on a bike (0 to 1)
                             --   body = 0.5    the share of the car's head movement (lean, tilt, braking, bumps)
                             --   swing = 0     seconds the head is behind the bike's turning, on top of the above
                             --   hold = 0      the share of that kept while the bike goes on turning (0 to 1)
                             --   rest = 0.6    seconds the rest takes to come back
                             --   neck = 0.12   seconds the neck takes to give: more is softer and later
                             --   spring = 0.14 the same for the dip over a bump
                             -- (lean, tilt, brake, power, nod and bob of neck_tune above can be named here too)
                             -- Example: bike_neck_tune = {level = 0.5, calm = 0.3},
  boat_view = 1,             -- 1 the game's own, 2 the boat camera, 3 first person, 4 the bow
  boat_cam_distance = 5.0,   -- metres behind the stern, so the same view of a dinghy and a yacht (2 to 15)
  boat_cam_height = 1.2,     -- metres over the boat's highest point (0 to 5)
  boat_cam_steady = 70,      -- how much of the waves' up and down the camera leaves out (0 to 100)
  boat_bow_height = 0,       -- the bow camera higher (+) or lower (-), metres (-1.5 to 1.5)
  boat_bow_forward = 0,      -- and forward (+) or back (-), metres (-5 to 2)

  -- ==== WHAT IS SHOWN ===============================================================================================
  units = "kmh",             -- or "mph"
  gear_panel = true,
  panel_style = 1,           -- the gear indicator (in the menu too): 1 Sunset, 2 Analog, 3 Rev arc, 4 Minimal,
                             -- 5 Retro LCD, 6 Rally bar
  panel_x = 0.80,            -- where the panel's top left corner sits, 0 to 0.95 of the screen
  panel_y = 0.80,
  panel_scale = 1.0,         -- the panel's size (0.5 to 2)

  -- ==== KEYS AND BUTTONS ============================================================================================
  -- Keys and buttons. The menu's Buttons page changes them too: press a row there, then the new button or key.
  -- (pad: b = Circle, x = Square, y = Triangle, a = Cross, lb = L1, rb = R1, ls = L3, rs = R3,
  -- up / down / left / right = the d-pad; "" for none)
  pad_up = "b",
  pad_down = "x",
  key_up = "PAGEUP",         -- keyboard shifting, "" for none
  key_down = "PAGEDOWN",
  pad_clutch = "lb",         -- L1, as in Forza; kept from the game while the clutch is on
  key_clutch = "",           -- a keyboard key too, e.g. "C" or "0x10" (Shift); "" for none
  key_menu = "F12",          -- opens the menu
  pad_menu = "rb+right",     -- on the pad: R1 and D-pad right held together for half a second open and close the menu.
                             -- R1 first: D-pad right alone is the game's. Other buttons
                             -- with + between them (ls+rs: both sticks clicked in), or "" for none
  pad_view = "rb+rs",        -- the next camera: hold R1, then click the right stick (R3). It goes through the
                             -- game's own, the drift camera, the driver's seat, the hood and the bumper, and round
                             -- again, while you drive. R1 first: R3 alone looks behind.
                             -- Other buttons with + between them (the last one is the one to press), or "" for none.
                             -- (In a rally stage this one works, the next one doesn't)
  key_view = "",             -- a key for the same, if you want one (HOME, ...)
  pad_toggle = "rb+lb",      -- between your own gears and the automatic: hold R1, then press L1. R1 first: L1 alone is
                             -- the game's (or the clutch's). Other buttons the same way, or "" for none
  key_toggle = "",           -- a key for the same, if you want one
  block_buttons = true,      -- keep the shift buttons (and the clutch's) from the game while in manual (needs
                             -- ViceShift.asi, and SDL3 for a PlayStation controller under VODKA: see the README)
  limiter_buzz = true,       -- the pad rumbles, held, from the shift point until you shift up
  buzz_strength = 3.0,       -- how strong ("Rumble" in the menu, for every rumble): 0.25 to 3, and 3 is the
                             -- whole of buzz_peak
  buzz_peak = 180,           -- the game's rumble number at full strength, 1 to 255: 180 is the heavy motor in the
                             -- pad's left grip (255 lands on the light one)

  -- ==== VEHICLES ====================================================================================================
  -- By their spawn-list names (ViceHook.log names each one you get in)
  skip_models = {            -- these the whole mod leaves alone
    -- "bus", "faggio",
  },
  car_models = {             -- a car the mod isn't sure of, or took for a bike: with the key
    -- "newbuggy",
  },
  bike_models = {            -- a motorbike it doesn't know: no key, its engine starts by itself
    -- "newbike",
  },
  quad_models = {            -- quads it doesn't know
    -- "newquad",
  },
  unknown_models = true,     -- false: vehicles ViceHook's lists don't name are left alone

  -- ==== FOR REPORTS =================================================================================================
  perf_log = false,          -- the mod's time per frame in ViceHook.log, every 30 s of driving
  hard_limiter = false,      -- only if ViceShift.asi is missing: holds the car's speed at the limit by setting
                             -- it, which fights the physics (kills slides)
}
