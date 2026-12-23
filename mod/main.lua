-- Vice Shift: a sequential manual gearbox and a drift camera for GTA VI story mode.
-- https://github.com/Claus-GS/ViceShift (MIT licence)
--
-- A ViceHook Lua mod (it runs under ViceLua or ViceMenu), with a small native plugin beside it, ViceShift.asi.
-- Circle shifts up and Square shifts down (Xbox: B and X), like Forza's manual. F12 opens the in-game menu.
--
-- How it drives. GTA VI has no known native for its gearbox, so this gearbox is simulated on top of the game's own
-- automatic one. GTA VI's driving ignores a script's control blocks and any engine power below normal, so the limits
-- go through the car's own physics speed cap instead, which the plugin sets (ViceHook's VH_HANDLING_SPEED_CAP):
--   * each gear has a top speed, its rev limiter: there the car gains no more speed, its physics otherwise untouched.
--   * a downshift that would over-rev is refused; with that off the cap comes down gently, like engine braking.
--   * a gear too high for the speed bogs: the cap only lets the car speed up slowly.
--   * each shift holds the speed for shift_time, the gap in drive of a real shift.
--   * a short gear pulls harder than the game's automatic would (low_gear_torque, through the game's power multiplier,
--     which does work above 1), so you can hold 2nd or 3rd and keep the rear wheels spinning through a drift. In a
--     slide the revs run ahead of the road speed: the limiter sounds sooner, but its cap stays at the gear's top
--     speed, so the wheels keep spinning.
--   * race mode is for grip driving: no extra pull, wheelspin that reaches the limiter gains no more speed, and the
--     game's own camera (no drift camera).
--   * the clutch, when turned on, is on L1 like Forza's. Held, the engine is out of gear: no drive, the revs follow
--     the throttle, and a shift is instant. Let out with the revs up, it kicks: a moment of extra power.
--   * on the limiter the pad buzzes, so you feel when to shift.
--   * the plugin also keeps Circle and Square (and L1, with the clutch on) from the game while manual is on, so they
--     don't work the headlights or the door. They come back when manual is off, you get out, a menu or the phone is
--     open, or the game pauses.
--   * the engine sound still follows the game's own automatic gearbox.
-- The drift camera is a scripted chase camera that swings with the slide: it looks along where the car is going more
-- than where it points, like the chase cams of Assetto Corsa or Forza. It stands aside while the phone is open.

local VERSION = "1.5.0"
local TAG = "Vice Shift"
local MENU = "Vice Shift " .. VERSION     -- the in-game window's title
local OWNER = "vice-shift drift camera"  -- the tag on the camera's hidden prop (vh.entity_owner)
local PLUGIN_PROTOCOL = 2                  -- what ViceShift.asi should say in "viceshift:plugin"

-- ---- settings ------------------------------------------------------------------------------------------------------

local DEFAULTS = {
  mod_on = true,             -- the whole mod (the menu's top switch): false is the game as it comes
  enabled = true,            -- start in manual
  gears = 6,                 -- gears for cars
  bike_gears = 5,            -- gears for motorbikes and quads
  gears_by_model = {},       -- { banshee = 7, sanchez = 6 }: by spawn-list name
  skip_models = {},          -- { "mule", "bus" }: these stay automatic
  unknown_models = true,     -- vehicles ViceHook's spawn lists don't name get gears too
  spacing = 0.75,            -- gear spread: lower = shorter, punchier low gears
  top_speed_scale = 1.0,     -- scales the top speed the gears are spread over
  lug = true,                -- a gear too high for the speed bogs
  stall = true,              -- with lug: a gear far too high (3rd up, almost standing, the clutch out) stalls it
  ignition = true,           -- a stall turns the engine off, and so does getting into a standing car: a half turn of
                             -- the left stick (like a key) starts it
  key_ignition = "",         -- keyboard: this key starts it too; "" for none
  native_gears = false,      -- the game's own gearbox, each car's own gears, shifted by hand (through the plugin)
  car_gears = false,         -- the mod's own gears, as many as the car has of its own (read through the plugin)
  protect_downshift = true,  -- refuse a downshift that would pass the rev limiter
  rev_match = true,          -- a downshift blips the throttle up to the new gear's revs: no gap, no jolt
  shift_time = 0.12,         -- seconds without drive on each shift
  downshift_braking = 7.0,   -- m/s per second the cap comes down at after a downshift past it
  engine_braking = 1.5,      -- m/s per second of slowing off the throttle at the top of first, less in higher
                             -- gears and at lower revs; 0 = off (config only: a small push against the car)
  low_gear_torque = 1.4,     -- most extra pull a low gear gives over the game's automatic (1.0 = none)
  race = false,              -- race mode: no extra pull, wheelspin meets the limiter, no drift camera (grip driving)
  power = 1.0,               -- engine power on top (1.0 = the game's own; only above 1 does anything)
  hard_limiter = false,      -- without the plugin only: hold the car's speed at the limit (fights the physics)
  pad_up = "b",              -- vh.pad() button names: b = Circle, x = Square, y = Triangle, a = Cross, lb, rb, ...
  pad_down = "x",            -- "" for none
  drift_score = true,        -- a drift score and combo counter above the gear panel (drift mode only)
  spawn_point = true,        -- config only: L1 + D-pad down held a second sets a spawn point, L1 + D-pad up held
                             -- half a second puts the car back there (for trying a drift line over and over)
  spawn_fix = true,          -- going back to the spawn point repairs the car
  brake_strength = 1.0,      -- the brakes, against the game's own (1.0): above it a push slows the car more, below it
                             -- a push takes some of the braking away (the same on every car)
  clutch = false,            -- a clutch on pad_clutch / key_clutch: hold it for no drive, let it out to kick
  clutch_kick = 1.5,         -- how hard letting the clutch out with the revs up kicks (0 = not at all)
  launch_control = true,     -- config only: standing in 1st with the brake and full throttle held, the revs hold;
                             -- letting the brake go launches the car
  launch_boost = 1.6,        -- the launch's power at first (1.0 = no more than usual), fading over 1.5 s
  handbrake_assist = true,   -- drift mode: the handbrake with steering turns the car in a little more, and letting
                             -- it go with the throttle in gives a short kick
  left_foot_brake = 3.5,     -- config only, drift mode: in a slide with the throttle held, the brake slows the car
                             -- this gently (m/s per second at the full pedal) in place of the game's brake; 0 = off
  pad_clutch = "lb",         -- L1, like Forza's clutch
  key_clutch = "",           -- keyboard; "" for none
  key_up = "PAGEUP",         -- keyboard; "" for none
  key_down = "PAGEDOWN",
  key_menu = "F12",          -- opens and closes the menu
  pad_menu = "rb+right",     -- config only: these pad buttons held together for half a second do too; "" for none
  key_toggle = "",           -- a straight on/off key too, if wanted
  block_buttons = true,      -- keep the shift buttons from the game while in manual (needs the plugin)
  limiter_buzz = true,       -- the pad rumbles, held, from the shift point until you shift up
  buzz_strength = 3.0,       -- how strong ("Shift rumble" in the menu): 3 is the whole of buzz_peak
  buzz_peak = 180,           -- config only: the game's rumble number at full strength (180 is the pad's strong side)
  drift_cam = false,         -- the drift chase camera
  cam_inside = false,        -- the in-car view: the game's own first person while driving, with the driver's head
                             -- leaning and looking into the slide as Assetto Corsa's NeckFX does (the plugin's work).
                             -- The drift camera stands aside for it. NeckFX's options, with its names and defaults:
  neck_slide = true,         -- "Slide following": the head turns to where the car slides
  neck_slide_amount = 0.5,
  neck_track = true,         -- "Track following": it turns into the bend the car is on
  neck_track_amount = 0.7,
  neck_track_distance = 20,  -- metres ahead
  neck_steering = 0.7,       -- "Steering following", with track following off (as in NeckFX)
  -- The body's movement, each as a share of NeckFX's own (1): his word, Dec 23, "a more detailed menu for the
  -- in-car view". And where the head sits, in metres from the game's own seat view.
  neck_lean = 1, neck_tilt = 1, neck_push = 1, neck_bumps = 1,
  neck_seat_height = 0, neck_seat_forward = 0,
  -- How fast each look follows, as a share of NeckFX's own pace, and how much of NeckFX's dead zone at the start of
  -- a slide is kept (0: the head turns from the first of the slide). His word, Dec 23: "the camera is not picking up
  -- as fast as the turns are ... going from left to right on a big drift", "more full in-depth settings".
  neck_slide_speed = 1, neck_slide_from = 1, neck_track_speed = 1, neck_steer_speed = 1,
  -- Where the camera sits: 1 the driver's seat, 2 over the hood, 3 ahead of the bumper ("one front hood mounted,
  -- like Gran Turismo maybe, and then another like in front of the bumper"). Hood and bumper: no head movement,
  -- the looks stay; height and forward move each from where the plugin puts it, in metres.
  neck_view = 1,
  neck_hood_height = 0, neck_hood_forward = 0, neck_bumper_height = 0, neck_bumper_forward = 0,
  put_gun_away = true,       -- config only: with the drift camera on, a weapon left out while driving is put away
  cam_swing = 0.9,           -- how far the camera follows the slide instead of the car's nose (0 to 1)
  cam_lag = 5.0,             -- how quickly it swings round: lower is lazier
  cam_distance = 5.5,        -- metres behind
  cam_follow_road = true,    -- config only: on a hill the camera keeps its height over the road (false: level)
  cam_height = 1.6,          -- metres up, from the middle of a car that sits at the usual height: on a lower or
                             -- higher car the camera keeps the same height above the road
  cam_fov = 62.0,            -- field of view, degrees
  cam_one = true,            -- config only. true: with cam_method "blend" and ViceShift.asi, the drift camera is the
                             -- game's own camera, placed on every frame drawn (no blends, nothing to twitch).
                             -- false: the two blended script cameras, which are also what is used without the plugin
  cam_method = "blend",      -- "blend": two cameras on the car, the game blends between them for the swing;
                             -- "prop": rides on a hidden prop moved round the car; "fixed": no swing
  cam_third = false,         -- config only, an experiment: a third camera, so that one blend can hand over to the
                             -- next at any moment without the view jumping (untried in the game)
  cam_ride_with_car = true,  -- config only. true: in a donut or a spin the camera is carried turning with the car
                             -- (the game carries it every frame, whatever the mod's frames do), with one change
                             -- of kind into the donut and one out of it; everywhere else it is steady in the
                             -- world's axes and never changes its kind (his word, Dec 22, 3:35 AM: "the one that
                             -- would stop the [twitching]. And would make donuts better. The least amount of
                             -- camera switches possible"). false: steady in the world always, donuts too
  hud = true,
  hud_style = 1,             -- the gear indicator: 1 Sunset, 2 Analog, 3 Rev arc, 4 Minimal, 5 Retro LCD, 6 Rally bar
  units = "kmh",             -- "kmh" or "mph"
  hud_x = 0.80,              -- the panel's top left corner, 0 to 1 of the screen
  hud_y = 0.80,
  hud_scale = 1.0,
  perf_log = false,          -- a line in ViceHook.log every 30 s of driving: the mod's time per frame
  cam_debug = false,         -- two minutes of the drift camera and the car each tick, per car (for bug reports)
}

-- Allowed ranges. The menu's sliders use the same, so opening the menu never changes a value by itself.
local RANGES = {
  gears = {2, 10}, bike_gears = {2, 10}, spacing = {0.4, 1.2}, top_speed_scale = {0.5, 1.5},
  shift_time = {0, 0.5}, power = {1, 5}, engine_braking = {0, 6}, downshift_braking = {1, 30},
  low_gear_torque = {1, 2.5}, cam_swing = {0, 1}, cam_lag = {1, 12}, cam_distance = {2.5, 12},
  cam_height = {0.5, 4}, cam_fov = {40, 100}, clutch_kick = {0, 3}, launch_boost = {1, 3},
  left_foot_brake = {0, 8}, brake_strength = {0.5, 2},
  neck_slide_amount = {0.1, 1}, neck_track_amount = {0.3, 1}, neck_track_distance = {10, 40}, neck_steering = {0, 2},
  neck_lean = {0, 2}, neck_tilt = {0, 2}, neck_push = {0, 2}, neck_bumps = {0, 2},
  neck_seat_height = {-0.15, 0.15}, neck_seat_forward = {-0.2, 0.3},
  neck_slide_speed = {0.25, 4}, neck_slide_from = {0, 2}, neck_track_speed = {0.25, 4}, neck_steer_speed = {0.25, 4},
  neck_view = {1, 3}, neck_hood_height = {-0.5, 0.5}, neck_hood_forward = {-1, 1},
  neck_bumper_height = {-0.5, 0.5}, neck_bumper_forward = {-1, 1},
  buzz_strength = {0.25, 3}, buzz_peak = {1, 255},
  hud_x = {0, 0.95}, hud_y = {0, 0.95}, hud_scale = {0.5, 2}, hud_style = {1, 6},
}
local CHOICES = {units = {kmh = true, mph = true}, cam_method = {blend = true, prop = true, fixed = true}}

-- What the menu changes, kept with vh.store on top of config.lua's values
local MENU_KEYS = {
  mod_on = true,
  enabled = true, gears = true, bike_gears = true, spacing = true, top_speed_scale = true, shift_time = true,
  lug = true, stall = true, ignition = true, protect_downshift = true, rev_match = true, handbrake_assist = true,
  block_buttons = true, hud = true, units = true,
  hud_scale = true, hud_x = true, hud_y = true, low_gear_torque = true, engine_braking = true, drift_cam = true,
  cam_swing = true, cam_lag = true, cam_distance = true, cam_height = true, cam_fov = true,
  race = true, clutch = true, clutch_kick = true, limiter_buzz = true, drift_score = true, buzz_strength = true,
  spawn_fix = true, brake_strength = true, hud_style = true, native_gears = true, car_gears = true,
  cam_inside = true, neck_slide = true, neck_slide_amount = true, neck_track = true, neck_track_amount = true,
  neck_track_distance = true, neck_steering = true,
  neck_lean = true, neck_tilt = true, neck_push = true, neck_bumps = true, neck_seat_height = true,
  neck_seat_forward = true, neck_slide_speed = true, neck_slide_from = true, neck_track_speed = true,
  neck_steer_speed = true, neck_view = true, neck_hood_height = true, neck_hood_forward = true,
  neck_bumper_height = true, neck_bumper_forward = true,
}

-- SDL_GamepadButton numbers, for the plugin (which buttons to keep from the game), and winuser.h's VK_GAMEPAD_*
-- codes, for vh.input_claim.
local SDL_BUTTON = {a = 0, b = 1, x = 2, y = 3, back = 4, start = 6, ls = 7, rs = 8, lb = 9, rb = 10, up = 11,
  down = 12, left = 13, right = 14}
local PAD_VK = {a = 0xC3, b = 0xC4, x = 0xC5, y = 0xC6, rb = 0xC7, lb = 0xC8, up = 0xCB, down = 0xCC, left = 0xCD,
  right = 0xCE, start = 0xCF, back = 0xD0, ls = 0xD1, rs = 0xD2}
local PAD_NAME = {a = "Cross", b = "Circle", x = "Square", y = "Triangle", lb = "L1", rb = "R1", up = "D-pad up",
  down = "D-pad down", left = "D-pad left", right = "D-pad right", start = "Options", back = "Share", ls = "L3",
  rs = "R3"}

-- the buttons vh.pad() reads (Options and Share aren't among them)
local PAD_READ = {a = true, b = true, x = true, y = true, lb = true, rb = true, ls = true, rs = true, up = true,
  down = true, left = true, right = true}

local function accept(cfg, k, v, from)
  local d = DEFAULTS[k]
  if d == nil then
    vh.log(TAG .. ": " .. from .. ": unknown setting " .. tostring(k) .. " (ignored)")
  elseif type(v) ~= type(d) then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " should be a " .. type(d) .. " (ignored)")
  elseif v ~= v then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " is not a number (ignored)")
  elseif CHOICES[k] and not CHOICES[k][v] then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " can't be \"" .. v .. "\" (ignored)")
  else
    local r = RANGES[k]
    if r then v = math.max(r[1], math.min(r[2], v)) end
    cfg[k] = v
  end
end

local function loadConfig()
  local cfg = {}
  for k, v in pairs(DEFAULTS) do cfg[k] = v end
  local text = vh.read_file("config.lua")
  if text then
    local chunk, err = load(text, "=config.lua", "t", {math = math})
    local ok, t = false, err
    if chunk then ok, t = pcall(chunk) end
    if ok and type(t) == "table" then
      for k, v in pairs(t) do accept(cfg, k, v, "config.lua") end
    else
      vh.notify(TAG .. ": config.lua has a mistake, using the defaults")
      vh.log(TAG .. ": config.lua: " .. tostring(t))
    end
  end
  local menu = vh.store.get("menu", {})
  if type(menu) == "table" then
    for k, v in pairs(menu) do if MENU_KEYS[k] then accept(cfg, k, v, "menu") end end
  end
  cfg.gears, cfg.bike_gears = math.floor(cfg.gears), math.floor(cfg.bike_gears)
  for _, k in ipairs({"pad_up", "pad_down", "pad_clutch"}) do
    if cfg[k] ~= "" and not SDL_BUTTON[cfg[k]] then
      vh.log(TAG .. ": " .. k .. " \"" .. cfg[k] .. "\" isn't a pad button name (b, x, y, a, lb, rb, up, ...)")
      cfg[k] = DEFAULTS[k]
    end
  end
  -- the menu's buttons on the pad: two or more that vh.pad() reads, held together
  local combo = {}
  for b in cfg.pad_menu:gmatch("[^+%s]+") do
    combo[#combo + 1] = PAD_READ[b] and b or false
  end
  local good = #combo >= 2
  for _, b in ipairs(combo) do good = good and b ~= false end
  if cfg.pad_menu ~= "" and not good then
    vh.log(TAG .. ": pad_menu \"" .. cfg.pad_menu .. "\" isn't two or more pad buttons with + between them " ..
      "(rb+right, ls+rs, ...): back to R1 + D-pad right")
    cfg.pad_menu = DEFAULTS.pad_menu
    combo = {"rb", "right"}
  end
  cfg.menu_combo = cfg.pad_menu ~= "" and combo or nil
  if cfg.pad_up ~= "" and cfg.pad_up == cfg.pad_down then
    vh.log(TAG .. ": pad_up and pad_down are the same button: back to Circle and Square")
    cfg.pad_up, cfg.pad_down = DEFAULTS.pad_up, DEFAULTS.pad_down
  end
  if cfg.pad_clutch ~= "" and (cfg.pad_clutch == cfg.pad_up or cfg.pad_clutch == cfg.pad_down) then
    vh.log(TAG .. ": pad_clutch is a shift button too: no clutch button")
    cfg.pad_clutch = ""
  end
  return cfg
end

local cfg = loadConfig()

-- ---- vehicles that keep the automatic ----------------------------------------------------------------------------

local function set(list)
  local s = {}
  for _, n in ipairs(list) do if type(n) == "string" then s[n] = true end end
  return s
end
local BICYCLES = set({"aphid", "bmx", "cruiser", "crusher", "eboost", "erode", "lombike", "mobilityscooter", "nimbe",
  "scorcher", "tribike", "wheelchair"})
-- From ViceHook's spawn lists (GTA VI 1.0.2.1): boats, aircraft, trains. No gears and no drift camera.
local NOT_DRIVEN = set({
  "cretacean", "fortune", "hemming", "inflatableflamingo", "inflatabletowring", "kayak", "marquis", "bombora",
  "dinghy", "lurepredator", "skivvy", "tao", "blade500", "clarion", "nepa", "rhode", "speeder700gt", "squalo", "azure",
  "seashark", "sedna", "airgator", "seacab", "flatdeck", "pontoon", "calder", "dibnah", "seaenchantress", "shasa",
  "torlan", "yakuruna",
  "216cstreamer", "buzzard", "dodo", "duster", "duster2", "dzy", "dzy200", "dzy80", "jet", "jet2", "mallard",
  "mammatus", "maverick", "nimbus", "seasparrow", "shamal", "supervolito", "swift", "volatus",
  "airmule", "freight", "freightcar", "freightgrain", "metromule", "metrotrain2", "tankercar", "train", "traincar2",
})
local ELECTRIC = set({"raiden", "schutzen"})      -- one gear, like Forza's EVs: left automatic
local QUADS = set({"blast", "blazer4", "verus"})  -- bike gears
local SKIP = set(type(cfg.skip_models) == "table" and cfg.skip_models or {})

-- ---- natives -------------------------------------------------------------------------------------------------------

-- A native that may be missing on this game build or runner: three failures in a row stop it for this run (logged
-- once), never the mod.
local failures, broken = {}, {}
local function try(name, ...)
  if broken[name] then return nil end
  local ok, r = pcall(vh.native, name, ...)
  if ok then failures[name] = nil return r end
  local n = (failures[name] or 0) + 1
  failures[name] = n
  if n == 1 then vh.log(TAG .. ": " .. name .. " failed: " .. tostring(r)) end
  if n >= 3 then
    broken[name] = true
    vh.log(TAG .. ": " .. name .. " is not used again this run")
  end
  return nil
end

-- A native whose failure only matters to the caller (clean-up, where it may be refused during a reload).
local function call(name, ...)
  local ok, r = pcall(vh.native, name, ...)
  return ok, r
end

local INPUT_ACCELERATE = vh.joaat("INPUT_VEH_ACCELERATE")
local INPUT_BRAKE = vh.joaat("INPUT_VEH_BRAKE")
local INPUT_HANDBRAKE = vh.joaat("INPUT_VEH_HANDBRAKE")

-- ---- state ---------------------------------------------------------------------------------------------------------

local S = {
  on = cfg.enabled,
  car = nil, ready = false, skip = false, camOk = false, name = nil, bike = false,
  gear = 1, n = 6, tops = {}, vmax = 0,
  powered = false,                 -- this mod set the car's power above 1
  cutUntil = 0, shiftSpeed = 0, limiting = false, limCap = nil, accRef = 4.0, accS = 0, prevSpeed = nil,
  speed = 0, rpm = 0.13, reversing = false, slipCos = 1, onWheels = true, vx = 0, vy = 0, tvx = 0, tvy = 0,
  -- the stall, launch control, a downshift's blip or jolt, the handbrake, and the pushes (engine braking)
  stalled = false, stallSince = nil, crankUntil = nil, launchSince = nil, launchArmed = false, blipUntil = 0,
  launching = false, shock = nil, hbSince = nil, hbHeld = false, kickMs = 400,
  noPush = false, noTwist = false, pushed = nil, twisted = false, heading = nil, turnAvg = 0, turnJump = 0,
  ebAsked = 0, ebGot = 0, ebMs = 0, ebSaid = 0, ebFrom = nil, ebDv = 0, ebDt = 0,
  lfb = false, lfAsked = 0, lfGot = 0, lfMs = 0, lfSaid = 0, lfFrom = nil, lfDv = 0, lfDt = 0,  -- left-foot braking
  flungAt = nil, spunAt = nil,
  prevPos = nil, lastNow = nil, frames = 0, faded = false,
  clock = nil, frameMs = 1000 / 60, clockBy = 1, clockSaid = 0,  -- the frame clock (frameClock)
  clockSums = {n = 0, ticks = 0, ft = 0, ftN = 0, gm = 0, gmN = 0},
  padUp = false, padDown = false, wantUp = false, wantDown = false, wantBest = false,
  flash = nil, flashUntil = 0,
  viceMenu = false, menuOpen = false, failed = false,
  plugin = nil, pluginInfo = nil, hooked = false, capRefused = false, sentCap = -1, sentHide = -1, sentAt = 0,
  backstopSaid = false, driveMs = 0, perfAt = 0,
  -- the drift camera
  cam = nil, prop = nil, propL = nil, propPending = false, propFailed = false, camYaw = nil, camFov = nil,
  camCheckAt = nil, camFixed = false, renderKnown = false, renderAt = 0,
  gameplayKnown = nil, gameplayBefore = false, camWait = nil, yielded = false,
  buttonsReach = nil,  -- the plugin saw the game read the shift buttons where it can hide them (true), or not (false)
  gameTime = nil, gameTimeAt = 0, gameTimeMoves = 0, paused = false,
  -- the clutch, the limiter's buzz, the phone
  clutchIn = false, kickUntil = 0, kickPower = 1, throttle = 0, badClutchKey = false,
  buzzAt = 0, phoneAside = false, phoneSaid = false,
  aside = nil, stoodSince = nil, fadedAt = nil, inside = false, insideAt = nil, standSaid = 0,  -- standAside
}
local HAS = {
  draw = vh.has("draw.rect"), gradient = vh.has("draw.gradient"), layers = vh.has("layer_begin"),
  phone = vh.has("phone.is_open"), pad = vh.has("pad"), screen = vh.has("screen"), ui = vh.has("ui.window"),
  perf = vh.has("perf"), owner = vh.has("entity_owner"), owned = vh.has("entities_owned"),
  claim = vh.has("input_claim"), game_time = vh.has("game_time"),
  key_down = vh.has("key_down"), tint = vh.has("ui.push_color"),
  styled = vh.has("text_style") and vh.has("draw.text_styled"), block = vh.has("block_input"),
}
local IDLE = 0.13
local SLIP = {0.60, 0.35, 0.20, 0.12}  -- the clutch lets each low gear rev this far off the line

local function clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function toUnits(ms) return ms * (cfg.units == "mph" and 2.23694 or 3.6) end
local function unitName() return cfg.units == "mph" and "mph" or "km/h" end

-- ---- the plugin: the speed cap and the hidden buttons --------------------------------------------------------------

local sendState  -- (set below, once HAND is there: the file is at Lua's 200 locals, and it reads HAND.OWN)

local function hideMask()
  local m = 0
  for _, b in ipairs({cfg.pad_up, cfg.pad_down, cfg.clutch and cfg.pad_clutch or ""}) do
    local n = SDL_BUTTON[b]
    if n then m = m | (1 << n) end
  end
  return m
end

-- While this mod's menu is open, the buttons that work it (the d-pad, Cross, Circle) and the other face buttons are
-- kept from the game, so working the menu doesn't open the phone or work the lights. The sticks and triggers stay
-- the game's.
local MENU_HIDE = 0
for _, b in ipairs({"up", "down", "left", "right", "a", "b", "x", "y"}) do
  MENU_HIDE = MENU_HIDE | (1 << SDL_BUTTON[b])
end

-- Gives the car and the buttons back to the game.
-- Ends the held shift rumble (see limiterBuzz).
local function buzzStop()
  if S.buzzing then try("PAD::STOP_CONTROL_SHAKE", 0) end
  S.buzzing, S.buzzOff = false, nil
end

-- PAUSE: only the buttons go back (the pause menu's); an engine the key has off stays off, and so does its state.
local function release(car, now, pause)
  local off = pause and S.engineCut
  if car and S.engineCut and not off then
    -- the engine is the game's again: running while the player still sits at the wheel (the mod switched off, a
    -- shop, a reload), off and free to start by itself once he is out (Vice Bike's rule, proven in his game)
    local ok, exists = call("ENTITY::DOES_ENTITY_EXIST", car)
    if ok and exists then
      local okMe, me = call("PLAYER::PLAYER_PED_ID")
      local okSeat, driver = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", car, -1)
      call("VEHICLE::SET_VEHICLE_ENGINE_ON", car, okMe and okSeat and me ~= nil and driver == me, true, false)
    end
  end
  if not off then S.engineCut, S.stalled, S.keyOff, S.crankUntil, S.armKey = false, false, false, nil, false end
  if car and S.powered then
    local ok, exists = call("ENTITY::DOES_ENTITY_EXIST", car)
    if ok and exists then call("VEHICLE::SET_VEHICLE_CHEAT_POWER_INCREASE", car, 1.0) end
  end
  S.powered, S.limiting, S.limCap, S.clutchIn, S.kickUntil = false, false, nil, false, 0
  S.stallSince, S.launchArmed, S.launchSince, S.launching, S.holdGear = nil, false, nil, false, 0
  S.shock, S.hbHeld, S.hbSince, S.pushed, S.twisted, S.ebFrom = nil, false, nil, nil, false, nil
  S.lfb, S.lfFrom = false, nil
  buzzStop()
  local hide = (S.menuOpen and not S.paused) and MENU_HIDE or 0
  -- (a gear held in the game's own gearbox is let go at once too, not when the plugin's 0.4 s run out)
  if S.sentCap ~= 0 or S.sentHide ~= hide or (S.sentGear or 0) ~= 0 then
    sendState(now or vh.ticks(), 0, hide, true)
  end
end

-- ---- the drift camera ----------------------------------------------------------------------------------------------
--
-- A game camera that a script moves or changes every frame makes the game treat every frame as a camera cut: the
-- picture goes grainy (DLSS starts over each frame) and stutters. So the camera is made once and then left alone.
-- It rides on a small hidden prop ("prop"), and the mod moves the prop round the car for the swing; the game carries
-- both with the car every frame it draws. Without the prop it rides on the car itself, behind it, without the swing
-- ("fixed"). When another camera takes over (a cutscene, the phone's camera), the drift camera stands aside and comes
-- back once the game's own camera is back.

local PROP_MODEL = "prop_am_bag_clutch_01a"  -- small; hidden and without collision once made

-- Deletes an entity of ours. DELETE_ENTITY takes a pointer to the entity, so its two cells go in a buffer.
local function deleteEntity(e)
  local a, b = (type(e) == "string" and e or tostring(e)):match("entity%s+(%S+):(%S+)")
  local function hex(t) return t and math.tointeger(tonumber((t:gsub("^0[xX]", "")), 16)) end
  local ha, hb = hex(a), hex(b)
  if not (ha and hb) then return false end
  local buf = vh.buffer(16)
  buf:set_i64(0, ha)
  buf:set_i64(8, hb)
  return (call("ENTITY::DELETE_ENTITY", buf))
end

local function propGone(e)
  local ok, exists = call("ENTITY::DOES_ENTITY_EXIST", e)
  if not ok then return false end
  if exists then
    call("ENTITY::DETACH_ENTITY", e, false, false)
    return deleteEntity(e)
  end
  return true
end

-- For the hand-over between the two kinds of camera (see HAND.over). HAND.cams: the ring's cameras, the spare one
-- for hand-overs too.
local HAND = {
  PREP = 3,    -- frames: the last blend of the kind that shows
  FRAMES = 3,  -- frames: the going over itself takes this long. (It took one frame: his clip of Dec 20, 2:30 PM,
               -- shows the game drawing that as a camera cut: one frame razor sharp, without motion blur, and the
               -- picture held for two or three frames, at the times the log has a going over. Three frames is the
               -- shortest ordinary blend, which the game never took for a cut.)
  EARLY = 2,   -- ticks before the blend's end from which the spare is got ready (each tick again, the last counts:
               -- the mod isn't run on every frame)
  FRESH = 2,   -- but not later than this many ticks before it: the spare has stood that long when it shows (attached
               -- only a tick before, a little grain was still seen at the changes)
  SOFT = math.rad(30),  -- a second: the nose turning slower than this, the change of kind is an ordinary blend
  SOFT_LEN = 4,         -- frames: at most as long as this (the nose may be starting to turn)
  ENTER = 0.08,         -- rad/s: the view turning this much slower round the car than in the world, the nose's
                        -- turn counts toward a donut (HAND.kind)
  STRAIGHT = 0.05,      -- rad/s: the nose and the view both turning slower than this for STRAIGHT_MS, the car goes
  STRAIGHT_MS = 250,    -- straight
  EASE_MS = 400,        -- over this long what the view is off the swing at a change of kind is taken up
  EASE_RATE = 1.5,      -- rad/s: and the most its turning speed is taken to be off the swing's
  REST = 6,    -- frames after a going over starts for which the camera the view left isn't touched
  ROUND = math.rad(200),  -- the camera is carried with the car once the nose's turn, summed and fading, comes to
  FADE = 2.0,             -- this: the sum fades in this many seconds (a donut; see the rule in HAND.kind. At half a
                          -- round in one go, a slow turn in his drive of 10:23 PM got it just as it ended, and
                          -- gave it back 0.8 s later)
  SLIP = math.rad(50),       -- or at once in a spin: the car going this far off its nose or more (and not more than
  SLIP_MOST = math.rad(120), -- this: that is reversing), the nose turning into it at
  SPIN = math.rad(40),       -- this much a second or more, for
  SLIP_MS = 200,             -- this long
  SLIP_REST = 800,           -- ms: and not again this soon after the camera came off the car
  CALM = math.rad(30),   -- a second: the nose turning slower than this, a change of kind is hardly seen (the rule
                         -- in HAND.kind looks for such moments)
  CALM_MS = 500,         -- ms: the nose that slow for this long with the car moving, the spin is over
  STILL = math.rad(14),  -- a second: and slower than this at a standstill for
  STAND_MS = 400,        -- this long, the car stands
  FAST = 16,             -- m/s: above this the camera is the one steady in the world, whatever the nose does
  LAUNCH_V = 3.0,        -- m/s: a donut is started with the car slower than this,
  LAUNCH_PEDAL = 0.8,    -- the throttle this far down
  LAUNCH_LOCK = 0.75,    -- and the stick this far over
  SPIN_PEDAL = 0.5,      -- a spin is one on the throttle (this far down)
  SLIP_EARLY = math.rad(14),  -- a donut begun on the roll: the tail this far out with the stick on lock into the
  EARLY_MS = 70,              -- turn and the throttle down, for this long
  STEER = vh.joaat("INPUT_VEH_MOVE_LR"),  -- the game's steering control, for those who steer with keys
  WAIT_MS = 1500,        -- a spin's change waits this long at most for the nose to turn slowly
  SLOWING = 0.3,         -- rad/s2: the nose's turning losing this much speed a second or more, it is slowing down
  ACC_ERR = math.rad(0.75),  -- a blend carried with the car is as long as the nose's turn stays foreseeable to this
                         -- (see where the blend's length is worked out)
  EXACT = 1.3,           -- a frame this many times the usual one or longer: the frame rate has dropped (HAND.per)
  LATE = 0.5,  -- frames after the blend's end: later than this (a frame the mod wasn't run on), the spare isn't
               -- where the view is any more
}
-- Each car's own gear count, for the mod's own gears (car_gears). His words, Dec 21, 4:54 PM: "Why would you make
-- every car have the same gears? Just keep them how the game natively handles the gear count", and Dec 22, 4:09 AM:
-- "instead of simulating the gear the whole time, we can get the gear range somehow from the vehicle, and then use
-- that as our gearing for the simulation if the [game's own gearbox] is [unchecked]."
-- The plugin reads a car's gearbox while the state it is sent says "native": 1, and says what it found about ten
-- times a second ("viceshift:gearbox"). With "gear": 0 it holds no gear: the game's gearbox is only looked at. So a
-- car whose count isn't known yet is asked about for a moment as the player sits down in it (ask, from setUp), the
-- answer is kept by the model's name for the run (known: a number, or false for a car with no gearbox to read), and
-- the mod's gears are spread again over that many (HAND.ownGears). Nothing else of the mod's gears changes: the top
-- gear's speed, the spread, the limiter, the bog and the clutch are the mod's as before.
HAND.OWN = {known = {}, WAIT = 3000}  -- ms: an answer is waited for this long (it comes within a few frames)

-- What the plugin is told: the speed cap, the buttons to hide, the gear to hold in the game's own gearbox.
function sendState(now, cap, hide, force)
  cap = cap or 0
  -- (a car's own gear count asked for: HAND.OWN. The wait runs from the first state that asks: with the gears
  -- left to the game for a while, nothing is sent)
  local A = HAND.OWN.ask
  if A then
    A.till = A.till or now + HAND.OWN.WAIT
    if now > A.till or A.car ~= S.car then A, HAND.OWN.ask = nil, nil end
  end
  local native = (cfg.native_gears or A) and 1 or 0
  if force or math.abs(cap - S.sentCap) > 0.01 or hide ~= S.sentHide or now - S.sentAt >= 200 or
     S.holdGear ~= S.sentGear or native ~= S.sentNative then
    vh.emit("viceshift:state", {cap = cap + 0.0, hide = hide, gear = S.holdGear or 0, native = native})
    S.sentCap, S.sentHide, S.sentAt, S.sentGear, S.sentNative = cap, hide, now, S.holdGear, native
  end
end
-- HAND.seen keeps where the nose pointed on the last few ticks (on the frame clock), and HAND.turn says from them how
-- far it will have turned MS from now: as fast as over the last four ticks, changing as it did against the four
-- before. (The smoothed turning speed the blends go by is a tenth of a second behind: too far out for placing a
-- camera a few frames ahead.) nil when there is too little to go by.
function HAND.seen(nose)
  local h = S.noseHist
  if not h or S.clock - h[#h].t > 250 then h = {} S.noseHist = h end
  local y = #h > 0 and h[#h].y + wrap(nose - h[#h].y) or nose  -- (unwrapped: it goes on past a half turn)
  h[#h + 1] = {t = S.clock, y = y}
  if #h > 9 then table.remove(h, 1) end
end
function HAND.turn(ms)
  local h = S.noseHist
  if not h or #h < 9 then return nil end
  local a, b, c = h[1], h[5], h[9]
  if c.t - b.t < 1 or b.t - a.t < 1 then return nil end
  local r1, r2 = (c.y - b.y) / (c.t - b.t), (b.y - a.y) / (b.t - a.t)  -- radians a millisecond
  local acc = clamp((r1 - r2) / ((c.t - a.t) / 2), -4e-6, 4e-6)
  local rate = r1 + acc * (c.t - b.t) / 2
  return rate * ms + acc * ms * ms / 2
end
-- Which kind of camera is wanted: carried with the car (S.carFrame) in a donut or a spin, steady in the world
-- everywhere else. TV: the car's speed over the ground, SLIDE: the way it goes against its nose, WR: how fast the
-- view turns, RR: how fast it turns round the car, PAD: the pad.
--
-- Each change of kind costs a little: a blend between a camera steady in the world and one carried round with the
-- car bows, and the view slows for a frame and catches up on the last, by two thirds of the nose's turning speed
-- (worked out and seen on the stand-in, Dec 22: a change at 128 degrees a second turned the view at 33, -61, 25,
-- 122, 80 degrees a second on five frames). His word, Dec 22, 4:00 AM, of the camera carried in donuts: "the
-- [donut] camera is perfect, but the transition into it seems like it's a little twitchy", "I just think we just
-- added too many switches. Is there a way to smooth these switches out?" Nothing softens a change made while the
-- nose turns fast, so the rule looks for the moments where it turns slowly (HAND.CALM: under 30 degrees a second
-- the change is an ordinary blend and no more to see than any hand-over), and makes fewer changes:
--  * ONTO THE CAR at a standstill, as a donut is started: the stick on lock and the throttle down with the car
--    hardly moving (both of his recorded donuts began so). Nothing turns yet: the change is not to be seen. A car
--    that then drives off straight is steady in the world again a quarter of a second later, unseen too.
--  * Or in a spin (below), at once while the nose is still speeding up (the change costs less the slower the nose
--    still turns), but where it is slowing down the change waits for the lull, up to HAND.WAIT_MS.
--  * OFF THE CAR only where it costs nothing: going straight, the nose turning slowly for half a second (at once
--    above 10 m/s), standing, or once the car is fast (HAND.FAST: the camera at speed is the one steady in the
--    world, always). It used to leave whenever the view ran ahead of the nose ("the round is over"), which took it
--    off and on again as a donut changed direction, and at 10 m/s whatever the nose did.
-- (History of the rule, kept: his word, Dec 20, 10:17 PM: "the least amount of possible for smoothness"; his log
-- had 24 changes in twelve minutes when any quick turn gave the carried camera. Dec 21, 11:52 PM, of slow tight
-- turns: "not good. Under like 10": a camera carried with the car shows every waver of a slow circle's turning,
-- which one steady in the world smooths; so not in a corner, a U-turn or a slow circle. Dec 22, 3:08 AM: his donuts
-- swell and ebb between 55 and 215 degrees a second within a round; steady in the world a donut is turned in
-- straight pieces, each at another speed: "the donuts are twitching still". 3:35 AM: "I just need the one that would
-- stop the [twitching]. And would make donuts better. The least amount of camera switches possible.")
function HAND.kind(tv, slide, wr, rr, dt, pad)
  local rate = S.noseRate or 0
  local nr = math.abs(rate)
  -- (the throttle is read here, not taken from the gearbox: the camera runs with the gears switched off too)
  local pedal = pad and type(pad.rt) == "number" and pad.rt or 0
  if pedal < 0.05 and tv < 8 and try("PAD::IS_CONTROL_PRESSED", 0, INPUT_ACCELERATE) == true then pedal = 1 end
  local lx = 0  -- the stick (left is under zero), read only where it tells something: slow, on the throttle
  if tv < 8 and pedal >= HAND.LAUNCH_PEDAL then
    lx = pad and type(pad.lx) == "number" and pad.lx or 0
    if math.abs(lx) < HAND.LAUNCH_LOCK then  -- (no stick on lock: the keys steer, perhaps)
      local key = try("PAD::GET_CONTROL_NORMAL", 0, HAND.STEER)
      if type(key) == "number" and key == key and math.abs(key) >= HAND.LAUNCH_LOCK then lx = key end
    end
  end
  local lock = math.abs(lx) >= HAND.LAUNCH_LOCK
  local launch = lock and tv < HAND.LAUNCH_V
  if S.carFrame then
    if wr < HAND.STRAIGHT and nr < HAND.STRAIGHT and tv > 1.5 then
      S.straightAt = S.straightAt or S.clock
    else
      S.straightAt = nil
    end
    if nr <= HAND.CALM and tv > 1.5 then S.calmAt = S.calmAt or S.clock else S.calmAt = nil end
    -- (standing: not while the stick and the throttle are held for the next launch)
    if tv < 1.0 and nr <= HAND.STILL and not launch then S.standAt = S.standAt or S.clock else S.standAt = nil end
    local why
    if tv > HAND.FAST then
      why = "fast"
    elseif S.straightAt and S.clock - S.straightAt >= HAND.STRAIGHT_MS then
      why = "going straight again"
    elseif S.calmAt and (tv > 10 or S.clock - S.calmAt >= HAND.CALM_MS) then
      why = "the spin is over"
    elseif S.standAt and S.clock - S.standAt >= HAND.STAND_MS then
      why = "standing"
    end
    if why then
      S.kindWhy = why
      S.carFrame, S.straightAt, S.calmAt, S.standAt, S.leftAt = false, nil, nil, nil, S.clock
    end
    return
  end
  -- A donut is told by how far the nose has come round lately: its turn is summed and the sum fades (HAND.FADE),
  -- so a nose turning at a steady speed fills it to that speed times HAND.FADE and no further. It reaches
  -- HAND.ROUND only where the nose turns faster than HAND.ROUND / HAND.FADE on the whole (100 degrees a second):
  -- after two and a half seconds of a donut at 135, never in a circle at 78, a corner or a U-turn.
  local asked = rr < wr * 0.8 - HAND.ENTER and tv < 8
  local sum = (S.enterTurn or 0) * math.exp(-dt / HAND.FADE) + (asked and rate * dt or 0)
  S.enterTurn = tv < 8 and sum or nil
  -- And a spin is told early by the car going sideways as it turns, tail out, on the throttle: the way it goes
  -- HAND.SLIP or more off the nose (not backwards: reversing), the nose turning into it at HAND.SPIN or more, for
  -- HAND.SLIP_MS. His donut of Dec 22, 3:08 AM, went 60 to 84 degrees sideways at 2.5 to 6 m/s while the nose came
  -- up from 110 to 210 degrees a second in three seconds, and was over after a round and a half: a rule that waits
  -- for a round gets there as it ends. A corner, a U-turn on the brakes and a slide at speed aren't that far
  -- sideways under 8 m/s. A turn on the handbrake is (half a round and away): so not with the handbrake held or
  -- the throttle shut, and the car is turned round with no change of camera.
  -- Earlier yet where the driver's hands say it: the stick held on lock into the turn (not against it: that is
  -- catching a slide) with the throttle down and the tail coming out (HAND.SLIP_EARLY), a donut begun on the roll.
  -- The nose still turns slowly then.
  local sl = math.abs(slide)
  local out = tv >= 1.5 and tv < 8 and sl <= HAND.SLIP_MOST and slide * rate < 0 and
    not (S.leftAt and S.clock - S.leftAt < HAND.SLIP_REST)
  if out and sl >= HAND.SLIP and nr >= HAND.SPIN and pedal >= HAND.SPIN_PEDAL and
     try("PAD::IS_CONTROL_PRESSED", 0, INPUT_HANDBRAKE) ~= true then
    S.spinSince = S.spinSince or S.clock
    if S.clock - S.spinSince >= HAND.SLIP_MS then S.spinWant = S.clock end
  else
    S.spinSince = nil
  end
  if out and sl >= HAND.SLIP_EARLY and lock and lx * rate < 0 then
    S.earlySince = S.earlySince or S.clock
    if S.clock - S.earlySince >= HAND.EARLY_MS then S.spinWant = S.clock end
  else
    S.earlySince = nil
  end
  if S.spinWant and (S.clock - S.spinWant > HAND.WAIT_MS or tv >= 8) then S.spinWant = nil end
  local why
  if launch and nr <= HAND.CALM then
    why = "a launch on full lock"
  elseif S.spinWant or (S.enterTurn and math.abs(S.enterTurn) >= HAND.ROUND) then
    -- (the nose slowing down: it will turn slower yet in a moment, and the change waits for that)
    local slowing = (S.noseAcc or 0) * rate < 0 and math.abs(S.noseAcc or 0) >= HAND.SLOWING
    if nr <= HAND.CALM or not slowing then why = S.spinWant and "a spin" or "a donut" end
  end
  if why then
    S.carFrame, S.straightAt, S.calmAt, S.standAt = true, nil, nil, nil
    S.enterTurn, S.spinSince, S.spinWant, S.earlySince = nil, nil, nil, nil
    S.kindWhy = why
  end
end

-- >>> dev (each change of camera kind is noted, and goes to the log once the car stands: for counting them)
function HAND.kindSay(tv)
  local R = S.ring
  if not R then return end
  local kind = R.rel[R.active]
  if S.sayKind ~= nil and kind ~= S.sayKind and not R.carAxes then
    S.sayN, S.sayLines = (S.sayN or 0) + 1, S.sayLines or {}
    if #S.sayLines < 60 then
      S.sayLines[#S.sayLines + 1] = string.format(
        "%s dev: camera change %d, %s (%s): the nose turning %d deg/s at %d km/h, %s",
        TAG, S.sayN, kind and "onto the car" or "off the car", S.kindWhy or "no reason noted",
        math.floor(math.deg(math.abs(S.noseRate or 0)) + 0.5), math.floor(tv * 3.6 + 0.5),
        R.overAt == S.clock and "a hand-over" or "an ordinary blend")
    end
  end
  S.sayKind = kind
  if S.sayLines and tv < 0.5 then
    for _, l in ipairs(S.sayLines) do vh.log(l) end
    S.sayLines = nil
  end
end
-- <<< dev
-- With cam_debug on, what the game shows on the ticks after each change of camera kind goes to the log (the first
-- sixty changes after a load): where its final camera is from the car, and whether the cameras still blend. For
-- finding out what the game does at a change when the picture grains there.
function HAND.spy(pos, tv)
  local R = S.ring
  if not (cfg.cam_debug and R and pos) then return end
  if S.spyLines and tv < 0.5 and not S.spyAt then  -- (written once the car stands: never while driving)
    for _, l in ipairs(S.spyLines) do vh.log(l) end
    S.spyLines = nil
  end
  local was = S.spyPos or pos  -- (the game's final camera is the last frame's: against where the car was then)
  S.spyPos = {x = pos.x, y = pos.y, z = pos.z}
  local kind = R.rel[R.active]
  if S.spyKind ~= nil and kind ~= S.spyKind and (S.spyN or 0) < 60 then
    S.spyN, S.spyAt, S.spyOver = (S.spyN or 0) + 1, S.clock, R.overAt == S.clock
  end
  S.spyKind = kind
  if not S.spyAt then return end
  if S.clock - S.spyAt > 5.5 * S.frameMs then S.spyAt = nil return end
  local at = try("CAM::GET_FINAL_RENDERED_CAM_COORD")
  local a, f = R.cams[R.active], R.cams[R.from]
  local function flag(name, c) local v = try(name, c) return v == true and "1" or v == false and "0" or "?" end
  local yaw, d, h = 0, 0, 0
  if type(at) == "table" and type(at.x) == "number" then
    local dx, dy = was.x - at.x, was.y - at.y
    yaw, d, h = math.deg(math.atan(dy, dx)), math.sqrt(dx * dx + dy * dy), at.z - was.z
  end
  S.spyLines = S.spyLines or {}
  if #S.spyLines >= 360 then return end
  -- (why: the only changes of kind left are into and out of a donut; a look changes none since Dec 21)
  S.spyLines[#S.spyLines + 1] = (string.format("%s: cam change %d (%s, to %s: %s) +%d ms: view %.2f deg, " ..
    "%.2f m off, %.2f m up; " ..
    "now/from rendering %s/%s blending %s/%s; nose turns %.0f deg/s, frame %.1f ms", TAG, S.spyN,
    S.spyOver and "over" or "blend", kind and "car" or "world", S.kindWhy or "no reason noted",
    math.floor(S.clock - S.spyAt + 0.5), yaw, d, h,
    flag("CAM::IS_CAM_RENDERING", a), flag("CAM::IS_CAM_RENDERING", f),
    flag("CAM::IS_CAM_INTERPOLATING", a), flag("CAM::IS_CAM_INTERPOLATING", f),
    math.deg(S.noseRate or 0), S.frameMs))
end
function HAND.cams()
  local R, all = S.ring, {}
  for _, c in ipairs(R.cams) do all[#all + 1] = c end
  if R.sp then all[#all + 1] = R.sp.cam end
  return all
end

-- Ends the drift camera. LEAVE_RENDER: another camera is showing, so the game's rendering is left as it is.
-- Returns false when a native was refused (as can happen while the mod reloads).
local function camOff(leaveRender)
  local clean = true
  local cams = S.ring and HAND.cams() or {S.cam}
  if #cams > 0 then
    local showing = not S.renderKnown
    for _, c in ipairs(cams) do
      if S.renderKnown then
        local ok, r = call("CAM::IS_CAM_RENDERING", c)
        local iok, i = call("CAM::IS_CAM_INTERPOLATING", c)
        showing = showing or not ok or r ~= false or (iok and i == true)
      end
    end
    if showing and not leaveRender then
      clean = call("CAM::RENDER_SCRIPT_CAMS", false, false, 0, true, false, 0) and clean
    end
    for _, c in ipairs(cams) do clean = call("CAM::DESTROY_CAM", c, false) and clean end
  end
  if S.prop then clean = propGone(S.prop) and clean end
  S.cam, S.prop, S.propL, S.camYaw, S.camFov, S.camCheckAt, S.camFixed = nil, nil, nil, nil, nil, nil, false
  S.camZ, S.ring, S.swing = nil, nil, nil
  if S.one then  -- (the one camera: the plugin eases back to the game's own)
    S.one = nil
    pcall(vh.emit, "viceshift:chase", {on = 0})
  end
  -- (nothing of this camera is left for the next one: what a change of kind had still to ease in, and where the
  -- nose pointed when it was last looked at, which gave one tick's false turning speed as the camera came back
  -- after the phone or the weapon wheel)
  S.handEase, S.prevNose = nil, nil
  return clean
end

local function makeProp(pos)
  if S.propPending then return end
  S.propPending = true
  local below = {x = pos.x, y = pos.y, z = pos.z - 10}
  vh.after(0, function()
    local key = vh.find_model(PROP_MODEL)
    local obj = key and vh.spawn_object(key, below)
    S.propPending = false
    if not obj then
      S.propFailed = true
      vh.log(TAG .. ": the drift camera's prop couldn't be made: the camera rides on the car, without the swing")
      return
    end
    if HAS.owner then pcall(vh.entity_owner, obj, OWNER) end
    try("ENTITY::SET_ENTITY_VISIBLE", obj, false)
    try("ENTITY::SET_ENTITY_COLLISION", obj, false, false, false)
    if S.prop or S.cam or not cfg.drift_cam or S.car == nil then propGone(obj) return end
    S.prop = obj
  end)
end

-- The same camera on every car: its height is kept above the road, not above the car's middle, which sits higher or
-- lower from car to car (0.29 m above the road on the Cypher, 0.46 m on the Futo). The car's ride height is measured
-- on its wheels at under 8 m/s, as the median of sixty ticks to the nearest 5 cm, and then held, so the camera
-- never follows the body's bounce. It is remembered for each model (vh.store, "ride"), so a car known already has
-- its camera in place from the first frame, and the same place every time: a new measurement only replaces the
-- remembered one when it is 10 cm or more away (a lowered car), not for the odd 5 cm.
local RIDE = 0.45  -- the usual height of a car's middle above the road, that cam_height is from
local RIDES = nil
local function rideKnown(name)
  if not RIDES then
    local t = vh.store.get("ride", {})
    RIDES = type(t) == "table" and t or {}
  end
  local h = name and RIDES[name]
  return type(h) == "number" and h == h and h >= 0.1 and h <= 1.5 and h or nil
end
local function rideTick()
  if S.rideDone or not S.car or not S.onWheels or S.speed > 8 then return end
  local h = try("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", S.car, true)
  if type(h) ~= "number" or h ~= h or h < 0.1 or h > 1.5 then return end
  S.rideAt = S.rideAt or {}
  S.rideAt[#S.rideAt + 1] = h
  if #S.rideAt >= 60 then
    table.sort(S.rideAt)
    local ride, known = math.floor(S.rideAt[30] * 20 + 0.5) / 20, rideKnown(S.name)
    S.rideDone, S.rideAt = true, nil
    if known and math.abs(ride - known) < 0.075 then return end  -- as remembered, or as good as
    S.ride = ride
    if S.name then
      RIDES[S.name] = ride
      vh.store.set("ride", RIDES)
    end
    vh.log(string.format("%s: %s sits %.2f m up: the camera is %.2f m %s for the same view", TAG, S.name or "this car",
      S.ride, math.abs(RIDE - S.ride), S.ride < RIDE and "higher on it" or "lower on it"))
  end
end
local function camH() return cfg.cam_height + RIDE - (S.ride or RIDE) end
local function aimAt() return {x = 0, y = 0, z = 0.7 + RIDE - (S.ride or RIDE)} end

local function newCam(car, at, on)
  local cam = try("CAM::CREATE_CAMERA_WITH_PARAMS", vh.joaat("DEFAULT_SCRIPTED_CAMERA"), at, {x = 0, y = 0, z = 0},
    cfg.cam_fov, true, 2)
  if type(cam) ~= "number" or cam < 0 then
    cfg.drift_cam = false
    vh.notify(TAG .. ": the drift camera couldn't be made")
    vh.log(TAG .. ": CREATE_CAMERA_WITH_PARAMS gave " .. tostring(cam) .. ": the drift camera is off")
    return nil
  end
  try("CAM::ATTACH_CAM_TO_ENTITY", cam, on, on == car and {x = 0, y = -cfg.cam_distance, z = camH()} or
    {x = 0, y = 0, z = 0}, true)
  try("CAM::POINT_CAM_AT_ENTITY", cam, car, aimAt(), true)
  try("CAM::RENDER_SCRIPT_CAMS", true, false, 0, true, false, 0)
  S.cam, S.camFov, S.camCheckAt = cam, cfg.cam_fov, vh.ticks() + 1500
  return cam
end

-- ---- the blend camera (the default) ----
-- Two cameras, both attached straight to the car, so the game carries them with it every frame it draws: no lag, and
-- nothing moved by the mod while it shows. They follow the car's position but not its turning (their offset is in the
-- world's axes), so the view stays steady and the car swings about in it, as a chase camera's does. To swing round the
-- car, the mod attaches the camera that isn't showing at the new place and asks the game to blend to it
-- (SET_CAM_ACTIVE_WITH_INTERP), which moves the picture between the two every frame.
-- The direction the camera looks along follows a critically damped spring (stiffness cam_lag) towards the slide; each
-- blend aims where that spring will be when the blend ends (its exact solution, which never overshoots), and the next
-- blend starts on the frame this one ends on, so they run on into each other with no pause and no jump.
HAND.BLEND_MS = 200              -- about how long a blend takes: a whole number of the game's frames near this
HAND.BLEND_ARC = math.rad(16)    -- and no more of a turn than this in one (a blend is a straight line, not an arc)
HAND.BLEND_FULL = math.rad(30)   -- blends are that long once the view turns this fast (a second), shorter below
HAND.NOSE_LAG = 0.1              -- seconds
-- The swing follows its aim from behind: by twice the aim's turning speed over the camera's lag setting, which is
-- 80 degrees in a donut of 200 degrees a second and half a turn at 450 (lag 5). Past half a turn the short way to
-- the aim is the other way round: the view flipped to the car's other side and back, 144 degrees in a frame, with
-- the camera going through the car on its way (the stand-in, Dec 22: a spin speeding up past 400 degrees a second).
-- So the swing is never further behind its aim than this, and is carried along from there. The view shows less of
-- it than that anyway (a blend's aim stays within reach of the nose, 80 degrees), so a slower spin looks as it did:
-- the same game calls, call for call, in every recorded test drive.
HAND.FAR = math.rad(120)
local NOSE_ACC_MIN = 0.3          -- rad/s2
local BLEND_BOW = math.rad(0.3)   -- (a blend between a camera carried with the car and one steady in the world)
local REST = math.rad(0.1)        -- nearer than this, with the spring still, the camera rests
local REST_CAR = math.rad(0.5)    -- the same for a camera turning with the car (the nose's estimate is a little noisy)
local REST_SPEED = math.rad(0.3)

-- A critically damped spring on an angle: at Y with speed V, pulled towards TARGET for DT seconds at stiffness K.
-- Solved exactly, so a long frame can't make it overshoot.
local function spring(y, v, target, k, dt)
  local x = wrap(y - target)
  local e = math.exp(-k * dt)
  local c = v + k * x
  return wrap(target + (x + c * dt) * e), (v - k * c * dt) * e
end

-- Where the swing SW (its spring) will be in T seconds, and how fast it will turn then, pulled by the aim eased
-- towards RAW from EASED (a lag of an eighth of a second), EASE of the way (1 at drift speeds, 0 at a crawl), RAW
-- itself turning on at RATE meanwhile (the nose's turning, as far as the aim goes with the nose: all of it at a
-- crawl, a tenth in a drift). Worked out in short steps, so a blend aims where the camera will really be, the
-- easing included.
HAND.EASE_AIM = 8
local function swingAhead(sw, eased, raw, ease, k, t, rate, look)
  local y, v, e, n = sw.y, sw.v, eased, 8
  local h = t / n
  local a = 1 - math.exp(-h * HAND.EASE_AIM)
  for i = 1, n do
    local far = HAND.LOOK_RATE * h * (i - 0.5)  -- (LOOK: what a look with the stick has still to go, at its own rate)
    local r = wrap(raw + (rate or 0) * h * (i - 0.5) + clamp(look or 0, -far, far))
    local e2 = wrap(e + wrap(r - e) * a)
    local mid = wrap(e + wrap(e2 - e) * 0.5)
    y, v = spring(y, v, wrap(r + wrap(mid - r) * ease), k, h)
    e = e2
  end
  return y, v
end

-- The road's slope. The camera's place is worked out level in the world, which on a hill puts it too high over the
-- road behind a car that climbs (looking down on its roof) and too low behind one that descends, for as long as the
-- hill lasts; and a car turning slowly on a slope leans a different way every moment, which a camera carried with
-- it had to chase. So the camera's height goes with the road: the road's rise for each metre east and north
-- (S.grade), learnt from where the car itself goes (how much it climbs for each step it drives: the body's lean,
-- different on every car, has no part in it). Each step corrects the slope along the way driven, over about
-- GRADE_LEN metres (and no quicker than GRADE_RATE), so a bump doesn't reach the view; across the way driven, what
-- was learnt fades over GRADE_FADE metres; nothing is learnt with a wheel off the ground. Kept in the world's
-- axes, so a car turning on a steady slope changes nothing. roadRise: how much higher the road is X, Y metres from
-- the car.
-- (At speed GRADE_RATE is a third of a second, and dips of 2 to 3 % half a second long moved the camera 13 to 20 cm
-- against the car at 33 to 41 m/s, in his recording of Dec 21, 1:12 AM: "going very high speed, it might be like
-- moving the camera up or down". So above 20 m/s the rate comes down, to HAND.GRADE_FAST by 30: replayed on that
-- drive, 1 halves the biggest move in half a second, 0.10 m for 0.22, for up to 0.26 m off the road's height for a
-- moment on a hill taken that fast, from 0.17. Slower than that, turning and drifting on a slope, it is as it was.)
local GRADE_LEN, GRADE_RATE, GRADE_FADE = 4, 3, 30  -- metres, a second, metres
HAND.GRADE_FAST = 1
local GRADE_MAX = 0.6                                -- (31 degrees)
local function roadRise(x, y)
  local G = S.grade
  if not G then return 0 end
  return clamp(G.x * x + G.y * y, -GRADE_MAX * cfg.cam_distance, GRADE_MAX * cfg.cam_distance)
end

local function gradeTick(pos, dt)
  if not cfg.cam_follow_road or not pos or type(pos.z) ~= "number" then S.grade = nil return end
  local G = S.grade
  if not G then
    S.grade = {x = 0, y = 0, at = {x = pos.x, y = pos.y, z = pos.z}, t = 0}
    return
  end
  G.t = G.t + dt
  local dx, dy, dz = pos.x - G.at.x, pos.y - G.at.y, pos.z - G.at.z
  local d2 = dx * dx + dy * dy
  -- (put somewhere else: further than its speed explains. Five metres was the mark at any speed, and at 60 m/s a
  -- frame of a tenth of a second, a hitch as traffic loads, is six: the slope was forgotten and the camera dropped
  -- or rose by all the road's rise at once, 0.9 m in half a second in his recording of Dec 21, 1:26 AM)
  local far = 5 + (S.speed or 0) * 1.0
  if not S.onWheels or d2 > far * far then  -- in the air, or put somewhere else: nothing to learn from that step
    G.at, G.t = {x = pos.x, y = pos.y, z = pos.z}, 0
    if d2 > far * far then G.x, G.y = 0, 0 end
    return
  end
  if d2 < 0.01 then return end  -- a tenth of a metre at a time
  local d = math.sqrt(d2)
  local rate = GRADE_RATE + (HAND.GRADE_FAST - GRADE_RATE) * clamp(((S.speed or 0) - 20) / 10, 0, 1)
  local a = 1 - math.exp(-math.min(d / GRADE_LEN, G.t * rate))
  local e = clamp(dz, -d, d) - (G.x * dx + G.y * dy)
  local gx, gy = G.x + a * e * dx / d2, G.y + a * e * dy / d2
  local ux, uy = dx / d, dy / d
  local along = gx * ux + gy * uy
  local k = math.exp(-d / GRADE_FADE)
  G.x = clamp(along * ux + (gx - along * ux) * k, -GRADE_MAX, GRADE_MAX)
  G.y = clamp(along * uy + (gy - along * uy) * k, -GRADE_MAX, GRADE_MAX)
  G.at, G.t = {x = pos.x, y = pos.y, z = pos.z}, 0
end

-- Where a camera sits to look along YAW (world radians): an offset in the world's axes, or with REL (the camera rides
-- turning with the car, or the game reads every offset that way: R.carAxes), the same place in the axes of a car
-- whose nose points along NOSE. The second value is that REL, for ATTACH_CAM_TO_ENTITY's isRelative.
local function ringOffset(yaw, nose, rel)
  local d, h = cfg.cam_distance, camH()
  if rel or (S.ring and S.ring.carAxes) then
    local phi = wrap(yaw - nose)
    return {x = d * math.sin(phi), y = -d * math.cos(phi), z = h}, true
  end
  local x, y = -d * math.cos(yaw), -d * math.sin(yaw)
  return {x = x, y = y, z = h + roadRise(x, y)}, false
end

local function ringCam(car, off, rel, active)
  local cam = try("CAM::CREATE_CAMERA_WITH_PARAMS", vh.joaat("DEFAULT_SCRIPTED_CAMERA"), {x = 0, y = 0, z = 0},
    {x = 0, y = 0, z = 0}, cfg.cam_fov, active, 2)
  if type(cam) ~= "number" or cam < 0 then return nil end
  try("CAM::ATTACH_CAM_TO_ENTITY", cam, car, off, rel)
  try("CAM::POINT_CAM_AT_ENTITY", cam, car, aimAt(), true)
  return cam
end

-- Is one of the ring's cameras showing (or blending in)? nil when the game won't say.
local function ringShowing()
  local any, known = false, false
  for _, c in ipairs(S.ring.cams) do
    local ok, r = call("CAM::IS_CAM_RENDERING", c)
    local iok, i = call("CAM::IS_CAM_INTERPOLATING", c)
    if ok then known = true end
    any = any or (ok and r == true) or (iok and i == true)
  end
  if not known then return nil end
  return any
end

-- Returns true when a blend started this tick. YAW is where to look from; NOSE the car's heading now and NOSE_END
-- at the blend's end; REST, that the camera may stay where it is; RIGID, that the camera rides turning with the car
-- (its offset in the car's axes) rather than steady in the world; CUT, a cut to the new place instead of a blend
-- (looking behind and back, as the game's own camera does); MS, how long the blend takes.
--
-- When the next blend starts matters. The game blends from the place of the camera it is told to blend from: asked
-- before the last blend has ended, the view jumps to that blend's end first (measured: by as much of a frame's turn
-- as the blend had frames left); asked after, the view has stood still meanwhile. So each blend lasts a whole number
-- of frames, timed on the frame clock (S.clock), and the next starts on the frame nearest its end.
--
-- cam_third (config only, an experiment): a third camera is put where the view is at that moment (between the two
-- of the blend under way, as far along as the blend is), and the next blend starts from it: then nothing jumps
-- however early the blend is asked for, and each is asked for a frame before its end.
--
-- A camera riding with the car (its offset in the car's own axes) is carried by the game every frame it draws,
-- whether the mod ran on that frame or not: a donut or a slow turn stays smooth through frames the mod misses, where
-- blends in the world's axes (three frames long at a donut's turning) can't be handed over in time. But the car's
-- axes lean with its body, and bodies lean differently from car to car. So such a camera is attached where the
-- same offset would be in a level car turned the same way: the mod works out that point in the world and asks the
-- game for it in the car's axes (GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS: the game's own reading of the body's
-- lean, no guess about its angles). A camera that shows is never touched (that grains the picture), so the lean is
-- taken out when a camera is attached, before it is blended to; while the camera rests, the lean is looked at ten
-- times a second, and once it has moved the camera LEVEL_EPS the view is blended over to the other camera, attached
-- afresh. What the body does quicker than that still reaches the view.
local LEVEL_EPS = 0.015  -- metres
local LEVEL_MS = 100     -- how often a resting camera's lean is looked at, and about how long that blend takes
local LEVEL_AHEAD = 50   -- ms: the camera is attached for where the lean will be this much later
local function levelOffset(car, pos, nose, off)
  if not pos then return off end
  local sn, cn = math.sin(nose), math.cos(nose)
  local wx, wy = off.x * sn + off.y * cn, -off.x * cn + off.y * sn
  local o = try("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", car,
    {x = pos.x + wx, y = pos.y + wy, z = pos.z + off.z + roadRise(wx, wy)})
  if type(o) ~= "table" or type(o.x) ~= "number" or type(o.y) ~= "number" or type(o.z) ~= "number" then return off end
  local far = math.sqrt((o.x - off.x) ^ 2 + (o.y - off.y) ^ 2 + (o.z - off.z) ^ 2)
  if far ~= far or far > 1.5 then return off end  -- (15 degrees of lean at 5.5 m) on its side or its roof: as it is
  return o
end

local function blendDue()
  local R = S.ring
  return not R or S.clock >= R.endAt - S.frameMs * (R.cams[3] and 1.25 or 0.5)
end

-- The change between a camera carried with the car and one steady in the world. The camera that shows is seldom
-- just where the aim is (a blend's end is a guess at where the nose will be, a fifth of a second on), and going
-- straight to the aim in the other kind of camera made the view jump at every change: a degree or two sideways,
-- sometimes backwards, and up to 0.2 m in height (recorded, Dec 20). So the change is a hand-over in place: a
-- camera of the other kind stands where the view is, as high and as far off as it is (worked out through the game's
-- own reading of how the car stands, lean and all), and the view goes over to it in a frame with nothing to see;
-- the blends that follow ease it to the aim as they always do.
--
-- That camera must not be one attached that same frame: the game takes a camera shown in full within a frame of
-- being attached for a camera cut, and the picture goes grainy for a moment (seen, Dec 20, at every change). So
-- the ring keeps a spare camera for it. While the other kind is wanted (HAND), the blends of the kind that shows
-- go on, HAND.PREP frames at a time, and on the last ticks before one ends the spare is attached, in the other kind,
-- where the view will be the frame after that blend's end (HAND.ready): the blend's own end, turned on by what the
-- blend turned the view in a frame, for a car turned on by what the nose turns until then. On the next tick the
-- view goes over to the spare (HAND.over), and the camera that is left over is the next spare. A tick too late
-- (a frame the mod wasn't run on) the spare isn't where the view is any more: the blends go on and it is got ready
-- again. Where the game won't say how the car stands (R.handFail), the change is a short blend straight to the aim,
-- as it was.
function HAND.ready(car, pos, nose, rel)
  local R = S.ring
  local ticks = (R.endAt - S.clock) / S.frameMs  -- until the blend ends
  if R.overAt and S.clock - R.overAt < HAND.REST * S.frameMs then return end  -- (the spare was just in the picture)
  if ticks > HAND.EARLY + 0.5 or ticks < HAND.FRESH - 0.5 then
    if R.prep and ticks < HAND.FRESH - 0.5 then R.prep.stood = (R.prep.stood or 1) + 1 end  -- (a tick, so a frame)
    return
  end
  R.prep = nil
  local d0, f0 = R.active, R.from  -- the blend under way ends on this camera, and came from that one
  local last = HAND.len()  -- ms from that blend's end to the frame the spare shows on
  local till = math.max(0, R.endAt - S.clock) + last
  -- the car turns this much by the frame the spare shows on
  local stepH = HAND.turn(till) or (S.noseRate or 0) * till / 1000
  -- and after the blend's end the view turns on as fast as the blend turned it (in the frame its cameras are
  -- carried in: the world's, or the car's)
  local turn = (S.swing and S.swing.v or S.noseRate or 0) * last / 1000
  if R.rel[f0] == R.rel[d0] and f0 ~= d0 then
    turn = wrap((rel and R.yaw[d0] - R.yaw[f0]) or (R.phi[d0] - R.phi[f0])) * last / R.dur
  elseif not rel then
    turn = turn - (S.noseRate or 0) * last / 1000
  end
  local function given(x, y, z)
    local o = pos and try("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", car,
      {x = pos.x + x, y = pos.y + y, z = pos.z + z})
    if type(o) ~= "table" or type(o.x) ~= "number" or type(o.y) ~= "number" or type(o.z) ~= "number" then return nil end
    return o
  end
  local function turned(v, by) -- V turned BY about the car, as the world sees it
    local c, sn = math.cos(by), math.sin(by)
    return {x = v.x * c - v.y * sn, y = v.x * sn + v.y * c, z = v.z}
  end
  local att, W
  if rel then
    -- steady in the world now: where the view will be, in the axes of the car as it will stand then
    W = turned(R.att[d0], turn)
    local back = turned(W, -stepH)
    local o = given(back.x, back.y, back.z)
    att = o and {x = o.x, y = o.y, z = o.z}
  else
    -- carried with the car now: where that is in the world's axes (the car's own axes as the game has them: where
    -- the world's three directions lie in the car's), carried on with the car until then and turned on round it
    -- by what the view turns
    local t, m = R.att[d0], {}
    for i, e in ipairs({{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}) do
      local o = given(e[1], e[2], e[3])
      m[i] = o and o.x * t.x + o.y * t.y + o.z * t.z
    end
    W = m[1] and m[2] and m[3] and turned({x = m[1], y = m[2], z = m[3]}, stepH + turn)
    att = W
  end
  local d = W and math.sqrt(W.x * W.x + W.y * W.y)
  if not att or d ~= d or d < 0.5 or d > 40 or math.abs(W.z) > 20 then
    R.handFail = S.clock  -- the game won't say where things are: a short blend straight to the aim, as it was
    return
  end
  local aimed = aimAt()
  if not R.sp then
    local c = ringCam(car, att, rel, false)
    if not c then R.handFail = S.clock return end
    R.sp = {cam = c, aimZ = aimed.z}
  else
    try("CAM::ATTACH_CAM_TO_ENTITY", R.sp.cam, car, att, rel)
    if R.sp.aimZ ~= aimed.z then
      try("CAM::POINT_CAM_AT_ENTITY", R.sp.cam, car, aimed, true)
      R.sp.aimZ = aimed.z
    end
  end
  local yaw = math.atan(-W.y, -W.x)
  local phi = wrap(yaw - (nose + stepH))
  R.prep = {rel = rel, att = att, yaw = yaw, phi = phi, at = S.clock, last = last,
    off = rel and {x = d * math.sin(phi), y = -d * math.cos(phi), z = camH()} or att}
end

-- How long a change of camera kind takes: HAND.FRAMES frames, of the longest of the last half dozen frames where the
-- frame rate has just dropped (S.frameSlow: by the usual frame's length such a change would be spread over one frame
-- fewer than meant, and a change made in a frame is drawn as a camera cut).
-- (Only where the frame rate has dropped, by HAND.EXACT or more: frames a little longer than usual come all the
-- time, and a change timed by the longest of them ended a tenth short of its last frame, where the next blend
-- took the view over with a jump: a frame at 106 degrees a second in a view turning at 69, on the stand-in.)
function HAND.per()
  local slow = S.frameSlow or S.frameMs
  return slow < S.frameMs * HAND.EXACT and S.frameMs or slow
end
function HAND.len() return HAND.FRAMES * HAND.per() end

-- The view goes over to the spare camera, got ready a tick or two before. Returns true when it did.
function HAND.over(rel)
  local R = S.ring
  local P, a, f = R.prep, R.active, R.from
  R.prep = nil
  local late = (S.clock - R.endAt) / S.frameMs
  if not P or P.rel ~= rel or f == a or S.clock - P.at > (HAND.EARLY + 1.5) * S.frameMs or
     (P.stood or 1) < HAND.FRESH or late > HAND.LATE then  -- (the spare has stood HAND.FRESH frames, counted)
    return false
  end
  local ms = math.max(1, math.floor(math.max(P.last or 0, HAND.len()) + 0.5))
  try("CAM::SET_CAM_ACTIVE_WITH_INTERP", R.sp.cam, R.cams[a], ms, 0, 0)
  -- the spare takes the place of the camera the last blend came from, and that one is the spare from now on
  R.cams[f], R.sp.cam = R.sp.cam, R.cams[f]
  R.aimZ[f], R.sp.aimZ = R.sp.aimZ, R.aimZ[f]
  R.yaw[f], R.phi[f], R.rel[f], R.att[f], R.off[f] = P.yaw, P.phi, P.rel, P.att, P.off
  if rel then R.lean, R.levelAt = nil, S.clock end
  R.active, R.from = f, a
  -- The camera the view has just left is still part of the picture until the game has finished going over (a frame,
  -- or two where frames run short): it is the spare from now on and is left alone meanwhile (R.overAt), and the
  -- next blend goes to the camera that was left over, out of the picture since the blend before. (That next blend
  -- used to move the camera just left, a tick after the view left it: a little grain and a blink of the lighting
  -- were still seen as a swing began, 2:14 PM.)
  R.cams[a], R.sp.cam = R.sp.cam, R.cams[a]
  R.aimZ[a], R.sp.aimZ = R.sp.aimZ, R.aimZ[a]
  R.overAt = S.clock
  R.startAt, R.dur, R.endAt = S.clock, ms, S.clock + ms
  S.cam, S.blendFrom, S.handed = R.cams[f], 1, (S.handed or 0) + 1
  local sw = S.swing
  if not S.handEase then  -- (a change that began resting: what lies between the view and the swing, from here)
    S.handEase = sw and {off = wrap(P.yaw - sw.y - sw.v * ms / 1000), rate = 0, at = S.clock} or nil
  end
  return true
end

local function blendTick(car, yaw, nose, noseEnd, now, rest, rigid, cut, ms, pos, hand)
  local R = S.ring
  if not R then
    local off, rel = ringOffset(yaw, nose, rigid)
    local c1 = ringCam(car, off, rel, true)
    local c2 = c1 and ringCam(car, off, rel, false)
    local c3 = c2 and cfg.cam_third and ringCam(car, off, rel, false) or nil
    if not c2 then
      if c1 then call("CAM::DESTROY_CAM", c1, false) end
      cfg.drift_cam = false
      vh.notify(TAG .. ": the drift camera couldn't be made")
      vh.log(TAG .. ": CREATE_CAMERA_WITH_PARAMS failed: the drift camera is off")
      return false
    end
    try("CAM::RENDER_SCRIPT_CAMS", true, false, 0, true, false, 0)
    local phi, z = wrap(yaw - nose), aimAt().z
    -- the spare camera for the changes of kind (HAND.over); FRESH until it has been a blend's end once
    local sp = cfg.cam_ride_with_car and ringCam(car, off, rel, false) or nil
    S.ring = {cams = {c1, c2, c3}, yaw = {yaw, yaw, yaw}, phi = {phi, phi, phi}, rel = {rel, rel, rel},
      sp = sp and {cam = sp, aimZ = z, fresh = true} or nil,
      off = {off, off, off}, att = {off, off, off}, aimZ = {z, z, z}, active = 1, from = 2, endAt = 0, startAt = 0,
      dur = 1,
      d = cfg.cam_distance, h = camH(), carAxes = false, checks = 0}
    S.cam, S.camFov, S.camCheckAt = c1, cfg.cam_fov, now + 1500
    vh.log(TAG .. ": drift camera on")
    return false
  end
  if cut then R.prep = nil end
  if hand ~= nil and not cut then
    if not blendDue() then  -- the last ticks before the blend ends: the spare is got ready
      HAND.ready(car, pos, nose, hand)
      return false
    end
    if HAND.over(hand) then return true end
  end
  if not cut and not blendDue() then return false end
  local a = R.active
  local changed = R.d ~= cfg.cam_distance or R.h ~= camH()
  local off, rel = ringOffset(yaw, noseEnd, rigid)
  local apart
  if rel ~= R.rel[a] then
    apart = math.huge  -- from riding with the car to steady in the world, or back: a blend
  elseif rel then
    apart = wrap(wrap(yaw - noseEnd) - R.phi[a])
  else
    apart = wrap(yaw - R.yaw[a])
  end
  R.prep = nil
  local resting = hand == nil and rest and math.abs(apart) < (rel and REST_CAR or REST) and not changed and not cut and
    (rel or math.abs(off.z - R.off[a].z) < LEVEL_EPS)  -- (the road's slope has moved a camera in the world's axes)
  -- where it is attached: the offset itself, or riding with the car, the same place with the body's lean taken out
  local att = off
  if rel and (not resting or S.clock - (R.levelAt or 0) >= LEVEL_MS) then
    att = levelOffset(car, pos, nose, off)
    -- the lean goes on while the blend runs: the camera is attached for where the lean will be a little later (as
    -- fast as it moved since the last look, if that was just now)
    local cx, cy, cz, was = att.x - off.x, att.y - off.y, att.z - off.z, R.lean
    R.lean = {x = cx, y = cy, z = cz, at = S.clock}
    if was and att ~= off and S.clock - was.at > 30 and S.clock - was.at < 400 then
      local k = LEVEL_AHEAD / (S.clock - was.at)
      att = {x = att.x + (cx - was.x) * k, y = att.y + (cy - was.y) * k, z = att.z + (cz - was.z) * k}
    end
    R.levelAt = S.clock
    if resting then  -- has the lean moved the resting camera? (what was taken out then, against what would be now)
      local o, t = R.off[a], R.att[a]
      local dx, dy, dz = (att.x - off.x) - (t.x - o.x), (att.y - off.y) - (t.y - o.y), (att.z - off.z) - (t.z - o.z)
      if dx * dx + dy * dy + dz * dz > LEVEL_EPS * LEVEL_EPS then
        resting = false
        ms = math.floor(clamp(math.floor(LEVEL_MS / S.frameMs + 0.5), 3, 24) * S.frameMs + 0.5)
      end
    end
  end
  if resting then return false end
  local aimed = aimAt()
  local function aim(i, z)  -- each camera is re-aimed as it's next used (the ride height came in): then all match
    if R.aimZ[i] ~= z then
      try("CAM::POINT_CAM_AT_ENTITY", R.cams[i], car, {x = aimed.x, y = aimed.y, z = z}, true)
      R.aimZ[i] = z
    end
  end
  local f = R.from
  local b, from = f, a  -- the blend goes from the camera the last one ended on to the one it started from
  local p = (S.clock - R.startAt) / R.dur
  S.blendFrom = p
  if R.cams[3] and not cut and p < 0.999 and R.rel[f] == R.rel[a] then
    -- the last blend is P of the way along: the spare camera goes there, and the blend starts from it
    local s, o1, o2 = 6 - a - f, R.off[f], R.off[a]
    p = math.max(p, 0)
    local at = {x = o1.x + (o2.x - o1.x) * p, y = o1.y + (o2.y - o1.y) * p, z = o1.z + (o2.z - o1.z) * p}
    local t1, t2 = R.att[f], R.att[a]
    local atAtt = {x = t1.x + (t2.x - t1.x) * p, y = t1.y + (t2.y - t1.y) * p, z = t1.z + (t2.z - t1.z) * p}
    try("CAM::ATTACH_CAM_TO_ENTITY", R.cams[s], car, atAtt, R.rel[a])
    aim(s, R.aimZ[f] + (R.aimZ[a] - R.aimZ[f]) * p)
    R.off[s], R.att[s], R.rel[s], R.yaw[s], R.phi[s] = at, atAtt, R.rel[a], R.yaw[a], R.phi[a]
    from = s
  end
  if R.sp and R.sp.fresh and not cut then
    -- a camera's first showing is as a blend's end, the spare's too (a camera that has never shown, shown in full
    -- at once, could count as a cut): it takes this blend, and the camera it took it from is the spare
    R.cams[b], R.sp.cam = R.sp.cam, R.cams[b]
    R.aimZ[b], R.sp.aimZ = R.sp.aimZ, R.aimZ[b]
    R.sp.fresh = nil
  end
  try("CAM::ATTACH_CAM_TO_ENTITY", R.cams[b], car, att, rel)
  aim(b, aimed.z)
  if cut then
    try("CAM::SET_CAM_ACTIVE", R.cams[b], true)
  else
    try("CAM::SET_CAM_ACTIVE_WITH_INTERP", R.cams[b], R.cams[from], ms, 0, 0)
  end
  R.yaw[b], R.phi[b], R.rel[b], R.off[b], R.att[b] = yaw, wrap(yaw - noseEnd), rel, off, att
  R.active, R.from, R.look = b, from, R.lookNext or 0
  R.startAt, R.dur, R.endAt = S.clock, math.max(ms, 1), cut and S.clock or S.clock + ms
  if cut then
    -- (a cut is no blend: nothing turned the view from the one camera to the other, for those who ask how fast the
    -- last blend turned it; and the camera the view has just left is let be for HAND.CUT_REST frames before the
    -- next blend moves it)
    R.yaw[from], R.phi[from] = R.yaw[b], R.phi[b]
    R.endAt = S.clock + HAND.CUT_REST * S.frameMs
  end
  R.d, R.h = cfg.cam_distance, camH()
  S.cam = R.cams[b]
  if hand ~= nil and not cut then HAND.ready(car, pos, nose, hand) end
  return true
end

-- Does the game read the world-axes offset as such? Once the two readings would put the camera 2 m apart, the
-- camera's place says which; in the car's axes, the ring goes over to those.
local function ringAxesCheck(pos, nose)
  local R = S.ring
  if not R or R.carAxes or R.checked or R.checks > 20 or R.rel[R.active] then return end
  local a = R.active
  local w = ringOffset(R.yaw[a], nose, false)
  -- the same numbers read in the car's axes (x right, y ahead)
  local sn, cn = math.sin(nose), math.cos(nose)
  local cx, cy = w.x * sn + w.y * cn, -w.x * cn + w.y * sn
  if math.sqrt((cx - w.x) ^ 2 + (cy - w.y) ^ 2) < 2 then return end
  R.checks = R.checks + 1
  local cc = try("CAM::GET_CAM_COORD", R.cams[a])
  if type(cc) ~= "table" then return end
  local dw = math.sqrt((cc.x - pos.x - w.x) ^ 2 + (cc.y - pos.y - w.y) ^ 2)
  local dc = math.sqrt((cc.x - pos.x - cx) ^ 2 + (cc.y - pos.y - cy) ^ 2)
  if dw < 1.0 then
    R.checked = true
  elseif dc < 1.0 then
    R.checked, R.carAxes = true, true
    vh.log(TAG .. ": the game reads the camera's offset in the car's axes here: the view turns with the car")
  end
end

-- cam_debug: two minutes of where the camera, the prop and the car are each tick (the car's height, pitch and
-- roll too), once the car moves at over 5 m/s, to camdebug-<car>.csv in the mod's folder (written every ten seconds),
-- again for each car got into. For finding where a judder comes from.
local REC = nil
local REC_MS = 120000  -- (two minutes: long enough to meet a truck at speed, or a crash)
-- The file holds the last two minutes driven, not the first two after a load (what he asked about at 1:47 AM,
-- Dec 21, had been driven after the record was full): the lines are kept in two halves of a minute, the older
-- dropped as the newer fills. Written every ten seconds for the first two minutes; after that only with the car
-- standing (a file of that size written at speed could cost a frame), so stop for a moment before reading it.
local function camRecord(now, dt, pos, fx, fy, L, moved, rx, angles)
  if S.speed < 5 and not REC then return end
  REC = REC or {from = now, wrote = now, half = now,
    file = "camdebug-" .. tostring(S.name or "car"):gsub("[^%w_]", "") .. ".csv",
    head = "ms,dt_ms,speed,slide_deg,rx,want_x,want_y,moved,cam_x,cam_y," ..
    "final_x,final_y,prop_x,prop_y,nose_deg,target_deg,spring_deg,final_yaw_deg,frame,rot_yaw_deg,rot_pitch_deg," ..
    "final_z,aim_deg,raw_deg,rigid,tv,car_z,cam_z,pitch,roll,ground," ..
    "clock,frame_ms,game_ms,usual_ms,clock_by,blend_ms,blend_from,rot_z,rot_x,look", lines = {}}
  if now - REC.half >= REC_MS / 2 then REC.old, REC.lines, REC.half = REC.lines, {}, now end
  local function rel(c)
    if type(c) ~= "table" then return "," end
    local dxx, dyy = c.x - pos.x, c.y - pos.y
    return string.format("%.3f,%.3f", dxx * fy - dyy * fx, dxx * fx + dyy * fy)
  end
  local slide = math.deg(wrap(math.atan(S.vy, S.vx) - math.atan(fy, fx)))
  REC.lines[#REC.lines + 1] = string.format("%d,%.1f,%.2f,%.1f,%.2f,%.3f,%.3f,%d,%s,%s,%s", now - REC.from, dt * 1000,
    S.speed, slide, rx, L.x, L.y, moved and 1 or 0, rel(S.cam and try("CAM::GET_CAM_COORD", S.cam) or nil),
    rel(try("CAM::GET_FINAL_RENDERED_CAM_COORD")),
    S.prop and rel(try("ENTITY::GET_ENTITY_COORDS", S.prop, true)) or ",")
  local fc = try("CAM::GET_FINAL_RENDERED_CAM_COORD")
  local fyaw = type(fc) == "table" and math.deg(math.atan(pos.y - fc.y, pos.x - fc.x)) or 0
  local an = angles or {}
  local fr = try("MISC::GET_FRAME_COUNT")
  local rot = try("CAM::GET_FINAL_RENDERED_CAM_ROT", 2)
  local rt = type(rot) == "table"
  REC.lines[#REC.lines] = REC.lines[#REC.lines] .. string.format(",%.2f,%.2f,%.2f,%.2f,%s,%s,%s,%s,%.2f,%.2f,%d,%.2f",
    math.deg(an.nose or 0), math.deg(an.tw or 0), math.deg(an.y or 0), fyaw, type(fr) == "number" and fr or "",
    rt and string.format("%.2f", rot.z) or "", rt and string.format("%.2f", rot.x) or "",
    type(fc) == "table" and string.format("%.3f", fc.z - pos.z) or "", math.deg(an.aim or 0), math.deg(an.raw or 0),
    an.rigid and 1 or 0, an.tv or 0)
  local r = try("ENTITY::GET_ENTITY_ROTATION", S.car, 2)
  local gh = try("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", S.car, true)
  REC.lines[#REC.lines] = REC.lines[#REC.lines] .. string.format(",%.3f,%s,%s,%s,%s", pos.z or 0,
    type(fc) == "table" and string.format("%.3f", fc.z) or "", type(r) == "table" and string.format("%.2f", r.x) or "",
    type(r) == "table" and string.format("%.2f", r.y) or "", type(gh) == "number" and string.format("%.3f", gh) or "")
  -- the clock the blends are timed by, the frame's length by the game and by its timer, the usual frame, which
  -- clock is in use; a blend started this tick: its length and how far along the last one was; the view's rotation
  REC.clock = REC.clock or S.clock
  REC.lines[#REC.lines] = REC.lines[#REC.lines] .. string.format(",%.2f,%s,%s,%.2f,%d,%d,%s,%s,%s,%d",
    S.clock - REC.clock, S.frameTime and string.format("%.3f", S.frameTime) or "", S.gameMs or "", S.frameMs,
    S.clockBy, moved and an.ms or 0, moved and string.format("%.3f", S.blendFrom or 0) or "",
    rt and string.format("%.5f", rot.z) or "", rt and string.format("%.5f", rot.x) or "",
    math.floor(math.deg(an.look or 0) + 0.5))
  local early = now - REC.from <= REC_MS + 1000
  if early or (an.tv or 0) >= 1 then REC.dirty = true end
  if REC.dirty and now - REC.wrote >= (early and 10000 or 3000) and (early or (an.tv or 0) < 1) then
    REC.wrote, REC.dirty = now, false
    local n = #REC.lines + (REC.old and #REC.old or 0)
    vh.write_file(REC.file, REC.head .. "\n" .. (REC.old and table.concat(REC.old, "\n") .. "\n" or "") ..
      table.concat(REC.lines, "\n") .. "\n")
    vh.log(TAG .. ": " .. REC.file .. " written (" .. n .. " ticks)")
  end
end

-- Where the drift camera looks along, from the car's nose and its travel (VX, VY): behind where the car is going in
-- a slide. The swing fades in with speed, so at a crawl the camera stays behind the nose (the travel is no guide
-- there), and fades out over a wide band as the car turns past sideways (a spin, or backing up), so the aim never
-- jumps. The same for every car. Also returns the slide angle (radians, 0 at a crawl), and how much of the nose's
-- turning the aim turns with (1 at a crawl: the aim is the nose; a tenth in a drift: the aim is the travel).
-- (For an hour on Dec 20 there was no swing under 6 degrees of slide, coming in by 18: his idea, to have no sway
-- until the slide had a side to it. Then the camera was made to hold still up to a dead point, HAND.dead, which
-- does that at a slide's start, and the band was left as a zone the swing went dead in at the middle of every
-- change from a slide one way to a slide the other: "I still kind of feel that dead zone in the center". Taken out.)
local function swingTarget(nose, vx, vy)
  local v = math.sqrt(vx * vx + vy * vy)
  if v < 0.5 then return nose, 0, 1 end
  local slide = wrap(math.atan(vy, vx) - nose)
  local ws = clamp((v - 4) / 8, 0, 1)
  ws = ws * ws * (3 - 2 * ws)
  local wd = clamp((2.62 - math.abs(slide)) / 1.22, 0, 1)  -- all of it to 80 degrees, none past 150
  local share = cfg.cam_swing * ws * wd
  return wrap(nose + clamp(slide, -1.4, 1.4) * share), slide, math.abs(slide) < 1.4 and 1 - share or 1
end

-- The camera holds still while the car swivels, up to a dead point (his word, Dec 20, 9:34 PM: "the camera is fixed
-- and the car just swivels until a certain dead point and then it goes to whatever the current one is"). While the
-- aim (swingTarget's) stays within HAND.DEAD of where the camera was last at rest, the camera is aimed there still:
-- a wobble, a lane change, the first degrees of a turn or a slide swivel the car in the picture and move no camera.
-- Past it the camera goes with the aim from that moment on, and makes up the angle it is behind by over
-- HAND.DEAD_IN seconds, softly at both ends. The camera is at rest again, where it is, only once the car has
-- SETTLED (no slide to speak of, the nose hardly turning: the caller says) and the aim has stayed within
-- HAND.DEAD_QUIET of one direction, for HAND.DEAD_STILL seconds on end: never in the middle of a slide or a turn
-- (his word, 10:26 PM: "once you're transitioning, it goes back to that less than 8 degrees. So then there is that
-- dead point. So that is a little weird"; it came to rest wherever the aim paused for 0.4 s). Returns the aim to
-- use and how fast that turns on.
HAND.DEAD, HAND.DEAD_IN, HAND.DEAD_STILL, HAND.DEAD_QUIET = math.rad(8), 0.8, 0.7, math.rad(2.5)
HAND.DEAD_TURN = math.rad(8)  -- a second: the nose turning faster than this, the car hasn't settled
HAND.DEAD_SLIDE = math.rad(6)  -- nor has it while it slides by more than this
HAND.SIDE, HAND.SIDE_IN, HAND.SIDE_OUT = math.rad(90), 0.6, 0.35  -- the side look: its angle, and the stick past
-- No turning round by itself to look where a reversing car goes: his word (Dec 21, 1:32 AM), "when you crash and like
-- you reverse, it does some kind of twitch" (the cut, then a camera carried by the rocking body). R3 looks behind.
HAND.AUTO_BACK = false
HAND.CUT_REST = 2  -- frames after a look's cut before the camera the view left is used again
-- No hurrying. A blend ends where the swing was expected to be, and the next starts when the mod is next run: so
-- the view is seldom just where the swing is as a blend starts. It has stood still for a frame where the mod wasn't
-- run on the frame the blend ended on, or for several after a long frame; and where the nose turned otherwise than
-- expected, it is a little ahead or behind. Each blend used to make all of that up at once, by turning faster or
-- slower than the swing for its whole length and then stepping back: in his recording of Dec 21, 1:42 AM, backing
-- up with the nose turning a steady 63 degrees a second, the view stood for a frame and then ran at 93 to 99 for a
-- whole blend, "the biggest jerk in the whole reverse" (his words, 1:43 and 1:45 AM: "on the reverse, there's still
-- a tiny bit of twitchiness", "slow turns have twitches"). Now the view goes on as fast as the swing does, and what
-- it is off by is taken up little by little, a share of it each blend (all of it within about HAND.OFF_S seconds):
-- nobody sees a camera two degrees off behind a car, everybody sees it hurry. Past HAND.OFF_MAX the rest is made
-- up at once, as before.
-- For a camera carried with the car too (since Dec 22; NOSE says where the car points, and the view is where that
-- camera sits on it): there each blend's end is a guess at where the nose will be, and each next blend made up at
-- once what the nose had turned otherwise. His recorded donut of 3:08 AM, replayed on the stand-in with the camera
-- carried from the launch on: steps of up to 99 degrees a second from one frame to the next in the lull between its
-- two spins, 46 with this. HELD: what an ease after a change of kind (S.handEase) holds the view off the swing by,
-- which is no lateness.
HAND.OFF_S, HAND.OFF_MAX = 0.6, math.rad(12)
function HAND.behindBy(sw, ms, nose, held)
  local R = S.ring
  local view = nose and nose + R.phi[R.active] or R.yaw[R.active]
  local e = clamp(wrap(view - (R.look or 0) - sw.y - (held or 0)), -HAND.OFF_MAX, HAND.OFF_MAX)
  return e * math.exp(-ms / 1000 / HAND.OFF_S)
end
HAND.LOOK_RATE = math.rad(200)  -- a second: how fast a look with the right stick goes round
-- Going straight again with the camera resting a little off behind the car (the aim steady within HAND.DEAD_STRAIGHT
-- for HAND.DEAD_STILL seconds, the car settled), the camera goes back behind it the same soft way. His words (Dec
-- 21): 1:13 AM, "when you're driving straight and you're not drifting, it feels a little weird ... maybe not
-- centering at low speeds or like the direction": after a bend of under 8 degrees the camera stayed that far off
-- for good. For twenty minutes the hold was for slides only instead, and the camera went with every small turn of
-- the wheel again: 1:33 AM, "significantly" twitchier "since the last changes".
HAND.DEAD_STRAIGHT, HAND.DEAD_OFF = math.rad(1), math.rad(1)
function HAND.dead(aim, rate, dt, settled)
  if not (S.ring or S.one) or not S.holdAt then
    S.holdAt, S.holdT, S.holdRef, S.holdStill = aim, nil, aim, 0
  end
  if not S.holdT then
    local off = wrap(aim - S.holdAt)
    if math.abs(off) <= HAND.DEAD then
      if not settled or math.abs(off) <= HAND.DEAD_OFF or math.abs(wrap(aim - S.holdRef)) > HAND.DEAD_STRAIGHT then
        S.holdRef, S.holdStill = aim, 0
        return S.holdAt, 0
      end
      S.holdStill = S.holdStill + dt
      if S.holdStill < HAND.DEAD_STILL then return S.holdAt, 0 end
    end
    S.holdT, S.holdOff, S.holdRef, S.holdStill = 0, off, aim, 0
  end
  S.holdT = S.holdT + dt
  if not settled or math.abs(wrap(aim - S.holdRef)) > HAND.DEAD_QUIET then
    S.holdRef, S.holdStill = aim, 0
  else
    S.holdStill = S.holdStill + dt
  end
  local u = clamp(S.holdT / HAND.DEAD_IN, 0, 1)
  if u >= 1 and S.holdStill >= HAND.DEAD_STILL then
    S.holdAt, S.holdT = aim, nil
    return aim, 0
  end
  return wrap(aim - S.holdOff * (1 - u * u * (3 - 2 * u))), rate + S.holdOff * 6 * u * (1 - u) / HAND.DEAD_IN
end

-- May the drift camera be made now? Not while another camera shows (a cutscene's), when the game says so.
local function camAllowed(now)
  if S.camWait and now < S.camWait then return false end
  if S.gameplayKnown then
    local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
    if ok and g == false then S.camWait = now + 100 return false end  -- asked again soon: back as soon as it can
  elseif S.yielded then
    return false  -- the game can't say when its own camera is back: wait for the next car
  elseif S.gameplayKnown == nil then
    local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
    -- (Not the game's own camera just now: this mod's camera from before a reload, on its way out, or the game still
    -- loading. Asked again for a second and a half, once: after a reload the game used to be taken for one that
    -- can't say when its own camera shows, and the camera didn't stand aside for cutscenes until the next car.)
    if ok and g == false and not S.askedOut then
      S.askSince = S.askSince or now
      if now - S.askSince < 1500 then
        S.camWait = now + 50
        return false
      end
    end
    S.askedOut = S.askSince ~= nil
    S.gameplayBefore = ok and g == true
  end
  S.camWait, S.yielded = nil, false
  return true
end

-- The in-car view (cam_inside). His ask, Dec 22: Assetto Corsa's NeckFX, "an inside drift camera where it swings left
-- and right", with "similar options as neck FX in its own sub category". All of the movement is the plugin's: it puts
-- the game in first person and moves the game's own camera on every frame drawn, so there is no script camera here and
-- nothing to blend. This side says when it is wanted, whether the head may turn, and the menu's options
-- ("viceshift:neck", five times a second: the plugin gives the view back when it hears nothing for a second), and
-- keeps the drift camera out of its way. The plugin answers "viceshift:view": can it, and is the game in first person.
-- When it can't (another game build, another mod on that camera), or the game stays in third person for WAIT ms, the
-- drift camera is back as if the switch were off, and the player is told why, once.
-- the views: the menu's name, the settings that move each, and the plugin's number for it
HAND.VIEWS = {{"Driver's seat", "neck_seat_height", "neck_seat_forward", 0},
  {"Hood", "neck_hood_height", "neck_hood_forward", 1}, {"Bumper", "neck_bumper_height", "neck_bumper_forward", 2}}
-- Ready-made settings for the in-car view, from the calmest to the keenest (his word, Dec 23: "a slider system that
-- you can change between presets, and it has like a racing mode, a drifting mode, because ... you don't want the full
-- sensitivity of drifting in the in-view camera when you're racing ... as many categories as you think are needed to
-- cover all the ranges"). Each is every setting of the Following page and the head's four shares; the view and its
-- place are left alone. Standard is NeckFX's own values, the mod's defaults. The others are worked out from what
-- each setting does, not measured in the game: the racing ones take the slide look and the body's movement down
-- (sim racers halve the g-force movement so a braking zone doesn't nod the view), the drifting ones follow the slide
-- from its first moment and two to four times as fast as NeckFX, whose half second behind is what he saw as "the
-- camera is not going as fast as the actual drift is happening".
HAND.PRESET_KEYS = {"neck_slide", "neck_slide_amount", "neck_slide_speed", "neck_slide_from", "neck_track",
  "neck_track_amount", "neck_track_speed", "neck_track_distance", "neck_steering", "neck_steer_speed", "neck_lean",
  "neck_tilt", "neck_push", "neck_bumps"}
HAND.PRESETS = {
  -- name,          slide: amount, speed, from;  track: amount, speed, metres;  steering, speed;  lean, tilt, push,
  -- bumps
  {"Steady",        false, 0.5, 1, 1,     false, 0.7, 1, 20,     0, 1,      0, 0, 0, 0},
  {"Race",          true, 0.3, 1, 1.5,    true, 0.5, 1, 20,      0.7, 1,    0.5, 0.25, 0.5, 0.5},
  {"Standard",      true, 0.5, 1, 1,      true, 0.7, 1, 20,      0.7, 1,    1, 1, 1, 1},
  {"Rally",         true, 0.6, 1.5, 0.75, true, 0.6, 1.5, 15,    0.7, 1,    0.75, 0.5, 0.75, 1.5},
  {"Drift",         true, 0.8, 2.5, 0.5,  false, 0.7, 1, 20,     1, 1.5,    1, 0.75, 1, 1},
  {"Drift, sharp",  true, 1, 4, 0,        false, 0.7, 1, 20,     1.2, 2,    1, 1, 1, 1},
}
HAND.PRESET_TIPS = {
  {"Preset: Steady", "A fixed view: nothing turns or moves"},
  {"Preset: Race", "Calm: a little look into the bend, little movement"},
  {"Preset: Standard", "NeckFX's own values"},
  {"Preset: Rally", "Quicker, looks into slides and bends, more bumps"},
  {"Preset: Drift, sharp", "The fastest and furthest look into a slide"},
  {"Preset: Drift", "Follows the slide fast and far, and the wheels"},
  {"Reset presets", "Every preset back to its built-in values"},
  {"Sure? Press again", "Your own preset values will be lost"},
}
-- Each preset keeps what the player changed in it (his word, Dec 23, 1:06 AM: "maybe the user can save their own
-- preferred settings on the category they've selected, and then they can be like a restart all to default. At the
-- bottom just in case they fuck their saves ... I just made the rally a little better, for rallying, but you know
-- you should be able to save it"). One preset is the chosen one (sel); the settings in force are its values. A
-- setting of the Following or Head pages that is moved is kept as that preset's own (own[its name], only what
-- differs from the built-in), in the store under "presets"; going to another preset and back brings it back.
-- Before, a changed setting made the preset "Custom", and the next move of the slider lost it.
HAND.PRE = {own = {}, sel = 3, SURE = 3000}
HAND.PRESET_KEY = {}
for k, key in ipairs(HAND.PRESET_KEYS) do HAND.PRESET_KEY[key] = k end
function HAND.presetSame(a, b)
  if type(b) == "boolean" then return a == b end
  return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.004
end
-- A preset's value for its k-th setting: the player's own, else the built-in
function HAND.presetValue(i, k)
  local p = HAND.PRESETS[i]
  local own = HAND.PRE.own[p[1]]
  if own and own[HAND.PRESET_KEYS[k]] ~= nil then return own[HAND.PRESET_KEYS[k]] end
  return p[k + 1]
end
function HAND.presetSave()
  local own, any = {}, false
  for name, t in pairs(HAND.PRE.own) do own[name], any = t, true end
  vh.store.set("presets", {sel = HAND.PRESETS[HAND.PRE.sel][1], own = any and own or nil})
end
-- The settings in force are the chosen preset's: what differs from its built-in values is the player's own.
-- Says whether that changed anything (then it is kept).
function HAND.presetOwn()
  local P = HAND.PRE
  local p = HAND.PRESETS[P.sel]
  local mine, any, was = {}, false, P.own[p[1]]
  local changed = false
  for k, key in ipairs(HAND.PRESET_KEYS) do
    if not HAND.presetSame(cfg[key], p[k + 1]) then mine[key], any = cfg[key], true end
    if (was and was[key]) ~= mine[key] then changed = true end
  end
  P.own[p[1]] = any and mine or nil
  if changed then HAND.presetSave() end
  return changed
end
-- At the start, and after Reset to config.lua: what is kept, read with care (a store written by hand or by an older
-- version), and the chosen preset. None chosen yet (the first run of this version): the built-in the settings are,
-- else the nearest one, which takes them as its own (his Rally of Dec 23, made while it still said "Custom").
function HAND.presetLoad()
  local P = HAND.PRE
  P.own, P.sel, P.sure = {}, nil, nil
  local t = vh.store.get("presets", nil)
  for i, p in ipairs(HAND.PRESETS) do
    if type(t) == "table" and t.sel == p[1] then P.sel = i end
    local o = type(t) == "table" and type(t.own) == "table" and t.own[p[1]]
    if type(o) == "table" then
      local mine = {}
      for k, key in ipairs(HAND.PRESET_KEYS) do
        local v, r = o[key], RANGES[key]
        if type(v) == "boolean" and type(p[k + 1]) == "boolean" then
          mine[key] = v
        elseif type(v) == "number" and v == v and type(p[k + 1]) == "number" then
          mine[key] = r and clamp(v, r[1], r[2]) or v
        end
      end
      if next(mine) then P.own[p[1]] = mine end
    end
  end
  if not P.sel then
    local least
    for i, p in ipairs(HAND.PRESETS) do
      local n = 0
      for k, key in ipairs(HAND.PRESET_KEYS) do
        if not HAND.presetSame(cfg[key], p[k + 1]) then n = n + 1 end
      end
      if not least or n < least then P.sel, least = i, n end
    end
  end
  HAND.presetOwn()
end
function HAND.presetSet(i)
  if not HAND.PRESETS[i] then return end
  HAND.PRE.sel = i
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  for k, key in ipairs(HAND.PRESET_KEYS) do
    local v = HAND.presetValue(i, k)
    cfg[key], t[key] = v, v
  end
  vh.store.set("menu", t)
  HAND.presetSave()
end
-- Every preset back to its built-in values; the chosen one stays the chosen one
function HAND.presetReset()
  HAND.PRE.own, HAND.PRE.sure = {}, nil
  HAND.presetSet(HAND.PRE.sel)
end
HAND.presetLoad()
-- leftAt: the view was given back then, and the plugin hasn't said yet that the game is in third person again
HAND.IN = {WAIT = 4000, LEAVE = 1000}
function HAND.insideTick(now)
  local I = HAND.IN
  if not I.want then
    if I.since then
      I.since = nil
      vh.emit("viceshift:neck", {["in"] = 0, look = 0})
    end
    return
  end
  if not I.since then I.since, I.sentAt, I.goodAt, I.ok, I.first, I.why = now, nil, nil, nil, nil, nil end
  -- the head doesn't turn with the phone out, or while the player aims (the game may call a weapon merely held at the
  -- wheel "aimed": with a pad, it is aimed only with L1 or R1 held, and L1 may be the clutch)
  local look = 1
  if HAND.phoneOpen() then
    look = 0
  else
    local pad = HAS.pad and HAND.pad() or nil
    if not pad or pad.rb == true or (pad.lb == true and not (cfg.clutch and cfg.pad_clutch == "lb")) then
      local player = try("PLAYER::GET_PLAYER_INDEX")
      if player and try("PLAYER::IS_PLAYER_FREE_AIMING", player) == true then look = 0 end
    end
  end
  if look ~= I.look or not I.sentAt or now - I.sentAt >= 200 then
    I.look, I.sentAt = look, now
    local view = HAND.VIEWS[cfg.neck_view] or HAND.VIEWS[1]
    vh.emit("viceshift:neck", {["in"] = 1, look = look, slide = cfg.neck_slide and cfg.neck_slide_amount or 0,
      track = cfg.neck_track and cfg.neck_track_amount or 0, steer = cfg.neck_track and 0 or cfg.neck_steering,
      far = cfg.neck_track_distance, lean = cfg.neck_lean, tilt = cfg.neck_tilt, push = cfg.neck_push,
      bumps = cfg.neck_bumps, up = cfg[view[2]], fwd = cfg[view[3]], view = view[4],
      sspeed = cfg.neck_slide_speed, from = cfg.neck_slide_from, tspeed = cfg.neck_track_speed,
      stspeed = cfg.neck_steer_speed})
  end
  if I.ok and I.first then
    I.goodAt, I.told = now, nil
  elseif not I.told and now - (I.goodAt or I.since) >= I.WAIT then
    I.told = I.why or (I.ok and "the game stays in third person") or
      (not S.plugin and "ViceShift.asi is missing") or
      (S.pluginInfo and S.pluginInfo.inside ~= true and "this ViceShift.asi is older than the script: update it") or
      "ViceShift.asi doesn't answer"
    vh.log(TAG .. ": the in-car view isn't there: " .. I.told)
    vh.notify(TAG .. ": no in-car view: " .. I.told)
  end
end
-- Is the view the in-car one now (or about to be), so that the drift camera keeps out of the way?
function HAND.inside(now)
  local I = HAND.IN
  if I.leftAt then
    if now >= I.leftAt and now - I.leftAt < I.LEAVE then return true end
    I.leftAt = nil
  end
  return I.want and I.since ~= nil and I.ok == true and (I.first or now - (I.goodAt or I.since) < I.WAIT)
end

-- ---- the one camera ---------------------------------------------------------------------------------------------
-- With ViceShift.asi (its hello says "rule") the drift camera is one camera: the game's own third-person camera,
-- which the plugin places on every frame the game draws. His "Build it" (Dec 23, 12:15 AM) on the research's finding:
-- every chase camera looked at moves one camera every drawn frame and none blends, while this mod's two script
-- cameras are blended by the game and each blend ends a few milliseconds off its frame, which is the twitch that
-- was left in slow driving.
-- And the plugin works the view out itself, with the rule below, number for number (the swing, the hold, the ease,
-- the spring): his word (Dec 23, 1:51 AM) after the in-car view, which the plugin works out on every drawn frame:
-- "it has to be like the current perfect chase cam by just using the neck effects physics for complete smoothness".
-- This side is run on fewer and less even frames than the game draws, so a view worked out here has to be carried
-- over the frames in between; worked out there, from the car's place on every frame, nothing has to be. This side
-- says on each of its frames ("viceshift:chase") the rule's numbers (the menu's, the Developer page's), the
-- distance, the height, the road's slope, the lens, a held look, and its own swing, which it goes on working out
-- as ever: the plugin's begins there (the first frame, after a break, after a respawn: "anew" counts those).
-- There are no script cameras, no blends and no changes of camera kind. Same angle, distance and height: the plugin
-- puts the camera where ringOffset puts a camera steady in the world, looking where POINT_CAM_AT_ENTITY looks.
-- The plugin answers twice a second ("viceshift:chased"). When it can't (another game build, another mod on that
-- camera), doesn't answer, or says for two seconds that it placed no frame while the game's own camera shows, the
-- two blended script cameras are used as before, until the plugin says hello again; the log says why. cam_one =
-- false (config only) keeps them too, and so does the Developer page's "Classic chase cam" switch, ticked
-- (HAND.ONE.off): the two cameras are the camera as it was, kept as it is (his word: "let's keep the original one").
-- (The first one camera, Dec 23, had this side's own swing carried on by the plugin between this side's frames,
-- "yaw" and "rate". His word, 1:52 AM: "Remove one cam chase cam from the next update. And just store it in the
-- background for us now." The plugin still does that for a word without "rule"; this side no longer asks for it.)
-- (A time in which this side wasn't run is no silence of the plugin's: the pause menu, the map, the game out of
-- front. It heard nothing then and said nothing. His first drive on the one camera, Dec 23, 1:38 AM: back from 9.6 s
-- in the pause menu's Options the first frame found the last answer ten seconds old, "ViceShift.asi doesn't
-- answer", and the rest of that drive was on the two cameras. After a gap of HAND.ONE.GAP the answer is waited for
-- anew; 400 ms is where the plugin lets go of the camera for want of a word from here.)
HAND.ONE = {WAIT = 2000, GAP = 400}
function HAND.oneOk()
  local O = HAND.ONE
  return cfg.cam_one ~= false and not O.off and not O.bad and S.pluginInfo ~= nil and S.pluginInfo.rule == true
end
-- SW: the swing (its yaw and turning speed); SNAP: a held look's angle, or nil. True: this frame is the one camera's.
function HAND.one(now, sw, snap)
  local O = HAND.ONE
  if not HAND.oneOk() then
    if not S.one then return false end
    camOff()  -- (the swing starts anew for the script cameras, on the next frame)
    return true
  end
  if S.ring or S.cam or S.prop then  -- script cameras from before the plugin said hello: gone first
    camOff()
    return true
  end
  if not S.one then
    S.one, O.since, O.heard, O.idle, O.why = true, now, nil, 0, nil
    if not O.said then
      O.said = true
      vh.log(TAG .. ": the drift camera is the game's own camera, placed by ViceShift.asi on every frame drawn, " ..
        "its view worked out there on every frame too")
    end
  elseif now - (O.ran or now) > O.GAP then  -- (this side wasn't run: the plugin is waited for anew)
    O.since, O.heard, O.idle = now, nil, 0
  end
  O.ran = now
  local G = cfg.cam_follow_road and S.grade or nil
  if sw ~= O.sw then O.sw, O.anew = sw, (O.anew or 0) % 1000 + 1 end  -- (this side's swing begun anew)
  local m = O.word  -- (one table, filled anew on every frame)
  if not m then
    m = {on = 1, rule = 1}
    O.word = m
  end
  m.yaw, m.rate, m.look, m.anew = wrap(sw.y + (snap or 0)), sw.v, snap or 0, O.anew
  m.dist, m.height, m.aim, m.fov = cfg.cam_distance, camH(), aimAt().z, cfg.cam_fov
  m.gx, m.gy, m.tvx, m.tvy = G and G.x or 0, G and G.y or 0, S.tvx or 0, S.tvy or 0
  -- the rule's numbers, as they are now (chasefx.h has the same ones as built)
  m.swing, m.lag, m.ease, m.far = cfg.cam_swing, cfg.cam_lag, HAND.EASE_AIM, HAND.FAR
  m.dead, m.din, m.still, m.quiet = HAND.DEAD, HAND.DEAD_IN, HAND.DEAD_STILL, HAND.DEAD_QUIET
  m.turn, m.dslide, m.straight, m.doff = HAND.DEAD_TURN, HAND.DEAD_SLIDE, HAND.DEAD_STRAIGHT, HAND.DEAD_OFF
  vh.emit("viceshift:chase", m)
  local why = O.why
  if not why and now - O.since >= O.WAIT then
    if not O.heard or now - O.heard > 1500 then
      why = "ViceShift.asi doesn't answer"
    elseif O.idle >= 4 then
      -- (no frame placed for two seconds. Another camera of the game's showing, a cutscene, is no fault)
      local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
      if ok and g == false then
        O.idle = 0
      else
        why = string.format("the game's own camera wasn't reached: %s of its frames seen, %s too far off",
          tostring(O.calls or "?"), tostring(O.far or "?"))
      end
    end
  end
  if why then
    O.bad = why
    vh.log(TAG .. ": the one camera can't be used (" .. why .. "): the drift camera is the two blended cameras, as " ..
      "before")
    camOff()
  end
  return true
end

local function camTick(car, pos, fv, dt, pad, now)
  if not (cfg.drift_cam and not cfg.race and S.camOk and pos and fv) then  -- race mode keeps the game's camera
    if S.cam or S.prop or S.one then camOff() end
    return
  end
  -- The phone (its map, its camera) and the game's wheel (L1 held, unless L1 is the clutch: weapons, healing,
  -- outfits) want the game's own camera: stand aside while they're open, back once they close.
  local wheel = pad and pad.lb == true and not (cfg.clutch and cfg.pad_clutch == "lb") and not HAND.spawnHeld(pad)
                and not S.nav  -- (in the game's Quick Navigation L1 is no wheel: HAND.navTick)
  if wheel then S.wheelSince = S.wheelSince or now else S.wheelSince = nil end
  local phone = HAND.phoneOpen()
  if phone or (S.wheelSince and now - S.wheelSince >= 150) then
    if S.cam or S.prop or S.ring or S.one then
      camOff()
      if phone and not S.phoneSaid then
        S.phoneSaid = true
        vh.log(TAG .. ": the phone is open: the drift camera stands aside until it closes")
      end
    end
    S.phoneAside = true
    return
  elseif S.phoneAside then
    S.phoneAside, S.camWait = false, nil  -- straight back
  end
  local fl = math.sqrt(fv.x * fv.x + fv.y * fv.y)
  if fl < 0.1 then return end
  local fx, fy = fv.x / fl, fv.y / fl
  local nose = math.atan(fy, fx)
  if S.prevNose and dt > 0 then  -- how fast the nose turns
    local rate = clamp(wrap(nose - S.prevNose) / dt, -6, 6)
    local was = S.noseRate or 0
    S.noseRate = was + (rate - was) * math.min(1, dt * 10)
    -- and how fast that changes (a turn beginning or ending), for telling where the nose will be when a blend ends
    S.noseAcc = (S.noseAcc or 0) + (clamp((S.noseRate - was) / dt, -4, 4) - (S.noseAcc or 0)) * math.min(1, dt * 6)
  end
  S.prevNose = nose
  HAND.seen(nose)
  local target = (swingTarget(nose, S.vx, S.vy))
  if not S.camYaw then S.camYaw = target end
  S.camYaw = wrap(S.camYaw + wrap(target - S.camYaw) * (1 - math.exp(-dt * cfg.cam_lag)))
  -- The right stick looks straight left or right, with a cut there and back, as R3 looks behind: his word (Dec 21,
  -- 1:08 AM): "the side views are like too slow and too choppy ... can we just make like a right or a left with no
  -- gradual transition? ... The same way that it's like a backwards where you just click and it's back." Pushed
  -- past HAND.SIDE_IN it looks to that side, back under HAND.SIDE_OUT (so a stick held near the line doesn't flicker).
  local sx = pad and not S.navLook and pad.rx or 0  -- (an arrow held: the stick is the game's, HAND.navTick)
  if math.abs(sx) >= HAND.SIDE_IN then
    S.side = sx > 0 and -1 or 1  -- (stick left shows the left side: his word, 1:12 AM, "left go left, right go right")
  elseif math.abs(sx) < HAND.SIDE_OUT then
    S.side = 0
  end
  local rx = 0  -- (the gradual look of before is gone: the look below stays at 0)
  -- The look goes to where the stick asks at a steady HAND.LOOK_RATE, as an angle of its own that is never wrapped:
  -- added to the aim at once it was a jump of up to 126 degrees, which the swing's spring took at its hardest (the
  -- view went 152, 80, 20 degrees a second from blend to blend in his recording of Dec 20, 10:22 PM), and a flick
  -- from full left to full right was a jump of 252: the short way between the two is round the front of the car,
  -- and the view whipped that way at 600 degrees a second and back at 1000.
  local lookWas = S.lookAt or 0
  S.lookAt = lookWas + clamp(rx * 2.2 - lookWas, -HAND.LOOK_RATE * dt, HAND.LOOK_RATE * dt)
  -- (and for a while after a look the blends may aim as far round as it went: the swing comes back behind it)
  S.lookReach = math.max(math.abs(S.lookAt), (S.lookReach or 0) - dt)
  local look = S.camYaw + S.lookAt
  local dx, dy = math.cos(look), math.sin(look)
  local back = cfg.cam_distance
  local W = {x = -dx * back, y = -dy * back, z = camH()}  -- where the camera sits from the car, world axes
  local L = {x = W.x * fy - W.y * fx, y = W.x * fx + W.y * fy, z = W.z}  -- in the car's axes (x right, y ahead)
  local at = {x = pos.x + W.x, y = pos.y + W.y, z = pos.z + W.z}
  if cfg.cam_method == "blend" then
    if not (S.ring or S.one) and not camAllowed(now) then return end
    -- where to look from (from a quick travel estimate: the spring smooths it), the right stick added
    local tw, slide, own = swingTarget(nose, S.tvx, S.tvy)
    local twRate = (S.noseRate or 0) * own  -- how fast the aim turns on while a blend runs
    tw, twRate = HAND.dead(tw, twRate, dt,
      math.abs(slide) < HAND.DEAD_SLIDE and math.abs(S.noseRate or 0) < HAND.DEAD_TURN)
    tw = wrap(tw + S.lookAt)
    local k = cfg.cam_lag
    -- Reversing on purpose (from a stop, with the brake / reverse held, the car not spinning), the camera turns round
    -- to look where the car goes, as a reversing camera would, and back once it drives forwards. Knocked backwards by a
    -- hit, or spinning, it doesn't. R3 held looks the other way, from in front of the car as the game's own camera
    -- does. Each is a cut there and back (a blend would pass the camera through the car).
    local tv = math.sqrt(S.tvx * S.tvx + S.tvy * S.tvy)
    local along = tv > 0.01 and (S.tvx * fx + S.tvy * fy) / tv or 0
    if tv < 1.0 then  -- a stop: under 1 m/s for a quarter of a second (a hit passes through 0 far quicker)
      S.stillSince = S.stillSince or now
      if now - S.stillSince >= 250 then S.stopped = now end
    else
      S.stillSince = nil
    end
    if S.autoBack then
      if along > 0.3 and tv > 1 then S.autoBack, S.backSince = false, nil end
    elseif along < -0.7 and tv > 1.0 and tv < 11 and math.abs(S.noseRate or 0) < 1.0 and S.stopped and
           (S.backSince or now) - S.stopped < 2500 and
           ((pad and (pad.lt or 0) > 0.3) or try("PAD::IS_CONTROL_PRESSED", 0, INPUT_BRAKE) == true) then
      S.backSince = S.backSince or now
      if HAND.AUTO_BACK and now - S.backSince >= 300 then S.autoBack = true end
    else
      S.backSince = nil
    end
    -- (not the menu's R3, nor with an arrow held: HAND.navTick)
    local behind = (pad and pad.rs == true and not S.comboSince and not S.navLook or false) ~= (S.autoBack == true)
    -- where a held look points, from the nose: behind wins over a side
    local snap = behind and math.pi or (S.side or 0) ~= 0 and S.side * HAND.SIDE or nil
    local cut = snap ~= S.snap or S.spawnCut == true
    S.spawnCut = nil
    S.snap = snap
    -- A look is a flip of the view, not another camera: the camera that shows goes on as it does in driving (the
    -- swing, the hold, its kind: steady in the world, or carried with the car in a donut), and the look is an angle
    -- added to where it looks from, there with a cut and back with a cut to where the view has got to meanwhile. His
    -- word (Dec 21, 1:51 AM): "the default cam view that comes with the game ... there's no switches from the camera
    -- even when you look in reverse ... We need to flip views. We need to no switches at any point." (Till then a
    -- look went over to a camera carried rigid on the car and back: two changes of camera kind a look, and a view
    -- that nodded with the body on rough ground.)
    behind = snap ~= nil  -- (from here on: a held look of either kind)
    local sw = S.swing
    -- At drift speeds the aim is eased into the spring (a first-order lag of an eighth of a second), so a swing into,
    -- out of or across a slide starts and ends softly instead of jumping to its full turning speed: smoother to the
    -- eye, hardly later. Not at a crawl, where the aim is the nose itself: no lag is added there.
    local raw = tw
    if not (S.ring or S.one) or not sw or not S.easedAim then
      S.easedAim = tw
    else
      S.easedAim = wrap(S.easedAim + wrap(tw - S.easedAim) * (1 - math.exp(-dt * HAND.EASE_AIM)))
    end
    local ease = clamp((tv - 4) / 8, 0, 1)
    ease = ease * ease * (3 - 2 * ease)
    tw = wrap(tw + wrap(S.easedAim - tw) * ease)
    if not (S.ring or S.one) or not sw then
      sw = {y = tw, v = 0}
      S.swing = sw
    else
      sw.y, sw.v = spring(sw.y, sw.v, tw, k, dt)
      local far = wrap(tw - sw.y)  -- (HAND.FAR: carried along from there)
      if math.abs(far) > HAND.FAR then sw.y = wrap(tw - (far > 0 and HAND.FAR or -HAND.FAR)) end
    end
    -- the one camera (HAND.one): the view goes to the plugin, and nothing below is needed
    if HAND.one(now, sw, snap) then
      -- (the record, cam_debug, as with the script cameras: what the mod asked for on this tick, and what the game
      -- showed. There is no script camera and no blend: cam_x/cam_y are empty, moved and blend_ms are 0)
      if cfg.cam_debug and S.one then
        local view = wrap(sw.y + (snap or 0))
        local ox, oy = -cfg.cam_distance * math.cos(view), -cfg.cam_distance * math.sin(view)
        camRecord(now, dt, pos, fx, fy, {x = ox * fy - oy * fx, y = ox * fx + oy * fy}, false, rx,
          {nose = nose, tw = tw, y = sw.y, aim = view, raw = raw, rigid = false, tv = tv, ms = 0, look = snap})
      end
      return
    end
    -- Below about 30 km/h the camera is carried in whichever frame its aim moves least in: turning with the car
    -- through a slow turn, a donut or at a crawl (the game carries it every frame it draws, whether the mod ran on
    -- that frame or not; the body's lean is taken out as it is attached: levelOffset); steady in the world where the
    -- car turns under the aim, and always at drift speeds. cam_ride_with_car = false (config only) keeps it steady
    -- in the world throughout.
    local wr, rr = math.abs(sw.v), math.abs(sw.v - (S.noseRate or 0))
    if not cfg.cam_ride_with_car then
      S.carFrame = false
    else
      HAND.kind(tv, slide, wr, rr, dt, pad)
    end
    local rigid = S.carFrame == true
    -- The other kind of camera than the one that shows is wanted. A blend between the two kinds bows by the nose's
    -- turn while it runs (the one camera is carried round, the other isn't), so the change is made where the nose
    -- hardly turns: an ordinary short blend then (SOFT), with nothing to see. The rule above asks for the change early
    -- for that: as a slide or a turn begins, and once the car goes straight. Where the nose turns faster (a slide
    -- started in a slow corner, a corner taken up briskly) the change is the hand-over to the spare camera (HAND:
    -- the kind wanted; the blends go on in the kind that shows until then: HAND.over).
    local hand, soft
    do
      local R0 = S.ring
      local kind = R0 and R0.rel[R0.active]
      local want = rigid or (R0 and R0.carAxes) or false
      if R0 and (cut or behind) then
        rigid = kind  -- (no change of kind in a look: it waits until the look is over)
      elseif R0 and want ~= kind then
        local ahead = HAND.turn(HAND.PREP * S.frameMs)  -- the nose over the frames such a blend takes
        local nr = math.max(math.abs(S.noseRate or 0), ahead and math.abs(ahead) / (HAND.PREP * S.frameMs / 1000) or 0)
        if nr <= HAND.SOFT then
          soft = true
        elseif not (R0.handFail and S.clock - R0.handFail < 500) then
          hand, rigid = want, kind
        end
      end
    end
    -- The blend's length: a whole number of frames, about HAND.BLEND_MS, fewer while the view turns fast (in the
    -- frame it is carried in), so that no blend's straight line cuts more than HAND.BLEND_ARC off the circle round the
    -- car.
    local frames = math.floor(HAND.BLEND_MS / S.frameMs + 0.5)
    local turn = (rigid and rr or wr) * S.frameMs / 1000
    if turn * frames > HAND.BLEND_ARC then frames = math.floor(HAND.BLEND_ARC / turn) end
    -- A blend turns the view at one speed from end to end, and nothing new shows until it has ended: so while
    -- the view turns slowly (resting behind the car, settling back there) the blends are short, as short as three
    -- frames at a standstill, and a swing starts within a few frames and builds up in small steps instead of
    -- waiting out a long blend and then jumping to speed. The faster the view turns the longer they get (every
    -- handover risks a frame's hiccup, the bigger the faster the view turns), to the full length at HAND.BLEND_FULL.
    -- For a camera carried with the car too (by how fast the view turns round the car): a slide that starts while
    -- it rides must not wait out a long blend aimed by where the nose was going before (the view was dragged round
    -- with the nose by 7 degrees and snapped back, in the stand-in).
    if frames > 3 then
      frames = math.min(frames, math.floor(3 + (frames - 3) * clamp((rigid and rr or wr) / HAND.BLEND_FULL, 0, 1)))
    end
    -- A blend carried with the car ends where the nose is expected to be, and the camera goes there with the nose
    -- as it really turns: while the nose's turning speeds up or slows down the view is dragged along with it and
    -- then catches up (a donut changing direction on the stand-in: the view fell to 9 degrees a second and jumped
    -- to 218). So such a blend is no longer than the nose's turn stays foreseeable to HAND.ACC_ERR: short in a spin
    -- that swells or ebbs, as long as ever in a steady one.
    if rigid and frames > 3 then
      local accN = math.abs(S.noseAcc or 0)
      if accN > 1e-3 then
        frames = math.max(3, math.min(frames, math.floor(math.sqrt(2 * HAND.ACC_ERR / accN) * 1000 / S.frameMs)))
      end
    end
    -- A blend from a camera carried round with the car to one steady in the world (or back) bows out by the nose's
    -- turn over a quarter of its length: such a blend is short enough to bow no more than BLEND_BOW, but never
    -- shorter than three frames (HAND.FRAMES: the game draws a change of kind made in a frame as a camera cut).
    local R0, least, per = S.ring, 3, S.frameMs
    if R0 and (rigid or R0.carAxes) ~= R0.rel[R0.active] then
      per = HAND.per()  -- (HAND.len)
      local bow = math.abs(S.noseRate or 0) * S.frameMs / 4000
      if bow * frames > BLEND_BOW then frames = math.max(HAND.FRAMES, math.floor(BLEND_BOW / bow)) end
      if soft then frames, least = clamp(frames, HAND.PREP, HAND.SOFT_LEN), HAND.PREP end
    end
    if hand ~= nil then frames, least = HAND.PREP, HAND.PREP end
    local ms = math.floor(clamp(frames, least, 24) * per + 0.5)
    -- the blend aims where the spring will be when it ends, kept within reach of the nose (the nose then, where the
    -- camera turns with the car)
    -- (the nose's turning speed is a tenth of a second behind, being smoothed: HAND.NOSE_LAG makes that up)
    local T = ms / 1000
    local acc = S.noseAcc or 0
    acc = acc - clamp(acc, -NOSE_ACC_MIN, NOSE_ACC_MIN)  -- (less than this is as likely the estimate's own noise)
    local noseEnd = wrap(nose + (S.noseRate or 0) * T + acc * T * (HAND.NOSE_LAG + T / 2))
    local aim
    if not cut and S.ring and not blendDue() then
      aim = sw.y  -- no blend starts this frame: nothing to aim
    else
      aim = swingAhead(sw, S.easedAim, raw, ease, k, ms / 1000, twRate, rx * 2.2 - S.lookAt)
      local reach = math.max(1.4, S.lookReach + 0.3)
      local around = (rigid or (S.ring and S.ring.carAxes)) and noseEnd or nose
      aim = wrap(around + clamp(wrap(aim - around), -reach, reach))
      -- a change of kind starts from where the view is, not from where the swing is: what lies between is taken up
      -- over HAND.EASE_MS, without a step in the view's turning at either end
      -- (nor at another turning speed than the view's: where frames the mod wasn't run on let the nose carry the
      -- view off, the first blend of the change snapped it back at 120 degrees a second, in the stand-in)
      -- (so too where the short blends before a hand-over were left standing by such frames)
      if R0 and (soft or (hand ~= nil and (not S.handEase or S.clock - R0.endAt > 1.5 * S.frameMs))) then
        local a, f = R0.active, R0.from
        local view = R0.rel[a] and wrap(nose + R0.phi[a]) or R0.yaw[a]
        local rate = R0.rel[a] and (S.noseRate or 0) or 0
        if f ~= a and R0.rel[f] == R0.rel[a] and S.clock - R0.endAt < 1.5 * S.frameMs then
          rate = rate + wrap(R0.rel[a] and R0.phi[a] - R0.phi[f] or R0.yaw[a] - R0.yaw[f]) / R0.dur * 1000
        end
        S.handEase = {off = wrap(view - sw.y), rate = clamp(rate - sw.v, -HAND.EASE_RATE, HAND.EASE_RATE), at = S.clock}
      end
      local e = S.handEase
      local held = 0  -- what the ease holds the view off the swing by as this blend starts
      if e then
        local u = clamp((S.clock + ms - e.at) / HAND.EASE_MS, 0, 1)
        if u >= 1 or behind or cut then
          S.handEase = nil
        else
          aim = wrap(aim + e.off * (1 - u * u * (3 - 2 * u)) + e.rate * HAND.EASE_MS / 1000 * u * (1 - u) * (1 - u))
          u = clamp((S.clock - e.at) / HAND.EASE_MS, 0, 1)
          held = e.off * (1 - u * u * (3 - 2 * u)) + e.rate * HAND.EASE_MS / 1000 * u * (1 - u) * (1 - u)
        end
      elseif R0 and not cut and not rigid and not R0.rel[R0.active] and not R0.carAxes and hand == nil and not soft then
        aim = wrap(aim + HAND.behindBy(sw, ms))
      end
      -- (and no hurrying for a camera carried with the car: HAND.behindBy. Not with cam_third's camera in between,
      -- where a blend starts before the last has ended and the view isn't at its end)
      if R0 and not cut and rigid and R0.rel[R0.active] and not R0.carAxes and hand == nil and not R0.cams[3] then
        aim = wrap(aim + HAND.behindBy(sw, ms, nose, held))
      end
    end
    if snap then aim = wrap(aim + snap) end
    if S.ring and (cut or blendDue()) then S.ring.lookNext = snap or 0 end
    local blended = blendTick(car, aim, nose, noseEnd, now, rigid and rr < REST_SPEED * 3 or wr < REST_SPEED,
      rigid, cut, ms, pos, hand)
    ringAxesCheck(pos, nose)
    if not S.ring then return end
    -- (a camera made while a look is held looks from the side already: said here, or the look's angle was taken for
    -- lateness and made up, a side view 11 degrees off that crept back over a second)
    if S.ring.look == nil then S.ring.look = snap or 0 end
    HAND.spy(pos, tv)
    -- >>> dev
    HAND.kindSay(tv)
    -- <<< dev
    if S.camFov ~= cfg.cam_fov then  -- changed in the menu: once, on both
      for _, c in ipairs(HAND.cams()) do try("CAM::SET_CAM_FOV", c, cfg.cam_fov) end
      S.camFov = cfg.cam_fov
    end
    if cfg.cam_debug then
      local o = ringOffset(S.ring.yaw[S.ring.active], nose, S.ring.rel[S.ring.active])
      camRecord(now, dt, pos, fx, fy, {x = o.x * fy - o.y * fx, y = o.x * fx + o.y * fy}, blended, rx,
        {nose = nose, tw = tw, y = sw.y, aim = aim, raw = raw, rigid = rigid, tv = tv, ms = ms, look = snap})
    end
    if S.camCheckAt and now > S.camCheckAt then
      S.camCheckAt = nil  -- once: does the game say when this camera shows, and when its own does?
      S.renderKnown, S.renderAt = ringShowing() == true, now
      if S.gameplayKnown == nil and S.gameplayBefore then
        local gok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
        S.gameplayKnown = S.renderKnown and gok and g == false or false
      end
      vh.log(TAG .. ": drift camera showing; " .. (S.gameplayKnown and "cutscenes and other cameras are left alone"
        or "the game doesn't say when its own camera shows, so the camera can't stand aside for cutscenes"))
    elseif not S.camCheckAt and S.renderKnown and now - S.renderAt >= 500 then
      S.renderAt = now
      S.notShowing = ringShowing() == false and (S.notShowing or 0) + 1 or 0
      if S.notShowing >= 2 then  -- another camera took over (a cutscene, the phone's camera): stand aside
        S.notShowing = 0
        camOff(true)
        S.yielded, S.camWait = true, now + 1000
        vh.log(TAG .. ": another camera took over: the drift camera stands aside" ..
          (S.gameplayKnown and " until the game's own camera is back" or " until you next get in a car"))
      end
    end
    return
  end
  local swing = cfg.cam_method == "prop" and not S.propFailed
  if swing and S.prop then
    -- Stabilised: the camera's place is worked out in the world, level and with its height smoothed, so it doesn't
    -- copy the body's bumps, pitch and roll. The game moves an attached prop with the car one physics step late, so
    -- the place is predicted one frame ahead (the game's own frame time), then turned into the car's own axes.
    local ft = try("MISC::GET_FRAME_TIME")
    local tau = type(ft) == "number" and ft == ft and clamp(ft, 0.005, 0.05) or 0.024
    local px, py = pos.x + S.vx * tau, pos.y + S.vy * tau
    local wantZ = pos.z + camH()
    S.camZ = S.camZ and clamp(S.camZ + (wantZ - S.camZ) * (1 - math.exp(-dt * 6)), wantZ - 1.5, wantZ + 1.5) or wantZ
    at = {x = px + W.x, y = py + W.y, z = S.camZ}
    local local_ = try("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", car, at)
    if type(local_) == "table" and local_.x == local_.x then L = local_ end
  end
  if not S.cam and not camAllowed(now) then return end

  if swing then
    if not S.prop then return makeProp(pos) end
    -- the prop rides on the car where the camera should be; the camera rides on the prop and looks at the car
    local d = S.propL and math.abs(S.propL.x - L.x) + math.abs(S.propL.y - L.y) + math.abs(S.propL.z - L.z)
    local moved = not d or d > 0.01
    if moved then
      try("ENTITY::ATTACH_ENTITY_TO_ENTITY", S.prop, car, 0, L, {x = 0, y = 0, z = 0}, false, false, false, false, 2)
      S.propL = L
    end
    if cfg.cam_debug and S.cam then camRecord(now, dt, pos, fx, fy, L, moved, rx) end
    if not S.cam then
      if not newCam(car, at, S.prop) then return end
      vh.log(TAG .. ": drift camera on")
    end
  else
    if S.prop then propGone(S.prop) S.prop, S.propL = nil, nil end
    if not S.cam then
      if not newCam(car, at, car) then return end
      S.camFixed = {d = cfg.cam_distance, h = camH()}
      vh.log(TAG .. ": drift camera on (fixed behind the car, no swing)")
    elseif S.camFixed and (S.camFixed.d ~= cfg.cam_distance or S.camFixed.h ~= camH()) then
      try("CAM::ATTACH_CAM_TO_ENTITY", S.cam, car, {x = 0, y = -cfg.cam_distance, z = camH()}, true)
      S.camFixed = {d = cfg.cam_distance, h = camH()}  -- changed in the menu: once
    end
  end
  if S.camFov ~= cfg.cam_fov then  -- changed in the menu: once
    try("CAM::SET_CAM_FOV", S.cam, cfg.cam_fov)
    S.camFov = cfg.cam_fov
  end

  if S.camCheckAt and now > S.camCheckAt then
    S.camCheckAt = nil  -- once: is the camera where it should be, and does the game say when it shows?
    local cc = try("CAM::GET_CAM_COORD", S.cam)
    local want = swing and at or {x = pos.x - fx * cfg.cam_distance, y = pos.y - fy * cfg.cam_distance}
    local off = cc and math.sqrt((cc.x - want.x) ^ 2 + (cc.y - want.y) ^ 2)
    local ok, r = call("CAM::IS_CAM_RENDERING", S.cam)
    S.renderKnown, S.renderAt = ok and r == true, now
    if S.gameplayKnown == nil and S.gameplayBefore then  -- (not before: e.g. still loading; asked again next time)
      local gok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
      S.gameplayKnown = S.renderKnown and gok and g == false or false
    end
    vh.log(string.format("%s: drift camera %s m from where it should be; %s", TAG,
      off and string.format("%.1f", off) or "?", S.gameplayKnown and "cutscenes and other cameras are left alone" or
      "the game doesn't say when its own camera shows, so the camera can't stand aside for cutscenes"))
    if swing and off and off > 3 + S.speed * 0.1 then
      vh.log(TAG .. ": the prop doesn't carry the camera here: no swing")
      S.propFailed = true
      camOff()
      return
    end
  elseif not S.camCheckAt and S.renderKnown and now - S.renderAt >= 500 then
    -- only once this camera has been checked (a new camera doesn't show in its first frames), and twice in a row
    S.renderAt = now
    local ok, r = call("CAM::IS_CAM_RENDERING", S.cam)
    S.notShowing = ok and r == false and (S.notShowing or 0) + 1 or 0
    if S.notShowing >= 2 then  -- another camera took over (a cutscene, the phone's camera): stand aside
      S.notShowing = 0
      camOff(true)
      S.yielded, S.camWait = true, now + 1000
      vh.log(TAG .. ": another camera took over: the drift camera stands aside" ..
        (S.gameplayKnown and " until the game's own camera is back" or " until you next get in a car"))
    end
  end
end

-- What a reload left behind: a camera whose clean-up was refused, and props tagged as ours.
local function cleanLeftovers()
  local lo = vh.kept("leftovers")
  if lo then vh.keep("leftovers", false) end
  local cams = type(lo) == "table" and (type(lo.cam) == "table" and lo.cam or {lo.cam}) or {}
  local stopped = false
  for _, c in ipairs(cams) do
    if type(c) == "number" then
      local ok, exists = call("CAM::DOES_CAM_EXIST", c)
      if ok and exists then
        local rok, showing = call("CAM::IS_CAM_RENDERING", c)
        if not stopped and (not rok or showing ~= false) then
          call("CAM::RENDER_SCRIPT_CAMS", false, false, 0, true, false, 0)
          stopped = true
        end
        call("CAM::DESTROY_CAM", c, false)
      end
    end
  end
  if HAS.owned then
    local ok, list = pcall(vh.entities_owned, OWNER)
    if ok and type(list) == "table" then
      for _, e in ipairs(list) do propGone(e) end
    end
  end
end

-- ---- gears ---------------------------------------------------------------------------------------------------------

local function flash(kind, now)
  S.flash, S.flashAt, S.flashUntil = kind, now, now + (kind == "rev" and 700 or 250)
end

-- The top gear's limit on every car: 68.6 m/s, 247 km/h (the Elegy's own top speed, the car the feel was tuned on)
local GEAR_TOP = 68.6

-- The speed each gear tops out at (its rev limiter); the top gear has no limiter, so a faster car runs on past it.
local function gearTops(vmax, n)
  local t = {}
  for i = 1, n do t[i] = vmax * (i / n) ^ cfg.spacing end
  return t
end

-- The lowest gear with room above the speed: where the mod starts when it takes over a moving car.
local function bestGear(speed)
  for g = 1, S.n do if speed < S.tops[g] * 0.85 then return g end end
  return S.n
end

-- Motorbikes by name. The game's own word (IS_PED_ON_ANY_BIKE) is "no" for some of them: a Sanchez was set up as a
-- car here, with a car's gears and the key (his log, Dec 21, 2:22 AM: "sanchez, car, 6 gears"), and a Manchez and a
-- Sanchez in Vice Bike's rides. The list is Vice Bike's. (Here, not a local: the file is at Lua's 200 locals.)
HAND.MOTORBIKES = set({"akuma", "avarus", "bagger", "bati", "bati2", "bf400", "carbonrs", "chimera", "cliffhanger",
  "daemon", "daemon2", "defiler", "diablous", "diablous2", "double", "enduro", "esskey", "faggio", "faggio2",
  "faggio3", "fcr", "fcr2", "gargoyle", "hakuchou", "hakuchou2", "hexer", "innovation", "lectro", "manchez",
  "manchez2", "manchez3", "nemesis", "nightblade", "pcj", "powersurge", "ratbike", "reever", "rrocket", "ruffian",
  "sanchez", "sanchez2", "sanctus", "shinobi", "shotaro", "sovereign", "stryder", "thrust", "vader", "vindicator",
  "vortex", "wolfsbane", "zombiea", "zombieb"})

-- The mod's own gears over the car's own count N (the plugin's word: HAND.ownSaid).
function HAND.ownGears(n)
  if S.simN == n then return end
  S.simN = n
  S.tops = gearTops(S.vmax, n)
  -- (on the game's own gearbox the count shown is the game's already; the mod's gears wait behind it)
  if not HAND.NATIVE.live then S.n, S.gear, S.wantBest = n, clamp(S.gear, 1, n), true end
  local t = {}
  for i, top in ipairs(S.tops) do t[i] = string.format("%d", math.floor(top * 3.6 + 0.5)) end
  vh.log(string.format("%s: %s has %d gears of its own: top speeds %s km/h", TAG, S.name or "this car", n,
    table.concat(t, "/")))
end
-- The plugin's word about the car's gearbox (V, as it came), for the mod's own gears.
function HAND.ownSaid(v)
  local O, N = HAND.OWN, HAND.NATIVE
  if not (S.car and S.ready) then return end
  local n = v.ok == true and (N.count or 0) >= 2 and clamp(N.count, 2, 10) or nil
  if n then O.known[S.name or S.car] = n end  -- (kept whenever it is said: on the game's own gearbox too)
  local A = O.ask
  if not A or A.car ~= S.car then return end
  O.ask = nil
  if n then return HAND.ownGears(n) end
  -- no count for this car: the gears as set in the menu. A reason that isn't this car's (another game build,
  -- another mod on the game's gearbox) holds for every car: not asked again this run
  O.known[A.key] = false
  local why = tostring(v.why or "no gearbox found")
  if not why:find("this car", 1, true) then O.dead = true end
  vh.log(string.format("%s: %s's own gear count can't be read (%s): %d gears, as set in the menu", TAG,
    S.name or "this car", why, S.n))
end

local function setUp(car, me)
  local key = vh.model_key and vh.model_key(car)
  local name = key and vh.model_name and vh.model_name(key)
  S.name = name
  if cfg.cam_debug and name ~= S.recorded then REC, S.recorded = nil, name end  -- a new record for each car
  local driven = not (name and NOT_DRIVEN[name])
  S.camOk = driven
  S.skip = not driven or (name and (BICYCLES[name] or ELECTRIC[name] or SKIP[name])) or
           (not name and not cfg.unknown_models)
  S.bike = try("PED::IS_PED_ON_ANY_BIKE", me) == true or (name and (QUADS[name] or HAND.MOTORBIKES[name])) == true
  S.twoWheels = S.bike or (name and BICYCLES[name]) == true  -- what Vice Bike takes, when it runs
  local own = name and type(cfg.gears_by_model) == "table" and cfg.gears_by_model[name]
  local n = type(own) == "number" and own == own and math.floor(own) or (S.bike and cfg.bike_gears or cfg.gears)
  -- the car's own gear count (car_gears; a count set for the model in config.lua comes first): what the plugin
  -- said of this model before, else it is asked now, and the gears are spread again when it answers
  HAND.OWN.ask = nil
  if cfg.car_gears and type(own) ~= "number" and not S.skip and S.plugin ~= false then
    local known = HAND.OWN.known[name or car]
    if known then
      n = known
    elseif known == nil and not HAND.OWN.dead then
      HAND.OWN.ask = {car = car, key = name or car}
    end
  end
  S.n = clamp(n, 1, 10)
  S.simN = S.n
  -- every car gets the same gears, whatever its own top speed, so they all feel alike
  S.vmax = GEAR_TOP * cfg.top_speed_scale
  S.tops = gearTops(S.vmax, S.n)
  S.gear, S.rpm, S.limiting, S.cutUntil, S.prevPos, S.limCap = 1, IDLE, false, 0, nil, nil
  S.prevSpeed, S.accS, S.vx, S.vy, S.slipCos, S.reversing = nil, 0, 0, 0, 1, false
  S.noseAcc, S.grade, S.noseHist = nil, nil, nil
  S.tvx, S.tvy, S.prevNose, S.noseRate, S.autoBack, S.backSince, S.stillSince, S.stopped =
    0, 0, nil, 0, false, nil, nil, nil
  S.carFrame, S.easedAim = nil, nil
  S.enterTurn, S.spinSince, S.leftAt, S.straightAt = nil, nil, nil, nil
  S.calmAt, S.standAt, S.spinWant, S.earlySince = nil, nil, nil, nil
  S.ride, S.rideDone, S.rideAt = rideKnown(name), false, nil
  S.clutchIn, S.kickUntil = false, 0
  S.stallSince, S.launchSince, S.launchArmed, S.blipUntil = nil, nil, false, 0
  -- (the gears spread again from the menu, the engine off: it stays off, the key still to be turned)
  if not S.engineCut then S.stalled, S.keyOff, S.crankUntil = false, false, nil end
  S.launching, S.shock, S.hbSince, S.hbHeld, S.pushed, S.twisted = false, nil, nil, false, nil, false
  S.heading, S.turnAvg, S.turnJump, S.ebFrom, S.ebAsked, S.ebGot, S.ebMs = nil, 0, 0, nil, 0, 0, 0
  S.lfb, S.lfFrom, S.lfAsked, S.lfGot, S.lfMs, S.flungAt, S.spunAt = false, nil, 0, 0, 0, nil, nil
  S.wantUp, S.wantDown, S.wantBest = false, false, true  -- start in the gear that fits the speed
  S.ready = true
  -- the key: only for a car the player was seen getting into, never the one he sits in as the mod loads (a reload
  -- on a save would turn his engine off each time) or as its gears are spread again. The gearbox takes it from here
  S.armKey = S.afoot == true and not S.skip and not S.bike
  S.afoot = false
  local t = {}
  for i, top in ipairs(S.tops) do t[i] = string.format("%d", math.floor(top * 3.6 + 0.5)) end
  vh.log(string.format("%s: %s, %s, %d gears, top speeds %s km/h", TAG, name or "unknown model",
    S.skip and "left automatic" or (S.bike and "bike" or "car"), S.n, table.concat(t, "/")))
end

-- ---- pushes --------------------------------------------------------------------------------------------------------
-- Engine braking, an unmatched downshift's jolt, left-foot braking and the handbrake assist each push the car a
-- little: a change of speed in the car's own axes (an impulse scaled by the car's mass, so every car gets the same).
-- The speed cap can't do this: in GTA VI it only stops a car speeding up. A push is at most PUSH_MOST in a frame, and
-- each is checked on the next frame: if the car's speed or its turning jumped far more than was asked, with nothing
-- hit, twice within a second (a push the game takes wrongly does it on every frame; once is a hitch, or a knock the
-- game didn't report), that kind of push stays off until the mod is loaded again. A native that fails is left alone
-- after three errors, like any other.
local PUSH_MOST = 0.2  -- m/s in one frame
local ARM = 1.4        -- metres ahead of and behind the car's middle that a turning push is made at

-- DV: metres per second along the car's nose (negative slows it).
local function push(car, dv)
  if S.noPush or dv == 0 then return end
  dv = clamp(dv, -PUSH_MOST, PUSH_MOST)
  -- (entity, 1 = an impulse, the push, component 0, in the car's axes, scaled by its mass, not to its children)
  try("ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS", car, 1, {x = 0.0, y = dv, z = 0.0}, false, true, true, false)
  S.pushed = (S.pushed or 0) + dv
end

-- DX, DY: metres per second to the car's right and along its nose.
local function pushXY(car, dx, dy)
  local len = math.sqrt(dx * dx + dy * dy)
  if S.noPush or len == 0 then return end
  if len > PUSH_MOST then dx, dy, len = dx * PUSH_MOST / len, dy * PUSH_MOST / len, PUSH_MOST end
  try("ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS", car, 1, {x = dx, y = dy, z = 0.0}, false, true, true, false)
  S.pushed = (S.pushed or 0) - len
end

-- Turns the car without moving it: the nose pushed one way and the tail the other. DV > 0 turns it left.
local function twist(car, dv)
  if S.noTwist or dv == 0 then return end
  dv = clamp(dv, -PUSH_MOST, PUSH_MOST)
  -- (entity, 1 = an impulse, the push, where, bone 0, push in the car's axes, where in the car's axes, scaled by
  -- its mass, no sound, scaled with slow motion)
  try("ENTITY::APPLY_FORCE_TO_ENTITY", car, 1, {x = -dv, y = 0.0, z = 0.0}, {x = 0.0, y = ARM, z = 0.0}, 0,
    true, true, true, false, true)
  try("ENTITY::APPLY_FORCE_TO_ENTITY", car, 1, {x = dv, y = 0.0, z = 0.0}, {x = 0.0, y = -ARM, z = 0.0}, 0,
    true, true, true, false, true)
  S.twisted = true
end

-- Last frame's pushes against what the car did since (S.prevSpeed is still last frame's), and what engine braking
-- and left-foot braking got for what they asked, for the log (rolling, air and the slide's drag are in what they got).
local STRIKE_MS = 1000  -- a second jump this soon after the first: the push is taken wrongly
local function pushCheck(car, speed, dt, now)
  local jump = S.pushed and S.prevSpeed and not S.noPush and math.abs(speed - S.prevSpeed) or 0
  local flung = jump > 3 + 15 * dt
  local spun = S.twisted and not S.noTwist and S.turnJump > 2.5
  if (flung or spun) and try("ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING", car) ~= true then
    if flung and S.flungAt and now - S.flungAt <= STRIKE_MS then
      S.noPush = true
      vh.log(string.format("%s: twice in a second a push (%.2f m/s) was followed by a change of %.1f m/s in one " ..
        "frame with nothing hit: engine braking, the downshift jolt and left-foot braking are off until the mod " ..
        "is loaded again", TAG, S.pushed, jump))
    elseif flung then
      S.flungAt = now
    end
    if spun and S.spunAt and now - S.spunAt <= STRIKE_MS then
      S.noTwist = true
      vh.log(string.format("%s: twice in a second the handbrake assist's push was followed by a jump of %.1f " ..
        "rad/s in the car's turning with nothing hit: its push is off until the mod is loaded again", TAG,
        S.turnJump))
    elseif spun then
      S.spunAt = now
    end
  end
  S.pushed, S.twisted = nil, false
  if S.lfFrom then
    S.lfAsked, S.lfGot, S.lfMs = S.lfAsked + S.lfDv, S.lfGot + S.lfFrom - speed, S.lfMs + S.lfDt * 1000
    S.lfFrom = nil
    if S.lfMs >= 1500 then
      if S.lfSaid < 3 then
        S.lfSaid = S.lfSaid + 1
        vh.log(string.format("%s: left-foot braking asked for %.1f m/s2, the car slowed %.1f m/s2 (the slide's own " ..
          "drag included)", TAG, S.lfAsked / S.lfMs * 1000, S.lfGot / S.lfMs * 1000))
      end
      S.lfAsked, S.lfGot, S.lfMs = 0, 0, 0
    end
  end
  if S.ebFrom then
    S.ebAsked, S.ebGot, S.ebMs = S.ebAsked + S.ebDv, S.ebGot + S.ebFrom - speed, S.ebMs + S.ebDt * 1000
    S.ebFrom = nil
    if S.ebMs >= 3000 then
      if S.ebSaid < 3 then
        S.ebSaid = S.ebSaid + 1
        vh.log(string.format("%s: engine braking asked for %.1f m/s2, the car slowed %.1f m/s2 (rolling and air " ..
          "included)", TAG, S.ebAsked / S.ebMs * 1000, S.ebGot / S.ebMs * 1000))
      end
      S.ebAsked, S.ebGot, S.ebMs = 0, 0, 0
    end
  end
end

-- How hard gear G pulls at X, the share of that gear's range it's at (0 to 1).
local function pull(x, g)
  if not cfg.lug then return 1 end
  local xe = math.max(x, SLIP[g] or 0.08)
  return clamp(0.15 + (xe - 0.08) / 0.32 * 0.85, 0.15, 1)
end

-- QUICK: the clutch is in, so the shift needs no gap of its own.
local function shiftUp(now, quick)
  if S.gear >= S.n then return flash("top", now) end
  S.gear = S.gear + 1
  S.cutUntil, S.shiftSpeed = quick and now or now + cfg.shift_time * 1000, S.speed
  flash("up", now)
end

local BLIP_MS = 140   -- a rev-matched downshift's blip of the throttle
local BLIP = 0.10     -- and how far past the new gear's revs the needle flicks
local SHOCK_MS = 250  -- an unmatched downshift's jolt lasts this long,
local SHOCK = 4.0     -- and slows the car this many m/s for a whole rev range that the engine had to gain

-- Rev-matched (rev_match), the throttle is blipped up to the new gear's revs: no gap in the drive and no jolt.
-- Unmatched, the shift has its gap and then the engine is dragged up to speed by the wheels: a short jolt, harder
-- the further the revs had to rise.
local function shiftDown(now, quick)
  if S.gear <= 1 then return flash("bottom", now) end
  local g = S.gear - 1
  if cfg.protect_downshift and not S.reversing and S.speed > S.tops[g] * 1.02 then return flash("rev", now) end
  S.gear = g
  local match = cfg.rev_match and not quick and not S.reversing and not S.stalled
  S.cutUntil, S.shiftSpeed = (quick or match) and now or now + cfg.shift_time * 1000, S.speed
  if match then
    S.blipUntil = now + BLIP_MS
    if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 40, 110) end
  elseif not quick and not S.reversing and not S.stalled and cfg.engine_braking > 0 then
    local gap = clamp(S.speed / S.tops[g], 0, 1) - S.rpm
    if gap > 0.05 then S.shock = {from = S.cutUntil, till = S.cutUntil + SHOCK_MS, dv = SHOCK * gap} end
  end
  flash("down", now)
end

local function setOn(on)
  if on == S.on then return end
  S.on = on
  if on then S.wantBest = true else release(S.car) end
  vh.notify(on and "Manual gears ON" or "Manual gears OFF (automatic)")
end

-- ---- the panel -----------------------------------------------------------------------------------------------------
-- What doesn't change from frame to frame (the box, the bar's track and its segment gaps, the units) is recorded in two
-- layers once, and drawn each frame with one call each.
--
-- The rev bar has 24 segments: violet to pink, then amber from where a shift up is worth it, then red. The track
-- under them is tinted the same, faintly, so the amber and the red are in sight before the needle gets there. At the
-- shift point the whole bar blinks yellow, red and white (not in the top gear: there is nothing to shift to).

local P = {sig = nil, under = nil, over = nil}
local SEGS = 24
local AMBER, RED = 17 / SEGS, 21 / SEGS  -- on segment edges
local POP_MS = 160  -- after a shift the gear's number swells a little and settles

-- The panel's measures (read only): made once, and again only when the screen or the panel's settings change, so a
-- frame makes no table, no functions and no text for them.
local function panelGeometry()
  local sw, sh = 1920, 1080
  if HAS.screen then
    local w, h = HAND.screen()
    if w and h and h > 0 then sw, sh = w, h end
  end
  local g = P.geo
  if g and g.sw == sw and g.sh == sh and g.x0 == cfg.hud_x and g.y0 == cfg.hud_y and g.k == cfg.hud_scale and
     g.units == cfg.units then
    return g
  end
  local ar, k, x0, y0 = sw / sh, cfg.hud_scale, cfg.hud_x, cfg.hud_y
  g = {sw = sw, sh = sh, x0 = x0, y0 = y0, k = k, units = cfg.units}
  function g.X(px) return x0 + px / 1080 * k / ar end  -- panel pixels at 1080p to screen fractions
  function g.Y(px) return y0 + px / 1080 * k end
  function g.W(px) return px / 1080 * k / ar end
  function g.H(px) return px / 1080 * k end
  g.sig = string.format("%d %d %.3f %.3f %.3f %s", sw, sh, x0, y0, k, cfg.units)
  P.geo = g
  return g
end

-- The look (Dec 21): a Vice City sunset, so it can't be taken for Vice Bike's meter: plum glass, a low striped sun
-- between two palms, hot pink and orange. All of that art is in the cached layer and costs nothing from frame to frame;
-- the one thing added to a frame is the rim, which lights up pink with the revs (a step for each lit segment).
HAND.UI = {
  GLASS_A = 0x1C0B26E0, GLASS_B = 0x3A0F2E98, RIM_A = 0xFF4FA350, RIM_B = 0xFF9A3C40, PALM = 0x12061AE8,
  PINK = 0xFF4FA3FF, VIOLET = 0xB44BE1FF, AMBER = 0xFFB000FF, RED = 0xFF2E3BFF, WHITE = 0xFFF4F8FF,
  DIM = 0xFFD3E4B0, GOOD = 0x7DF5B0FF, GAP = 0x1A0A22FF, YELLOW = 0xFFD400FF, SUN = 0xFFD45AFF, BLUSH = 0xFFB3D4FF,
  -- the menu window's own colours, while this mod draws it
  MENU = {bg = 0x1C0B26EC, bar = 0x4A1640FF, accent = 0xD81B78FF, hot = 0xFF4FA338, box = 0x5A2A55FF,
          dim = 0xE8BFD4FF},
  HOT = 0x3E9AFF55,  -- the window's own colour for the row the cursor is on, where this mod's colours can't be set
}

-- The lettering: heavy Impact with a black outline and a fade, like the GTA logos. A style is made once for each size
-- and colour and kept, and ViceHook makes each text into a picture once, so a frame only draws ready pictures (the
-- speed is drawn digit by digit for that: ten pictures do for every number). Without styles it is plain Impact.
HAND.UI.DIGITS = {[0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9"}
function HAND.UI.text(g, text, x, y, size, color, align, bottom)
  local U = HAND.UI
  if HAS.styled then
    if U.sig ~= g.sig then U.sig, U.styles = g.sig, {} end
    local fade = bottom or color
    local by = U.styles[fade]
    if not by then by = {} U.styles[fade] = by end
    local key = (size * 4 + align) * 0x100000000 + color
    local st = by[key]
    if st == nil then
      st = vh.text_style({size = g.H(size), font = 1, color = color, gradient = fade, align = align,
                          outline = g.H(size > 30 and 2.5 or 1.5), outline_color = 0x12061AFF}) or false
      by[key] = st
    end
    if st then return vh.draw.text_styled(text, g.X(x), g.Y(y), 0, 0, st) end
  end
  vh.draw.text(text, g.X(x), g.Y(y), g.H(size), color, align, 1)
end

-- The menu's lettering. ViceHook's window draws its rows with this mod's own vh.draw.text, so that function is stood in
-- for while the window draws and put back straight after: the rows in the same Impact, the title with the outline.
-- It also notes the row the cursor is on, for the row's description (HAND.tip): the window draws that row's
-- highlight (a box in the menu's "hot" colour) and then the row's words, so the first words after such a box are
-- that row's label.
function HAND.UI.window(...)
  local U, plain, box = HAND.UI, vh.draw.text, vh.draw.rect
  U.hotRow, U.hotNext = nil, false
  local function text(t, x, y, size, color, align)
    if U.hotNext then U.hotNext, U.hotRow = false, t end
    if t == MENU and HAS.styled then
      if U.titleStyle == nil then
        U.titleStyle = vh.text_style({size = size * 1.15, font = 1, color = U.SUN, gradient = U.WHITE,
                                      outline = 0.0018, outline_color = 0x12061AFF}) or false
      end
      if U.titleStyle then return vh.draw.text_styled("VICE SHIFT", x, y - size * 0.15, 0, 0, U.titleStyle) end
    end
    plain(t, x, y - size * 0.02, size, color, align or 0, 1)
  end
  local function rect(x, y, w, h, c, ...)
    if c == U.MENU.hot or c == U.HOT then U.hotNext = true end
    return box(x, y, w, h, c, ...)
  end
  vh.draw.text, vh.draw.rect = text, rect  -- luacheck: ignore 122
  local ok, open = pcall(vh.ui.window, ...)
  vh.draw.text, vh.draw.rect = plain, box  -- luacheck: ignore 122
  return ok, open
end

-- A row's description: one line at the foot of each page, for the row the cursor is on. His ask, Dec 22, 10:32 AM:
-- "Maybe give [...] like a little item description on developer. Or maybe on all of them. Keep it simple."
-- {how the row's label begins, what it says}; the first that fits is taken, so a longer label stands before a
-- shorter one that begins the same. MORE: a page's own list, looked through first (the developer page's).
HAND.TIPS = {
  {"Vice Shift (everything)", "The whole mod, on or off"},
  {"Manual gears", "You shift. Off: the game shifts for you"},
  {"Game's own gearbox", "The car's real gears. Can cost frame rate"},
  {"Race mode", "Grip driving: no drift help, no drift camera"},
  {"Gearing >", "Gears, shifting and the clutch"},
  {"Braking >", "Brakes, engine braking, handbrake"},
  {"Drift camera settings >", "How the drift camera sits and swings"},
  {"Drift camera", "A chase camera that swings out in a slide"},
  {"In-car view settings >", "The view, presets, following, head and position"},
  {"In-car view", "First person at the wheel, like NeckFX"},
  {"Slide following", "The head turns to where the car slides"},
  {"Slide amount", "How far the head turns in a slide"},
  {"Track following", "The head turns into the bend you are on"},
  {"Track amount", "How far the head turns into a bend"},
  {"Track distance", "How many metres ahead it looks"},
  {"Lean in corners %", "How far the head is pushed sideways in a corner"},
  {"Head tilt %", "How much the view tilts with that lean"},
  {"Braking and power %", "How far the head goes forward and back"},
  {"Bumps %", "How much the head bobs over bumps"},
  {"Seat height", "The head higher or lower, in metres"},
  {"Seat forward", "The head forward or back, in metres"},
  {"Steering following", "How far the head turns with the front wheels"},
  {"View:", "Where the camera sits: seat, hood or bumper"},
  {"Following >", "How the view turns with the slide and the road"},
  {"Head and position >", "The head's movement, and where the camera sits"},
  {"Slide speed %", "How fast the view follows a slide. 100: NeckFX"},
  {"Slide starts at %", "How much slide before the view turns. 0: at once"},
  {"Track speed %", "How fast the view turns into a bend"},
  {"Steering speed %", "How fast the view follows the front wheels"},
  {"Hood view height", "The hood camera higher or lower, in metres"},
  {"Hood view forward", "The hood camera forward or back, in metres"},
  {"Bumper view height", "The bumper camera higher or lower, in metres"},
  {"Bumper view forward", "The bumper camera forward or back, in metres"},
  {"Shift rumble", "The pad buzzes when it is time to shift. 0 is off"},
  {"Gear panel", "The look of the gear display. 0 hides it"},
  {"Drift score", "Points for long, fast slides"},
  {"Fix car on respawn", "Going back to your spawn point repairs the car"},
  {"Reset to config.lua", "Every setting back to the config file's value"},
  {"Developer >", "The drift camera's inner numbers, to tune"},
  {"Close", "Closes the menu"},
  {"Back", "Back to the main page"},
  {"Each car's own gear count", "As many gears as the car has in the game"},
  {"Gears", "How many gears every car gets"},
  {"Gear spread", "Lower: shorter, punchier low gears"},
  {"Gear length", "Higher: every gear runs to a higher speed"},
  {"Drift torque", "Extra pull in the low gears, for drifting"},
  {"Shift time", "How long a shift cuts the drive"},
  {"Bog in too high a gear", "Too high a gear pulls weakly, like a real car"},
  {"Stall in too high a gear", "Far too high a gear at a crawl kills the engine"},
  {"Ignition start", "Engine off after a stall: turn the stick to start"},
  {"Rev-match downshifts", "Downshifts blip the throttle: no jolt"},
  {"Clutch kick", "How hard the car kicks as the clutch comes up"},
  {"Clutch", "Hold to free the engine, let go for a kick"},
  {"Brake strength", "How hard the brakes bite. 1 is the game's own"},
  {"Engine braking", "How much the car slows when you lift off"},
  {"Handbrake drift assist", "The handbrake keeps the tail out and the speed up"},
  {"Swing speed", "How quickly the camera follows a slide"},
  {"Swing", "How far the camera swings out in a slide"},
  {"Distance", "How far behind the car the camera sits"},
  {"Height", "How high above the car the camera sits"},
  {"Field of view", "Wider shows more and feels faster"},
}
function HAND.tip(more)
  local row, says = HAND.UI.hotRow, ""
  if type(row) == "string" then
    for _, list in ipairs({more or {}, HAND.TIPS}) do
      for _, t in ipairs(list) do
        if row:sub(1, #t[1]) == t[1] then says = t[2] break end
      end
      if says ~= "" then break end
    end
  end
  vh.ui.label(says, HAND.UI.BLUSH)
end

-- The dark glass both boxes stand on
function HAND.UI.glass(g, top, h, x, w)
  local U = HAND.UI
  x, w = x or 0, w or 300
  if HAS.gradient then
    vh.draw.gradient(g.X(x), g.Y(top), g.W(w), g.H(h), U.GLASS_A, U.GLASS_B, true, g.H(10))
    vh.draw.gradient(g.X(x), g.Y(top), g.W(w), g.H(h), U.RIM_A, U.RIM_B, true, g.H(10), g.H(1.5))
  else
    vh.draw.rect(g.X(x), g.Y(top), g.W(w), g.H(h), U.GLASS_A)
  end
end

-- A palm's shape against the sun: the trunk's foot at x, y, its crown h higher and lean to the side
function HAND.UI.palm(g, x, y, h, lean)
  local c, cx, cy = HAND.UI.PALM, x + lean, y - h
  vh.draw.poly({g.X(x - 1.6), g.Y(y), g.X(x + 1.6), g.Y(y), g.X(cx + 0.8), g.Y(cy), g.X(cx - 0.8), g.Y(cy)}, c)
  for _, f in ipairs({{-15, 3}, {-12, -6}, {-4, -10}, {6, -9}, {13, -4}, {14, 5}}) do
    local mx, my = cx + f[1] * 0.5, cy + f[2] * 0.5 - 3.5
    vh.draw.poly({g.X(cx), g.Y(cy - 1), g.X(mx), g.Y(my - 1), g.X(cx + f[1]), g.Y(cy + f[2]),
                  g.X(mx), g.Y(my + 1.6), g.X(cx), g.Y(cy + 1.4)}, c)
  end
end

local function drawUnder(g)
  local U = HAND.UI
  U.glass(g, 0, 104)
  -- the sun, half set behind a thin horizon (the status words have the row under it): strips from yellow down to
  -- pink, the gaps wider the lower they are
  local cx, cy, rad = 164, 74, 37
  local function half(y) return math.sqrt(math.max(0, rad * rad - (cy - y) ^ 2)) end
  for i = 0, 6 do
    local y = cy - rad + i * 5.3
    local y2, f = math.min(cy, y + 5.3 - 0.35 * i), i / 6
    local a, m, b, ym = math.max(3, half(y)), half(y + 1.6), half(y2), math.min(y2, y + 1.6)
    vh.draw.poly({g.X(cx - a), g.Y(y), g.X(cx + a), g.Y(y), g.X(cx + m), g.Y(ym), g.X(cx + b), g.Y(y2),
                  g.X(cx - b), g.Y(y2), g.X(cx - m), g.Y(ym)},
      0xFF000000 + math.floor(200 - 130 * f) * 0x10000 + math.floor(70 + 80 * f) * 0x100 + 0x90)
  end
  vh.draw.rect(g.X(112), g.Y(cy), g.W(104), g.H(1.2), 0xFF4FA3A0)
  U.palm(g, 130, cy, 30, -4)
  U.palm(g, 199, cy, 23, 4)
  vh.draw.rect(g.X(12), g.Y(12), g.W(276 * AMBER), g.H(14), 0xFF4FA330)
  vh.draw.rect(g.X(12 + 276 * AMBER), g.Y(12), g.W(276 * (RED - AMBER)), g.H(14), 0xFFB00050)
  vh.draw.rect(g.X(12 + 276 * RED), g.Y(12), g.W(276 * (1 - RED)), g.H(14), 0xFF2E3B68)
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(288), g.Y(77), g.H(15), U.DIM, 2, 1)
end

local function drawOver(g)  -- the gaps between the bar's segments, leaning forward
  local segW = (276 - (SEGS - 1) * 2) / SEGS
  for i = 1, SEGS - 1 do
    local x = 12 + i * (segW + 2) - 1
    vh.draw.line(g.X(x + 2), g.Y(12), g.X(x - 2), g.Y(26), g.H(2), HAND.UI.GAP)
  end
end

function HAND.UI.sunset(now, g)
  local U = HAND.UI
  if HAS.layers then
    if g.sig ~= P.sig or P.style ~= 1 then
      P.under = vh.layer_begin(P.under) drawUnder(g) vh.layer_end()
      P.over = vh.layer_begin(P.over) drawOver(g) vh.layer_end()
      P.sig, P.style = g.sig, 1
    end
    vh.draw.layer(P.under, 0, 0)
  else
    drawUnder(g)
  end
  local r = clamp(S.rpm, 0, 1)
  local lit = math.floor(r * SEGS + 0.5) / SEGS
  local blink = r >= 0.96 and (S.gear < S.n or S.limiting) and not S.reversing and (now // 70) % 2 == 0
  local function span(a, b, c)
    if b > a then vh.draw.rect(g.X(12 + 276 * a), g.Y(12), g.W(276 * (b - a)), g.H(14), c) end
  end
  if blink then
    -- shift lights: the whole bar, yellow at the ends, red inside them, white in the middle (on segment edges)
    span(0, 5 / SEGS, U.YELLOW) span(5 / SEGS, 9 / SEGS, U.RED)
    span(9 / SEGS, 15 / SEGS, U.WHITE)
    span(15 / SEGS, 19 / SEGS, U.RED) span(19 / SEGS, 1, U.YELLOW)
  else
    if HAS.gradient and lit > 0 then
      vh.draw.gradient(g.X(12), g.Y(12), g.W(276 * math.min(lit, AMBER)), g.H(14), U.VIOLET, U.PINK, true)
    else
      span(0, math.min(lit, AMBER), U.PINK)
    end
    span(AMBER, math.min(lit, RED), U.AMBER)
    span(RED, lit, U.RED)
  end
  if HAS.layers then vh.draw.layer(P.over, 0, 0) else drawOver(g) end
  if HAS.gradient and lit > 0.25 then
    local a = math.floor(230 * lit * lit)
    vh.draw.gradient(g.X(0), g.Y(0), g.W(300), g.H(104), 0xFF4FA300 + a, 0xFF9A3C00 + a, true, g.H(10), g.H(2))
  end
  local gc, fade, size = U.SUN, U.PINK, 60
  if now < S.flashUntil then
    fade = nil
    gc = S.flash == "up" and U.GOOD or (S.flash == "down" and U.AMBER or U.RED)
    local since = now - (S.flashAt or now)
    if (S.flash == "up" or S.flash == "down") and since < POP_MS then
      size = since < POP_MS * 0.3 and 68 or (since < POP_MS * 0.6 and 64 or 62)  -- (whole sizes: each is a style)
    end
  end
  -- the number swells about its middle (it is 0.54 of its height wide, a digit of this font)
  local gear = S.reversing and "R" or tostring(S.gear)
  local grow = size - 60
  U.text(g, gear, 16 - grow * 0.27 * #gear, 27 - grow * 0.6, size, gc, 0, fade)
  if not S.reversing then
    vh.draw.text("/" .. S.n, g.X(S.gear >= 10 and 98 or 58), g.Y(72), g.H(18), U.DIM, 0, 1)
  end
  -- the status word: centred under the sun, between the gear count and the unit (clear of both with ten gears too)
  local word, wc
  if now < S.flashUntil and S.flash == "rev" then word, wc = "REV LIMIT", U.RED
  elseif S.stalled then word, wc = HAND.offWord(), U.RED
  elseif S.launching then word, wc = "LAUNCH", U.GOOD
  elseif S.lfb then word, wc = "LEFT FOOT", U.AMBER
  elseif S.limiting then word, wc = "LIMITER", U.RED
  elseif S.clutchIn then word, wc = "CLUTCH", U.WHITE end
  if word then U.text(g, word, S.gear >= 10 and not S.reversing and 178 or 164, 78, 15, wc, 1) end
  local v, x = toUnits(S.speed) + 0.5, 277
  v = (v >= 0 and v < 10000) and math.floor(v) or (v >= 10000 and 9999 or 0)  -- (a NaN or below 0 is 0)
  repeat
    U.text(g, U.DIGITS[v % 10], x, 28, 40, U.WHITE, 1, U.BLUSH)
    v, x = math.floor(v / 10), x - 22
  until v <= 0
end

-- ---- the other gear indicators (his pick, Dec 21 7:27 PM: all six of the previews, chosen in the menu) ------------
-- Each is drawn in the panel's own units (pixels at 1080p from hud_x, hud_y), its bottom right corner where the
-- panel's is (300, 104), so hud_x / hud_y / hud_scale place them all alike. What doesn't move is recorded once into a
-- layer (style.under, style.over); what does is a layer too where it can be: the lit part of a rev scale is recorded
-- once for each number of lit segments (HAND.UI.litLayer), so a frame draws a few ready layers and the numbers.
HAND.UI.STYLES = {"Sunset", "Analog", "Rev arc", "Minimal", "Retro LCD", "Rally bar"}
HAND.UI.LIT = {}  -- [k] = layer of k lit segments; litDone[k]: recorded for the style and measures showing now

-- a ring's piece from angle a0 to a1 (degrees, clockwise from the right, as on screen), radii r0 to r1
function HAND.UI.ring(g, cx, cy, r0, r1, a0, a1, color, steps)
  steps = steps or math.max(1, math.ceil(math.abs(a1 - a0) / 6))
  for i = 0, steps - 1 do
    local p, q = math.rad(a0 + (a1 - a0) * i / steps), math.rad(a0 + (a1 - a0) * (i + 1) / steps)
    vh.draw.poly({g.X(cx + r1 * math.cos(p)), g.Y(cy + r1 * math.sin(p)), g.X(cx + r1 * math.cos(q)),
      g.Y(cy + r1 * math.sin(q)), g.X(cx + r0 * math.cos(q)), g.Y(cy + r0 * math.sin(q)),
      g.X(cx + r0 * math.cos(p)), g.Y(cy + r0 * math.sin(p))}, color)
  end
end
function HAND.UI.disc(g, cx, cy, r, color, a0, a1)
  a0, a1 = a0 or 0, a1 or 360
  local pts, n = {}, math.max(8, math.ceil(math.abs(a1 - a0) / 8))
  if a1 - a0 < 360 then pts[1], pts[2] = g.X(cx), g.Y(cy) end
  for i = 0, n do
    local a = math.rad(a0 + (a1 - a0) * i / n)
    pts[#pts + 1], pts[#pts + 2] = g.X(cx + r * math.cos(a)), g.Y(cy + r * math.sin(a))
  end
  vh.draw.poly(pts, color)
end
-- a colour between two (0xRRGGBBAA), f from 0 to 1
function HAND.UI.mix(a, b, f)
  local c = 0
  for sh = 24, 0, -8 do
    local x, y = (a >> sh) & 0xFF, (b >> sh) & 0xFF
    c = c | (math.floor(x + (y - x) * f + 0.5) << sh)
  end
  return c
end
-- a rev scale's segment colour: violet to pink, then amber, then red (the panel's AMBER and RED points)
function HAND.UI.segColor(i, n)
  local U, f = HAND.UI, (i - 0.5) / n
  if f >= RED then return U.RED elseif f >= AMBER then return U.AMBER end
  return U.mix(U.VIOLET, U.PINK, f / AMBER)
end
-- the speed, digit by digit (ten ready pictures do for every number), centred on x
function HAND.UI.number(g, v, x, y, size, color, fade)
  local U = HAND.UI
  v = (v >= 0 and v < 10000) and math.floor(v + 0.5) or (v >= 10000 and 9999 or 0)
  local n, step = v >= 1000 and 4 or v >= 100 and 3 or v >= 10 and 2 or 1, size * 0.55
  local dx = x + (n - 1) * step / 2
  repeat
    U.text(g, U.DIGITS[v % 10], dx, y, size, color, 1, fade)
    v, dx = v // 10, dx - step
  until v <= 0
end
-- what every style shows, worked out once a frame (into the one table, used again each frame)
HAND.UI.C = {}
function HAND.UI.common(now)
  local U, c = HAND.UI, HAND.UI.C
  c.r, c.gear, c.gc, c.fade, c.pop = clamp(S.rpm, 0, 1), S.reversing and "R" or tostring(S.gear), U.SUN, U.PINK, 0
  c.word, c.wc = nil, nil
  c.blink = c.r >= 0.96 and (S.gear < S.n or S.limiting) and not S.reversing and (now // 70) % 2 == 0
  if now < S.flashUntil then
    c.fade = nil
    c.gc = S.flash == "up" and U.GOOD or (S.flash == "down" and U.AMBER or U.RED)
    local since = now - (S.flashAt or now)
    if (S.flash == "up" or S.flash == "down") and since < POP_MS then
      c.pop = since < POP_MS * 0.3 and 3 or (since < POP_MS * 0.6 and 2 or 1)
    end
  end
  if now < S.flashUntil and S.flash == "rev" then c.word, c.wc = "REV LIMIT", U.RED
  elseif S.stalled then c.word, c.wc = HAND.offWord(), U.RED
  elseif S.launching then c.word, c.wc = "LAUNCH", U.GOOD
  elseif S.lfb then c.word, c.wc = "LEFT FOOT", U.AMBER
  elseif S.limiting then c.word, c.wc = "LIMITER", U.RED
  elseif S.clutchIn then c.word, c.wc = "CLUTCH", U.WHITE end
  c.speed = toUnits(S.speed)
  c.two = S.gear >= 10 and not S.reversing  -- the gear has two digits: each indicator makes room for it
  return c
end
-- the gear, centred on x, its size swelling by c.pop steps after a shift (whole sizes: each is a style)
function HAND.UI.gearAt(g, c, x, y, size)
  local big = size + c.pop * math.max(2, size // 15)
  HAND.UI.text(g, c.gear, x, y - (big - size) * 0.6, big, c.gc, 1, c.fade)
end
-- the layer of k lit segments of the style: recorded the first time it's needed, then only drawn. A layer made for
-- that count before (another style, other measures) is recorded over, so none is thrown away and none piles up
function HAND.UI.litLayer(g, style, k)
  local U = HAND.UI
  if k == 0 then return end
  if not HAS.layers then return style.lit(g, k) end
  if U.litSig ~= g.sig or U.litStyle ~= style then U.litDone, U.litSig, U.litStyle = {}, g.sig, style end
  local l = U.LIT[k]
  if not U.litDone[k] then
    l = vh.layer_begin(l)
    if not l then return style.lit(g, k) end
    style.lit(g, k)
    vh.layer_end()
    U.LIT[k], U.litDone[k] = l, true
  end
  vh.draw.layer(l, 0, 0)
end

-- Where the status word goes (his word, Dec 22, 1:40 AM: "the left foot and the clutch things is 2. It's off now",
-- "rework all of them"): each indicator has a place kept for it alone, where nothing else is drawn and nothing that
-- moves passes: not the needle, not the gear at its biggest (ten gears, swollen after a shift), not the speed at four
-- digits. tests/test_indicators.lua walks every word through every indicator and measures it against the rest.

-- 2: an analog speedometer: a dial to 280 km/h (180 mph), a needle, the redline, the gear in a window under the hub
-- and the speed under that, in the quarter the needle never crosses. The status word hangs under the dial on a tag
-- of its own (on the face the needle went through it, and it stood against the 80, the 120 and the 160).
HAND.UI.ANALOG = {cx = 204, cy = -12, r = 84, top = -108, n = 28}
function HAND.UI.ANALOG.max() return cfg.units == "mph" and 180 or 280 end
function HAND.UI.ANALOG.under(g)
  local U, A = HAND.UI, HAND.UI.ANALOG
  local cx, cy, r, top = A.cx, A.cy, A.r, A.max()
  U.disc(g, cx, cy, r + 12, 0x4A2A50F0)
  U.disc(g, cx, cy, r + 7, 0x1C0B26F4)
  U.ring(g, cx, cy, r + 6, r + 7.5, 0, 360, U.PINK)
  U.ring(g, cx, cy, r - 7, r - 1, 135 + 270 * (top * 6 / 7) / top, 405, 0xFF2E3BC8)
  for k = 0, top, 5 do
    local a = math.rad(135 + 270 * k / top)
    local long = k % 20 == 0
    local L = long and 13 or (k % 10 == 0 and 8 or 4)
    vh.draw.line(g.X(cx + (r - L) * math.cos(a)), g.Y(cy + (r - L) * math.sin(a)), g.X(cx + r * math.cos(a)),
      g.Y(cy + r * math.sin(a)), g.H(long and 2.4 or 1.2), k >= top * 6 / 7 and U.RED or U.WHITE)
    if k % (top >= 200 and 40 or 20) == 0 then
      vh.draw.text(tostring(k), g.X(cx + (r - 26) * math.cos(a)), g.Y(cy + (r - 26) * math.sin(a) - 7), g.H(13),
        k >= top * 6 / 7 and U.RED or U.DIM, 1, 1)
    end
  end
  vh.draw.rect(g.X(cx - 24), g.Y(cy + 20), g.W(48), g.H(44), 0x0A0410F0)
  vh.draw.rect(g.X(cx - 24), g.Y(cy + 20), g.W(48), g.H(1.2), U.PINK)
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(cx + 8), g.Y(cy + 69), g.H(12), U.DIM, 0, 1)
end
function HAND.UI.ANALOG.lit(g, k)  -- the arc round the dial, lit up to the speed
  local U, A = HAND.UI, HAND.UI.ANALOG
  for i = 1, k do
    U.ring(g, A.cx, A.cy, A.r + 1.5, A.r + 4.5, 135 + 270 * (i - 1) / A.n, 135 + 270 * i / A.n - 0.6,
      U.segColor(i, A.n), 1)
  end
end
function HAND.UI.ANALOG.live(g, c)
  local U, A = HAND.UI, HAND.UI.ANALOG
  local f = clamp(c.speed / A.max(), 0, 1)
  U.litLayer(g, A, math.floor(f * A.n + 0.5))
  local a = math.rad(135 + 270 * f)
  local ca, sa = math.cos(a), math.sin(a)
  local cx, cy, r = A.cx, A.cy, A.r - 6
  vh.draw.poly({g.X(cx + r * ca), g.Y(cy + r * sa), g.X(cx - 4 * sa), g.Y(cy + 4 * ca), g.X(cx - 16 * ca),
    g.Y(cy - 16 * sa), g.X(cx + 4 * sa), g.Y(cy - 4 * ca)}, c.blink and U.WHITE or U.PINK)
  if HAS.gradient then
    vh.draw.gradient(g.X(cx - 8), g.Y(cy - 8), g.W(16), g.H(16), 0x4A2A50FF, 0x4A2A50FF, false, g.H(8))
  else
    U.disc(g, cx, cy, 8, 0x4A2A50FF)
  end
  U.gearAt(g, c, cx, cy + 22, c.two and 34 or 38)
  U.number(g, c.speed, cx - 14, cy + 67, 15, U.WHITE)
  if c.word then
    if HAS.gradient then
      vh.draw.gradient(g.X(cx - 50), g.Y(84), g.W(100), g.H(20), 0x1C0B26F4, 0x1C0B26F4, true, g.H(10))
    else
      vh.draw.rect(g.X(cx - 50), g.Y(84), g.W(100), g.H(20), 0x1C0B26F4)
    end
    U.text(g, c.word, cx, 86, 14, c.wc, 1)
  end
end

-- 3: a rev arc, as racing games have: the gear big in the middle, the speed under it, and a foot under the arc
-- that is the status word's (the word stood on the speed, half off the indicator's bottom)
HAND.UI.ARC = {cx = 198, cy = 80, r = 84, w = 14, top = -23, n = 28}
function HAND.UI.ARC.under(g)
  local U, A = HAND.UI, HAND.UI.ARC
  U.disc(g, A.cx, A.cy, A.r + 18, U.GLASS_A, 180, 360)
  vh.draw.rect(g.X(A.cx - A.r - 18), g.Y(A.cy), g.W(2 * A.r + 36), g.H(24), U.GLASS_A)
  U.ring(g, A.cx, A.cy, A.r + 17, A.r + 18.5, 180, 360, U.PINK)
  vh.draw.rect(g.X(A.cx - A.r - 18), g.Y(A.cy), g.W(2 * A.r + 36), g.H(1.2), 0xFF4FA360)
  for i = 1, A.n do
    U.ring(g, A.cx, A.cy, A.r - A.w, A.r, 182 + 176 * (i - 1) / A.n, 182 + 176 * i / A.n - 1.6,
      (U.segColor(i, A.n) & 0xFFFFFF00) | 0x2C, 1)
  end
  -- the scale's numbers, outside the arc, between it and the rim. (They were inside it, and the gear stood on the
  -- 4 at the top and against the 3 and the 5: his word, Dec 22, 12:09 AM, "the shift number is over the 4,000 RPM")
  for k = 0, 8 do
    local a = math.rad(182 + 176 * k / 8)
    local rr = A.r + 8.5
    vh.draw.text(tostring(k), g.X(A.cx + rr * math.cos(a)), g.Y(A.cy + rr * math.sin(a) - 6.5), g.H(11),
      k >= 7 and U.RED or U.DIM, 1, 1)
  end
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(A.cx + 8), g.Y(A.cy - 17), g.H(12), U.DIM, 0, 1)
end
function HAND.UI.ARC.lit(g, k)
  local U, A = HAND.UI, HAND.UI.ARC
  for i = 1, math.abs(k) do
    local col = k < 0 and ((i <= 5 or i > A.n - 5) and U.YELLOW or (i <= 10 or i > A.n - 10) and U.RED or U.WHITE)
      or U.segColor(i, A.n)
    U.ring(g, A.cx, A.cy, A.r - A.w, A.r, 182 + 176 * (i - 1) / A.n, 182 + 176 * i / A.n - 1.6, col, 1)
  end
end
function HAND.UI.ARC.live(g, c)
  local U, A = HAND.UI, HAND.UI.ARC
  U.litLayer(g, A, c.blink and -A.n or math.floor(c.r * A.n + 0.5))  -- (-n: the shift lights)
  U.gearAt(g, c, A.cx, A.cy - (c.two and 66 or 70), c.two and 44 or 48)
  U.number(g, c.speed, A.cx - 16, A.cy - 20, 19, U.WHITE)
  if c.word then U.text(g, c.word, A.cx, A.cy + 4, 15, c.wc, 1) end
end

-- 4: minimal: the gear big, a thin rev line under it, the speed, and a row under the speed for the status word
-- (it stood on the gear's lower corner)
HAND.UI.MINIMAL = {top = -54}
function HAND.UI.MINIMAL.under(g)
  local U = HAND.UI
  vh.draw.rect(g.X(176), g.Y(55), g.W(124), g.H(6), 0xFFFFFF2E)
  vh.draw.rect(g.X(176 + 124 * RED), g.Y(52), g.W(2), g.H(12), U.RED)
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(300), g.Y(70), g.H(13), U.DIM, 2, 1)
end
function HAND.UI.MINIMAL.live(g, c)
  local U = HAND.UI
  local w = 124 * c.r
  if w > 0 then
    if c.blink then vh.draw.rect(g.X(176), g.Y(55), g.W(124), g.H(6), U.WHITE)
    elseif HAS.gradient then vh.draw.gradient(g.X(176), g.Y(55), g.W(w), g.H(6), U.VIOLET,
      c.r >= RED and U.RED or U.PINK, true)
    else vh.draw.rect(g.X(176), g.Y(55), g.W(w), g.H(6), U.PINK) end
  end
  if c.two then  -- two digits: smaller and further left, the count of gears at the right edge
    U.gearAt(g, c, 210, -34, 78)
    vh.draw.text("/" .. S.n, g.X(300), g.Y(-14), g.H(18), U.DIM, 2, 1)
  else
    U.gearAt(g, c, 232, -52, 96)
    if not S.reversing then vh.draw.text("/" .. S.n, g.X(270), g.Y(-30), g.H(18), U.DIM, 0, 1) end
  end
  U.number(g, c.speed, 220, 66, 22, U.WHITE)
  if c.word then U.text(g, c.word, 300, 89, 14, c.wc, 2) end
end

-- 5: a retro LCD: amber, a bar graph of the revs, the gear and the speed in it, the status word beside the gear
-- under its label
HAND.UI.LCD = {top = -6, n = 30, AMB = 0xFFB000FF}
function HAND.UI.LCD.under(g)
  local L = HAND.UI.LCD
  vh.draw.rect(g.X(0), g.Y(-6), g.W(300), g.H(110), 0x4A2A50F0)
  if HAS.gradient then
    vh.draw.gradient(g.X(4), g.Y(-2), g.W(292), g.H(102), 0x2A1A06F4, 0x120B03F4, true, g.H(6))
  else
    vh.draw.rect(g.X(4), g.Y(-2), g.W(292), g.H(102), 0x1A1206F4)
  end
  for i = 1, L.n do
    local h = 6 + i * 0.9
    vh.draw.rect(g.X(10 + (i - 1) * 9.3), g.Y(36 - h), g.W(7), g.H(h), i > L.n * RED and 0xFF2E3B22 or 0xFFB00022)
  end
  vh.draw.rect(g.X(10), g.Y(42), g.W(278), g.H(1), 0xFFB0004C)
  vh.draw.text("GEAR", g.X(76), g.Y(50), g.H(12), 0xFFB000B0, 0, 1)
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(288), g.Y(84), g.H(12), 0xFFB000B0, 2, 1)
end
function HAND.UI.LCD.lit(g, k)
  local U, L = HAND.UI, HAND.UI.LCD
  for i = 1, math.abs(k) do
    local h = 6 + i * 0.9
    local col = k < 0 and U.WHITE or (i > L.n * RED and U.RED or L.AMB)
    vh.draw.rect(g.X(10 + (i - 1) * 9.3), g.Y(36 - h), g.W(7), g.H(h), col)
  end
end
function HAND.UI.LCD.live(g, c)
  local U, L = HAND.UI, HAND.UI.LCD
  U.litLayer(g, L, c.blink and -L.n or math.floor(c.r * L.n + 0.5))
  local gc = c.gc == U.SUN and L.AMB or c.gc
  local size = (c.two and 46 or 50) + c.pop * 2
  U.text(g, c.gear, 40, 46 - c.pop, size, gc, 1)
  U.number(g, c.speed, 232, 44, 36, L.AMB)
  if c.word then U.text(g, c.word, 76, 70, 15, c.wc == U.WHITE and L.AMB or c.wc, 0) end
end

-- 6: a rally bar: the revs up a tall bar, five shift lights over it, the gear and the speed beside, and under the
-- speed the status word, on two lines where it is two words (in one line it ran from the bar to the glass's edge)
HAND.UI.RALLY = {top = -156, n = 22, TWO = {}}
function HAND.UI.RALLY.seg(g, i, col)
  local y = 92 - (i - 1) * 10.4
  vh.draw.poly({g.X(208), g.Y(y), g.X(232), g.Y(y - 3), g.X(232), g.Y(y + 4), g.X(208), g.Y(y + 7)}, col)
end
function HAND.UI.RALLY.under(g)
  local U, R = HAND.UI, HAND.UI.RALLY
  U.glass(g, -156, 260, 196, 104)
  for i = 1, R.n do R.seg(g, i, (U.segColor(i, R.n) & 0xFFFFFF00) | 0x2C) end
  local lights = {U.YELLOW, U.RED, U.WHITE, U.RED, U.YELLOW}
  for k = 0, 4 do U.disc(g, 216 + k * 16, -140, 5, lights[k + 1] & 0xFFFFFF3C) end
  vh.draw.rect(g.X(242), g.Y(-22), g.W(50), g.H(1), U.PINK)
  vh.draw.text(cfg.units == "mph" and "MPH" or "KM/H", g.X(267), g.Y(22), g.H(12), U.DIM, 1, 1)
end
function HAND.UI.RALLY.lit(g, k)
  local U, R = HAND.UI, HAND.UI.RALLY
  if k < 0 then  -- the shift lights, and the bar white
    for k2 = 0, 4 do U.disc(g, 216 + k2 * 16, -140, 5, ({U.YELLOW, U.RED, U.WHITE, U.RED, U.YELLOW})[k2 + 1]) end
  end
  for i = 1, math.abs(k) do R.seg(g, i, k < 0 and U.WHITE or U.segColor(i, R.n)) end
end
function HAND.UI.RALLY.live(g, c)
  local U, R = HAND.UI, HAND.UI.RALLY
  U.litLayer(g, R, c.blink and -R.n or math.floor(c.r * R.n + 0.5))
  U.gearAt(g, c, 267, c.two and -104 or -114, c.two and 50 or 66)
  if not S.reversing then U.text(g, "/" .. S.n, 267, -44, 14, U.DIM, 1) end
  U.number(g, c.speed, 267, -12, c.speed >= 999.5 and 22 or 28, U.WHITE)
  if c.word then
    local two = R.TWO[c.word]
    if two == nil then  -- (worked out once for each word)
      local a, b = c.word:match("^(%S+) (%S+)$")
      two = a and {a, b} or false
      R.TWO[c.word] = two
    end
    if two then
      U.text(g, two[1], 267, 50, 15, c.wc, 1)
      U.text(g, two[2], 267, 66, 15, c.wc, 1)
    else
      U.text(g, c.word, 267, 58, 14, c.wc, 1)
    end
  end
end

HAND.UI.BY = {[2] = HAND.UI.ANALOG, [3] = HAND.UI.ARC, [4] = HAND.UI.MINIMAL, [5] = HAND.UI.LCD, [6] = HAND.UI.RALLY}
function HAND.UI.top()  -- where the indicator showing starts (panel units), for the score box over it
  local st = HAND.UI.BY[cfg.hud_style]
  return st and st.top or 0
end

local function hud(now)
  if not HAS.draw or S.shy then return end
  S.drew = true
  local g, U = panelGeometry(), HAND.UI
  HAND.keyDial(now, g)
  local st = U.BY[cfg.hud_style]
  if not st then return U.sunset(now, g) end
  if HAS.layers then
    if g.sig ~= P.sig or P.style ~= cfg.hud_style then
      P.under = vh.layer_begin(P.under) st.under(g) vh.layer_end()
      P.sig, P.style = g.sig, cfg.hud_style
    end
    vh.draw.layer(P.under, 0, 0)
  else
    st.under(g)
  end
  st.live(g, U.common(now))
end

-- ---- the drift score -----------------------------------------------------------------------------------------------
-- While the car slides (drift mode only), points run up in a chain. The slide's side changing and time spent in the
-- chain raise a multiplier. When the slide ends the chain waits a moment for the next one; if none comes it is banked.
-- A hit, a spin or reversing loses the chain. A small box above the gear panel shows it.

local SCORE_MIN_SPEED = 8        -- m/s: slower than this is not a drift
local SCORE_MIN_ANGLE = 12       -- degrees between the way it travels and the way the nose points
local SCORE_MAX_ANGLE = 120
local SCORE_SPIN = 150           -- past this angle the car has spun out: the chain is lost
local SCORE_RATE = 10            -- points a second at 15 degrees and 10 m/s (it grows with both)
local SCORE_SIDE_TIME = 0.4      -- seconds on one side before changing sides counts
local SCORE_TIME_STEP = 5        -- seconds of drifting in a chain for each step of the multiplier
local SCORE_MAX_MULT = 9
local SCORE_GRACE = 1.2          -- seconds the chain waits after the slide ends
local SCORE_MIN_POINTS = 50      -- a chain under this is dropped without a word
local SCORE_SHOW = 2.5           -- seconds a banked chain stays on show
local SCORE_LOST_SHOW = 1.5
local SCORE_BRAKING = 14         -- m/s per second: the hardest slowing that isn't a hit,
local SCORE_KNOCK = 2            -- and how many m/s under that a knock has to leave the car
local SCORE_GRADES = {{10000, "LEGENDARY"}, {4000, "SUPERB"}, {1500, "GREAT"}, {500, "NICE"}}

-- Clears the chain and what the box shows (the best score stays)
local function scoreReset()
  local best = S.score and S.score.best
  S.score = {
    alive = false, sliding = false, pts = 0, flips = 0, drifted = 0, side = 0, sideT = 0, grace = 0,  -- the chain
    shown = 0, total = 0, word = "", isBest = false, lost = 0,  -- after it
    best = best, fast = nil,
  }
end

local function scoreBank(sc)
  sc.alive = false
  if sc.pts < SCORE_MIN_POINTS then return end
  sc.total, sc.shown, sc.word = math.floor(sc.pts), SCORE_SHOW, ""
  for _, g in ipairs(SCORE_GRADES) do
    if sc.total >= g[1] then sc.word = g[2] break end
  end
  sc.isBest = sc.total > sc.best
  if sc.isBest then
    sc.best = sc.total
    vh.store.set("score", {best = sc.best})
  end
end

local function scoreLose(sc)
  sc.alive = false
  if sc.pts >= SCORE_MIN_POINTS then sc.lost, sc.shown = SCORE_LOST_SHOW, 0 end
end

local function scoreMult(sc)
  return math.min(SCORE_MAX_MULT, 1 + sc.flips + math.floor(sc.drifted / SCORE_TIME_STEP))
end

-- The box sits above the gear panel, or below it when there is no room above.
local function drawScore(sc, g)
  local top = math.min(0, cfg.hud and HAND.UI.top() or 0) - 52
  if g.Y(top) < 0 then top = 112 end
  local U = HAND.UI
  local function box() U.glass(g, top, 44) end
  if sc.alive then
    box()
    vh.draw.text(tostring(math.floor(sc.pts)), g.X(14), g.Y(top + 4), g.H(27), U.WHITE, 0, 1)
    U.text(g, "x" .. scoreMult(sc), 286, top + 7, 24, U.SUN, 2, U.PINK)
    if sc.grace > 0 then
      vh.draw.rect(g.X(12), g.Y(top + 38), g.W(276 * sc.grace / SCORE_GRACE), g.H(3), U.PINK)
    end
  elseif sc.shown > 0 then
    box()
    U.text(g, tostring(sc.total), 14, top + 4, 27, U.WHITE, 0, U.BLUSH)
    local word = sc.word
    if sc.isBest then word = word == "" and "BEST" or (word .. " BEST") end
    if word ~= "" then U.text(g, word, 286, top + 9, 20, U.GOOD, 2) end
  elseif sc.lost > 0 then
    box()
    U.text(g, "LOST", 14, top + 4, 27, U.RED, 0)
  end
end

-- fv is the car's forward vector
local function scoreTick(dt, car, fv)
  local sc = S.score
  if not cfg.drift_score or cfg.race then
    if sc and (sc.alive or sc.shown > 0 or sc.lost > 0) then scoreReset() end
    return
  end
  if not sc then scoreReset() sc = S.score end
  if not sc.best then
    local kept = vh.store.get("score", {})  -- (store.json is the player's to edit: anything may be in it)
    sc.best = type(kept) == "table" and tonumber(kept.best) or 0
  end
  dt = clamp(dt or 0, 0, 0.1)
  sc.shown, sc.lost = math.max(0, sc.shown - dt), math.max(0, sc.lost - dt)

  local angle, side = 0, 0
  if S.slipCos < 1 then angle = math.deg(math.acos(clamp(S.slipCos, -1, 1))) end
  if angle > 0 then side = (S.vx * fv.y - S.vy * fv.x) >= 0 and 1 or -1 end
  local on = S.onWheels and not S.reversing and S.speed >= SCORE_MIN_SPEED and
             angle >= SCORE_MIN_ANGLE and angle <= SCORE_MAX_ANGLE

  -- A hit: the car lost speed faster than any braking does (sc.fast falls no quicker than the hardest braking, so
  -- only a knock leaves the speed well under it), and the game says it touched something. The game is asked only
  -- then: a kerb or a brush that costs no speed isn't a hit.
  sc.fast = math.max(S.speed, (sc.fast or S.speed) - SCORE_BRAKING * dt)
  if sc.alive then
    local hit = S.speed < sc.fast - SCORE_KNOCK and try("ENTITY::HAS_ENTITY_COLLIDED_WITH_ANYTHING", car) == true
    if hit or angle > SCORE_SPIN or S.reversing then
      scoreLose(sc)
      on = false
    end
  end
  if on and sc.lost <= 0 then  -- (no new chain while LOST shows: a scrape along a wall would start one each frame)
    if not sc.alive then
      sc.alive, sc.pts, sc.flips, sc.drifted, sc.side, sc.sideT, sc.shown = true, 0, 0, 0, 0, 0, 0
    end
    sc.sliding, sc.grace = true, 0
    if side ~= sc.side then
      if sc.side ~= 0 and sc.sideT >= SCORE_SIDE_TIME then sc.flips = sc.flips + 1 end
      sc.side, sc.sideT = side, 0
    end
    sc.sideT, sc.drifted = sc.sideT + dt, sc.drifted + dt
    sc.pts = sc.pts + angle / 15 * (S.speed / 10) * SCORE_RATE * scoreMult(sc) * dt
  elseif sc.alive then
    if sc.sliding then sc.sliding, sc.grace = false, SCORE_GRACE end
    sc.grace = sc.grace - dt
    if sc.grace <= 0 then scoreBank(sc) sc.grace = 0 end
  end

  if HAS.draw and not S.faded and not S.shy and (sc.alive or sc.shown > 0 or sc.lost > 0) then
    S.drew = true
    drawScore(sc, panelGeometry())
  end
end

-- ---- each frame ---------------------------------------------------------------------------------------------------

-- The throttle and brake, 0 to 1: the pad's triggers, else the game's own controls (a keyboard, or a pad the runner
-- reads in a way ViceHook doesn't see).
local function pedals(pad, speed)
  local throttle = pad and pad.rt or 0
  local brake = pad and pad.lt or 0
  if throttle < 0.05 and try("PAD::IS_CONTROL_PRESSED", 0, INPUT_ACCELERATE) == true then throttle = 1 end
  if brake < 0.05 and speed < 1.5 and try("PAD::IS_CONTROL_PRESSED", 0, INPUT_BRAKE) == true then brake = 1 end
  return throttle, brake
end

local KICK_MS = 400  -- a clutch kick's extra power fades out over this
local STALL_X = 0.07      -- below this share of the gear's top speed, in third or higher with the clutch out,
local STALL_MS = 500      -- for this long, the engine stalls
local RESTART_X = 0.12    -- it comes back in first or second, with the clutch in, in reverse or rolling this fast,
local CRANK_MS = 600      -- after cranking for this long
local STALL_DRAG = 3.0    -- m/s per second: a dead engine in gear drags the car to a stop
local LAUNCH_ARM_MS = 400 -- the brake and the throttle held this long, standing in first, arm launch control
local LAUNCH_MS = 1500    -- a launch's extra power fades out over this
local LAUNCH_REVS = 0.62  -- where the needle holds while it is armed
local HB_SPEED = 8.0      -- m/s: the handbrake assist works above this
local HB_MS = 600         -- its push fades out over this from when the handbrake goes on,
local HB_PUSH = 0.6       -- from this (m/s per second at each end of the car, full steering)
local HB_KICK = 1.3       -- letting the handbrake go with the throttle in: this much power,
local HB_KICK_MS = 500    -- fading out over this
-- Held in a slide, the handbrake carries it on, as locking the rear wheels does in a real car: of the speed lost while
-- it is held this share is given back along the way the car goes (the slide runs on further instead of stopping),
-- and while the car straightens up from the angle it had when the handbrake went on it is turned back toward it
-- (the tail stays out). His word (Dec 21, 1:11 AM): "the real car with the handbrake only engages kind of like the
-- rear tires ... I just wanted to help it extend the drift".
HAND.HB_CARRY = 0.5
HAND.HB_HOLD = 0.8        -- m/s per second at each end of the car, ten degrees or more straighter than at the start,
HAND.HB_FROM, HAND.HB_TO = math.rad(8), math.rad(45)  -- in slides of between these
local LF_SPEED, LF_ANGLE, LF_THROTTLE = 8.0, 12, 0.2  -- left-foot braking starts above these (m/s, degrees of slide),
local LF_SPEED_STAY, LF_ANGLE_STAY, LF_THROTTLE_STAY = 5.0, 6, 0.1  -- and carries on above these

function HAND.hbCarry(car, speed, dt)
  local a = math.acos(clamp(S.slipCos or 1, -1, 1))
  local sliding = S.onWheels and not S.reversing and speed > HB_SPEED and a >= HAND.HB_FROM and a <= HAND.HB_TO + 0.1
  if not sliding then
    S.hbAngle, S.hbSpeed = nil, nil
    return
  end
  local side = (S.slipSin or 0) < 0 and 1 or -1  -- the way the nose turns to slide more (the travel right of it: left)
  if not S.hbAngle or S.hbSide ~= side then S.hbAngle, S.hbSide = math.min(a, HAND.HB_TO), side end
  if S.hbSpeed and speed < S.hbSpeed then  -- give back part of what it lost since the last frame
    local give = (S.hbSpeed - speed) * HAND.HB_CARRY
    pushXY(car, -(S.slipSin or 0) * give, (S.slipCos or 1) * give)
  end
  S.hbSpeed = speed
  local short = S.hbAngle - a
  if short > 0 then twist(car, side * HAND.HB_HOLD * math.min(1, short / math.rad(10)) * dt) end
end

-- The handbrake: the game's own control, whatever button or key it is on (Cross / A on a pad in GTA VI). R1 was
-- taken for it here as well, as in GTA V, so R1 alone gave the assist's turn and kick with no handbrake on (his
-- word, Dec 21, 7:59 PM: "Handbrake on gta is x or a"). Not while the menu's combo is held.
local function handbrakeHeld()
  if S.comboSince then return false end
  return try("PAD::IS_CONTROL_PRESSED", 0, INPUT_HANDBRAKE) == true
end

-- The clutch pedal: pad_clutch or key_clutch held, with the clutch turned on. Never while a menu or the phone has
-- the buttons.
local function clutchHeld(pad, busy)
  if not cfg.clutch or busy then return false end
  if pad and cfg.pad_clutch ~= "" and pad[cfg.pad_clutch] == true and not HAND.navKey(cfg.pad_clutch) then
    return true
  end
  if cfg.key_clutch ~= "" and HAS.key_down and not S.badClutchKey then
    local ok, down = pcall(vh.key_down, cfg.key_clutch)
    if ok then return down == true end
    S.badClutchKey = true
    vh.log(TAG .. ": key_clutch \"" .. cfg.key_clutch .. "\" isn't a key name: no clutch key")
  end
  return false
end

-- The shift buttons are kept from the game for as long as the player drives: standing still and with the engine
-- stalled too. (Standing for a second with the throttle out they used to be the game's again, for a shop's menu the
-- mod might not know of; so a stalled car, which stands, had Circle and Square doing the game's things while he
-- shifted down to start it. His word, Dec 22, 1:15 AM: "when the car is stalled, circle and square are active. So
-- let's make sure that doesn't work", "completely disabled" but for the phone and the menus.) The game gets them
-- with the phone or a menu open, in a shop or a garage (standAside) and in the pause menu: BUSY, and release.
function HAND.hideNow(busy)
  local hide = (cfg.block_buttons and not busy) and hideMask() or 0
  if S.gunOut then hide = hide & ~(1 << SDL_BUTTON.lb) end  -- (L1 puts it away: HAND.gun)
  if S.spawnArm and not busy then hide = hide | HAND.SPAWN_HIDE end
  if S.nav then hide = hide & ~HAND.NAV_FREE end  -- (Quick Navigation's buttons are the game's: HAND.navTick)
  if S.menuOpen then hide = MENU_HIDE end
  return hide
end

-- ---- the game's own gearbox (native_gears) -----------------------------------------------------------------------
-- With native_gears on, the plugin finds the player's car's own gearbox and holds the gear the mod asks for: each car
-- keeps its own gear count, ratios, shifts and sound, and the mod only says which gear. No speed cap, no bog, no
-- shift gap of the mod's: the game's gearbox does those. The plugin says what it found about ten times a second;
-- when it can't (another game build, an electric car), the mod's own gears carry on as before.
-- Reverse is the game's own, from first: braking to a stop in first backs the car up as it always did. A car held in
-- a higher gear keeps pulling at a crawl and never quite stops (the engine stays coupled), so braking to a near
-- stop drops it to first, once for each stop (as vise-manuals found and does).
HAND.NATIVE = {ok = false, ROLL = 0.6, MOVING = 1.5}  -- m/s: the roll to first under ROLL, armed again over MOVING
function HAND.nativeOn(now)
  local N = HAND.NATIVE
  return cfg.native_gears and N.ok and now - (N.at or -1e9) < 600 and (N.count or 0) >= 2
end
function HAND.nativeTick(now, dt, car, pad, speed, busy)
  local N = HAND.NATIVE
  if S.n ~= N.count then S.n = N.count S.gear = clamp(S.gear, 1, S.n) end
  -- coming to it (a new car, the switch, a respawn): the gear the game has in now, first if that is reverse
  if S.wantBest or not N.live then S.gear, S.wantBest, N.live = clamp(N.gear or 1, 1, S.n), false, true end
  if S.wantUp then
    if S.gear < S.n then S.gear = S.gear + 1 flash("up", now) else flash("top", now) end
  end
  if S.wantDown then
    if S.gear > 1 then S.gear = S.gear - 1 flash("down", now) else flash("bottom", now) end
  end
  S.wantUp, S.wantDown = false, false
  local throttle, brake = pedals(pad, speed)
  if speed > N.MOVING then
    N.rolls = true
  elseif N.rolls and speed < N.ROLL and brake > 0.5 and throttle < 0.25 and not S.reversing then
    N.rolls = false
    if S.gear > 1 then S.gear = 1 flash("down", now) end
  end
  S.throttle, S.clutchIn = throttle, false  -- (no clutch on the game's gearbox: the button does nothing there)
  S.prevSpeed = speed  -- (for the check on the pushes, next frame: pushCheck)
  S.rpm = S.rpm + (clamp(N.rpm or IDLE, 0, 1) - S.rpm) * math.min(1, dt * 14)
  S.limiting = S.rpm >= 0.97 and throttle > 0.3 and not S.stalled
  -- the key still works on the game's gearbox: off when got in, a half turn starts it
  if S.stalled and HAND.keyed(pad) then
    HAND.keyTick(now, dt, car, pad, busy, speed, throttle, true)
  elseif S.stalled or S.engineCut then
    S.stalled, S.keyOff, S.crankUntil = false, false, nil
    if S.engineCut then HAND.engine(car, true) end
  end
  HAND.keyHold(now, car)
  -- left-foot braking, brake strength and the handbrake assist as on the mod's own gears; of the engine's power only
  -- what config.lua's power and the handbrake's kick ask for (a low gear pulls harder by itself here)
  HAND.assists(now, dt, car, pad, speed, throttle, brake, busy, S.stalled, false)
  local kick = 1
  if now < S.kickUntil then kick = 1 + (S.kickPower - 1) * (S.kickUntil - now) / (S.kickMs or KICK_MS) end
  local power = S.stalled and 1 or math.min(5, cfg.power * kick)
  if power > 1.001 or S.powered then
    -- (the game's own power exactly, once the extra is gone: not the last hair of a fading kick, for good)
    try("VEHICLE::SET_VEHICLE_CHEAT_POWER_INCREASE", car, power > 1.001 and power or 1.0)
    S.powered = power > 1.001
  end
  S.holdGear = S.gear
  sendState(now, 0, HAND.hideNow(busy))
  S.sentThisFrame = true
end

-- ---- the ignition ---------------------------------------------------------------------------------------------
-- With ignition on, a stalled engine is really off (the game's own engine, sound and lights), and so is a standing
-- car's when the player gets in. A half turn of the left stick, like a key, within KEY_MS cranks it; it catches in
-- first or second, with the clutch in, in reverse or rolling fast enough, as a stall's restart always did.
-- The engine is handled as Vice Bike's kickstart handles it, which is proven in his game: the game is asked to keep
-- it off on every frame (it starts it again by itself otherwise), and a car that drives off on the throttle all the
-- same is given up on: twice, and the key is left out for the run (the log says so). Without a pad, and with no
-- key_ignition set, there is nothing to turn the key with: the engine is the game's, a stall the mod's own.
HAND.KEY_TURN = math.pi  -- half a circle
HAND.KEY_MS = 1500       -- to be turned within this long
HAND.KEY_RING = 0.6      -- the stick at least this far out
HAND.KEY_FLICK = 2.5     -- radians between two frames: more is the stick thrown across, not turned
-- The key turned, the engine catches after this long on the starter (a stall's own restart, with no key to turn,
-- takes CRANK_MS). It was CRANK_MS here too: his word (Dec 22, 12:00 AM), "after I started and I have R2 held down,
-- it does take a little bit": the half turn has taken its time already.
HAND.KEY_CRANK = 200
-- For this long after the key's start the game is asked to keep the engine on, on every frame, as it is asked to
-- keep it off while it is off. His word (Dec 22, 1:16 AM), the throttle held all the way after a stall: "sometimes
-- it goes and then it seems like it stops and then it gets turned on again". It doesn't happen in the stand-in and
-- his log had nothing; the likeliest cause is the game's own start (the throttle asks for one while the engine is
-- off) running on after the mod's and taking the engine through its starter once more. A stall and each turn of the
-- key say a line in the log (the first forty), so the next time it shows what the mod did.
HAND.KEY_HOLD = 1500
function HAND.keyHold(now, car)
  if not S.keyHoldUntil then return end
  if now >= S.keyHoldUntil or S.stalled or S.engineCut then S.keyHoldUntil = nil return end
  try(HAND.KEYS.ENGINE, car, true, true, false)
end
function HAND.keySay(fmt, ...)
  HAND.KEYS.said = (HAND.KEYS.said or 0) + 1
  if HAND.KEYS.said <= 40 then vh.log(TAG .. ": " .. string.format(fmt, ...)) end
end
HAND.KEYS = {strikes = 0, off = false, ENGINE = "VEHICLE::SET_VEHICLE_ENGINE_ON"}
-- Is there a key to turn here?
function HAND.keyed(pad)
  local K = HAND.KEYS
  return cfg.ignition and not K.off and not broken[K.ENGINE] and
         (pad ~= nil or (cfg.key_ignition ~= "" and HAS.key_down))
end
function HAND.engine(car, on)
  -- (the vehicle, running or not, at once, and whether the game may not start it by itself)
  try(HAND.KEYS.ENGINE, car, on, true, not on)
  if not on and not S.engineCut then S.keyV0, S.keyGasMs = S.speed or 0, 0 end
  S.engineCut = not on
end
-- The engine didn't stay off: it is the game's again, on this car and, the second time, for the run.
function HAND.keyGive(car, speed)
  local K = HAND.KEYS
  K.strikes = K.strikes + 1
  K.off = K.strikes >= 2
  S.stalled, S.keyOff, S.crankUntil, S.stallSince = false, false, nil, nil
  HAND.engine(car, true)
  vh.log(string.format("%s: the engine didn't stay off (%.0f km/h on the throttle): no key %s", TAG, speed * 3.6,
    K.off and "again this run" or "for this start"))
end
-- Each frame with the engine off and a key to turn. CATCHES: would it start now (the gear, the clutch)?
function HAND.keyTick(now, dt, car, pad, busy, speed, throttle, catches)
  HAND.engine(car, false)
  if throttle > 0.5 then S.keyGasMs = (S.keyGasMs or 0) + dt * 1000 end
  if (S.keyGasMs or 0) > 800 and speed > (S.keyV0 or 0) + 4 then return HAND.keyGive(car, speed) end
  if S.crankUntil then
    if now >= S.crankUntil then
      S.crankUntil = nil
      if catches then
        S.stalled, S.keyOff, S.keyStartedAt, S.keyHoldUntil = false, false, now, now + HAND.KEY_HOLD
        HAND.engine(car, true)
        HAND.keySay("the key turned: the engine started (gear %d, %.0f km/h, throttle %.0f %%)", S.gear, speed * 3.6,
          throttle * 100)
      else
        S.keyNoCatch = now  -- turned over, didn't catch: in gear, the clutch out
        HAND.keySay("the key turned: no start in gear %d with the clutch out (first or second starts it)", S.gear)
        if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 150, 160) end
      end
    end
  elseif HAND.keyTurned(pad, now, busy) then
    S.crankUntil = now + HAND.KEY_CRANK
  end
end
-- What the panel says with the engine off (steady: how to start it is on the key's dial, HAND.keyDial)
function HAND.offWord()
  if S.engineCut and S.crankUntil then return "STARTING" end
  return S.keyOff and "ENGINE OFF" or "STALLED"
end

-- The key's dial, in the look of Vice Bike's kickstart dial (his asks, Dec 21: "white, clear, somewhere in the
-- middle"; then no words on it, only the left stick's mark and a little arrow for the way to turn it; then off the
-- car, a little right and lower). While the engine is off: the left stick as a white ring with L in it (its cap
-- leaning the way the stick does) and an arc of dots over it, the half turn, ending in an arrowhead. The dots light
-- up as the stick goes round; all of it turns green as the engine catches, and goes.
-- Every white mark has a dark rim under it (K.RIM: a dot, a ring or an arrowhead a little bigger, drawn first): his
-- word, Dec 22, 4:01 AM, "the engine starts sometimes if the surface is too light, you can't really see it". White
-- alone was lost on a pale road, sand and the sky; on dark ground the rims don't show and it looks as it did. About
-- thirty five things drawn, while the engine is off.
HAND.KD = {X = 0.68, Y = 0.72, R = 32, N = 13, RIM = 0x12061AB0, styles = {}, made = 0}
function HAND.kdWrite(g, text, x, y, size, color, align)
  local K = HAND.KD
  if HAS.styled then
    if K.sig ~= g.sig then K.sig, K.styles = g.sig, {} end
    local key = (size * 4 + align) * 0x100000000 + color
    local st = K.styles[key]
    if st == nil and K.made < 40 then
      K.made = K.made + 1
      st = vh.text_style({size = g.H(size), font = 1, color = color, align = align, outline = g.H(size * 0.07),
        outline_color = 0x12061AFF}) or false
      K.styles[key] = st
    end
    if st then return vh.draw.text_styled(text, x, y, 0, 0, st) end
  end
  vh.draw.text(text, x, y, g.H(size), color, align, 1)
end
function HAND.kdDot(g, x, y, d, c, ring)
  if HAS.gradient then
    vh.draw.gradient(x - g.W(d / 2), y - g.H(d / 2), g.W(d), g.H(d), c, c, false, g.H(d / 2), ring and g.H(ring))
  elseif not ring then
    vh.draw.rect(x - g.W(d / 2), y - g.H(d / 2), g.W(d), g.H(d), c)
  end
end
function HAND.keyDial(now, g)
  local K = HAND.KD
  local started = S.keyStartedAt and now - S.keyStartedAt < 900
  if not (S.engineCut or started) or S.shy then return end
  S.drew = true
  local cx, cy, r = K.X, K.Y, K.R
  local function at(a, rr) return cx + g.W(rr or r) * math.cos(a), cy - g.H(rr or r) * math.sin(a) end
  local green = started or S.crankUntil
  local done = green and 1 or math.min(1, math.abs(S.keyAng or 0) / HAND.KEY_TURN)
  local lit = math.floor(done * K.N + 0.5)
  local hot = green and 0x6CF08AFF or 0xFFFFFFFF
  if not green and S.keyNoCatch and now - S.keyNoCatch < 700 then hot = 0xFF3B30FF end  -- turned over, no catch
  -- the arc: the half turn from the left over the top to the right, lit from where the turn began
  local fromRight = (S.keyAng or 0) > 0
  for i = 0, K.N - 1 do
    local on = fromRight and i < lit or (not fromRight and i >= K.N - lit)
    local x, y = at(math.pi * i / (K.N - 1))
    HAND.kdDot(g, x, y, on and 10 or 8, K.RIM)
    HAND.kdDot(g, x, y, on and 6 or 4, on and hot or 0xFFFFFF80)
  end
  -- the arrowhead at the arc's right end, pointing on round (down): the way to turn
  local ax, ay = at(0)
  local tip = g.H(9)
  vh.draw.poly({ax - g.W(10.5), ay + g.H(0.5), ax + g.W(10.5), ay + g.H(0.5), ax, ay + tip + g.H(5)}, K.RIM)
  vh.draw.poly({ax - g.W(7), ay + g.H(2), ax + g.W(7), ay + g.H(2), ax, ay + tip + g.H(2)}, hot)
  -- the left stick: a ring with L in it, the cap leaning the way the stick does
  local lx, ly = 0, 0
  if not green and HAS.pad then
    local pad = HAND.pad()
    lx, ly = pad and tonumber(pad.lx) or 0, pad and tonumber(pad.ly) or 0
  end
  local sx, sy = cx + g.W(6 * lx), cy - g.H(6 * ly)
  HAND.kdDot(g, cx, cy, 33, 0x12061A90, 4.5)
  HAND.kdDot(g, cx, cy, 30, 0xFFFFFF50, 1.5)
  HAND.kdDot(g, sx, sy, 22, 0x12061AC0)
  HAND.kdDot(g, sx, sy, 22, hot, 1.5)
  HAND.kdWrite(g, "L", sx, sy - g.H(9), 16, hot, 1)
end

function HAND.keyTurned(pad, now, busy)
  if cfg.key_ignition ~= "" and HAS.key_down and not busy then
    local ok, down = pcall(vh.key_down, cfg.key_ignition)
    if ok and down then S.keyAng, S.keyPrev = 0, nil return true end
  end
  local lx, ly = pad and pad.lx or 0, pad and pad.ly or 0
  if busy or type(lx) ~= "number" or type(ly) ~= "number" or lx * lx + ly * ly < HAND.KEY_RING ^ 2 then
    S.keyAng, S.keyPrev, S.keyFrom = 0, nil, nil
    return false
  end
  local a = math.atan(ly, lx)
  if not S.keyPrev or now - (S.keyFrom or now) > HAND.KEY_MS then
    S.keyAng, S.keyPrev, S.keyFrom = 0, a, now
    return false
  end
  local d = (a - S.keyPrev + math.pi) % (2 * math.pi) - math.pi
  S.keyPrev = a
  -- a flick across the middle, not a turn (a quick turn still counts when the mod misses a frame of it)
  if math.abs(d) > HAND.KEY_FLICK then S.keyAng, S.keyFrom = 0, now return false end
  -- one way only: turning back undoes it
  S.keyAng = S.keyAng + d
  if math.abs(S.keyAng) >= HAND.KEY_TURN then
    S.keyAng, S.keyPrev, S.keyFrom = 0, nil, nil
    return true
  end
  return false
end

-- The driving add-ons that have nothing to do with which gearbox does the gears (left-foot braking, brake strength,
-- the handbrake assist): the same on the mod's own gears and on the game's. DEAD: the engine is off.
function HAND.assists(now, dt, car, pad, speed, throttle, brake, busy, dead, clutch)
  -- left-foot braking (drift mode): in a slide with the throttle held, the brake pedal is kept from the game (its
  -- brake would end the slide) and slows the car gently instead, against the way it travels: the same on every car.
  -- The brake alone, the throttle lifted, is the game's own
  local lf = false
  if cfg.left_foot_brake > 0 and not cfg.race and not busy and not dead and not S.noPush and S.onWheels and
     not S.reversing and brake > 0.05 and not broken["PAD::DISABLE_CONTROL_ACTION"] and
     not broken["ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS"] then
    local slide = math.deg(math.acos(clamp(S.slipCos, -1, 1)))
    if S.lfb then
      lf = throttle > LF_THROTTLE_STAY and speed > LF_SPEED_STAY and slide > LF_ANGLE_STAY
    else
      lf = throttle > LF_THROTTLE and speed > LF_SPEED and slide > LF_ANGLE
    end
  end
  if lf then
    try("PAD::DISABLE_CONTROL_ACTION", 0, INPUT_BRAKE, true)
    local v = math.sqrt(S.vx * S.vx + S.vy * S.vy)
    if v > 1 and S.heading then
      local dv = math.min(cfg.left_foot_brake * brake * dt, PUSH_MOST)
      local fx, fy = math.cos(S.heading), math.sin(S.heading)
      local ux, uy = S.vx / v, S.vy / v
      pushXY(car, -dv * (ux * fy - uy * fx), -dv * (ux * fx + uy * fy))
      S.lfFrom, S.lfDv, S.lfDt = speed, dv, dt
    end
  end
  S.lfb = lf

  -- Brake strength (his ask, Dec 21 12:03 PM): the game's foot brake, made stronger or weaker by a push along the
  -- way the car travels, in proportion to the pedal. GTA VI gives a mod no brake force to set, so this is the same
  -- kind of push as left-foot braking's; HAND.BRAKE is about what the game's brake does at the full pedal.
  -- (a keyboard's brake has no pedal to read, and pedals() only looks at it standing: pressed is the full pedal)
  local pedal = brake
  if cfg.brake_strength ~= 1 and pedal < 0.05 and speed > 2 and not S.reversing and not lf and
     try("PAD::IS_CONTROL_PRESSED", 0, INPUT_BRAKE) == true then
    pedal = 1
  end
  if cfg.brake_strength ~= 1 and not lf and not busy and not dead and not S.noPush and S.onWheels and
     not S.reversing and pedal > 0.05 and speed > 2 and not broken["ENTITY::APPLY_FORCE_TO_ENTITY_CENTER_OF_MASS"] then
    local v = math.sqrt(S.vx * S.vx + S.vy * S.vy)
    if v > 1 and S.heading then
      local dv = (cfg.brake_strength - 1) * HAND.BRAKE * pedal * dt
      local fx, fy = math.cos(S.heading), math.sin(S.heading)
      local ux, uy = S.vx / v, S.vy / v
      pushXY(car, -dv * (ux * fy - uy * fx), -dv * (ux * fx + uy * fy))
    end
  end

  -- the handbrake assist (drift mode): with the steering over, the car is turned in a little more while the
  -- handbrake first bites (less the further it already slides); let go with the throttle in, a short kick
  local hb = false
  if cfg.handbrake_assist and not cfg.race and not busy and (speed > HB_SPEED or S.hbHeld) then
    hb = handbrakeHeld()
    if hb and not S.hbSaid then
      S.hbSaid = true  -- (once a load, for the log: here the game does say when the handbrake is on)
      vh.log(TAG .. ": the handbrake is on (the game's own control says so): its drift assist works here")
    end
  end
  if hb then
    if not S.hbHeld then S.hbSince = now end
    local lx = pad and type(pad.lx) == "number" and pad.lx or 0
    local since = now - S.hbSince
    if since < HB_MS and S.onWheels and not S.reversing and speed > HB_SPEED and math.abs(lx) > 0.2 then
      local slide = math.deg(math.acos(clamp(S.slipCos, -1, 1)))
      twist(car, (lx < 0 and 1 or -1) * HB_PUSH * math.min(1, math.abs(lx)) * (1 - since / HB_MS) *
        clamp((35 - slide) / 20, 0, 1) * dt)
    end
    HAND.hbCarry(car, speed, dt)
  else
    S.hbAngle, S.hbSpeed = nil, nil
  end
  if not hb and S.hbHeld and S.hbSince then
    if now - S.hbSince >= 150 and speed > HB_SPEED and throttle > 0.5 and not clutch and not dead and
       now >= S.kickUntil then
      S.kickUntil, S.kickMs, S.kickPower = now + HB_KICK_MS, HB_KICK_MS, HB_KICK
    end
    S.hbSince = nil
  end
  S.hbHeld = hb
end

local function gearbox(now, dt, car, pad, speed)
  local busy = S.viceMenu or S.menuOpen or HAND.phoneOpen() or S.aside ~= nil
  local up = pad and cfg.pad_up ~= "" and pad[cfg.pad_up] == true and not HAND.navKey(cfg.pad_up) or false
  local down = pad and cfg.pad_down ~= "" and pad[cfg.pad_down] == true and not HAND.navKey(cfg.pad_down) or false
  local clutch = clutchHeld(pad, busy)
  pushCheck(car, speed, dt, now)
  if not busy then
    if up and not S.padUp and not down then S.wantUp = true end
    if down and not S.padDown and not up then S.wantDown = true end
    if cfg.block_buttons and ((up and not S.padUp) or (down and not S.padDown)) then
      S.padShifts = (S.padShifts or 0) + 1
    end
  end
  S.padUp, S.padDown = up, down
  if S.armKey then
    -- just got into a standing car, with a key to turn: the engine is off until it is turned
    S.armKey = false
    if HAND.keyed(pad) and speed < 2 then S.stalled, S.keyOff = true, true end
  end
  if HAND.nativeOn(now) then return HAND.nativeTick(now, dt, car, pad, speed, busy) end
  if HAND.NATIVE.live then HAND.NATIVE.live, S.wantBest = false, true end  -- back on the mod's own gears
  S.holdGear = 0
  if S.n ~= S.simN and S.simN then S.n = S.simN S.gear = clamp(S.gear, 1, S.n) end
  if S.wantBest then S.gear, S.wantBest, S.limiting, S.limCap = bestGear(speed), false, false, nil end
  if S.wantUp then shiftUp(now, clutch) end
  if S.wantDown then shiftDown(now, clutch) end
  S.wantUp, S.wantDown = false, false

  local g, n = S.gear, S.n
  local top = S.tops[g]
  local throttle, brake = pedals(pad, speed)
  S.throttle = throttle
  -- the clutch let out with the revs above the wheels': a kick, harder the further apart they were
  if S.clutchIn and not clutch and not busy and cfg.clutch_kick > 0 then
    local gap = S.rpm - clamp(speed / top, IDLE, 1)
    if gap > 0.1 then S.kickUntil, S.kickMs, S.kickPower = now + KICK_MS, KICK_MS, 1 + cfg.clutch_kick * gap end
  end
  S.clutchIn = clutch
  local wasLimiting = S.limiting
  local road = speed / top
  local x = road

  -- the stall, where the bog ends: a gear far too high for a car that is almost standing, the clutch out. The engine
  -- comes back in first or second, with the clutch in, in reverse, or rolling fast enough for the gear, after a
  -- moment's cranking
  local keyed = HAND.keyed(pad)
  if S.stalled and keyed then
    HAND.keyTick(now, dt, car, pad, busy, speed, throttle, g <= 2 or clutch or S.reversing or road >= RESTART_X)
  elseif S.engineCut then
    S.stalled, S.keyOff, S.crankUntil = false, false, nil
    HAND.engine(car, true)  -- the ignition switched off, or the pad gone, with the engine off
  elseif not (cfg.stall and cfg.lug) then
    S.stalled, S.keyOff, S.stallSince, S.crankUntil = false, false, nil, nil
  elseif S.stalled then
    if g <= 2 or clutch or S.reversing or road >= RESTART_X then
      S.crankUntil = S.crankUntil or now + CRANK_MS
      if now >= S.crankUntil then S.stalled, S.keyOff, S.crankUntil = false, false, nil end
    else
      S.crankUntil = nil
    end
  elseif g >= 3 and road < STALL_X and not clutch and not S.reversing and S.onWheels then
    S.stallSince = S.stallSince or now
    if now - S.stallSince >= STALL_MS then
      S.stalled, S.stallSince, S.kickUntil, S.shock = true, nil, 0, nil
      if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 220, 200) end
      if keyed then HAND.engine(car, false) end
      HAND.keySay("stalled in gear %d at %.0f km/h (throttle %.0f %%)%s", g, speed * 3.6, throttle * 100,
        S.keyStartedAt and now - S.keyStartedAt < 5000 and
        string.format(", %.1f s after the key's start", (now - S.keyStartedAt) / 1000) or "")
    end
  else
    S.stallSince = nil
  end
  HAND.keyHold(now, car)
  local dead = S.stalled

  -- launch control: standing in first with the brake and the throttle down, the revs hold and the car with them;
  -- the brake let go, it goes with more power, fading out
  local launch = false
  if cfg.launch_control and g == 1 and not clutch and not busy and not dead and S.onWheels and not S.reversing and
     throttle > 0.8 then
    if S.launchArmed then
      if brake < 0.2 then
        S.launchArmed, S.launchSince = false, nil
        if cfg.launch_boost > 1 then
          S.kickUntil, S.kickMs, S.kickPower = now + LAUNCH_MS, LAUNCH_MS, cfg.launch_boost
        end
      elseif speed > 2 then
        S.launchArmed, S.launchSince = false, nil
      else
        launch = true
      end
    elseif speed < 1 and brake > 0.5 and throttle > 0.9 then
      S.launchSince = S.launchSince or now
      if now - S.launchSince >= LAUNCH_ARM_MS then
        S.launchArmed, launch = true, true
        if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 80, 180) end
      end
    else
      S.launchSince = nil
    end
  else
    S.launchArmed, S.launchSince = false, nil
  end
  S.launching = launch
  -- sliding with the throttle in, the wheels turn faster than the car moves: the revs run ahead of the road speed
  local spin = 1
  if S.onWheels and not S.reversing then spin = 1 + 1.5 * throttle * clamp(1 - S.slipCos, 0, 0.3) end
  x = x * spin

  -- how quickly this car really speeds up in a good gear, for the bog
  local a = S.prevSpeed and (speed - S.prevSpeed) / dt or 0
  S.prevSpeed = speed
  S.accS = S.accS + (a - S.accS) * math.min(1, dt * 8)
  if throttle > 0.8 and S.onWheels and not S.reversing and x > 0.4 and x < 0.97 and now >= S.cutUntil and
     not clutch and now >= S.kickUntil then
    S.accRef = math.max(S.accRef * (1 - 0.05 * dt), math.min(S.accS, 20))
  end

  -- the cap: the limiter, then a downshift's braking, the bog, the shift's gap; the clutch, a dead engine and
  -- launch control's hold over all
  local cap
  local free = S.reversing or (speed < 1.0 and brake > 0.2 and throttle < 0.1)
  if not free then
    if g < n then
      -- in a slide the limiter only sounds sooner: its cap stays at the gear's top speed, so the wheels keep spinning.
      -- In race mode wheelspin that reaches it gains no more speed (but isn't braked either).
      local limit = top
      if cfg.race and spin > 1 then limit = math.max(top / spin, math.min(speed, top)) end
      if not S.limCap or limit >= S.limCap then
        S.limCap = limit
      else
        S.limCap = math.max(limit, math.min(S.limCap, speed + 0.5) - cfg.downshift_braking * dt)
      end
      cap = S.limCap
    else
      S.limCap = nil
    end
    if S.onWheels then
      local p = pull(x, g)
      if p < 0.999 and throttle > 0.05 then
        cap = math.min(cap or math.huge, speed + math.max(0.3, p * S.accRef) * dt * 1.5)
      end
      if now < S.cutUntil then cap = math.min(cap or math.huge, math.max(speed, S.shiftSpeed)) end
    end
  else
    S.limCap = nil
  end
  -- out of gear: no drive either way. The game's own drive still pushes while the throttle is in, so the cap comes
  -- down as a coasting car slows (rolling and air), from where it was: the speed follows it
  if clutch then
    S.coastCap = math.min(S.coastCap or speed, speed) - (0.25 + 0.0025 * speed ^ 1.5) * dt
    cap = S.coastCap
  elseif dead and not free and not (brake > 0.2 and throttle < 0.1) then
    -- a dead engine in gear: no drive, and it drags the car to a stop (the brake alone is left to the game: it
    -- is also how the car is put into reverse)
    S.coastCap = math.min(S.coastCap or speed, speed) - STALL_DRAG * dt
    cap = S.coastCap
  else
    S.coastCap = nil
  end
  if launch then cap = 0.05 end
  if cap then cap = math.max(cap, 0.05) end
  S.limiting = g < n and x >= 0.995 and not dead
  if clutch then S.limiting = throttle > 0.3 and S.rpm >= (wasLimiting and 0.9 or 0.95) and not dead end

  -- engine braking off the throttle (most in a low gear near its top, none in a deep slide), and an unmatched
  -- downshift's jolt: small pushes against the car, along its nose
  if S.shock and now >= S.shock.till then S.shock = nil end
  if S.onWheels and not clutch and not dead and not S.reversing and speed > 3 and not S.noPush then
    local grip = clamp((S.slipCos - 0.5) / 0.4, 0, 1)
    local slow = 0
    if cfg.engine_braking > 0 and throttle < 0.05 then
      local share = n > 1 and (n - g) / (n - 1) * 0.8 + 0.2 or 1
      slow = cfg.engine_braking * share * clamp(road, 0, 1) * grip * dt
      if brake < 0.05 and not S.shock and slow > 0 then S.ebFrom, S.ebDv, S.ebDt = speed, slow, dt end
    end
    if S.shock and now >= S.shock.from then slow = slow + S.shock.dv * grip * dt * 1000 / SHOCK_MS end
    push(car, -slow)
  end

  HAND.assists(now, dt, car, pad, speed, throttle, brake, busy, dead, clutch)
  sendState(now, cap, HAND.hideNow(busy))
  S.sentThisFrame = true

  -- a short gear pulls harder than the game's automatic would here (that one keeps about 65 % of its range); race
  -- mode leaves the game's own pull
  local boost = 1
  if cfg.low_gear_torque > 1 and not free and not cfg.race then
    boost = clamp(clamp(speed / 0.65, S.tops[1], S.vmax) / top, 1, cfg.low_gear_torque)
  end
  local kick = 1
  if now < S.kickUntil and not clutch then
    kick = 1 + (S.kickPower - 1) * (S.kickUntil - now) / (S.kickMs or KICK_MS)
  end
  if dead then boost, kick = 1, 1 end
  local power = math.min(5, cfg.power * boost * kick)
  if power > 1.001 or S.powered then
    -- (the game's own power exactly, once the extra is gone: not the last hair of a fading kick, for good)
    try("VEHICLE::SET_VEHICLE_CHEAT_POWER_INCREASE", car, power > 1.001 and power or 1.0)
    S.powered = power > 1.001
  end

  -- without the plugin: the backup limiter, if asked for
  if S.plugin == false and cfg.hard_limiter and g < n and S.onWheels and not S.reversing and S.slipCos > 0.95 and
     speed > top * 1.04 and not clutch then
    local hold = speed <= top * 1.12 and top * 1.02 or math.max(top, speed - 20.0 * dt)
    try("VEHICLE::SET_VEHICLE_FORWARD_SPEED", car, hold, false)
    if not S.backstopSaid then
      S.backstopSaid = true
      vh.log(string.format("%s: the backup limiter held gear %d at %.0f km/h", TAG, g, top * 3.6))
    end
  end

  -- the rev needle
  local target
  if dead then
    target = S.crankUntil and 0.07 + 0.02 * math.sin(now / 18) or 0  -- still, or turning over on the starter
  elseif clutch then
    target = IDLE + (1 - IDLE) * throttle  -- out of gear: the throttle alone
  elseif launch then
    target = LAUNCH_REVS + 0.02 * math.sin(now / 30)
  elseif S.reversing then
    target = clamp(speed / (S.tops[1] * 0.6), IDLE, 1)
  else
    target = math.max(IDLE, math.min(x, 1.0))
    local slip = SLIP[g] or 0.08
    if throttle > 0.05 and x < slip + 0.15 and S.onWheels then
      target = math.max(target, IDLE + (slip + 0.15 - IDLE) * throttle)
    end
    if not S.onWheels and throttle > 0.05 then target = math.max(target, 0.85 * throttle) end
  end
  if S.limiting then target = 0.965 + 0.035 * math.sin(now / 25) end
  local rate = clutch and (target > S.rpm and 5 or 2.5) or 14  -- out of gear the engine revs up and down freely
  if dead then
    rate = 6
  elseif now < S.blipUntil and not clutch then  -- a rev-matched downshift: the needle flicks up past the new revs
    target, rate = math.min(1, target + BLIP), 30
  end
  S.rpm = S.rpm + (target - S.rpm) * math.min(1, dt * rate)
end

-- ---- the limiter's buzz -------------------------------------------------------------------------------------------

-- The pad's rumble: one held rumble, not pulses. NEAR: the needle has reached the shift point (where the gear
-- panel's bar blinks) with the throttle in and a gear left to go up to. ON: on the limiter with the throttle in.
-- While either holds the pad rumbles without a break, and it stops with the shift (or as the revs fall). The game
-- shakes the pad itself all the time (the road, the engine) and each of its shakes takes the place of the mod's:
-- one long shake was gone within a frame or two (barely felt), and one every 100 ms came through as pulses. So the
-- mod asks again on every frame, each time for a short while, and the pad never gets to stop in between. The
-- number is buzz_peak at the top of the "Shift rumble" slider (buzz_strength 3) and less below: 180 is the heavy
-- motor in the pad's left grip, and 255 landed on the light one.
-- With the slider at the top both sides shake: the game takes one number at a time and each number is one motor, so
-- the two are asked for in turn, one a tick, and neither has time to stop. His word (Dec 21, 2:26 AM): "I personally
-- don't think the rumble is strong enough. Maybe if everything was vibrating at the same time". HAND.BUZZ_LIGHT = nil
-- is the heavy motor alone again.
HAND.BUZZ_LIGHT = 255
function HAND.buzz()
  S.buzzTurn = not S.buzzTurn
  if HAND.BUZZ_LIGHT and cfg.buzz_strength >= 3 and S.buzzTurn then return HAND.BUZZ_LIGHT end
  return clamp(math.floor(cfg.buzz_peak * cfg.buzz_strength / 3 + 0.5), 1, 255)
end
local BUZZ_MS, BUZZ_LINGER = 250, 150
local function limiterBuzz(now, near, on)
  if cfg.limiter_buzz and (near or on) then
    S.buzzing, S.buzzOff, S.buzzGear = true, nil, S.gear
    try("PAD::SET_CONTROL_SHAKE", 0, BUZZ_MS, HAND.buzz())
  elseif S.buzzing then
    -- a shift or falling revs stop it at once; a flicker of the limiter doesn't make a gap
    S.buzzOff = S.buzzOff or now
    if not cfg.limiter_buzz or S.buzzGear ~= S.gear or S.rpm < 0.9 or now - S.buzzOff >= BUZZ_LINGER then
      buzzStop()
    else
      try("PAD::SET_CONTROL_SHAKE", 0, BUZZ_MS, HAND.buzz())
    end
  end
end

local function hello(now)
  -- the plugin answers a hello; ask every 2 s for half a minute, as either side may start first
  if S.plugin == true or S.hellos >= 15 or now - S.helloAt <= 2000 then return end
  S.hellos, S.helloAt = S.hellos + 1, now
  vh.emit("viceshift:hello", {})
  if S.hellos == 15 then
    S.plugin = false
    vh.log(TAG .. ": ViceShift.asi didn't answer: no speed-cap limiter and no hidden buttons this run. " ..
      "Is it in the mods folder next to ViceHook.dll?")
    if cfg.native_gears then
      vh.log(TAG .. ": native_gears is on, but the game's own gearbox needs ViceShift.asi: the mod's own gears " ..
        "instead")
    end
  end
end

-- The game's clock stops while it is paused (the pause menu, the map). Trusted once it has been seen to move.
local function pausedNow(now)
  if not HAS.game_time then return false end
  local gt = HAND.gameTime()
  if type(gt) ~= "number" then return false end
  if gt ~= S.gameTime then
    if S.gameTime then S.gameTimeMoves = math.min(S.gameTimeMoves + 1, 10) end
    S.gameTime, S.gameTimeAt = gt, now
  end
  return S.gameTimeMoves >= 3 and now - S.gameTimeAt > 150
end

-- ---- standing aside: a shop, a garage ------------------------------------------------------------------------------
-- In a repair, paint or mod shop the game takes the car, shows its own menu and wants Circle to back out. The mod
-- can't ask the game "is this a shop", so it goes by what it can see: the car stands still inside a building, or the
-- screen faded to black and the car hasn't driven off since. Then the mod stands aside: the game's own camera, no
-- gear panel, no shifting, and the shift buttons are the game's again; the car drives on the game's own gears
-- meanwhile. It comes back when the car drives off.
local ASIDE_STILL_MS = 700  -- standing this long inside a building
local ASIDE_FADE_MS = 4000  -- or standing within this long of a fade
local ASIDE_GO = 2.5        -- m/s: driving again (or half that, with the throttle in)
local AFTER_FADE = "standing after a fade"
local function standAside(now, car, speed, pad)
  if S.faded then S.fadedAt = now end
  if speed < 0.5 then S.stoodSince = S.stoodSince or now else S.stoodSince = nil end
  local throttle = pad and type(pad.rt) == "number" and pad.rt or 0
  if S.aside then
    -- Back once the car drives off; after a fade alone (a respawn in a race puts the car back standing, behind a
    -- fade), as soon as the throttle goes in. In the gear for its speed: first, from a standstill.
    if not S.faded and (speed > ASIDE_GO or (speed > ASIDE_GO / 2 and throttle > 0.3) or
                        (S.aside == AFTER_FADE and throttle > 0.3)) then
      vh.log(TAG .. ": driving again: the mod is back")
      S.aside, S.fadedAt, S.camWait, S.wantBest = nil, nil, nil, true
    end
    return
  end
  if not S.stoodSince then return end
  local stood = now - S.stoodSince
  if stood >= ASIDE_STILL_MS and (not S.insideAt or now - S.insideAt >= 500) then
    local i = try("INTERIOR::GET_INTERIOR_FROM_ENTITY", car)
    S.inside, S.insideAt = type(i) == "number" and i ~= 0, now
    if cfg.cam_debug and stood >= 2000 and S.standSaid < 8 and now - (S.standSaidAt or -20000) >= 20000 then
      S.standSaid, S.standSaidAt = S.standSaid + 1, now
      local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
      vh.log(string.format("%s: standing: building %s, the game's camera %s, faded %s ago", TAG, tostring(i),
        ok and tostring(g) or "?", S.fadedAt and (now - S.fadedAt) .. " ms" or "never"))
    end
  end
  local why = stood >= ASIDE_STILL_MS and S.inside and "standing inside a building" or
              (S.fadedAt and now - S.fadedAt <= ASIDE_FADE_MS and stood >= 300 and AFTER_FADE)
  if why then
    S.aside = why
    vh.log(TAG .. ": " .. why .. " (a shop, a garage): the mod stands aside until the car drives off")
  end
end

local RESPAWN_FAR = 6                  -- m, further than this beyond what the car's speed explains
local RESPAWN_TURN = math.rad(50)      -- or turned this far in one tick, standing
local RESPAWN_SETTLE_MS = 400
-- With the drift camera on, a weapon left out at the wheel is put away (put_gun_away): after HAND.GUN_MS, or
-- HAND.GUN_USED_MS from when it was last aimed or fired, so never in the middle of a shot. Taken out again, it is put
-- away again. Where the drift camera isn't showing yet, it goes first and the camera waits for it (S.gunHold, at most
-- HAND.GUN_HOLD_MS). And while a weapon is out, the game gets L1 even where that is the clutch (S.gunOut): L1 is how
-- the player puts it away, and the clutch kept it from the game. A weapon the game won't put away is asked for three
-- times, then left alone until it is put away or the car changes.
-- (Here, not a local function: the file is at Lua's limit of 200 locals.)
HAND.GUN_MS, HAND.GUN_USED_MS, HAND.GUN_HOLD_MS = 500, 1500, 2500
HAND.HOLSTER = "INPUT_TOGGLE_HOLSTER"  -- the control pressed for an L1 tap
HAND.L1_NAMES = {"INPUT_TOGGLE_HOLSTER", "INPUT_OPEN_WHEEL_MENU", "INPUT_SELECT_WEAPON", "INPUT_VEH_AIM",
  "INPUT_VEH_ATTACK", "INPUT_VEH_PASSENGER_AIM", "INPUT_VEH_SELECT_NEXT_WEAPON", "INPUT_VEH_SELECT_PREV_WEAPON"}
-- Every tick: the simulated tap (S.gunTap ticks of it left), and, for the log, which controls the game says are
-- pressed while the player holds L1 with a weapon out.
function HAND.gunKeys(pad)
  if (S.gunTap or 0) > 0 then
    S.gunTap = S.gunTap - 1
    local ok = try("PAD::SET_CONTROL_VALUE_NEXT_FRAME", 0, vh.joaat(HAND.HOLSTER), 1.0)
    if S.gunTap == 0 then
      vh.log(string.format("%s: tapped L1 for the player (the game took it: %s)", TAG, tostring(ok)))
    end
  end
  if not cfg.cam_debug then return end
  if S.gunOut and pad and pad.lb == true then
    S.l1Seen = S.l1Seen or {}
    for _, n in ipairs(HAND.L1_NAMES) do
      if try("PAD::IS_CONTROL_PRESSED", 0, vh.joaat(n)) == true then S.l1Seen[n] = true end
    end
  elseif S.l1Seen then
    local t = {}
    for _, n in ipairs(HAND.L1_NAMES) do if S.l1Seen[n] then t[#t + 1] = n end end
    S.l1Seen = nil
    vh.log(TAG .. ": L1 with a weapon out was, to the game: " ..
      (#t > 0 and table.concat(t, ", ") or "none of the known controls"))
  end
end
function HAND.gun(me, now, pad)
  if not (cfg.put_gun_away and cfg.drift_cam and not cfg.race and S.camOk) or S.phoneAside then
    S.gunAt, S.gunOut, S.gunHold, S.gunHeldAt, S.gunTap = nil, nil, nil, nil, nil
    return
  end
  HAND.gunKeys(pad)
  if S.gunCar ~= S.car then S.gunLook = nil end  -- (a car just got into: looked at before the camera starts)
  if now - (S.gunLook or -10000) < 200 then return end
  S.gunLook = now
  if S.gunCar ~= S.car then S.gunCar, S.gunAt, S.gunTries, S.gunSaid, S.gunHeldAt = S.car, nil, 0, nil, nil end
  local function hash(h) return math.type(h) == "integer" and h & 0xFFFFFFFF or 0 end
  local bare = hash(try("WEAPON::_GET_DEFAULT_UNARMED_WEAPON_HASH", me))
  if bare == 0 then bare = hash(vh.joaat("WEAPON_UNARMED")) end
  -- the weapon in the hand, as the game says it three ways (at the wheel it may say only one of them): its name,
  -- whether it is holstered, and whether there is a weapon object in the hand
  local held = hash(try("WEAPON::_GET_PED_CURRENT_HELD_WEAPON", me))
  local holstered = try("WEAPON::_IS_PED_CURRENT_WEAPON_HOLSTERED", me)
  local thing = try("WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX", me, 0)
  thing = thing ~= nil and thing ~= 0 and thing ~= false
  -- (a weapon object in the hand is a weapon out, whatever "holstered" says: at the wheel the game says "holstered"
  -- of a pistol held out in plain view, recorded Dec 20)
  local named = held ~= 0 and held ~= bare
  local out = (named and (thing or holstered ~= true) and held) or (thing and holstered == false and 1) or nil
  local said = string.format("%08X %s %s", held, tostring(holstered), tostring(thing))
  if said ~= S.gunSaid then  -- (what the game says, in each car and each time it changes: for the log)
    S.gunSaid = said
    vh.log(string.format("%s: at the wheel: weapon in the hand %08X (bare hands %08X), holstered %s, a weapon " ..
      "object in the hand %s", TAG, held, bare, tostring(holstered), tostring(thing)))
  end
  if not out then
    if S.gunAt and S.gunTries > 0 then vh.log(TAG .. ": the weapon left out is put away") end
    S.gunAt, S.gunTries, S.gunOut, S.gunHold, S.gunHeldAt, S.gunTap = nil, 0, nil, nil, nil, nil
    return
  end
  S.gunOut = true
  local showing = S.ring or S.cam or S.prop or S.one
  if not showing and not S.gunHeldAt then
    S.gunHeldAt = now
    vh.log(TAG .. ": a weapon is out: the drift camera waits until it is put away")
  end
  S.gunHold = S.gunHeldAt ~= nil and now - S.gunHeldAt < HAND.GUN_HOLD_MS
  if S.gunTries >= 3 then return end
  local player = try("PLAYER::GET_PLAYER_INDEX")
  -- (the game may call a weapon merely held at the wheel "aimed": with a pad, it is aimed only with L1 or R1 held)
  local aimed = player and try("PLAYER::IS_PLAYER_FREE_AIMING", player) == true or false
  if try("PED::IS_PED_SHOOTING", me) == true or (aimed and (not pad or pad.lb == true or pad.rb == true)) then
    S.gunAt = now + HAND.GUN_USED_MS - HAND.GUN_MS
    return
  end
  if not S.gunAt then S.gunAt = now return end
  if now - S.gunAt < (S.gunTries == 0 and not showing and 0 or HAND.GUN_MS) then return end
  -- three ways to put it away, each tried if the one before did nothing: bare hands chosen, an L1 tap, and the weapons
  -- hidden, as on a horse
  if S.gunTries == 1 then
    S.gunTap = 3
  else
    try("WEAPON::SET_CURRENT_PED_WEAPON", me, bare, true, 0, false, false, 0)
    if S.gunTries == 2 then try("WEAPON::_HIDE_PED_WEAPONS", me, 2, true) end
  end
  S.gunAt, S.gunTries = now, S.gunTries + 1
  vh.log(string.format("%s: asked the game to put the weapon away (%08X), try %d (aimed, it says: %s)", TAG, out,
    S.gunTries, tostring(aimed)))
  if S.gunTries == 3 then
    vh.log(string.format("%s: the game keeps the weapon out (%08X): it is left alone", TAG, out))
  end
end

-- The spawn point (his idea, Dec 21, 11:32 AM, like Skate's): L1 + D-pad down held for a second keeps where the car
-- is (its place, the way it faces and leans, its speed and its gear); L1 + D-pad up held half a second puts it back
-- there, as it was, to try a drift line again and again. With spawn_fix (the menu's "Fix car on respawn") the car is
-- repaired each time. While L1 and an arrow are held the game doesn't get the pad's buttons (D-pad up is the phone)
-- and L1 isn't taken for the game's wheel. The camera is put behind the car with a cut, the way a look is: no other
-- camera, no change of kind.
HAND.SPAWN_SET_MS, HAND.SPAWN_GO_MS = 1000, 500
HAND.BRAKE = 9  -- m/s per second: about what the game's foot brake does at the full pedal (for Brake strength)
-- From the moment L1 is down, D-pad up and down are kept from the game by the plugin (vh.block_input comes a frame
-- late: in his game, Dec 21 11:45 AM, the phone opened on L1 + up). So: L1 first, then the arrow.
HAND.SPAWN_HIDE = (1 << SDL_BUTTON.up) | (1 << SDL_BUTTON.down)
-- The game's Quick Navigation: the D-pad's down arrow held (a tap is the objective and the minimap). While it is up
-- the right stick, L1, R1 and R3 work it, so for as long as the arrow is held the mod leaves those four alone: the
-- stick and R3 cut to no look, L1 is no clutch, no spawn point and isn't kept from the game (nor are the arrows, which
-- L1 used to take away: the game saw the arrow let go), and none of them shifts. His word (Dec 22, 1:43 AM): "when
-- you hold down the bottom arrow, ... the right thumbstick pushing right or left shouldn't toggle any of the
-- cameras. And you should be able to use R1 and L1 without interacting in the mod menu and then R3 to set
-- direction." Whose the arrow is is settled as it goes down: with L1 already held it is the spawn point's (L1 first,
-- then the arrow, as ever), otherwise the game's until it is let go.
HAND.NAV_KEYS = {lb = true, rb = true, rs = true}
HAND.NAV_FREE = (1 << SDL_BUTTON.lb) | (1 << SDL_BUTTON.rb) | (1 << SDL_BUTTON.rs)
-- The left and the right arrow held block the looks as well (his word, 2:12 AM: "when the left arrow is being held
-- down, and the right arrow being held down, none of the camera view switches should work. The same as like the
-- bottom one"), and L1, R1 and R3 are the game's with them as with the down arrow. Whose L1 is is settled as the
-- first of the arrows goes down: held already, it stays the mod's (the clutch isn't let out by a tap on an arrow;
-- with the down arrow it is the spawn point), and then only the looks are blocked, by the left and right arrows.
-- (The mod's menu still opens by its combo, R1 and an arrow.)
function HAND.navTick(pad)
  local down = pad ~= nil and pad.down == true
  local side = pad ~= nil and (pad.left == true or pad.right == true)
  if not (down or side) then
    S.navFree = nil
  elseif S.navFree == nil then
    S.navFree = pad.lb ~= true
  end
  S.nav = S.navFree == true or nil  -- L1, R1 and R3 are the game's: no clutch, spawn point or shift, never hidden
  S.navLook = S.nav or side or nil  -- no look from the stick or R3
end
function HAND.navKey(button) return S.nav == true and HAND.NAV_KEYS[button] == true end
function HAND.spawnHeld(pad)
  return cfg.spawn_point and pad ~= nil and pad.lb == true and (pad.up == true or pad.down == true) and not S.nav
end
function HAND.spawnTick(car, now)
  local pad = HAS.pad and not S.menuOpen and HAND.pad() or nil
  HAND.navTick(pad)
  local held = HAND.spawnHeld(pad) and (pad.down and "set" or "go") or nil
  S.spawnArm = cfg.spawn_point and pad ~= nil and pad.lb == true and not S.nav
  if held and HAS.block then vh.block_input("pad") end
  if held ~= S.spawnHold then S.spawnHold, S.spawnSince, S.spawnDone = held, now, false end
  if not held or S.spawnDone then return end
  if now - S.spawnSince < (held == "set" and HAND.SPAWN_SET_MS or HAND.SPAWN_GO_MS) then return end
  S.spawnDone = true
  if held == "set" then
    local pos = try("ENTITY::GET_ENTITY_COORDS", car, true)
    local rot = try("ENTITY::GET_ENTITY_ROTATION", car, 2)
    if not (pos and rot) then return end
    -- (the game has no call for an entity's velocity here: the way the car moves, as worked out each tick, at the
    -- game's own speed)
    local mv, v = math.sqrt(S.vx * S.vx + S.vy * S.vy), S.speed or 0
    local vel = mv > 0.5 and {x = S.vx / mv * v, y = S.vy / mv * v, z = 0} or {x = 0, y = 0, z = 0}
    S.spawn = {pos = pos, rot = rot, vel = vel, gear = S.gear, off = S.stalled == true}
    vh.store.set("spawn", S.spawn)  -- (kept, so a reload of the mod doesn't lose it)
    vh.notify("Spawn point set: hold L1 + up to come back here")
    return
  end
  if S.spawn == nil then
    -- (store.json is the player's to edit: a point is only taken with every number of it there)
    local kept = vh.store.get("spawn", false)
    local function vec(t)
      return type(t) == "table" and type(t.x) == "number" and type(t.y) == "number" and type(t.z) == "number" and
             t.x == t.x and t.y == t.y and t.z == t.z
    end
    S.spawn = type(kept) == "table" and vec(kept.pos) and vec(kept.rot) and vec(kept.vel) and kept or false
  end
  local sp = S.spawn
  if not sp then return vh.notify("No spawn point yet: hold L1 + down for a second to set one") end
  if cfg.spawn_fix then
    try("VEHICLE::SET_VEHICLE_FIXED", car)
    try("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", car, 1000.0)
  end
  try("ENTITY::SET_ENTITY_COORDS", car, sp.pos, false, false, false, false, -1.0)
  try("ENTITY::SET_ENTITY_ROTATION", car, sp.rot, 2, true)
  try("ENTITY::SET_ENTITY_VELOCITY", car, sp.vel)
  try("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", car, {x = 0, y = 0, z = 0})
  -- what the mod knows of the car's motion starts again from there (not taken for the game's own respawn, nor for a
  -- push that went wrong), in the gear it had
  local v = sp.vel
  S.prevPos, S.respawnAt, S.pushed, S.twisted, S.prevSpeed = nil, nil, nil, false, nil
  S.vx, S.vy, S.tvx, S.tvy = v.x, v.y, v.x, v.y
  S.heading, S.prevNose, S.noseRate, S.noseAcc = nil, nil, 0, 0
  local gear = math.tointeger(tonumber(sp.gear))
  if gear and gear >= 1 and gear <= (S.n or gear) then S.gear = gear end
  -- and its engine running, as it was there: a stall on the way (the ignition has it off) isn't brought along, or
  -- every try at the line after one would start at speed with a dead engine and the key to turn
  S.stallSince = nil
  if S.stalled and not sp.off then
    S.stalled, S.keyOff, S.crankUntil = false, false, nil
    if S.engineCut then HAND.engine(car, true) end
  end
  -- the camera: behind the car at once, with a cut, its swing and hold started afresh
  S.swing, S.easedAim, S.camYaw, S.holdAt, S.holdT, S.lookAt = nil, nil, nil, nil, nil, 0
  S.spawnCut = true
  scoreReset()
end

local function tick(now, dt)
  if S.leftovers then S.leftovers = false cleanLeftovers() end
  local paused = pausedNow(now)
  if paused ~= S.paused then
    S.paused = paused
    if paused then release(S.car, now, true) end  -- the pause menu gets Circle and Square back
  end
  if paused then return end
  HAND.IN.want = false  -- (said again below, driving)
  hello(now)
  if not cfg.mod_on then
    -- the menu's top switch: everything off, the game as it comes (the menu still opens, to turn it on again)
    release(S.car, now)
    if S.cam or S.prop or S.ring or S.one then camOff() end
    if not S.allOff then
      S.allOff = true
      scoreReset()
      S.aside, S.stoodSince, S.fadedAt, S.prevPos = nil, nil, nil, nil
    end
    S.wantUp, S.wantDown = false, false
    return
  elseif S.allOff then
    S.allOff, S.wantBest, S.camWait, S.yielded = false, true, nil, false
    S.gunCar = nil  -- (a weapon out is looked at afresh, and put away before the camera starts: HAND.gun)
  end
  local me = vh.native("PLAYER::PLAYER_PED_ID")
  local car = me and vh.native("PED::GET_VEHICLE_PED_IS_USING", me, false)

  if car ~= S.car then
    release(S.car, now)
    camOff()
    S.car, S.ready, S.propFailed, S.camWait, S.yielded = car, false, false, nil, false
    -- (what the plugin said of the game's gearbox was the last car's: its next word, in a moment, is this one's)
    HAND.NATIVE.ok, HAND.NATIVE.skipUntil = false, now + 150
    S.aside, S.stoodSince, S.fadedAt, S.inside, S.insideAt = nil, nil, nil, false, nil
    scoreReset()
  end
  if not car then S.wantUp, S.wantDown, S.afoot = false, false, true return end

  local driving = try("VEHICLE::GET_PED_IN_VEHICLE_SEAT", car, -1) == me and
                  (S.ready or try("PED::IS_PED_SITTING_IN_ANY_VEHICLE", me) ~= false)
  if not driving then
    release(car, now)
    if S.cam or S.prop or S.one then camOff() end
    S.ready, S.wantUp, S.wantDown, S.camWait, S.yielded = false, false, false, nil, false
    S.afoot = true  -- (seen out of the driver's seat: the next car he drives is one he got into)
    scoreReset()
    return
  end
  -- >>> dev
  HAND.lap("before the car")
  -- <<< dev
  if not S.ready then setUp(car, me) end
  -- >>> dev
  HAND.lap("setting the car up")
  -- <<< dev
  S.driveMs = S.driveMs + dt * 1000
  HAND.spawnTick(car, now)

  -- motion
  local speed = vh.native("ENTITY::GET_ENTITY_SPEED", car) or 0
  if speed ~= speed or speed < 0 then speed = 0 end
  local pos = vh.native("ENTITY::GET_ENTITY_COORDS", car, true)
  local fv = vh.native("ENTITY::GET_ENTITY_FORWARD_VECTOR", car)
  S.speed = speed
  if S.prevPos and pos and fv then
    -- the direction the car moved since the last tick, at the game's own speed: ticks come unevenly, two can see the
    -- same frame (no movement) and one can be late, so the distance only gives the direction
    local mx, my = pos.x - S.prevPos.x, pos.y - S.prevPos.y
    local moved = math.sqrt(mx * mx + my * my)
    local hspeed = math.min(speed, 200)
    if moved > 0.02 and moved < (hspeed + 5) * 0.25 then
      local vx, vy = mx / moved * hspeed, my / moved * hspeed
      S.vx = S.vx + (vx - S.vx) * math.min(1, dt * 8)
      S.vy = S.vy + (vy - S.vy) * math.min(1, dt * 8)
      S.tvx = S.tvx + (vx - S.tvx) * math.min(1, dt * 20)  -- quicker, for the camera (its spring smooths it)
      S.tvy = S.tvy + (vy - S.tvy) * math.min(1, dt * 20)
    elseif speed < 0.5 then
      S.vx, S.vy, S.tvx, S.tvy = 0, 0, 0, 0
    end
    local sv = math.sqrt(S.vx * S.vx + S.vy * S.vy)
    local fl = math.sqrt(fv.x * fv.x + fv.y * fv.y)
    if sv > 0.7 and fl > 0.1 then
      S.slipCos = (S.vx * fv.x + S.vy * fv.y) / (sv * fl)
      S.slipSin = (fv.x * S.vy - fv.y * S.vx) / (sv * fl)  -- (> 0: the car goes to the left of its nose)
      S.reversing = S.slipCos < -0.3
    else
      S.slipCos, S.slipSin, S.reversing = 1, 0, false
    end
  end
  -- A respawn (in a race, after a crash) puts the car back on the road, standing or rolling, in whatever gear it
  -- crashed in: a high one, which bogs. Some respawns fade the screen (standAside sees those); all of them move the
  -- car further than it could have driven since the last tick, or turn it round on the spot. Then the gear is the
  -- one for the car's speed, first from a standstill, and stays so for a moment while the game settles the car.
  local since = math.max(now - (S.posAt or now), 16) / 1000
  local heading = fv and math.atan(fv.y, fv.x)
  local yaw = fv and fv.x * fv.x + fv.y * fv.y > 0.25 and heading or nil  -- not of a car on its nose or tail
  if S.prevPos and pos then
    local dx, dy, dz = pos.x - S.prevPos.x, pos.y - S.prevPos.y, (pos.z or 0) - (S.prevPos.z or 0)
    local far = math.sqrt(dx * dx + dy * dy + dz * dz)
    local turned = yaw and S.yawWas and math.abs(wrap(yaw - S.yawWas)) or 0
    if far > RESPAWN_FAR + 2 * math.max(speed, S.speedWas or 0) * since or
       (turned > RESPAWN_TURN and since <= 0.1 and speed < 3) then
      if now - (S.respawnAt or -10000) > 2000 then
        vh.log(string.format("%s: the car was put back on the road (%.0f m away, turned %.0f degrees): the gear " ..
          "for its speed", TAG, far, math.deg(turned)))
      end
      S.respawnAt = now
      S.vx, S.vy, S.tvx, S.tvy = 0, 0, 0, 0
    end
  end
  if S.respawnAt and now - S.respawnAt <= RESPAWN_SETTLE_MS then S.wantBest = true end
  S.prevPos, S.posAt, S.speedWas, S.yawWas = pos, now, speed, yaw
  if fv then  -- how far this tick's turning is from the usual, for the check on the handbrake assist's push
    if S.heading and dt > 0 then
      local rate = wrap(heading - S.heading) / dt
      S.turnJump = math.abs(rate - S.turnAvg)
      S.turnAvg = S.turnAvg + (rate - S.turnAvg) * math.min(1, dt * 10)
    end
    S.heading = heading
  end
  S.onWheels = try("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", car) ~= false
  S.frames = S.frames + 1
  if S.frames % 10 == 1 then S.faded = try("CAM::IS_SCREEN_FADED_OUT") == true end

  local pad = HAS.pad and HAND.pad() or nil
  standAside(now, car, speed, pad)
  gradeTick(pos, dt)
  HAND.IN.want = cfg.cam_inside and S.ready and S.camOk and not S.twoWheels and not S.aside
  do
    -- No longer wanted, with the game in first person at the plugin's asking: the drift camera waits for the plugin's
    -- word that the game's own view is in third person again, a second at most (HAND.inside). His report, Dec 23,
    -- 12:28 AM: "I'm stuck on first person", with the in-car view off. His log: the drift camera came on 35 ms
    -- before the plugin began to give the view back, and the game's view stayed in first person under it, to be seen
    -- as soon as the drift camera was unticked or stood aside.
    local I = HAND.IN
    if not I.want and I.since and I.ok and I.first and not I.leftAt and S.pluginInfo and S.pluginInfo.back == true then
      I.leftAt = now
    end
  end
  if S.faded or S.aside then
    if S.cam or S.prop or S.one then camOff() end
  elseif HAND.inside(now) then
    if S.cam or S.prop or S.ring or S.one then camOff() end
    S.insideWas = true
  else
    if S.insideWas then S.insideWas, S.camWait, S.yielded = nil, nil, false end  -- the drift camera: straight back
    rideTick()
    HAND.gun(me, now, pad)
    -- >>> dev
    HAND.lap("reading the car")
    -- <<< dev
    if not S.gunHold or S.ring or S.cam or S.prop or S.one then camTick(car, pos, fv, S.camDt or dt, pad, now) end
    -- >>> dev
    HAND.lap("the camera")
    -- <<< dev
  end

  -- Vice Bike (a mod of its own for motorbikes, quads and bicycles) runs their gears itself, through this plugin:
  -- while it says it is there, this gearbox leaves them alone and sends the plugin nothing
  if S.skip or not S.on or ((S.twoWheels or S.viceBikeHas) and now - (S.viceBikeAt or -10000) <= 2000) then
    release(car, now)
    S.wantUp, S.wantDown = false, false
    scoreReset()
    return
  end
  if S.aside then
    -- standing aside, the car is the game's: its own gears, no limit from the mod's (in a high gear the car
    -- couldn't pull away, and so the mod would never come back)
    release(car, now)
    S.wantUp, S.wantDown = false, false
    return
  end
  gearbox(now, dt, car, pad, speed)
  limiterBuzz(now, S.rpm >= 0.96 and S.throttle > 0.3 and S.gear < S.n and not S.clutchIn and not S.reversing,
    S.limiting and S.throttle > 0.3)
  scoreTick(dt, car, fv)
  -- >>> dev
  HAND.lap("the gears")
  -- <<< dev
  if not S.faded and not S.aside then
    if cfg.hud then hud(now) elseif HAS.draw then HAND.keyDial(now, panelGeometry()) end  -- (the key's dial always)
  end
  -- >>> dev
  HAND.lap("the panel")
  -- <<< dev

  if cfg.perf_log and HAS.perf and S.driveMs - S.perfAt >= 30000 then
    S.perfAt = S.driveMs
    local avg, most = vh.perf()
    vh.log(string.format("%s: %.2f ms a frame on average, %.2f ms at most", TAG, avg or 0, most or 0))
  end
  -- >>> dev (dev.lua's own work each tick of driving, if it has any: a measuring tool of the developer's)
  if HAND.dev and HAND.dev.frame then HAND.dev.frame() end
  -- <<< dev
end

-- ---- the menu ------------------------------------------------------------------------------------------------------

local STEPS = {
  gears = 1, bike_gears = 1, spacing = 0.05, top_speed_scale = 0.05, low_gear_torque = 0.1, shift_time = 0.02,
  engine_braking = 0.25, cam_swing = 0.05, cam_lag = 0.5, cam_distance = 0.25, cam_height = 0.1, cam_fov = 1,
  neck_track_distance = 5, neck_seat_height = 0.01, neck_seat_forward = 0.01, hud_scale = 0.05, hud_x = 0.01,
  neck_hood_height = 0.05, neck_hood_forward = 0.05, neck_bumper_height = 0.05, neck_bumper_forward = 0.05,
  hud_y = 0.01, clutch_kick = 0.1, brake_strength = 0.1,
}
local DIM, GOOD, WARN, BAD = 0xE8BFD4FF, 0x7DF5B0FF, 0xFFB000FF, 0xFF6B5BFF
local claimClutch  -- (below, with the keys) says the clutch's button and key are this mod's while the clutch is on

local function keep(key, value)
  if cfg[key] == value then return false end
  cfg[key] = value
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  t[key] = value
  vh.store.set("menu", t)
  if HAND.PRESET_KEY[key] then HAND.presetOwn() end  -- (a setting of the in-car view's preset: now that preset's own)
  return true
end

-- A slider over the setting's whole range. vh.ui.slider snaps the value to its steps every frame, so a value is
-- only kept when the player moved it, never because the menu was opened.
local function slider(key, label)
  local r, step, v = RANGES[key], STEPS[key], cfg[key]
  -- (whole numbers only where the step is one: a value saved as 1.0 comes back from the store as the integer 1, and
  -- taken for a whole-number setting it could never move off it: Drift torque stuck at 1.0, Dec 21 11:52 AM)
  local whole = math.type(step) == "integer"
  local shown = clamp(r[1] + math.floor((v - r[1]) / step + 0.5) * step, r[1], r[2])
  if whole then shown = math.floor(shown) else shown = shown + 0.0 end
  local got = vh.ui.slider(label, shown, r[1], r[2], step)
  if math.abs(got - shown) < step * 0.01 then return false end
  if whole then got = math.floor(got + 0.5) else got = tonumber(string.format("%.4f", got)) + 0.0 end
  return keep(key, got)
end

local function checkbox(key, label)
  return keep(key, vh.ui.checkbox(label, cfg[key]))
end

-- The same for a share, shown in percent, as NeckFX shows its own.
function HAND.percent(key, label)
  local r = RANGES[key]
  local shown = clamp(math.floor(cfg[key] * 20 + 0.5) * 5, math.floor(r[1] * 100 + 0.5), math.floor(r[2] * 100 + 0.5))
  local got = vh.ui.slider(label, shown, math.floor(r[1] * 100 + 0.5), math.floor(r[2] * 100 + 0.5), 5)
  if math.abs(got - shown) >= 1 then keep(key, math.floor(got + 0.5) / 100) end
end

-- One line: the worst thing wrong, else that all works.
local function statusLine()
  if S.plugin == nil then return {"Waiting for ViceShift.asi...", DIM} end
  if S.plugin == false then return {"ViceShift.asi missing: no limiter", BAD} end
  if S.pluginInfo and (S.pluginInfo.version or 1) < PLUGIN_PROTOCOL then
    return {"ViceShift.asi is old: update it", WARN}
  end
  if S.capRefused then return {"Limiter: can't cap this car", BAD} end
  if cfg.block_buttons and (not S.hooked or S.buttonsReach == false) then
    return {"Limiter on; this pad's buttons can't be hidden", WARN}
  end
  return {"Limiter on" .. (cfg.block_buttons and ", shift buttons hidden" or ""), GOOD}
end

-- The menu's pages. His asks (Dec 22, 12:07 AM): "drift camera settings can be like a secondary menu that you click
-- into", "gearing, braking, just break the menu into more sub menus to keep it less dense". The main page has the
-- switches and a button for each page; a page has its settings and Back. Escape, Backspace or the pad's Circle on a
-- page go back to the main page as well (on the main page they close the menu).
-- The in-car view's settings have pages of their own inside its page (his word, Dec 23: "make the in-car view camera
-- settings a sub menu within the sub menu, to fit stuff"): HAND.PARENT says which page Back, Escape and Circle go to.
HAND.PAGES = {gearing = "GEARING", braking = "BRAKING", camera = "DRIFT CAMERA", inside = "IN-CAR VIEW",
  inside_follow = "IN-CAR VIEW: FOLLOWING", inside_head = "IN-CAR VIEW: HEAD AND POSITION"}
HAND.PARENT = {inside_follow = "inside", inside_head = "inside"}
HAND.PAGE_ROWS = {main = 19, gearing = 12, braking = 4, camera = 6, inside = 8, inside_follow = 10, inside_head = 8,
  dev = 22}  -- about what's under
-- Into a page, the cursor on its top row (menuTop, in menu). Back out of it, the cursor on the row that opened it:
-- his word (Dec 23, 12:57 AM), "once you hit back out of a sub menu, make sure it stays on the same that you were as
-- before and it doesn't put you to the top". ViceHook keeps the cursor as a count of the window's rows (labels and
-- lines too) and has no call to read or move it, so the mod counts the rows as it draws them: the count at the
-- moment a page's button says it was pressed is that button's row.
-- A row can come or go while he is on the page under it (a warning line, a switch's own rows): so the button's words
-- are kept too, and the first frame the page is drawn again says where that button is now. Elsewhere than the
-- cursor was put: the cursor is put once more, on it.
HAND.ROWS = {n = 0, from = {}, name = {}}
function HAND.rowsCounted()
  local R = HAND.ROWS
  if R.on ~= nil then return R.on end
  R.on = pcall(function()
    for _, name in ipairs({"label", "button", "checkbox", "slider", "separator"}) do
      local real = vh.ui[name]
      if type(real) ~= "function" then error("vh.ui." .. name) end
      vh.ui[name] = function(...)  -- luacheck: ignore 122
        R.n = R.n + 1
        if name == "button" then
          R.btn = (...)
          if R.watch == 2 and R.want == R.btn then R.found = R.n end
        end
        return real(...)
      end
    end
  end)
  return R.on
end
function HAND.menuGo(page)
  HAND.ROWS.from[page], HAND.ROWS.name[page] = HAND.ROWS.n, HAND.ROWS.btn
  S.page, S.menuTop, S.menuAt = page, true, nil
end
function HAND.menuBack()
  local from = S.devPage and "dev" or S.page
  S.devPage = false
  S.page = from and HAND.PARENT[from] or nil
  S.menuTop, S.menuAt = true, from and HAND.ROWS.on and HAND.ROWS.from[from] or nil
  HAND.ROWS.want, HAND.ROWS.watch = S.menuAt and HAND.ROWS.name[from] or nil, nil
end
-- A page's rows. Says whether the gears are to be spread again.
-- "Game's own gearbox", a row of the Developer page (his word, Dec 23, 12:29 AM: "I wanted each car's own gears
-- count outside under manual gears, and then game's own gearbox in the developer box"; I had moved the wrong one of
-- the two the evening before). The same switch as it was on the main page, kept with the menu's values.
function HAND.nativeGearsRow()
  checkbox("native_gears", "Game's own gearbox")
end
function HAND.menuPage(page)
  local regear = false
  vh.ui.label(HAND.PAGES[page], HAND.UI.SUN)
  if page == "gearing" then
    if cfg.native_gears then vh.ui.label("The game's own gearbox is on: its gears", DIM) end
    -- (his ask, Dec 22, 4:09 AM: the mod's gears, as many as the car has of its own. The slider is for the others)
    -- ("Each car's own gear count" is on the main page, under Manual gears)
    if not cfg.car_gears then regear = slider("gears", "Gears") or regear end
    regear = slider("spacing", "Gear spread") or regear
    regear = slider("top_speed_scale", "Gear length") or regear
    if not cfg.race then slider("low_gear_torque", "Drift torque") end
    slider("shift_time", "Shift time")
    checkbox("lug", "Bog in too high a gear")
    if cfg.lug then checkbox("stall", "Stall in too high a gear") end
    -- (his word, Dec 23, 12:59 AM: "let's add in gearing switchable on off for the ignition start")
    checkbox("ignition", "Ignition start")
    checkbox("rev_match", "Rev-match downshifts")
    local where = cfg.pad_clutch ~= "" and PAD_NAME[cfg.pad_clutch] or (cfg.key_clutch ~= "" and cfg.key_clutch)
    if checkbox("clutch", "Clutch" .. (where and " on " .. where or ": no button set")) then claimClutch() end
    if cfg.clutch then slider("clutch_kick", "Clutch kick") end
  elseif page == "braking" then
    slider("brake_strength", "Brake strength")
    slider("engine_braking", "Engine braking")
    if not cfg.race then checkbox("handbrake_assist", "Handbrake drift assist") end
  elseif page == "inside" then
    if HAND.IN.told then vh.ui.label("Not working: ViceHook.log says why", WARN) end
    do  -- where the camera sits: one row, as the gear panel's
      local was = HAND.VIEWS[cfg.neck_view] and cfg.neck_view or 1
      local pick = math.floor(vh.ui.slider("View: " .. HAND.VIEWS[was][1], was, 1, #HAND.VIEWS, 1) + 0.5)
      if pick ~= was and HAND.VIEWS[pick] then keep("neck_view", pick) end
    end
    do  -- ready-made settings, the calmest first; each keeps what he changed in it ("yours")
      local was = HAND.PRE.sel
      local name = HAND.PRESETS[was][1]
      local pick = math.floor(vh.ui.slider("Preset: " .. name .. (HAND.PRE.own[name] and " (yours)" or ""), was, 1,
        #HAND.PRESETS, 1) + 0.5)
      if pick ~= was and HAND.PRESETS[pick] then HAND.presetSet(pick) end
    end
    if vh.ui.button("Following >") then HAND.menuGo("inside_follow") end
    if vh.ui.button("Head and position >") then HAND.menuGo("inside_head") end
    do  -- at the bottom, "just in case": every preset as it came. Two presses, so a slip of the thumb loses nothing
      local now = vh.ticks()
      local sure = HAND.PRE.sure and now - HAND.PRE.sure < HAND.PRE.SURE
      if vh.ui.button(sure and "Sure? Press again" or "Reset presets to default") then
        if sure then
          HAND.presetReset()
          vh.notify(TAG .. ": in-car presets back to default")
        else
          HAND.PRE.sure = now
        end
      end
    end
  elseif page == "inside_follow" then
    checkbox("neck_slide", "Slide following")
    if cfg.neck_slide then
      HAND.percent("neck_slide_amount", "Slide amount %")
      HAND.percent("neck_slide_speed", "Slide speed %")
      HAND.percent("neck_slide_from", "Slide starts at %")
    end
    checkbox("neck_track", "Track following")
    if cfg.neck_track then
      HAND.percent("neck_track_amount", "Track amount %")
      HAND.percent("neck_track_speed", "Track speed %")
      slider("neck_track_distance", "Track distance")
    else
      HAND.percent("neck_steering", "Steering following")
      HAND.percent("neck_steer_speed", "Steering speed %")
    end
  elseif page == "inside_head" then
    if cfg.neck_view == 2 then
      vh.ui.label("The hood view: fixed to the car", DIM)
      slider("neck_hood_height", "Hood view height")
      slider("neck_hood_forward", "Hood view forward")
    elseif cfg.neck_view == 3 then
      vh.ui.label("The bumper view: fixed to the car", DIM)
      slider("neck_bumper_height", "Bumper view height")
      slider("neck_bumper_forward", "Bumper view forward")
    else
      HAND.percent("neck_lean", "Lean in corners %")
      HAND.percent("neck_tilt", "Head tilt %")
      HAND.percent("neck_push", "Braking and power %")
      HAND.percent("neck_bumps", "Bumps %")
      slider("neck_seat_height", "Seat height")
      slider("neck_seat_forward", "Seat forward")
    end
  else
    slider("cam_swing", "Swing")
    slider("cam_lag", "Swing speed")
    slider("cam_distance", "Distance")
    slider("cam_height", "Height")
    slider("cam_fov", "Field of view")
  end
  if vh.ui.button("Back") then HAND.menuBack() end
  HAND.tip(page == "inside" and HAND.PRESET_TIPS or nil)
  return regear
end

-- One column, worked the same with the keyboard, the mouse or a pad: a short main page, and a page each for the
-- gears, the brakes and the drift camera (HAND.menuPage).
-- What is set once and left (the bikes' gears, mph, the panel's size, hiding the buttons) is in config.lua only.
local function menu()
  local regear, tinted = false, 0
  HAND.rowsCounted()
  if HAS.tint then
    for name, c in pairs(HAND.UI.MENU) do vh.ui.push_color(name, c) tinted = tinted + 1 end
  end
  local ok, open = HAND.UI.window(MENU, 0.04, 0.02, 0.27, function()
    -- ViceHook keeps a window's cursor where it was left, and has no call to move it. But a cursor whose row is
    -- can't be stood on moves to the next row that can: so the first frame of each opening has the top row and
    -- empty rows below it, and the cursor is on the top row.
    -- (the same on going to a page and back from it: a page's first frame is one row that can be stood on)
    local R = HAND.ROWS
    if R.watch == 2 then  -- the frame before drew the page he came back to: is the button where the cursor was put?
      if R.found and R.found ~= R.placed and not S.menuTop then S.menuTop, S.menuAt = true, R.found end
      R.watch, R.want, R.found = nil, nil, nil
    elseif R.watch == 1 then
      R.watch, R.found = 2, nil
    end
    R.n = 0
    if S.menuTop then
      S.menuTop = false
      local dev = S.devPage and HAND.dev
      local at = S.menuAt
      S.menuAt = nil
      if at and at >= 1 then  -- back from a page: the one row that can be stood on is the row that opened it
        if R.want then R.placed, R.watch = at, 1 end
        for _ = 1, at - 1 do vh.ui.label("") end
        vh.ui.button(" ")
        for _ = at, HAND.PAGE_ROWS[dev and "dev" or S.page or "main"] do vh.ui.label("") end
        return
      end
      if S.page or dev then vh.ui.button(" ") else vh.ui.checkbox("Vice Shift (everything)", cfg.mod_on) end
      -- (empty rows, so the window keeps about its length for that frame: the page's rows and its foot)
      for _ = 1, HAND.PAGE_ROWS[dev and "dev" or S.page or "main"] + 1 do vh.ui.label("") end
      return
    end
    if S.devPage and HAND.dev then return HAND.dev.page() end  -- (the Developer page: dev.lua, HAND.devLoad)
    if S.page and cfg.mod_on then
      regear = HAND.menuPage(S.page)
      return
    end
    -- the top switch: everything (gears, camera, panel, rumble, score) off at once, and on again as it was
    local all = vh.ui.checkbox("Vice Shift (everything)", cfg.mod_on)
    if all ~= cfg.mod_on then
      keep("mod_on", all)
      vh.notify(all and "Vice Shift ON" or "Vice Shift OFF: the game as it comes")
    end
    if not cfg.mod_on then
      vh.ui.label("Everything is off: the game as it comes", DIM)
      if vh.ui.button("Close (" .. (cfg.key_menu ~= "" and cfg.key_menu or "Esc") .. ")") then S.closeMenu = true end
      return
    end
    local on = vh.ui.checkbox("Manual gears", S.on)
    if on ~= S.on then keep("enabled", on) setOn(on) end
    -- each car's own gear count for the mod's gears, right under Manual gears (his word, Dec 23, 12:29 AM). The
    -- game's own gearbox is on the Developer page: HAND.nativeGearsRow
    if checkbox("car_gears", "Each car's own gear count") then S.ready = false end  -- (the gears are spread again)
    -- one line under them: what is wrong with the plugin if anything is, else this car's gears
    local st = statusLine()
    if st[2] ~= GOOD then
      vh.ui.label(st[1], st[2])
    elseif S.car and S.ready and not S.skip and HAND.NATIVE.live then
      vh.ui.label(string.format("%s: the game's own %d gears", S.name or "This car", S.n), DIM)
    elseif S.car and S.ready and not S.skip and cfg.native_gears and S.on then
      vh.ui.label("The game's gearbox isn't reached: the mod's gears", WARN)  -- (ViceHook.log says why)
    elseif S.car and S.ready and not S.skip then
      -- each gear's top speed, so the gears' sliders show what they do as they move (too many to list: the ends)
      local tops, n = {}, math.min(S.n, #S.tops)
      for i = 1, n do tops[i] = tostring(math.floor(toUnits(S.tops[i]) + 0.5)) end
      if n > 7 then tops = {n .. " gears, " .. tops[1], "...", tops[n]} end
      vh.ui.label(string.format("%s: %s %s", S.name or "This car", table.concat(tops, ", "), unitName()), DIM)
    elseif S.car and S.ready then
      vh.ui.label((S.name or "This vehicle") .. " stays automatic", DIM)
    end
    checkbox("race", "Race mode (no drift torque)")
    if vh.ui.button("Gearing >") then HAND.menuGo("gearing") end
    if vh.ui.button("Braking >") then HAND.menuGo("braking") end
    vh.ui.separator()
    if cfg.race then
      vh.ui.label("Drift camera: drift mode only", DIM)
    else
      if checkbox("drift_cam", "Drift camera") then
        S.camWait, S.yielded = nil, false
        if not cfg.drift_cam then camOff() end
      end
      if cfg.drift_cam and vh.ui.button("Drift camera settings >") then HAND.menuGo("camera") end
    end
    -- the in-car view as the drift camera above: its switch here, its settings a page of their own (his word,
    -- Dec 23, 12:27 AM: "make the in-car view like on the on-off switch, like out of the sub menu, and then make the
    -- in-car view sub menu openable, in-car view settings maybe ... So it fits how the other one works")
    checkbox("cam_inside", "In-car view")
    if cfg.cam_inside and vh.ui.button("In-car view settings >") then HAND.menuGo("inside") end
    vh.ui.separator()
    -- the pad's rumble on one row: how strong, 0 = off
    local buzz = cfg.limiter_buzz and clamp(math.floor(cfg.buzz_strength / 0.25 + 0.5) * 0.25, 0.25, 3) or 0
    local got = vh.ui.slider("Shift rumble", buzz, 0, 3, 0.25)
    if math.abs(got - buzz) >= 0.01 then
      got = tonumber(string.format("%.2f", got))
      keep("limiter_buzz", got > 0)
      if got > 0 then keep("buzz_strength", got) end
    end
    -- the gear panel: off, or one of the six indicators (one row: his pick of all six, Dec 21 7:27 PM)
    do
      local was = cfg.hud and cfg.hud_style or 0
      local pick = vh.ui.slider("Gear panel: " .. (HAND.UI.STYLES[was] or "off"), was, 0, #HAND.UI.STYLES, 1)
      pick = math.floor(pick + 0.5)
      if pick ~= was then
        keep("hud", pick > 0)
        if pick > 0 then keep("hud_style", pick) end
      end
    end
    checkbox("drift_score", "Drift score")
    if cfg.spawn_point then checkbox("spawn_fix", "Fix car on respawn (L1 + up)") end
    if vh.ui.button("Reset to config.lua") then
      vh.store.delete("menu")
      vh.store.delete("presets")
      local was = S.on
      cfg = loadConfig()
      HAND.presetLoad()
      S.on = was
      setOn(cfg.enabled)
      if not cfg.drift_cam then camOff() end
      claimClutch()
      regear = true
      vh.notify(TAG .. ": back to config.lua's values")
    end
    -- the Developer page (dev.lua, beside main.lua: HAND.devLoad), a row of its own above Close
    if HAND.dev and vh.ui.button("Developer >") then
      S.devPage, S.menuTop, S.menuAt = true, true, nil
      HAND.ROWS.from.dev, HAND.ROWS.name.dev = HAND.ROWS.n, HAND.ROWS.btn
    end
    if vh.ui.button("Close (" .. (cfg.key_menu ~= "" and cfg.key_menu or "Esc") .. ")") then S.closeMenu = true end
    HAND.tip()
  end)
  if tinted > 0 then vh.ui.pop_color(tinted) end
  if not ok then error(open, 0) end
  if regear then S.ready = false end  -- the gears are spread again for this car on the next frame
  if not open and (S.page or S.devPage) and not S.closeMenu then
    -- backed out of a page (Escape, Backspace, the pad's Circle): the page it is in, or the main page, again, the
    -- menu still open
    HAND.menuBack()
    vh.ui.focus(MENU)
  elseif not open or S.closeMenu then
    S.menuOpen, S.closeMenu = false, false
    vh.ui.focus(nil)
  end
end

local function toggleMenu()
  if not HAS.ui then return vh.notify(TAG .. ": this ViceHook has no in-game windows (needs 0.12 or newer)") end
  if (S.paused or S.shy) and not S.menuOpen then return end  -- (not over the pause menu or the map: HAND.menuShut)
  S.menuOpen = not S.menuOpen
  S.menuTop, S.page, S.menuAt = S.menuOpen, nil, nil  -- the main page, the cursor on its top row, every time
  HAND.ROWS.watch, HAND.ROWS.want = nil, nil
  S.devPage = false  -- (the main page first, every time)
  vh.ui.focus(S.menuOpen and MENU or nil)
end

-- The game paused (the pause menu, the map): the mod's menu leaves the screen, whatever page it was on, and gives
-- the keys and the pad back; nothing of the mod's lies over the game's own screens. It stays shut until it is opened
-- again with the game running: its key and the pad's combo don't open it over a pause. What it had changed is kept,
-- as with any closing.
function HAND.menuShut()
  if not S.menuOpen then return end
  S.menuOpen, S.closeMenu, S.page, S.comboKeep = false, false, nil, nil
  S.devPage = false
  pcall(vh.ui.focus, nil)
end

-- Out of the way of the game's own screens. His word, Dec 22: "any menu and submenu and anything related to the mod
-- that is left open when it's paused or goes into a pause menu is off ... every time that the map is open and all
-- that stuff, or you pause the game, that it closes all the menus and overlays on top of the screen."
-- Why they stayed: the pause menu and the map hold the game's scripts, and ViceHook runs its mods from one of them
-- ("Nothing in a mod runs while the pause menu is open", its wiki says), while its overlay goes on showing the last
-- picture a mod drew. So the mod can't take its picture away once such a screen is up (the stopped clock of
-- pausedNow is never seen there): the picture has to be gone BEFORE the screen comes. Options opens the pause menu
-- and Share the map (ViceHook's own test tool opens them so). From the frame one of them is pressed the menu is shut,
-- from whatever page, and nothing of the mod's is drawn: no panel, no key dial, no score. That lasts SHY.MS after
-- the button was last seen down; when no screen came after all, the panel is back then.
-- The plugin makes it certain: while the mod has something on screen (it is told so, "viceshift:shown"), it holds a
-- press of those buttons back from the game until the mod says its picture is gone, a frame or two, and tells the mod
-- of a press it holds ("viceshift:hold": the touchpad too, which vh.pad doesn't give). Without the plugin, or with an
-- older one, the game gets the press at once and the picture goes in the same frame, as well as it can.
-- Frames that stop coming for SHY.GAP mean such a screen was up (or the game was out of view): the mod draws again
-- at once, and a button still held from closing that screen counts for nothing until it is let go.
-- Escape counts too with the mod's menu shut (in the menu it goes back a page and the game doesn't get it: a press
-- that began there is the menu's until the key is let go).
HAND.SHY = {MS = 2000, GAP = 400, BUTTONS = {{"start", "Options"}, {"back", "Share"}}, KEY = "ESCAPE"}
function HAND.shy(now)
  local Y = HAND.SHY
  local gap = S.frameAt and now - S.frameAt or 0
  S.frameAt = now
  local down
  local pad = HAS.pad and HAND.pad() or nil
  if pad then
    for _, b in ipairs(Y.BUTTONS) do
      if pad[b[1]] == true then down = b[2] break end
    end
  end
  if Y.KEY and HAS.key_down then
    local ok, esc = pcall(vh.key_down, Y.KEY)
    if not ok then Y.KEY = nil end  -- (a ViceHook that doesn't know the key's name: not asked again)
    esc = ok and esc == true
    if not esc then S.escMenu = false elseif S.menuOpen then S.escMenu = true end
    if esc and not S.escMenu and not down then down = "Escape" end
  end
  if not down and S.shyAsk then down = "a button the plugin held back" end
  S.shyAsk = nil
  if gap > Y.GAP then
    -- >>> dev
    vh.log(string.format("%s dev: the mod wasn't run for %.1f s (the pause menu, the map, or the game out of view); " ..
      "its picture was %s%s", TAG, gap / 1000, S.drewLast and "STILL UP when that came" or "off the screen by then",
      S.shyWhy and string.format(": %s seen %d frames before", S.shyWhy, S.shyFrames or 0) or ""))
    -- <<< dev
    S.shyUntil, S.shyWhy, S.shyWait = nil, nil, down ~= nil
  end
  if S.shyWait then
    if down then return false end
    S.shyWait = false
  end
  if down then
    if not S.shyUntil then S.shyWhy, S.shyFrames = down, 0 end
    S.shyUntil = now + Y.MS
  elseif S.shyUntil and now >= S.shyUntil then
    S.shyUntil, S.shyWhy = nil, nil
  end
  if S.shyUntil then S.shyFrames = (S.shyFrames or 0) + 1 end
  return S.shyUntil ~= nil
end
-- What the plugin is told for that: whether anything of the mod's was drawn in this frame. At every change, and five
-- times a second or so while something is (the plugin stops going by it after 0.4 s of silence).
function HAND.shownSay(now)
  local on = S.drew and 1 or 0
  S.drewLast = S.drew
  if S.plugin ~= true then return end
  if on ~= (S.sentShown or 0) or (on == 1 and now - (S.shownAt or 0) >= 150) then
    vh.emit("viceshift:shown", {on = on})
    S.sentShown, S.shownAt = on, now
  end
end

-- The Developer page, for trying the drift camera's inner numbers live while driving: dev.lua, a file beside
-- main.lua. It began as the developer's own page, kept out of the release; since 1.5.0 it is part of the mod (his
-- word, Dec 22: "I think we should keep the developer, for people to mess around, maybe make improvements"). A
-- "Developer >" row above Close opens it in the menu (his ask, Dec 21: a tab in the menu; no pad combo of its own, so
-- none another mod's menu uses). Without the file, or with one that doesn't load, the menu simply has no such row.
-- dev.lua gets HAND, S, cfg (as it is now: the menu's reset makes a new one) and vh, and gives back
-- {page = function() ... end}, the page's rows (vh.ui widgets), and keep/back for the pad's closing combo.
-- (What is still cut from the release, between the two dev marks here and in dev.lua, is the developer's measuring:
-- the frame-rate meter, the slow frame's split and the count of camera changes. scripts/build.sh cuts them.)
function HAND.devLoad()
  local text = vh.read_file("dev.lua")
  if type(text) ~= "string" or text == "" then return end
  local env = setmetatable({HAND = HAND, S = S, vh = vh, MENU = MENU}, {__index = function(_, k)
    if k == "cfg" then return cfg end
    return _G[k]
  end})
  local chunk, err = load(text, "=dev.lua", "t", env)
  local ok, dev = false, err
  if chunk then ok, dev = pcall(chunk) end
  if ok and type(dev) == "table" and type(dev.page) == "function" then
    HAND.dev = dev
    vh.log(TAG .. ": dev.lua loaded: the menu's Developer row opens the Developer page")
  else
    vh.log(TAG .. ": dev.lua didn't load: " .. tostring(dev))
  end
end
HAND.devLoad()

-- The menu from the pad: pad_menu's buttons (R1 and a d-pad arrow, like Vice Bike's menu) held together for half a
-- second open it, and close it again. Once for each hold.
--
-- Closing it so, the combo's arrow works the open menu as well: a slider under the cursor moves a step, and D-pad
-- right is a step up, so a setting crept up a step with every closing and never came down by itself. So what the
-- menu holds is noted as the first of the combo's buttons that work the menu goes down, before the menu sees it
-- (this runs before the menu in a frame), and put back when the combo closes the menu. Noted at that button and
-- not at the whole combo: the arrow often lands a frame or two before R1, and its step was kept then.
local PAD_MENU_MS = 500
HAND.MENU_WORKS = {up = true, down = true, left = true, right = true, a = true, b = true}
local function padMenu(now)
  local combo = cfg.menu_combo
  local pad = combo and HAS.pad and not S.paused and HAND.pad() or nil
  local all, works = pad ~= nil, false
  if pad then
    for _, b in ipairs(combo) do
      all = all and pad[b] == true
      works = works or (pad[b] == true and HAND.MENU_WORKS[b] == true)
    end
  end
  if not (works or all) then
    S.comboKeep = nil
  elseif S.menuOpen and not S.comboKeep and not S.comboDone then
    local saved = vh.store.get("menu", {})
    local was = {}
    for k, v in pairs(type(saved) == "table" and saved or {}) do was[k] = v end
    local c = {}
    for k, v in pairs(cfg) do if type(v) ~= "table" then c[k] = v end end
    S.comboKeep = {menu = was, cfg = c, pre = vh.store.get("presets", nil)}
    if HAND.dev and HAND.dev.keep then S.comboKeep.dev = HAND.dev.keep() end
  end
  if not all then
    S.comboSince, S.comboDone = nil, false
    return
  end
  S.comboSince = S.comboSince or now
  if not S.comboDone and now - S.comboSince >= PAD_MENU_MS then
    S.comboDone = true
    local back = S.menuOpen and S.comboKeep
    toggleMenu()
    if back then
      local moved = false
      for k, v in pairs(back.cfg) do
        if cfg[k] ~= v then cfg[k], moved = v, true end
      end
      if moved then
        vh.store.set("menu", back.menu)
        -- (a preset's setting put back is put back in the preset too, and so is which preset is the chosen one)
        if back.pre == nil then vh.store.delete("presets") else vh.store.set("presets", back.pre) end
        HAND.presetLoad()
        S.ready = false  -- (the gears are spread again, in case a gear setting moved)
      end
      if back.dev and HAND.dev and HAND.dev.back then HAND.dev.back(back.dev) end
    end
    S.comboKeep = nil
  end
end

-- The frame clock. vh.ticks() moves in steps of Windows' clock (15.6 ms), so by it a 23 ms frame is 15, 16, 31 or
-- 32 ms long: too rough to time a camera's blends by, or to work out a turning speed. The game's own frame time is
-- exact, and it is the time the game's blends run on, so the clock (S.clock, ms) is the sum of those. Only spans of
-- it are used, so it needn't agree with vh.ticks() to the millisecond: it is checked against it over every 240
-- ticks instead. A source that isn't there, or is over 8 % out over those ticks, isn't used for the next 240:
-- then the game's timer (whole ms) is, and failing that vh.ticks() alone: rougher, never wrong.
--
-- The game draws frames the mod isn't run on (recorded: one in twenty, one in three in a donut), and the frame time
-- is only the last frame's: counted alone, the clock lost each of those frames, the next blend was handed over a
-- frame late and the view stood still for a frame. So the frames since the last tick are counted: by the game's
-- timer against the frame time, or without the timer by the game's frame counter. A tick that spans more than one
-- frame takes the timer's step (or the frame time, times the frames); one that spans more than six (a pause, a
-- loading hitch) takes vh.ticks()'s and isn't judged by. A frame that vh.ticks() says took far longer or shorter
-- than the source does is taken from vh.ticks() too. Returns the tick's length in seconds; S.frameMs is the usual
-- single frame's length (frames far from it count for little: one long frame isn't a trend).
-- ---- one question a frame ------------------------------------------------------------------------------------------
-- Several parts of a frame ask ViceHook the same thing: the pad four times, the phone, the game's clock and the
-- screen's size twice each. Every call costs, and most on a slow PC (his word, Dec 23: "how can we lower that to the
-- least for lower specs"), so within a frame each is asked once. Outside a frame (a key, a timer) it is asked afresh.
HAND.F = {on = false}
function HAND.pad()
  local F = HAND.F
  if not F.on then return vh.pad() end
  if F.pad == nil then F.pad = vh.pad() or false end
  return F.pad or nil
end
function HAND.phoneOpen()
  if not HAS.phone then return false end
  local F = HAND.F
  if not F.on then return vh.phone.is_open() == true end
  if F.phone == nil then F.phone = vh.phone.is_open() == true end
  return F.phone
end
function HAND.gameTime()
  local F = HAND.F
  if not F.on then return vh.game_time() end
  if not F.gtAsked then F.gtAsked, F.gt = true, vh.game_time() end
  return F.gt
end
function HAND.screen()
  local F = HAND.F
  if not F.on then return vh.screen() end
  if not F.swAsked then
    F.swAsked = true
    F.sw, F.sh = vh.screen()
  end
  return F.sw, F.sh
end

local CLOCK_BY = {"the game's frame time", "the game's timer", "ViceHook's clock"}
local function frameClock(now)
  local step = S.lastNow and now - S.lastNow or 1000 / 60
  S.lastNow = now
  local ft = try("MISC::GET_FRAME_TIME")
  ft = type(ft) == "number" and ft == ft and ft * 1000 or nil
  local gt = HAS.game_time and HAND.gameTime() or nil
  local gms = type(gt) == "number" and type(S.lastGt) == "number" and gt - S.lastGt or nil
  S.lastGt, S.frameTime, S.gameMs = gt, ft, gms
  -- Slow motion (a crash): the game's time, its frame time and its timer, goes on at a share of the real time, and
  -- its blends and the car with it. Both say so on the very tick: a frame time and a timer step of well under half
  -- the tick (frames the mod wasn't run on make the frame time short, never the timer's step). The clock then goes
  -- by the game's time too, however short the frames: a frame time of under 2 ms used to be thrown away as no frame
  -- time at all, the clock went by ViceHook's instead, ten times too fast for the blends, and every blend was cut
  -- off a tenth of the way through. (His log, Dec 21, 1:16 AM, at a crash: "the game's frame time doesn't keep time
  -- here"; his word: "when you crash and the screen goes like slow mo ... if it's not too choppy". In the stand-in
  -- the view's turning stepped by 170 to 320 degrees a second from frame to frame at a tenth speed, for 2 to 5.)
  local slow = ft ~= nil and ft > 0.05 and gms ~= nil and gms > 0 and step >= 10 and
               step <= (S.slowMo and 250 or 100) and ft < step * 0.45 and gms < step * 0.45
  -- (and over the last six ticks together: at a high frame rate vh.ticks() reads 0 for most ticks and 15 or 16 for
  -- the rest, and the timer's whole milliseconds read 0 for a frame of under one)
  local W = S.slowWin
  if not W or step > 100 or gms == nil then  -- (a hitch: the game shows only a capped time for a long frame)
    W = {n = 0, i = 0, step = 0, gms = 0, steps = {}, gmss = {}}
    S.slowWin = W
  end
  if gms ~= nil and step <= 100 then
    W.i = W.i % 6 + 1
    W.step, W.gms = W.step + step - (W.steps[W.i] or 0), W.gms + gms - (W.gmss[W.i] or 0)
    W.steps[W.i], W.gmss[W.i], W.n = step, gms, math.min(W.n + 1, 6)
    slow = slow or (W.n == 6 and W.step >= 30 and W.step <= 600 and W.gms < W.step * 0.55 and ft ~= nil and
                    ft > 0.05 and ft * 6 < W.step * 0.55)
  end
  -- Three such ticks running and it is slow motion, until the timer has kept up with the real time for three: one
  -- tick that reads otherwise (vh.ticks() reads 15 for a frame of 24, a run of frames the mod wasn't run on) mustn't
  -- put the clock back on the real time for that tick, forty frames of the game's time at a tenth speed.
  if slow then
    S.slowN = math.min((S.slowN or 0) + 1, 3)
    if S.slowN == 3 and not S.slowMo then
      S.slowMo = {frameMs = S.frameMs, frameSlow = S.frameSlow, at = now, back = 0}
      S.frameMs = clamp(ft, 1, 60)  -- (the frames are this short now, on the game's time; a blend is whole ms)
      S.frameSlow = S.frameMs
      if cfg.cam_debug then
        vh.log(string.format("%s: slow motion: the game's time at %.0f %% (frames of %.1f ms in ticks of %d)", TAG,
          ft / math.max(step, 1) * 100, ft, step))
      end
    end
    if S.slowMo then S.slowMo.back = 0 end
  else
    S.slowN = 0
    local M = S.slowMo
    if M then
      if gms ~= nil and step >= 10 and gms >= step * 0.7 then M.back = M.back + 1 end
      if M.back >= 3 or gms == nil or ft == nil or ft <= 0.05 then
        S.frameMs, S.frameSlow = M.frameMs, M.frameSlow
        if cfg.cam_debug then vh.log(string.format("%s: slow motion over after %d ms", TAG, now - M.at)) end
        S.slowMo = nil
      else
        slow = true
      end
    end
  end
  if ft and ((ft <= 2 and not slow) or ft >= 250) then ft = nil end
  local paused = gms == 0  -- (the game's timer stands still in the pause menu: nothing to judge by)
  if gms and (gms <= 2 or gms >= 250) then gms = nil end
  -- the frames the game drew since the last tick
  local frames = 1
  local fc = try("MISC::GET_FRAME_COUNT")
  local drawn = type(fc) == "number" and type(S.lastFc) == "number" and fc > S.lastFc and fc - S.lastFc or nil
  S.lastFc = fc
  if ft and gms and not slow then
    frames = math.max(1, math.floor(gms / ft + 0.5))
  elseif ft and (slow or type(gt) ~= "number") then  -- (in slow motion the timer's whole milliseconds are too rough)
    frames = drawn or 1
  end
  local gap = frames > 6
  -- what the frame time makes of this tick
  local byFt = ft and (frames == 1 and ft or (gms and math.abs(gms - step) <= 24 and gms) or ft * frames)
  -- (nor by a tick of over a tenth of a second: a hitch, a loading screen or a menu, where the timer's step is thrown
  -- away as too long and the frame time is one frame's: one of two seconds drops the exact clock for the next 240
  -- ticks. In his recording of 9:03 PM it was dropped for the first eleven seconds of a drive, though it kept time to
  -- half a percent, and the blends were timed by steps of 16 and 31 ms)
  if not paused and not gap and step <= 100 and not slow then
    local w = S.clockSums
    w.n, w.ticks = w.n + 1, w.ticks + step
    if ft then w.ft, w.ftN, w.ftT = w.ft + ft * frames, w.ftN + 1, (w.ftT or 0) + step end
    if gms then w.gm, w.gmN, w.gmT = w.gm + gms, w.gmN + 1, (w.gmT or 0) + step end
    -- (off the exact clock, it is judged again every 60 ticks: back within a second and a half, not six)
    if w.n >= (S.clockBy == 1 and 240 or 60) then
      local function keepsTime(sum, n, ticks) return n >= w.n * 0.9 and math.abs(sum - ticks) < ticks * 0.08 end
      local by = keepsTime(w.ft, w.ftN, w.ftT or 0) and 1 or (keepsTime(w.gm, w.gmN, w.gmT or 0) and 2 or 3)
      -- Once the game's frame time has kept time for a stretch it is trusted for good, and before that one bad stretch
      -- alone doesn't drop it: it is the time the blends run on, in slow motion too. (It was dropped again in his
      -- recording of 9:24 PM, after the menu, for 240 ticks of driving in which it was right to half a percent.)
      if by == 1 then
        S.ftGood, S.ftBad = true, 0
      elseif w.ftN >= w.n * 0.9 then
        S.ftBad = (S.ftBad or 0) + 1
        if S.ftGood or S.ftBad < 2 then by = 1 end
      end
      if by ~= S.clockBy and S.clockSaid < 4 then
        S.clockSaid = S.clockSaid + 1
        vh.log(TAG .. ": " .. CLOCK_BY[S.clockBy] .. (by > S.clockBy and " doesn't keep time here" or
          " isn't needed") .. ": the camera goes by " .. CLOCK_BY[by])
      end
      S.clockBy = by
      S.clockSums = {n = 0, ticks = 0, ft = 0, ftN = 0, gm = 0, gmN = 0}
    end
  end
  local ms = not gap and (S.clockBy == 1 and byFt or (S.clockBy == 2 and gms)) or step
  if slow then
    ms = clamp(ft * math.min(frames, 6), 0.05, 250)  -- (the game's time, whichever clock is in use otherwise)
  else
    if math.abs(ms - step) > 24 then ms = step end
    ms = clamp(ms, 1, 250)
  end
  S.clock = (S.clock or now) + ms
  if not gap then
    local one = ms / frames
    S.frameMs = clamp(S.frameMs + (clamp(one, S.frameMs * 0.85, S.frameMs * 1.15) - S.frameMs) * 0.2,
      S.slowMo and 1 or 5, 60)
    -- (and the longest of the last half dozen frames, for a change of camera kind: HAND.len)
    S.frameSlow = math.max(S.frameMs, math.min(one, S.frameMs * 1.6), (S.frameSlow or 0) - S.frameMs * 0.1)
  end
  S.tickFrames = frames
  S.camDt = math.min(ms, 250) / 1000  -- (the camera keeps time through a run of frames the mod wasn't run on)
  return math.min(ms, 100) / 1000
end

-- >>> dev (where a slow frame of the mod's went. His words, Dec 22: 4:00 AM "why is it 10 milliseconds now though?",
-- 10:32 AM "it seems to have more of a performance impact than before". The frame-rate meter says how long the mod
-- took, not on what: on a frame it took LAP_MS or longer, the log gets the share of each part, the first 40 times)
HAND.LAPS, HAND.LAP_MS = {n = 0, said = 0, sum = {}}, 4
function HAND.lap(name)
  local L = HAND.LAPS
  if L.clock == nil then L.clock = type(os) == "table" and type(os.clock) == "function" and os.clock or false end
  if not L.clock then return end
  local c = L.clock()
  if not name then L.n, L.t0, L.at = 0, c, c return end
  if not L.t0 then return end
  local took = c - L.at
  L.n = L.n + 1
  L[L.n * 2 - 1], L[L.n * 2], L.at = name, took, c
  -- (and summed for the meter's line every ten seconds: os.clock moves in whole milliseconds here, far longer than a
  -- part takes, but over some five hundred frames the ticks fall on each part as often as its share of the time)
  L.sum[name] = (L.sum[name] or 0) + took
end
function HAND.lapSay()
  local L = HAND.LAPS
  if not L.clock or not L.t0 then return end
  local total = (L.clock() - L.t0) * 1000
  L.t0 = nil
  if total < HAND.LAP_MS or L.said >= 40 then return end
  L.said = L.said + 1
  local parts, sum = {}, 0
  for i = 1, L.n do
    local ms = L[i * 2] * 1000
    sum = sum + ms
    if ms >= 0.05 then parts[#parts + 1] = string.format("%s %.1f", L[i * 2 - 1], ms) end
  end
  parts[#parts + 1] = string.format("the rest %.1f", math.max(0, total - sum))
  vh.log(string.format("%s dev: a slow frame of the mod's, %.1f ms at %d km/h: %s", TAG, total,
    math.floor((S.speed or 0) * 3.6 + 0.5), table.concat(parts, ", ")))
end
-- <<< dev

vh.on_frame(function()
  if S.failed then return end
  local now = vh.ticks()
  local F = HAND.F
  F.on, F.pad, F.phone, F.gtAsked, F.swAsked = true, nil, nil, false, false
  -- >>> dev
  HAND.lap(false)
  -- <<< dev
  local dt = frameClock(now)
  S.sentThisFrame, S.drew = false, false
  -- >>> dev
  HAND.lap("the frame clock")
  -- <<< dev
  local ok, err = pcall(HAND.shy, now)
  S.shy = ok and err == true
  if S.shy then HAND.menuShut() end
  if ok then ok, err = pcall(padMenu, now) end
  -- >>> dev
  HAND.lap("the pause check and the menu's buttons")
  -- <<< dev
  if ok then ok, err = pcall(tick, now, dt) end
  if ok then ok, err = pcall(HAND.insideTick, now) end
  if ok and (S.paused or S.shy) then HAND.menuShut() end
  -- >>> dev
  HAND.lap("the rest of driving")
  -- <<< dev
  if ok and S.menuOpen then
    S.drew = true
    ok, err = pcall(menu)
  end
  if ok then ok, err = pcall(HAND.shownSay, now) end
  -- >>> dev
  HAND.lap("the menu")
  HAND.lapSay()
  -- <<< dev
  -- out of a car (or out of manual) the gearbox doesn't tell the plugin anything: the menu's buttons, then none
  if ok and not S.sentThisFrame and not S.paused then
    local hide = S.menuOpen and MENU_HIDE or 0
    if hide ~= 0 or S.sentHide ~= 0 then ok, err = pcall(sendState, now, 0, hide) end
  end
  if not ok then
    S.failed = true
    pcall(release, S.car, now)
    pcall(camOff)
    if S.menuOpen then pcall(vh.ui.focus, nil) end
    vh.log(TAG .. ": stopped after an error: " .. tostring(err))
    vh.notify(TAG .. " stopped after an error (see ViceHook.log). Save config.lua to start it again.")
  end
  F.on = false
end)

-- ---- keys, events --------------------------------------------------------------------------------------------------

-- Virtual-key codes for the key names vh.hotkey takes, for vh.input_claim (which says who else uses a key).
local function vkOf(name)
  name = name:upper()
  local f = name:match("^F(%d+)$")
  if f and tonumber(f) >= 1 and tonumber(f) <= 24 then return 0x6F + tonumber(f) end
  if name:match("^%u$") or name:match("^%d$") then return name:byte() end
  local np = name:match("^NUMPAD(%d)$")
  if np then return 0x60 + tonumber(np) end
  local hex = name:match("^0[xX](%x+)$")
  if hex then return tonumber(hex, 16) end
  return ({PAGEUP = 0x21, PAGEDOWN = 0x22, END = 0x23, HOME = 0x24, INSERT = 0x2D, DELETE = 0x2E, SPACE = 0x20,
    TAB = 0x09, LEFT = 0x25, UP = 0x26, RIGHT = 0x27, DOWN = 0x28})[name]
end

-- Says which keys and buttons the mod uses, for ViceMenu's Keys in use page; ViceHook.log names any other mod or
-- plugin using the same one. Given back on unload, so a reload doesn't clash with itself.
local claims = {}
local function claim(code, label)
  if not (HAS.claim and code) then return end
  local ok, id = pcall(vh.input_claim, {code}, label)
  if ok and id then claims[#claims + 1] = id end
end

local function bind(key, label, fn)
  if type(key) ~= "string" or key == "" then return end
  local ok, err = pcall(vh.hotkey, key, fn)
  if not ok then
    vh.log(TAG .. ": can't use key " .. key .. ": " .. tostring(err))
    return
  end
  claim(vkOf(key), label)
end
bind(cfg.key_up, "shift up", function() S.wantUp = true end)
bind(cfg.key_down, "shift down", function() S.wantDown = true end)
bind(cfg.key_menu, "menu", toggleMenu)
bind(cfg.key_toggle, "on/off", function() keep("enabled", not S.on) setOn(not S.on) end)
if cfg.pad_up ~= "" then claim(PAD_VK[cfg.pad_up], "shift up") end
if cfg.pad_down ~= "" then claim(PAD_VK[cfg.pad_down], "shift down") end
local clutchClaims = {}
claimClutch = function()
  for _, id in ipairs(clutchClaims) do pcall(vh.input_release, id) end
  clutchClaims = {}
  if not (cfg.clutch and HAS.claim) then return end
  local codes = {}
  if cfg.pad_clutch ~= "" then codes[#codes + 1] = PAD_VK[cfg.pad_clutch] end
  if cfg.key_clutch ~= "" then codes[#codes + 1] = vkOf(cfg.key_clutch) end
  for _, code in ipairs(codes) do
    local ok, id = pcall(vh.input_claim, {code}, "clutch")
    if ok and id then clutchClaims[#clutchClaims + 1] = id end
  end
end
claimClutch()

vh.on("menu_opened", function() S.viceMenu = true end)
vh.on("menu_closed", function() S.viceMenu = false end)
vh.on("viceshift:plugin", function(_, v)
  local first, was = S.plugin ~= true, S.hooked
  local info = type(v) == "table" and v or {}
  S.plugin, S.pluginInfo, S.hooked = true, info, info.hooked == true
  if first then HAND.ONE.bad = nil end  -- (a plugin just loaded: the one camera is tried again)
  if not first and S.hooked and not was then vh.log(TAG .. ": the shift buttons are kept from the game") end
  if first then
    local build = type(info.build) == "string" and " " .. info.build or ""
    vh.log(TAG .. ": ViceShift.asi" .. build .. " is there" ..
      (S.hooked and ", the shift buttons are kept from the game" or ""))
    if (tonumber(info.version) or 1) < PLUGIN_PROTOCOL then
      vh.log(TAG .. ": ViceShift.asi is older than this script: copy in the one from the same release")
    end
    if cfg.native_gears and info.native ~= true then
      vh.log(TAG .. ": native_gears is on, but this ViceShift.asi can't work the game's own gearbox (an older one: " ..
        "copy in the one from the same release, then start the game again); the mod's own gears instead")
    end
  end
end)
vh.on("viceshift:cap_refused", function() S.capRefused = true end)
vh.on("viceshift:chased", function(_, v)  -- (the one camera: HAND.one)
  local O = HAND.ONE
  if type(v) ~= "table" or not S.one then return end
  O.heard = vh.ticks()
  if v.ok ~= true then O.why = tostring(v.why or "?") return end
  O.calls, O.far = tonumber(v.calls), tonumber(v.far)
  if (tonumber(v.frames) or 0) > 0 or v.first == true then O.idle = 0 else O.idle = (O.idle or 0) + 1 end
end)
vh.on("viceshift:hold", function() S.shyAsk = true end)  -- (the plugin holds a pause or map press back: HAND.shy)
vh.on("viceshift:view", function(_, v)
  local I = HAND.IN
  if type(v) ~= "table" then return end
  if v.back == true then I.leftAt = nil return end  -- (given back: the game's own view again)
  if not I.since then return end
  I.ok, I.first = v.ok == true, v.ok == true and v.first == true
  I.why = not I.ok and tostring(v.why or "?") or nil
end)
vh.on("viceshift:gearbox", function(_, v)
  if type(v) ~= "table" then return end
  local N = HAND.NATIVE
  if vh.ticks() < (N.skipUntil or 0) then return end
  local was = N.ok
  N.ok, N.at = v.ok == true, vh.ticks()
  N.count = math.tointeger(tonumber(v.count) or 0) or 0
  N.gear, N.rpm = tonumber(v.gear), tonumber(v.rpm)
  HAND.ownSaid(v)
  -- (asked only for the car's gear count, with the mod's own gears: the game's gearbox isn't in use)
  if not cfg.native_gears then N.ok = false return end
  if was ~= N.ok then
    vh.log(TAG .. ": the game's own gearbox " .. (N.ok and ("in use, " .. N.count .. " gears") or
      ("not in use: " .. tostring(v.why or "?") .. "; the mod's own gears instead")))
  end
end)
-- Vice Bike says it is there (every half second): bikes, quads and bicycles are its own. Answered now and then, so
-- it knows this gearbox stands aside for them.
vh.on("vicebike:alive", function(_, v)
  if type(v) == "table" and v.on == false then S.viceBikeAt, S.viceBikeHas = nil, nil return end
  -- (has: Vice Bike is running the vehicle the player is on now, whatever this mod takes it for: the game calls
  -- some motorbikes no bike)
  S.viceBikeHas = type(v) == "table" and v.has == true
  local now = vh.ticks()
  if not S.viceBikeAt then vh.log(TAG .. ": Vice Bike is there: it has the gears of motorbikes, quads and bicycles") end
  if not S.yieldsAt or now - S.yieldsAt >= 10000 then
    S.yieldsAt = now
    vh.emit("viceshift:yields", {bikes = true})
  end
  S.viceBikeAt = now
end)
-- The plugin's count of the hidden buttons' presses it kept from the game. When the pad shifted a few times while
-- they were hidden and it kept none, the game reads this pad some other way (a DualSense that the runner reads from
-- its HID reports): nothing can keep the buttons from it.
vh.on("viceshift:buttons", function(_, v)
  if type(v) ~= "table" or type(v.kept) ~= "number" then return end
  -- the plugin counts the game's reads only from its own hook: so it is hooked (whatever its first hello said, which
  -- can come before it hooked and reach this mod after)
  if (tonumber(v.reads) or 0) > 0 then S.hooked = true end
  if v.kept > 0 then
    S.buttonsReach = true
  elseif (S.padShifts or 0) >= 4 and S.buttonsReach == nil then
    S.buttonsReach = false
    vh.log(TAG .. ": the game reads this pad some other way (a DualSense read from its HID reports?): the shift " ..
      "buttons can't be kept from it, so they still work the lights and the door. Keyboard shifting, or other " ..
      "buttons (pad_up / pad_down in config.lua), avoid that")
  end
end)
vh.on_unload(function()
  local cam = S.ring and HAND.cams() or S.cam
  local ok, clean = pcall(camOff)
  -- a reload can refuse natives here: what's left goes at the next start
  if not (ok and clean) then vh.keep("leftovers", {cam = cam or false}) end
  pcall(release, S.car)
  if S.menuOpen then pcall(vh.ui.focus, nil) end
  for _, id in ipairs(claims) do pcall(vh.input_release, id) end
  for _, id in ipairs(clutchClaims) do pcall(vh.input_release, id) end
end)
S.leftovers = true
S.helloAt, S.hellos = vh.ticks(), 0
vh.emit("viceshift:hello", {})
-- ViceHook sets its screen hooks up at a mod's first question about the phone, and that takes about half a second
-- (his log, Dec 23: the first frame in a car took 463 ms, 454 of them in the camera's first look at the phone, and
-- ViceHook warned "takes 15.6 ms a frame"). Asked here, as the mod loads, it falls in the game's loading and not in
-- the first seconds of a drive.
if HAS.phone and cfg.mod_on then pcall(vh.phone.is_open) end

local clutchSaid = ""
if cfg.clutch then
  clutchSaid = ", clutch on " .. (cfg.pad_clutch ~= "" and PAD_NAME[cfg.pad_clutch] or
    (cfg.key_clutch ~= "" and cfg.key_clutch or "no button"))
end
vh.log(string.format("%s %s loaded: %s, %d gears (bikes %d), %s up / %s down%s%s, %s opens the menu", TAG, VERSION,
  not cfg.mod_on and "switched off in the menu" or S.on and "manual" or "automatic", cfg.gears,
  cfg.bike_gears, PAD_NAME[cfg.pad_up] or "no button", PAD_NAME[cfg.pad_down] or "no button", clutchSaid,
  cfg.race and ", race mode" or "",
  cfg.key_menu ~= "" and cfg.key_menu or "no key"))
