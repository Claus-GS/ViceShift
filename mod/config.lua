-- Vice Shift: starting values. The in-game menu (F12) changes most of these too, and what you change there is kept
-- on top of this file ("Reset to config.lua" in the menu goes back to it). Save this file while the game runs and the
-- mod reloads. Leave a line out to get its default. Speeds are in metres per second (km/h divided by 3.6).
return {
  enabled = true,            -- start in manual

  -- Gears
  gears = 6,                 -- cars (2 to 10)
  bike_gears = 5,            -- motorbikes and quads (2 to 10)
  gears_by_model = {         -- per model, by its spawn-list name (ViceHook.log names each car you get in)
    -- banshee = 7,
  },
  skip_models = {            -- these stay automatic
    -- "bus", "mule",
  },
  unknown_models = true,     -- vehicles ViceHook's lists don't name get gears too
  spacing = 0.75,            -- gear spread: lower = shorter, punchier low gears (0.4 to 1.2)
  top_speed_scale = 1.0,     -- 0.9 makes every gear a bit shorter, 1.1 a bit longer (0.5 to 1.5); every car gets the
                             -- same gears (6th to 247 km/h at 1.0)

  -- Feel
  race = false,              -- race mode, for grip driving: no extra pull below, wheelspin that reaches the
                             -- limiter gains no more speed, and the game's own camera (the drift camera is for
                             -- drift mode). Off (drift): in a slide the limiter only comes sooner
  low_gear_torque = 1.4,     -- extra pull of a short gear over the game's automatic, for holding revs in a drift
                             -- (1.0 = none, up to 2.5; drift mode only)
  lug = true,                -- too high a gear for the speed bogs
  protect_downshift = true,  -- refuse a downshift that would over-rev (the gear flashes red)
  downshift_braking = 7.0,   -- with that off: how fast the limit comes down after a downshift past it (m/s per s)
  shift_time = 0.12,         -- seconds without drive on each shift (0 = instant, up to 0.5)
  engine_braking = 0.0,      -- slowing off the throttle, most in first (m/s per s, e.g. 1.5; up to 6); 0 = off.
                             -- Experimental: it works through the speed cap, which in GTA VI seems only to stop a car
                             -- speeding up, not slow it, so it may do little
  power = 1.0,               -- engine power on top of that (1.0 = the game's own; only above 1 does anything)

  -- Clutch (also in the menu): held, the engine is out of gear (no drive, the revs follow the throttle, shifts are
  -- instant); let it out with the revs up and it kicks, for starting a drift or a launch
  clutch = false,
  clutch_kick = 1.5,         -- how hard the kick is (0 = none, up to 3)
  pad_clutch = "lb",         -- L1, as in Forza; kept from the game while the clutch is on
  key_clutch = "",           -- a keyboard key too, e.g. "C" or "0x10" (Shift); "" for none

  limiter_buzz = true,       -- the pad taps at the shift point and throbs on the limiter (also in the menu)
  hard_limiter = false,      -- only if ViceShift.asi is missing: holds the car's speed at the limit by setting
                             -- it, which fights the physics (kills slides)

  -- Drift camera (also in the menu)
  drift_cam = false,
  cam_swing = 0.9,           -- 0 = always behind the nose, 1 = always behind where the car is going
  cam_lag = 5.0,             -- how quickly it swings round (1 lazy to 12 tight)
  cam_distance = 5.5,        -- metres behind (2.5 to 12)
  cam_height = 1.6,          -- metres up (0.5 to 4), kept the same above the road on low and high cars
  cam_fov = 62.0,            -- field of view (40 to 100)
  cam_method = "blend",      -- "blend" (swings with the slide; the smoothest), "prop" (swings, on a hidden prop)
                             -- or "fixed" (always straight behind)
  cam_ride_with_car = false, -- true: in slow turns and donuts the camera is carried turning with the car, as it
                             -- was at first. It then takes the body's pitch and roll, which differ from car to car
  cam_third = false,         -- an experiment: true adds a third camera so one swing can hand over to the next at
                             -- any moment without a jump. Untried in the game: leave it off unless asked

  -- Keys and buttons (pad: b = Circle, x = Square, y = Triangle, a = Cross, lb = L1, rb = R1, ls = L3, rs = R3,
  -- up / down / left / right = the d-pad; "" for none)
  pad_up = "b",
  pad_down = "x",
  key_menu = "F12",          -- opens the menu
  key_toggle = "",           -- a straight on/off key too, if you want one
  key_up = "PAGEUP",         -- keyboard shifting, "" for none
  key_down = "PAGEDOWN",
  block_buttons = true,      -- keep the shift buttons (and the clutch's) from the game while in manual (needs
                             -- ViceShift.asi)

  -- Display
  hud = true,
  drift_score = true,        -- a drift score and combo counter above the gear panel (drift mode only)
  units = "kmh",             -- or "mph"
  hud_x = 0.80,              -- where the panel's top left corner sits, 0 to 0.95 of the screen
  hud_y = 0.80,
  hud_scale = 1.0,           -- the panel's size (0.5 to 2)
  perf_log = false,          -- the mod's time per frame in ViceHook.log, every 30 s of driving
  cam_debug = false,         -- true: thirty seconds of the drift camera and the car each tick go to
                             -- camdebug-<car>.csv here, once for each car
}
