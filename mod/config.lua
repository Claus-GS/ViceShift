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
  cam_fov = 62.0,            -- field of view (40 to 100)
  cam_reverse = true,        -- backing up from a stop with the brake held, the view swings round to where the car
                             -- goes, and back when it drives off (not after a hit, in a spin or rolling back).
                             -- false: the view stays behind the nose; R3 looks back
  put_gun_away = true,       -- with the drift camera on, a weapon left out while driving is put away after a
                             -- second and a half (not while it is aimed or fired). false: left as the game has it
  drift_cam_bikes = false,   -- true: the drift camera on motorbikes and quads too

  -- ==== THE IN-CAR VIEW (cars only) =================================================================================
  -- In-car view (also in the menu, on its own page): the game's own first person while you drive a car, with your
  -- head leaning and looking into the slide as Assetto Corsa's NeckFX does. The drift camera waits meanwhile. The
  -- options are NeckFX's, and so are their values here. Needs ViceShift.asi and game build 1.0.2.1
  cam_inside = false,
  neck_slide = true,         -- slide following: the head turns to where the car slides
  neck_slide_amount = 0.5,   -- how far (0.1 to 1)
  neck_track = true,         -- track following: it turns into the bend you are on
  neck_track_amount = 0.7,   -- how far (0.3 to 1)
  neck_track_distance = 20,  -- how many metres ahead it looks (10 to 40)
  neck_steering = 0.7,       -- steering following: with the front wheels (0 to 2), when track following is off
  neck_lean = 1,             -- how far the head is pushed sideways in a corner (0 to 2; 1 is NeckFX's own)
  neck_tilt = 1,             -- how much the view tilts with that lean (0 to 2)
  neck_push = 1,             -- how far the head goes forward and back under braking and power (0 to 2)
  neck_bumps = 1,            -- how much the head bobs over bumps (0 to 2)
  neck_seat_height = 0,      -- the head higher (+) or lower (-) than the game's seat view, metres (-0.15 to 0.15)
  neck_seat_forward = 0,     -- the head forward (+) or back (-), metres (-0.2 to 0.3)
  neck_slide_speed = 1,      -- how fast the view follows a slide (0.25 to 4; 1 is NeckFX's own pace)
  neck_slide_from = 1,       -- how much slide before the view turns (0 to 2; 1 is NeckFX's own, 0 is at once)
  neck_track_speed = 1,      -- how fast it turns into a bend (0.25 to 4)
  neck_steer_speed = 1,      -- how fast it follows the front wheels (0.25 to 4)
  neck_view = 1,             -- where the camera sits: 1 the driver's seat, 2 over the hood, 3 ahead of the bumper
  neck_hood_height = 0,      -- the hood camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_hood_forward = 0,     -- and forward (+) or back (-), metres (-1 to 1)
  neck_bumper_height = 0,    -- the bumper camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_bumper_forward = 0,   -- and forward (+) or back (-), metres (-1 to 1)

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
  buzz_strength = 3.0,       -- how strong ("Shift rumble" in the menu, where 0 is off): 0.25 to 3, and 3 is the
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
