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
--   * race mode is for grip driving: no extra pull, and wheelspin that reaches the limiter gains no more speed. The
--     drift camera is there in both modes.
--   * the clutch, when turned on, is on L1 like Forza's. Held, the engine is out of gear: no drive, the revs follow
--     the throttle, and a shift is instant. Let out with the revs up, it kicks: a moment of extra power.
--   * on the limiter the pad buzzes, so you feel when to shift.
--   * the plugin also keeps Circle and Square (and L1, with the clutch on) from the game while manual is on, so they
--     don't work the headlights or the door. They come back when manual is off, you get out, a menu or the phone is
--     open, or the game pauses.
--   * the engine sound still follows the game's own automatic gearbox.
-- The drift camera is a scripted chase camera that swings with the slide: it looks along where the car is going more
-- than where it points, like the chase cams of Assetto Corsa or Forza. It stands aside while the phone is open.

local VERSION = "1.6.0"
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
  starter_sound = true,      -- the key's start is the game's own start: its starter is heard (false: on at once)
  ignition_off = true,       -- the stick turned a full circle switches a running engine off: only with the car
                             -- standing, both pedals out and the stick let go first
  neutral = false,           -- Neutral under first: a shift down with the car stopped (HAND.N)
  native_gears = false,      -- the game's own gearbox, each car's own gears, shifted by hand (through the plugin)
  car_gears = false,         -- the mod's own gears, as many as the car has of its own (read through the plugin)
  protect_downshift = true,  -- refuse a downshift that would pass the rev limiter
  rev_match = true,          -- a downshift blips the throttle up to the new gear's revs: no gap, no jolt
  shift_time = 0.12,         -- seconds without drive on each shift
  downshift_braking = 7.0,   -- m/s per second the cap comes down at after a downshift past it
  engine_braking = 1.5,      -- m/s per second of slowing off the throttle at the top of first, less in higher
                             -- gears and at lower revs; 0 = off (config only: a small push against the car)
  low_gear_torque = 1.4,     -- most extra pull a low gear gives over the game's automatic (1.0 = none)
  race = false,              -- race mode: no extra pull, wheelspin meets the limiter (grip driving)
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
  pad_menu = "rb+right",     -- these pad buttons held together for half a second do too; "" for none
  pad_view = "rb+rs",        -- the in-car view's quick button: with the first button held, a press of the last one
                             -- switches the view on and off while driving; "" for none
  key_view = "",             -- a key that switches the in-car view the same way; "" for none
  pad_toggle = "rb+lb",      -- the same for the gears: automatic and manual; "" for none
  key_toggle = "",           -- a key for it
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
  cam_reverse = true,        -- the view swings round behind the car while it is backed up on purpose
  hud = true,
  hud_style = 1,             -- the gear indicator: 1 Sunset, 2 Analog, 3 Rev arc, 4 Minimal, 5 Retro LCD, 6 Rally bar
  units = "kmh",             -- "kmh" or "mph"
  hud_x = 0.80,              -- the panel's top left corner, 0 to 1 of the screen
  hud_y = 0.80,
  hud_scale = 1.0,
  perf_log = false,          -- a line in ViceHook.log every 30 s of driving: the mod's time per frame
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
local CHOICES = {units = {kmh = true, mph = true}}

-- What the menu changes, kept with vh.store on top of config.lua's values
local MENU_KEYS = {
  mod_on = true,
  enabled = true, gears = true, bike_gears = true, spacing = true, top_speed_scale = true, shift_time = true,
  lug = true, stall = true, ignition = true, starter_sound = true, ignition_off = true, protect_downshift = true,
  neutral = true,
  rev_match = true,
  handbrake_assist = true, block_buttons = true, hud = true, units = true,
  hud_scale = true, hud_x = true, hud_y = true, low_gear_torque = true, engine_braking = true, drift_cam = true,
  cam_swing = true, cam_lag = true, cam_distance = true, cam_height = true, cam_fov = true, cam_reverse = true,
  race = true, clutch = true, clutch_kick = true, limiter_buzz = true, drift_score = true, buzz_strength = true,
  spawn_fix = true, brake_strength = true, hud_style = true, native_gears = true, car_gears = true,
  cam_inside = true, neck_slide = true, neck_slide_amount = true, neck_track = true, neck_track_amount = true,
  neck_track_distance = true, neck_steering = true,
  neck_lean = true, neck_tilt = true, neck_push = true, neck_bumps = true, neck_seat_height = true,
  neck_seat_forward = true, neck_slide_speed = true, neck_slide_from = true, neck_track_speed = true,
  neck_steer_speed = true, neck_view = true, neck_hood_height = true, neck_hood_forward = true,
  neck_bumper_height = true, neck_bumper_forward = true,
  pad_up = true, pad_down = true, pad_clutch = true, pad_menu = true, pad_view = true, pad_toggle = true,
  key_up = true, key_down = true, key_clutch = true, key_menu = true, key_view = true, key_toggle = true,
  key_ignition = true,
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

-- >>> dev
DEFAULTS.cam_debug = false  -- (the developer's record of the camera: HAND.camRecord)
-- <<< dev
-- Settings of versions before this one: a config.lua kept from then still has them, and is passed over in silence.
-- (The two-camera chase cam and its ways went with 1.6.0; the camera's record is the developer's build's.)
local RETIRED = {cam_one = true, cam_method = true, cam_third = true, cam_ride_with_car = true, cam_debug = true}
local function accept(cfg, k, v, from)
  local d = DEFAULTS[k]
  if d == nil then
    if not RETIRED[k] then vh.log(TAG .. ": " .. from .. ": unknown setting " .. tostring(k) .. " (ignored)") end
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

-- Are all the buttons of one of two pairs among the other's? Then the other can't be held without it.
local function pairInPair(a, b)
  if #a > #b then a, b = b, a end
  for _, x in ipairs(a) do
    local has = false
    for _, y in ipairs(b) do has = has or x == y end
    if not has then return false end
  end
  return true
end

-- The buttons' settings, checked: names that aren't buttons and buttons with two jobs. What the rest of the file reads
-- is made here (cfg.menu_combo, cfg.view_combo, cfg.toggle_combo: nil for none). Run on the file's and the menu's
-- values as they are loaded, and again each time the menu's Buttons page has changed one.
local function checkButtons(cfg)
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
  -- The quick buttons, the in-car view's and automatic / manual's: the first buttons held, then the last one pressed
  -- (HAND.quick). OTHER: the one before. The clutch's button may be the last one: with the others held, a press of
  -- it is the quick button's and not the clutch's.
  local function quick(key, what, back, other)
    local t, twice, fine = {}, {}, true
    for b in cfg[key]:gmatch("[^+%s]+") do
      fine = fine and PAD_READ[b] == true and not twice[b]
      t[#t + 1], twice[b] = b, true
    end
    if cfg[key] == "" then return nil end
    if not (fine and #t >= 2) then
      vh.log(TAG .. ": " .. key .. " \"" .. cfg[key] .. "\" isn't two or more different pad buttons with + between " ..
        "them (rb+rs, rb+up, ...): back to " .. back)
      cfg[key], t = DEFAULTS[key], {}
      for b in cfg[key]:gmatch("[^+]+") do t[#t + 1] = b end
    end
    -- the button pressed can't be one the mod has other work for: a press of it would do both (the menu's own pair
    -- is held, so a button of it may be this one's too; not its arrow, which HAND.holdTick keeps from the game)
    local last, why = t[#t], nil
    if cfg.menu_combo and pairInPair(t, cfg.menu_combo) then why = "its buttons are the menu's (pad_menu)" end
    for _, b in ipairs(cfg.menu_combo or {}) do
      if b == last and (b == "up" or b == "down" or b == "left" or b == "right") then
        why = "its last button is one of the menu's (pad_menu)"
      end
    end
    if last == cfg.pad_up or last == cfg.pad_down then why = "its last button is a shift button" end
    if other and pairInPair(t, other) then why = "its buttons are the in-car view's (pad_view)" end
    if other and last == other.last then why = "its last button is the in-car view's (pad_view)" end
    if cfg.spawn_point and (last == "up" or last == "down") then
      for i = 1, #t - 1 do
        if t[i] == "lb" then why = "L1 with that arrow is the spawn point's" end
      end
    end
    if why then
      vh.log(TAG .. ": " .. key .. " \"" .. cfg[key] .. "\": " .. why .. ": no quick button for " .. what)
      return nil
    end
    t.last, t.bit = last, 1 << SDL_BUTTON[last]
    return t
  end
  cfg.view_combo = quick("pad_view", "the in-car view", "R1 + R3")
  cfg.toggle_combo = quick("pad_toggle", "automatic / manual", "R1 + L1", cfg.view_combo)
  -- R3 shifts or is the clutch: then it is no look behind (HAND.lookTick)
  cfg.rs_shifts = cfg.pad_up == "rs" or cfg.pad_down == "rs" or cfg.pad_clutch == "rs"
end

local function loadConfig()
  local cfg = {}
  for k, v in pairs(DEFAULTS) do cfg[k] = v end
  -- what the file itself says of each setting, as a text ("-" below: no line for it): cfg.file_lines
  local lines = {}
  local function lineText(v)
    local ty = type(v)
    if ty == "number" then return "n:" .. string.format("%.14g", v) end
    if ty == "boolean" or ty == "string" then return ty:sub(1, 1) .. ":" .. tostring(v) end
    return "?:" .. ty
  end
  local text = vh.read_file("config.lua")
  if text then
    local chunk, err = load(text, "=config.lua", "t", {math = math})
    local ok, t = false, err
    if chunk then ok, t = pcall(chunk) end
    if ok and type(t) == "table" then
      for k, v in pairs(t) do
        accept(cfg, k, v, "config.lua")
        lines[k] = lineText(v)
      end
    else
      vh.notify(TAG .. ": config.lua has a mistake, using the defaults")
      vh.log(TAG .. ": config.lua: " .. tostring(t))
    end
  end
  -- The menu's values, over the file's. A line of config.lua edited after the menu kept a value for that setting wins
  -- over it (the review's point 4, Dec 24: before, the menu's older value won for ever, and silently). Beside its
  -- values the menu keeps what the file said of each when it was changed (_file, written by keep()); a line that
  -- says something else now was edited since: the menu's value for it is let go, and the log says so.
  -- Nothing is taken for an edit on the first run of a build (_version): an update's zip brings its own config.lua,
  -- and a store kept by an older build has no _file. What the file says then is what an edit is told against.
  local menu = vh.store.get("menu", {})
  if type(menu) == "table" then
    local fresh = type(menu._file) ~= "table" or menu._version ~= VERSION
    local was, wrote, won = fresh and {} or menu._file, false, {}
    for k, v in pairs(menu) do
      if MENU_KEYS[k] then
        local line = lines[k] or "-"
        if was[k] == nil then
          was[k], wrote = line, true
        elseif was[k] ~= line then
          vh.log(string.format("%s: config.lua's %s was changed since the menu set it (it says %s now, %s then): " ..
            "the file's value is used, and the menu's (%s) is let go", TAG, k, line:sub(3) == "" and "nothing" or
            line:sub(3), was[k]:sub(3) == "" and "nothing" or was[k]:sub(3), tostring(v)))
          menu[k], was[k], wrote, v = nil, nil, true, nil
          won[#won + 1] = k
        end
        if v ~= nil then accept(cfg, k, v, "menu") end
      end
    end
    if wrote then
      menu._file, menu._version = was, VERSION
      vh.store.set("menu", menu)
    end
    if #won > 0 then
      table.sort(won)
      vh.notify(TAG .. ": config.lua's new " .. table.concat(won, ", ", 1, math.min(#won, 3)) ..
        (#won > 3 and " and " .. (#won - 3) .. " more" or "") .. (#won > 1 and " are used" or " is used"))
    end
  end
  cfg.file_lines = lines
  cfg.gears, cfg.bike_gears = math.floor(cfg.gears), math.floor(cfg.bike_gears)
  checkButtons(cfg)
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
  "216cstreamer", "buzzard", "cargobob", "crake", "dodo", "duster", "duster2", "dzy", "dzy200", "dzy80", "jet",
  "jet2", "lazer", "mallard", "mammatus", "maverick", "nimbus", "polmav", "seasparrow", "shamal", "supervolito",
  "swift", "valkyrie", "volatus",
  "airmule", "freight", "freightcar", "freightgrain", "metromule", "metrotrain2", "tankercar", "train", "traincar2",
})
local ELECTRIC = set({"raiden", "schutzen"})      -- one gear, like Forza's EVs: left automatic
local QUADS = set({"blast", "blazer", "blazer2", "blazer3", "blazer4", "blazer5", "verus"})  -- bike gears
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
  takeNext = 0,  -- (HAND.takeTick)
  backstopSaid = false, driveMs = 0, perfAt = 0,
  -- the drift camera
  cam = nil, prop = nil, propL = nil, propPending = false, propFailed = false, camYaw = nil, camFov = nil,
  camCheckAt = nil, camFixed = false, renderKnown = false, renderAt = 0,
  gameplayKnown = nil, gameplayBefore = false, camWait = nil, yielded = false,
  buttonsReach = nil,  -- the plugin saw the game read the shift buttons where it can hide them (true), or not (false)
  gameTime = nil, gameTimeAt = 0, gameTimeMoves = 0, paused = false,
  -- the clutch, the limiter's buzz, the phone
  clutchIn = false, kickUntil = 0, kickPower = 1, throttle = 0, badClutchKey = false, neutral = false,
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

local function hideMask()  -- (every frame: no table made for it)
  local up, down, clutch = SDL_BUTTON[cfg.pad_up], SDL_BUTTON[cfg.pad_down], cfg.clutch and SDL_BUTTON[cfg.pad_clutch]
  return (up and 1 << up or 0) | (down and 1 << down or 0) | (clutch and 1 << clutch or 0)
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
  if not pause then S.neutral, S.stood = false, nil end
  if car and S.powered then
    local ok, exists = call("ENTITY::DOES_ENTITY_EXIST", car)
    if ok and exists then call("VEHICLE::SET_VEHICLE_CHEAT_POWER_INCREASE", car, 1.0) end
  end
  S.powered, S.limiting, S.limCap, S.clutchIn, S.kickUntil = false, false, nil, false, 0
  S.stallSince, S.launchArmed, S.launchSince, S.launching, S.holdGear = nil, false, nil, false, 0
  S.shock, S.hbHeld, S.hbSince, S.pushed, S.twisted, S.ebFrom = nil, false, nil, nil, false, nil
  S.lfb, S.lfFrom = false, nil
  buzzStop()
  -- (S.arrowHide: an arrow of the mod's stays kept from the game until it is let go, HAND.holdTick)
  local hide = S.paused and 0 or ((S.menuOpen and MENU_HIDE | (S.capHide or 0) or 0) | (S.arrowHide or 0))
  -- (a gear held in the game's own gearbox is let go at once too, not when the plugin's 0.4 s run out)
  if S.sentCap ~= 0 or S.sentHide ~= hide or (S.sentGear or 0) ~= 0 then
    sendState(now or vh.ticks(), 0, hide, true)
  end
end

-- ---- the drift camera ----------------------------------------------------------------------------------------------
--
-- The drift camera is the game's own follow camera, placed on every frame the game draws by ViceShift.asi (HAND.one
-- below; the rule itself is plugin/chasefx.h). No camera is made here, nothing is blended and nothing switches: a
-- look behind or to a side is the same camera swung round the car. When another camera of the game's takes over (a
-- cutscene, the phone's), nothing is placed, and the view is back with the game's own camera.
-- (Up to 1.5 it was two script cameras attached to the car, the game blending from one to the other, and before
-- that a camera on a hidden prop. An update over a running game can leave one of those behind: cleanLeftovers.)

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

-- The mod's tuning table: numbers and functions the Developer page (dev.lua) can reach. (This file is at Lua's
-- limit of 200 local names in one function, so what is new goes in here too.)
local HAND = {}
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
-- Ends the drift camera: the plugin eases the view back to the game's own. This side's swing starts anew with the
-- next camera (and so does the nose's turning speed: where it pointed when last looked at gave one tick's false
-- speed as the camera came back after the phone or the weapon wheel).
local function camOff()
  S.swing, S.easedAim, S.prevNose, S.snap, S.lookS = nil, nil, nil, nil, nil
  if S.one then
    S.one = nil
    pcall(vh.emit, "viceshift:chase", {on = 0})
  end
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

-- ---- this side's own swing ----
-- The rule for where the drift camera looks from (swingTarget, HAND.dead, the eased aim, the spring) is worked out
-- by the plugin on every frame drawn, from the car's place on that frame (plugin/chasefx.h has it number for
-- number). It is worked out here as well, on the frames this script is run on: the plugin's begins where this one
-- is (the camera's first frame, after another camera showed, after a respawn).
-- The swing follows its aim from behind: by twice the aim's turning speed over the camera's lag setting, which is
-- 80 degrees in a donut of 200 degrees a second and half a turn at 450 (lag 5). Past half a turn the short way to
-- the aim is the other way round, and the view would flip to the car's other side and back. So the swing is never
-- further behind its aim than this, and is carried along from there.
HAND.FAR = math.rad(120)

-- A critically damped spring on an angle: at Y with speed V, pulled towards TARGET for DT seconds at stiffness K.
-- Solved exactly, so a long frame can't make it overshoot.
local function spring(y, v, target, k, dt)
  local x = wrap(y - target)
  local e = math.exp(-k * dt)
  local c = v + k * x
  return wrap(target + (x + c * dt) * e), (v - k * c * dt) * e
end

-- At drift speeds the aim is eased into the spring: a first-order lag of an eighth of a second (1 / EASE_AIM), so a
-- swing into, out of or across a slide starts and ends softly.
HAND.EASE_AIM = 8

-- The road's slope. The camera's place is worked out level in the world, which on a hill puts it too high over the
-- road behind a car that climbs (looking down on its roof) and too low behind one that descends, for as long as the
-- hill lasts; and a car turning slowly on a slope leans a different way every moment, which a camera carried with
-- it had to chase. So the camera's height goes with the road: the road's rise for each metre east and north
-- (S.grade), learnt from where the car itself goes (how much it climbs for each step it drives: the body's lean,
-- different on every car, has no part in it). Each step corrects the slope along the way driven, over about
-- GRADE_LEN metres (and no quicker than GRADE_RATE), so a bump doesn't reach the view; across the way driven, what
-- was learnt fades over GRADE_FADE metres; nothing is learnt with a wheel off the ground. Kept in the world's
-- axes, so a car turning on a steady slope changes nothing. The plugin raises or lowers the camera by the road's
-- rise from the car to where the camera sits.
-- (At speed GRADE_RATE is a third of a second, and dips of 2 to 3 % half a second long moved the camera 13 to 20 cm
-- against the car at 33 to 41 m/s, in his recording of Dec 21, 1:12 AM: "going very high speed, it might be like
-- moving the camera up or down". So above 20 m/s the rate comes down, to HAND.GRADE_FAST by 30: replayed on that
-- drive, 1 halves the biggest move in half a second, 0.10 m for 0.22, for up to 0.26 m off the road's height for a
-- moment on a hill taken that fast, from 0.17. Slower than that, turning and drifting on a slope, it is as it was.)
local GRADE_LEN, GRADE_RATE, GRADE_FADE = 4, 3, 30  -- metres, a second, metres
HAND.GRADE_FAST = 1
local GRADE_MAX = 0.6                                -- (31 degrees)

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


-- >>> dev (the camera's record: in the developer's build only, the release has none of it)
-- cam_debug = true in config.lua: two minutes of where the view and the car are each tick (the car's height, pitch
-- and roll too), once the car moves at over 5 m/s, to camdebug-<car>.csv in the mod's folder (written every ten
-- seconds), again for each car got into. For finding where a judder comes from. The columns are those of the days
-- of the script cameras, so that old and new records read alike: what only those had stays empty.
-- The file holds the last two minutes driven, not the first two after a load (what he asked about at 1:47 AM,
-- Dec 21, had been driven after the record was full): the lines are kept in two halves of a minute, the older
-- dropped as the newer fills. Written every ten seconds for the first two minutes; after that only with the car
-- standing (a file of that size written at speed could cost a frame), so stop for a moment before reading it.
function HAND.camRecord(now, dt, pos, fx, fy, L, rx, angles)
  local REC, REC_MS = HAND.rec, 120000  -- (two minutes: long enough to meet a truck at speed, or a crash)
  local moved = false
  if S.speed < 5 and not REC then return end
  REC = REC or {from = now, wrote = now, half = now,
    file = "camdebug-" .. tostring(S.name or "car"):gsub("[^%w_]", "") .. ".csv",
    head = "ms,dt_ms,speed,slide_deg,rx,want_x,want_y,moved,cam_x,cam_y," ..
    "final_x,final_y,prop_x,prop_y,nose_deg,target_deg,spring_deg,final_yaw_deg,frame,rot_yaw_deg,rot_pitch_deg," ..
    "final_z,aim_deg,raw_deg,rigid,tv,car_z,cam_z,pitch,roll,ground," ..
    "clock,frame_ms,game_ms,usual_ms,clock_by,blend_ms,blend_from,rot_z,rot_x,look", lines = {}}
  HAND.rec = REC
  if now - REC.half >= REC_MS / 2 then REC.old, REC.lines, REC.half = REC.lines, {}, now end
  local function rel(c)
    if type(c) ~= "table" then return "," end
    local dxx, dyy = c.x - pos.x, c.y - pos.y
    return string.format("%.3f,%.3f", dxx * fy - dyy * fx, dxx * fx + dyy * fy)
  end
  local slide = math.deg(wrap(math.atan(S.vy, S.vx) - math.atan(fy, fx)))
  REC.lines[#REC.lines + 1] = string.format("%d,%.1f,%.2f,%.1f,%.2f,%.3f,%.3f,%d,%s,%s,%s", now - REC.from, dt * 1000,
    S.speed, slide, rx, L.x, L.y, moved and 1 or 0, rel(nil), rel(try("CAM::GET_FINAL_RENDERED_CAM_COORD")), ",")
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
    S.clockBy, moved and an.ms or 0, "",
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
-- <<< dev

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
-- The looks: R3 behind, the right stick to a side, and the view behind when backing up on purpose (cam_reverse,
-- "Reverse view" on the drift camera's page). Each
-- is the same camera swung round the car by the plugin on every frame drawn, there and back: nothing is cut and no
-- camera changes. His words (Dec 23, 3:35 AM): "make sure there is no more camera switches ... it seems to me like
-- the reverse camera is still a switch ... make sure they aren't switches, and it is using the new frame by frame
-- method"; 2:47 AM: "included with the drift camera and make sure that it has that one function where it's only
-- used where it's needed". (Till then a look was a cut: his word of Dec 21, when a gradual look on the blended
-- script cameras was "too slow and too choppy". And the view behind when reversing was off in the build: backing
-- out after a crash, the cut and the rocking body twitched the view. Now it only comes when the car is backed up
-- on purpose, and it swings.)
-- LOOK_S, BACK_S: about how many seconds a look to a side and the view behind take to swing round (0: a cut, as
-- before). The view behind has one pace, held with R3 or come by itself when backing up: till Dec 24 R3's was
-- LOOK_S, and it was R3's he called a camera switch, not the other (HAND.LOOK). The Developer page has both.
HAND.LOOK_S, HAND.BACK_S = 0.3, 0.5
-- Going straight again with the camera resting a little off behind the car (the aim steady within HAND.DEAD_STRAIGHT
-- for HAND.DEAD_STILL seconds, the car settled), the camera goes back behind it the same soft way. His words (Dec
-- 21): 1:13 AM, "when you're driving straight and you're not drifting, it feels a little weird ... maybe not
-- centering at low speeds or like the direction": after a bend of under 8 degrees the camera stayed that far off
-- for good. For twenty minutes the hold was for slides only instead, and the camera went with every small turn of
-- the wheel again: 1:33 AM, "significantly" twitchier "since the last changes".
HAND.DEAD_STRAIGHT, HAND.DEAD_OFF = math.rad(1), math.rad(1)
function HAND.dead(aim, rate, dt, settled)
  if not S.one or not S.holdAt then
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

-- May the drift camera start now? Not while another camera shows (a cutscene's), when the game says so.
local function camAllowed(now)
  if S.camWait and now < S.camWait then return false end
  if S.gameplayKnown then
    local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
    if ok and g == false then S.camWait = now + 100 return false end  -- asked again soon: back as soon as it can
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
  S.camWait = nil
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
-- Beside a value the menu keeps (T: the store's "menu"): what config.lua says of that setting now, so that a line
-- edited later is told and wins (loadConfig)
function HAND.menuLine(t, key)
  if type(t._file) ~= "table" then t._file = {} end
  t._file[key], t._version = cfg.file_lines[key] or "-", VERSION
end
function HAND.presetSet(i)
  if not HAND.PRESETS[i] then return end
  HAND.PRE.sel = i
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  for k, key in ipairs(HAND.PRESET_KEYS) do
    local v = HAND.presetValue(i, k)
    cfg[key], t[key] = v, v
    HAND.menuLine(t, key)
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
    if not pad or pad.rb == true or (pad.lb == true and not HAND.ours("lb")) then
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
-- The drift camera is one camera: the game's own third-person camera, which ViceShift.asi places on every frame the
-- game draws (its hello says "rule"). His "Build it" (Dec 23, 12:15 AM) on the research's finding: every chase
-- camera looked at moves one camera every drawn frame and none blends, while this mod's two script cameras were
-- blended by the game, and each blend ended a few milliseconds off its frame: the twitch that was left in slow
-- driving.
-- And the plugin works the view out itself, with the rule above, number for number (the swing, the hold, the ease,
-- the spring): his word (Dec 23, 1:51 AM) after the in-car view, which the plugin works out on every drawn frame:
-- "it has to be like the current perfect chase cam by just using the neck effects physics for complete smoothness".
-- This side is run on fewer and less even frames than the game draws, so a view worked out here has to be carried
-- over the frames in between; worked out there, from the car's place on every frame, nothing has to be. This side
-- says on each of its frames ("viceshift:chase") the rule's numbers (the menu's, the Developer page's), the
-- distance, the height, the road's slope, the lens, a held look and how long the view takes to swing round to it,
-- and its own swing: the plugin's begins there (the first frame, after a break, after a respawn: "anew" counts
-- those). The plugin answers twice a second ("viceshift:chased").
-- It is the only drift camera. His word (Dec 23, 3:36 AM): "we have to make the frame by frame [chase] cam the main
-- chase cam. And then the other one, just honestly, just get rid of it from the mod and store it." Where the plugin
-- can't place it (ViceShift.asi missing or an older one, another game build, another mod on that camera) the game's
-- own camera shows and the log says why. Nothing stands in for it; what may pass (no answer, no frame placed) is
-- tried on.
-- (A time in which this side wasn't run is no silence of the plugin's: the pause menu, the map, the game out of
-- front. It heard nothing then and said nothing. After a gap of HAND.ONE.GAP the answer is waited for anew; 400 ms
-- is where the plugin lets go of the camera for want of a word from here.)
HAND.ONE = {WAIT = 2000, GAP = 400}
function HAND.oneOk() return S.pluginInfo ~= nil and S.pluginInfo.rule == true end
-- Why the drift camera isn't placed: in a few words for the menu, and in full for the log. Nothing when it is
-- placed, or when nothing is known against it yet.
function HAND.oneWhy()
  local O = HAND.ONE
  if S.plugin == nil then return nil end  -- (ViceShift.asi is still being asked for)
  if S.plugin == false then return "needs ViceShift.asi", "ViceShift.asi is missing" end
  if not HAND.oneOk() then
    return "restart the game", "the ViceShift.asi in the game's memory is an older one: start the game again"
  end
  if O.dead then return "not on this game", O.dead end
  if O.cant then return "not placed, see the log", O.cant end
end
-- SW: this side's swing (its yaw and turning speed); SNAP: a held look's angle, or nil.
function HAND.one(now, sw, snap)
  local O = HAND.ONE
  if not HAND.oneOk() or O.dead then
    if S.one then camOff() end
    local _, why = HAND.oneWhy()
    if why and O.told ~= why then
      O.told = why
      vh.log(TAG .. ": no drift camera (" .. why .. "): the game's own camera shows")
    end
    return
  end
  if not S.one then
    S.one, O.since, O.heard, O.idle, O.why, O.cant, O.lost = true, now, nil, 0, nil, nil, nil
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
  m.looks = S.lookS or HAND.LOOK_S  -- (seconds the view takes to swing round to a look, or back from it)
  m.dist, m.height, m.aim, m.fov = cfg.cam_distance, camH(), aimAt().z, cfg.cam_fov
  m.gx, m.gy, m.tvx, m.tvy = G and G.x or 0, G and G.y or 0, S.tvx or 0, S.tvy or 0
  -- the rule's numbers, as they are now (chasefx.h has the same ones as built)
  m.swing, m.lag, m.ease, m.far = cfg.cam_swing, cfg.cam_lag, HAND.EASE_AIM, HAND.FAR
  m.dead, m.din, m.still, m.quiet = HAND.DEAD, HAND.DEAD_IN, HAND.DEAD_STILL, HAND.DEAD_QUIET
  m.turn, m.dslide, m.straight, m.doff = HAND.DEAD_TURN, HAND.DEAD_SLIDE, HAND.DEAD_STRAIGHT, HAND.DEAD_OFF
  vh.emit("viceshift:chase", m)
  -- Not placed? The plugin's own word that it can't (the game's code isn't the build it knows) ends it until a
  -- plugin says hello again. Else it is said once, with why, and tried on.
  if O.why then
    O.dead = O.why
    camOff()
    return
  end
  local why
  if now - O.since >= O.WAIT then
    if not O.heard or now - O.heard > 1500 then
      why = "ViceShift.asi doesn't answer"
    elseif O.idle >= 4 then
      -- (no frame placed for two seconds. Another camera of the game's showing, a cutscene, is no fault: asked
      -- twice a second)
      if now - (O.askedAt or -1000) >= 500 then
        O.askedAt = now
        local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
        if ok and g == false then
          O.idle, O.lost = 0, nil
        else
          O.lost = string.format("the game's own camera wasn't reached: %s of its frames seen, %s too far off",
            tostring(O.calls or "?"), tostring(O.far or "?"))
        end
      end
      why = O.lost
    else
      O.lost = nil
    end
  end
  if why ~= O.cant then
    O.cant = why
    vh.log(TAG .. (why and ": the drift camera can't be placed (" .. why .. "): the game's own camera shows " ..
      "until it can" or ": the drift camera is placed again"))
  end
end

-- The drift camera on this side: whether it may show, the looks, this side's own swing, and the word to the plugin.
local function camTick(pos, fv, dt, pad, now)
  if not (cfg.drift_cam and S.camOk and pos and fv) then  -- (in race mode too: his word, Dec 23, 3:43 AM)
    if S.one then camOff() end
    return
  end
  -- The phone (its map, its camera) and the game's wheel (L1 held, unless L1 is the clutch: weapons, healing,
  -- outfits) want the game's own camera: stand aside while they're open, back once they close.
  local wheel = pad and pad.lb == true and not HAND.ours("lb") and not HAND.spawnHeld(pad)
                and not S.nav  -- (in the game's Quick Navigation L1 is no wheel: HAND.navTick)
  if wheel then S.wheelSince = S.wheelSince or now else S.wheelSince = nil end
  local phone = HAND.phoneOpen()
  if phone or (S.wheelSince and now - S.wheelSince >= 150) then
    if S.one then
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
    S.noseRate = (S.noseRate or 0) + (rate - (S.noseRate or 0)) * math.min(1, dt * 10)
  end
  S.prevNose = nose
  -- The right stick looks straight left or right, as R3 looks behind: pushed past HAND.SIDE_IN it looks to that
  -- side, back under HAND.SIDE_OUT (so a stick held near the line doesn't flicker).
  local sx = pad and not S.navLook and pad.rx or 0  -- (an arrow held: the stick is the game's, HAND.navTick)
  if math.abs(sx) >= HAND.SIDE_IN then
    S.side = sx > 0 and -1 or 1  -- (stick left shows the left side: his word, 1:12 AM, "left go left, right go right")
  elseif math.abs(sx) < HAND.SIDE_OUT then
    S.side = 0
  end
  if not S.one and not camAllowed(now) then return end
  -- where to look from (from a quick travel estimate: the spring smooths it)
  local tw, slide = swingTarget(nose, S.tvx, S.tvy)
  tw = HAND.dead(tw, 0, dt, math.abs(slide) < HAND.DEAD_SLIDE and math.abs(S.noseRate or 0) < HAND.DEAD_TURN)
  -- Reversing on purpose (from a stop, with the brake / reverse held, the car not spinning), the view swings round
  -- to look where the car goes, as a reversing camera would, and back once it drives forwards. Knocked backwards by
  -- a hit, or spinning, it doesn't. R3 held looks the other way.
  local tv = math.sqrt(S.tvx * S.tvx + S.tvy * S.tvy)
  local along = tv > 0.01 and (S.tvx * fx + S.tvy * fy) / tv or 0
  if tv < 1.0 then  -- a stop: under 1 m/s for a quarter of a second (a hit passes through 0 far quicker)
    S.stillSince = S.stillSince or now
    if now - S.stillSince >= 250 then S.stopped = now end
  else
    S.stillSince = nil
  end
  if S.autoBack then
    if (along > 0.3 and tv > 1) or not cfg.cam_reverse then S.autoBack, S.backSince = false, nil end
  elseif along < -0.7 and tv > 1.0 and tv < 11 and math.abs(S.noseRate or 0) < 1.0 and S.stopped and
         (S.backSince or now) - S.stopped < 2500 and
         ((pad and (pad.lt or 0) > 0.3) or try("PAD::IS_CONTROL_PRESSED", 0, INPUT_BRAKE) == true) then
    S.backSince = S.backSince or now
    if cfg.cam_reverse and now - S.backSince >= 300 then S.autoBack = true end
  else
    S.backSince = nil
  end
  -- (not the menu's R3, nor with an arrow held: HAND.navTick; nor an R3 that shifts, nor one clicked together with
  -- L3: HAND.LOOK. The in-car view's isn't in PAD: HAND.quick)
  local r3 = pad ~= nil and pad.rs == true and not S.comboSince and not S.navLook and not HAND.LOOK.both and
             not HAND.ours("rs")
  local behind = r3 ~= (S.autoBack == true)
  -- Where a held look points, from where the view is: behind wins over a side. A look is no other camera and no
  -- cut: an angle added to where the one camera looks from, which the plugin swings round to on every frame drawn,
  -- and back from to where the view has got to meanwhile. To behind and back from there it swings at one pace,
  -- whatever turned it (BACK_S), to a side and back at another.
  local snap = behind and math.pi or (S.side or 0) ~= 0 and S.side * HAND.SIDE or nil
  if snap ~= S.snap or not S.lookS then
    S.lookS = (behind or S.snap == math.pi) and HAND.BACK_S or HAND.LOOK_S
    S.snap = snap
  end
  -- At drift speeds the aim is eased into the spring (a first-order lag of an eighth of a second), so a swing into,
  -- out of or across a slide starts and ends softly instead of jumping to its full turning speed: smoother to the
  -- eye, hardly later. Not at a crawl, where the aim is the nose itself: no lag is added there.
  local sw = S.swing
  -- >>> dev
  local raw = tw
  -- <<< dev
  if not S.one or not sw or not S.easedAim then
    S.easedAim = tw
  else
    S.easedAim = wrap(S.easedAim + wrap(tw - S.easedAim) * (1 - math.exp(-dt * HAND.EASE_AIM)))
  end
  local ease = clamp((tv - 4) / 8, 0, 1)
  ease = ease * ease * (3 - 2 * ease)
  tw = wrap(tw + wrap(S.easedAim - tw) * ease)
  if not S.one or not sw then
    sw = {y = tw, v = 0}
    S.swing = sw
  else
    sw.y, sw.v = spring(sw.y, sw.v, tw, cfg.cam_lag, dt)
    local far = wrap(tw - sw.y)  -- (HAND.FAR: carried along from there)
    if math.abs(far) > HAND.FAR then sw.y = wrap(tw - (far > 0 and HAND.FAR or -HAND.FAR)) end
  end
  HAND.one(now, sw, snap)
  -- >>> dev
  -- (the record, cam_debug: what this side's swing asked for on this tick, and what the game showed)
  if cfg.cam_debug and S.one then
    local view = wrap(sw.y + (snap or 0))
    local ox, oy = -cfg.cam_distance * math.cos(view), -cfg.cam_distance * math.sin(view)
    HAND.camRecord(now, dt, pos, fx, fy, {x = ox * fy - oy * fx, y = ox * fx + oy * fy}, 0,
      {nose = nose, tw = tw, y = sw.y, aim = view, raw = raw, rigid = false, tv = tv, ms = 0, look = snap})
  end
  -- <<< dev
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
-- Sanchez in Vice Bike's rides. The list is Vice Wheelie's (the mod that came after Vice Bike), as is the quads'
-- (QUADS): six motorbikes and four quads were missing here, and got a car's gears and the key on top of Vice
-- Wheelie's kickstart (his list, Dec 24). (Here, not a local: the file is at Lua's 200 locals.)
HAND.MOTORBIKES = set({"akuma", "alvinov1", "avarus", "bagger", "bati", "bati2", "bf400", "carbonrs", "chimera",
  "cliffhanger", "daemon", "daemon2", "defiler", "diablous", "diablous2", "double", "enduro", "esskey", "faggio",
  "faggio2", "faggio3", "fcr", "fcr2", "gargoyle", "hakuchou", "hakuchou2", "hexer", "innovation", "lectro",
  "manchez", "manchez2", "manchez3", "nemesis", "nightblade", "nightblade2", "pcj", "powersurge", "pulsebike",
  "ragno", "ratbike", "reever", "rrocket", "ruffian", "sanchez", "sanchez2", "sanctus", "sfb1000", "shinobi",
  "shotaro", "sovereign", "sovereign107", "stryder", "thrust", "vader", "vindicator", "vortex", "wolfsbane",
  "zombiea", "zombieb"})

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
  -- >>> dev
  if cfg.cam_debug and name ~= S.recorded then HAND.rec, S.recorded = nil, name end  -- a new record for each car
  -- <<< dev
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
  S.prevSpeed, S.accS, S.vx, S.vy, S.slipCos, S.reversing, S.restAt = nil, 0, 0, 0, 1, false, nil
  S.grade = nil
  S.tvx, S.tvy, S.prevNose, S.noseRate, S.autoBack, S.backSince, S.stillSince, S.stopped =
    0, 0, nil, 0, false, nil, nil, nil
  S.easedAim = nil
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
  -- on a save would turn his engine off each time) or as its gears are spread again. The gearbox takes it from here.
  -- Nor for a car taken from its driver, whose engine runs (HAND.TAKE).
  local fresh = S.afoot == true and not S.skip and not S.bike
  local how = fresh and HAND.taken(car, me) or nil
  S.armKey = fresh and not how
  if how and cfg.ignition then
    HAND.keySay("this car was taken from its driver (%s): its engine stays on, with no key to turn", how)
  end
  S.afoot, S.taken = false, nil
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

-- Neutral (neutral), a gear under first for a standing car: a shift down in first. It is out of gear, as with the
-- clutch held in, and gearbox() takes it for that: the revs follow the throttle and nothing drives the car. A shift
-- up is first again, with the clutch's kick if the revs are up. S.gear stays 1 meanwhile; S.neutral says it.
-- Only with the car stopped, stopped for a moment, and not by a press on the heels of another. A shift down too many,
-- driving or braking to a stop, does what it did without Neutral: nothing (his word on the reverse gear, Dec 24:
-- not "if you just downshift from first and you're driving ... I don't want to break how things work").
-- Not without the plugin: only its speed cap keeps the car standing with the throttle in.
HAND.N = {
  IN = 0.5,        -- m/s: slower than this the car is stopped,
  STOOD_MS = 300,  -- and stopped this long (S.stood, kept by gearbox()), Neutral can be selected
  FRESH_MS = 400,  -- by a shift down this long after the one before it
  said = 0,
}
function HAND.neutralOn() return cfg.neutral == true and S.plugin == true end
function HAND.neutralCan(now, last)  -- LAST: when the shift down before this one was (nil: none yet)
  local N = HAND.N
  return HAND.neutralOn() and S.stood ~= nil and S.stood >= N.STOOD_MS and (last == nil or now - last >= N.FRESH_MS)
end
function HAND.neutralGo(now, into)
  local N, revs = HAND.N, S.rpm
  S.neutral, S.stood = into, nil
  if not into then S.gear, S.limCap = bestGear(S.speed), nil end  -- first; if it rolled off, the gear for its speed
  S.cutUntil, S.shiftSpeed = now, S.speed
  flash(into and "down" or "up", now)
  N.said = N.said + 1
  if N.said <= 20 then
    vh.log(into and TAG .. ": Neutral" or
      string.format("%s: out of Neutral, gear %d at %.0f km/h, the revs at %.0f %%", TAG, S.gear, S.speed * 3.6,
        revs * 100))
  end
end

-- QUICK: the clutch is in, so the shift needs no gap of its own.
local function shiftUp(now, quick)
  if S.neutral then return HAND.neutralGo(now, false) end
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
  local last = S.downAt
  S.downAt = now
  if S.gear <= 1 then
    if not S.neutral and HAND.neutralCan(now, last) then return HAND.neutralGo(now, true) end
    return flash("bottom", now)
  end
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

-- What the panel shows for the gear, and whether it is one of the forward gears (then their count stands by it):
-- a number, N in Neutral, R while the car backs up.
function HAND.gearSays()
  if S.neutral then return "N", false end
  if S.reversing then return "R", false end
  return tostring(S.gear), true
end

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
  {"Race mode", "Grip driving: no drift torque, no drift help"},
  {"Gearing >", "Gears, shifting and the clutch"},
  {"Braking >", "Brakes, engine braking, handbrake"},
  {"Buttons >", "Change the pad's buttons and the keyboard's keys"},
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
  {"Sure? Reset everything", "Every setting and preset you changed will be lost"},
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
  {"Starter sound", "The key start cranks the game's starter. Off: instant"},
  {"Engine off by hand", "Standing still, pedals out: stick a full circle"},
  {"Rev-match downshifts", "Downshifts blip the throttle: no jolt"},
  {"Neutral under 1st", "Stopped in 1st, shift down: N. Shift up: 1st"},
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
  {"Reverse view", "The view turns round while you back up"},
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
  local gear, counts = HAND.gearSays()
  local grow = size - 60
  U.text(g, gear, 16 - grow * 0.27 * #gear, 27 - grow * 0.6, size, gc, 0, fade)
  if counts then
    vh.draw.text("/" .. S.n, g.X(S.gear >= 10 and 98 or 58), g.Y(72), g.H(18), U.DIM, 0, 1)
  end
  -- the status word: centred under the sun, between the gear count and the unit (clear of both with ten gears too)
  local word, wc
  if now < S.flashUntil and S.flash == "rev" then word, wc = "REV LIMIT", U.RED
  elseif S.stalled then word, wc = HAND.offWord(), U.RED
  elseif S.launching then word, wc = "LAUNCH", U.GOOD
  elseif S.lfb then word, wc = "LEFT FOOT", U.AMBER
  elseif S.limiting then word, wc = "LIMITER", U.RED
  elseif S.clutchIn and not S.neutral then word, wc = "CLUTCH", U.WHITE end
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
  c.gear, c.counts = HAND.gearSays()
  c.r, c.gc, c.fade, c.pop = clamp(S.rpm, 0, 1), U.SUN, U.PINK, 0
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
  elseif S.clutchIn and not S.neutral then c.word, c.wc = "CLUTCH", U.WHITE end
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
    if c.counts then vh.draw.text("/" .. S.n, g.X(270), g.Y(-30), g.H(18), U.DIM, 0, 1) end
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
  if c.counts then U.text(g, "/" .. S.n, 267, -44, 14, U.DIM, 1) end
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
-- (HAND.ours: is this pad button a shift button or the clutch just now, and so kept from the game? Then an L1 held is
-- not the game's wheel, and an R3 no look behind. In automatic they are the game's again.)
function HAND.ours(name)
  return S.on and not S.skip and
         (cfg.pad_up == name or cfg.pad_down == name or (cfg.clutch and cfg.pad_clutch == name)) or false
end
function HAND.hideNow(busy)
  local hide = (cfg.block_buttons and not busy) and hideMask() or 0
  if S.gunOut then hide = hide & ~(1 << SDL_BUTTON.lb) end  -- (L1 puts it away: HAND.gun)
  if S.spawnArm and not busy then hide = hide | HAND.SPAWN_HIDE end
  if S.nav then hide = hide & ~HAND.NAV_FREE end  -- (Quick Navigation's buttons are the game's: HAND.navTick)
  if S.menuOpen then hide = MENU_HIDE | (S.capHide or 0) end  -- (capHide: HAND.btnTick)
  -- (an arrow of the mod's until it is let go, the combo's before: HAND.holdTick; the quick buttons' and the look's)
  return hide | (S.arrowHide or 0)
end

-- ---- backing up, or only sliding backwards? ----------------------------------------------------------------------
-- Past about 107 degrees between the way the car travels and the way its nose points (BACK.COS) it moves against
-- its nose. That alone used to be "reversing": so a slide or a spin that went past it at speed, the throttle held
-- and the wheels driving forwards all the while, showed R on the panel, lifted the gear's speed limit, stopped the
-- drift torque, the wheelspin's revs and the handbrake's carry, and lost the drift score's chain at 107 degrees,
-- short of the 120 it counts to and the 150 it calls a spin (the review of Dec 24).
-- It is reversing now only when the driver backs up. A car moving against its nose begins to reverse
--   with the throttle out (the wheels aren't driving forwards), and
--   from rest (it stood or crept, under BACK.REST m/s, within the last BACK.REST_MS: backed up, or rolling back), or
--   with the brake in: the game's own reverse pedal, at any speed.
-- Once reversing it stays so until it no longer moves against its nose, whatever the pedals do then (the throttle
-- that stops it, a turn round on the spot out of reverse). So backing up is as it was, from the first metre; a
-- slide or a spin at speed is one in the gear the car is in, until the driver brakes in it with the throttle out,
-- which is where the game itself goes into reverse.
HAND.BACK = {COS = -0.3, REST = 1.0, REST_MS = 1500, PEDAL = 0.2}
function HAND.backing(back, now)
  if not back then return false end
  if S.reversing then return true end
  local B = HAND.BACK
  local pad = HAS.pad and HAND.pad() or nil
  local throttle = pad and tonumber(pad.rt) or 0
  if throttle < 0.05 and try("PAD::IS_CONTROL_PRESSED", 0, INPUT_ACCELERATE) == true then throttle = 1 end
  if throttle >= B.PEDAL then return false end
  if S.restAt and now - S.restAt <= B.REST_MS then return true end
  local brake = pad and tonumber(pad.lt) or 0
  if brake < 0.05 and try("PAD::IS_CONTROL_PRESSED", 0, INPUT_BRAKE) == true then brake = 1 end
  return brake >= B.PEDAL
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
  -- the key still works on the game's gearbox: off when got in, a half turn starts it, and switches it off standing
  HAND.keyOffTick(now, car, pad, busy, speed, throttle, brake)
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
-- The starter (Dec 24: a LibertyCity commenter's word, which he took up, "turning the stick to ignite the engine it
-- now does not have an ignition sound any longer ... The starter sound is what makes it cool"). The key's start put
-- the engine on "at once", which is the game's way of skipping its own start: no starter turns and none is heard.
-- With starter_sound the key's start asks for the game's own start instead (SET_VEHICLE_ENGINE_ON's third argument
-- false): the starter turns, is heard, and the engine runs when the game has it running, as when the game starts
-- a car itself. Nothing tells the mod when that is. So the mod's own engine counts as running from the turn of the
-- key (the gear on the panel, the pedals its own), and for KEY_STARTER ms nothing more is asked of the game's: an
-- "at once" would cut its starter short. After that the engine is put on at once, in case the game didn't, and
-- held on for KEY_HOLD as before. The pretended starter time before it (KEY_CRANK) is left out: the real one comes.
HAND.KEY_STARTER = 1500
function HAND.keyHold(now, car)
  if not S.keyHoldUntil then return end
  if now >= S.keyHoldUntil or S.stalled or S.engineCut then S.keyHoldUntil, S.starterUntil = nil, nil return end
  if S.starterUntil then
    if now < S.starterUntil then return end  -- on the game's starter
    -- the starter's time is up: from here the engine is put on at once, where the game didn't. Not one that died
    -- on the starter: that one is the game's (HAND.engine)
    S.starterUntil = nil
    if HAND.engineDead(car) then
      S.keyHoldUntil = nil
      return HAND.engine(car, true)
    end
  end
  try(HAND.KEYS.ENGINE, car, true, true, false)
end
function HAND.keySay(fmt, ...)
  HAND.KEYS.said = (HAND.KEYS.said or 0) + 1
  if HAND.KEYS.said <= 40 then vh.log(TAG .. ": " .. string.format(fmt, ...)) end
end
HAND.KEYS = {strikes = 0, off = false, ENGINE = "VEHICLE::SET_VEHICLE_ENGINE_ON"}
-- A car taken from its driver has its engine running, and no key to turn (the review of Dec 24). Who sat at the wheel
-- was looked at only once the game called the car the player's to use, and in his game that is as he sits in it: of
-- the cars he took on Dec 24 not one was known for taken, and each went dead under him (his word, 5:17 PM: "after
-- taking a car from its drivers ... the engine doesn't seem to" run on; his log: five cars got into, none with
-- another seen at the wheel). So the player is watched on foot, ten times a second, one question each time: which
-- car he is getting into (the game may say so from his first step towards it or only at its door: asked both ways),
-- and whether he is pulling somebody out. Of the car he is getting into it is asked who sits at the wheel, and once
-- who last did: a driver who has just run off left his engine running too. And once more who last did, as he sits
-- down. Any one of these is enough, and the log says which it was. At the wheel nothing of this is asked, nor
-- anywhere with the ignition off.
HAND.TAKEN_MS = 10000  -- from the driver last seen there, or pulled out, to the player at the wheel
HAND.TAKE = {EVERY = 100, KNOWN = 500, turn = 0}
-- Is PED another than the player, and there still?
function HAND.another(ped, me)
  return ped ~= nil and ped ~= 0 and ped ~= me and try("ENTITY::DOES_ENTITY_EXIST", ped) ~= false
end
-- CAR (true: the game didn't say which) is being taken from its driver: BY what that is known
function HAND.takenBy(car, by, now)
  S.taken, S.takenAt, S.takenHow = car, now, by
end
function HAND.takeTick(me, now)
  local T = HAND.TAKE
  S.takeNext, T.turn = now + T.EVERY, T.turn % 3 + 1
  local known = T.car ~= nil and now - T.at <= T.KNOWN
  if T.turn == 3 then
    if try("PED::IS_PED_JACKING", me) == true then HAND.takenBy(known and T.car or true, "pulled out", now) end
  else
    local car = try("PED::GET_VEHICLE_PED_IS_ENTERING", me, T.turn == 1)
    if car ~= nil and car ~= 0 then
      if not known or car ~= T.car then
        T.from = now
        if HAND.another(try("VEHICLE::GET_LAST_PED_IN_VEHICLE_SEAT", car, -1), me) then
          HAND.takenBy(car, "gone from the wheel", now)
        end
      end
      T.car, T.at, known = car, now, true
    end
  end
  if known and HAND.another(try("VEHICLE::GET_PED_IN_VEHICLE_SEAT", T.car, -1), me) then
    HAND.takenBy(T.car, "at the wheel", now)
  end
end
-- He sits at the wheel of CAR: was it taken from its driver, and how is that known? (nil: it was not)
function HAND.taken(car, me)
  local T, now = HAND.TAKE, vh.ticks()
  local how = (S.taken == car or S.taken == true) and now - S.takenAt <= HAND.TAKEN_MS and S.takenHow or nil
  local last
  if cfg.ignition and not how then
    last = try("VEHICLE::GET_LAST_PED_IN_VEHICLE_SEAT", car, -1)
    if HAND.another(last, me) then how = "last at the wheel" end
  end
  -- >>> dev
  vh.log(string.format("%s dev: got into a car on foot: %s; the game said which one he was getting into %s; last at " ..
    "the wheel: %s", TAG, how and "its driver was " .. how or "no driver was seen", T.car == car and T.at and
    string.format("%.1f s before, for %.1f s", (now - T.at) / 1000, (T.at - T.from) / 1000) or "never",
    how and "not asked" or last == nil and "nobody" or last == me and "himself" or tostring(last)))
  -- <<< dev
  return how
end
-- A dead engine isn't the key's to start (the review of Dec 24: the key started a wreck, and a car under water: the
-- start put the game's engine on at once and held it on, whatever state it was in). The game tells an engine's
-- health (1000 whole; at 0 and below it burns and is gone), a wreck, and how much of the car is under water. None
-- of the three had been read in his game, and a reading that is wrong would take the key away from every car. So
-- each is believed only once it has read as it must on a car that plainly runs (HAND.keyProve: driven at speed on
-- the throttle, once a run, and the log has what was read): a health that isn't above 0 there, a wreck there, a
-- car under water there, says nothing in this game and is left out for the run. Until then, and with none of the
-- three to go by, the key starts any car, as it did.
-- A dead engine is the game's: the mod doesn't put it on, and doesn't hold it off either (HAND.engine). So a car
-- got into dead has no key to turn, and a turn of the key in one that died with its engine off gives the engine
-- back to the game. Nothing is ever stuck off by this: what the game can start after all, it starts by itself.
HAND.KEY_DEAD = 0    -- an engine's health at or under this,
HAND.KEY_WET = 0.5   -- or this much of the car under water
HAND.KEY_PROOF = 8   -- m/s, on the throttle: this car runs
function HAND.engineDead(car)
  local K = HAND.KEYS
  if not K.proved then return nil end
  if K.health then
    local h = try("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", car)
    if type(h) == "number" and h <= HAND.KEY_DEAD then return "its engine is destroyed" end
  end
  if K.wreck and try("ENTITY::IS_ENTITY_DEAD", car) == true then return "it is a wreck" end
  if K.wet then
    local w = try("ENTITY::GET_ENTITY_SUBMERGED_LEVEL", car)
    if type(w) == "number" and w >= HAND.KEY_WET then return "it is under water" end
  end
  return nil
end
function HAND.keyProve(car, speed, throttle)
  local K = HAND.KEYS
  if K.proved or S.stalled or S.engineCut or not S.onWheels or S.reversing or speed < HAND.KEY_PROOF or
     throttle < 0.5 then
    return
  end
  K.proved = true
  local h = try("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", car)
  local d = try("ENTITY::IS_ENTITY_DEAD", car)
  local w = try("ENTITY::GET_ENTITY_SUBMERGED_LEVEL", car)
  K.health = type(h) == "number" and h > HAND.KEY_DEAD
  K.wreck = d == false
  K.wet = type(w) == "number" and w >= 0 and w < HAND.KEY_WET
  local by = {}
  if K.health then by[#by + 1] = "its health" end
  if K.wreck then by[#by + 1] = "a wreck" end
  if K.wet then by[#by + 1] = "water" end
  vh.log(string.format("%s: a car that runs reads engine health %s, wreck %s, under water %s: %s", TAG,
    type(h) == "number" and string.format("%.0f", h) or tostring(h), tostring(d),
    type(w) == "number" and string.format("%.2f", w) or tostring(w),
    #by > 0 and "a dead engine is told by " .. table.concat(by, ", ") .. ", and isn't the key's to start" or
    "nothing tells a dead engine here: the key starts any car"))
end
-- Off by hand (Dec 24: the same commenter, "You cannot turn the engine off once it is started"). With ignition_off
-- the stick turned a full circle (or key_ignition pressed) switches a running engine off, where nothing else can be
-- meant by it: the car standing on its wheels (KEY_STILL), both pedals out, for KEY_PARK ms, and the stick let go
-- (KEY_REST) since then. A full circle and not the start's half: a thumb rolled round the rim from one lock to the
-- other is half a circle, and steering is never to switch an engine off. So none of these does it: a turn begun
-- while the car still rolled; the turn that started the engine, carried on round; steering, through the middle or
-- round the rim; the stick whirled to rock a car off its roof; a turn with a menu, the phone or one of the game's
-- held menus up. Past the half the key's dial shows, its dots going out as the stick goes on round (HAND.keyDial):
-- whoever tries the start's half turn sees that there is more to it. The engine is then off as it is in a car just
-- got into (ENGINE OFF on the panel, the key's dial) and a half turn starts it again, once the stick has been let
-- go in between (S.keyWait): one long turn isn't off and on again.
HAND.KEY_STILL = 0.5              -- m/s
HAND.KEY_PARK = 500
HAND.KEY_REST = 0.3
HAND.KEY_OFF_TURN = 2 * math.pi   -- a full circle,
HAND.KEY_OFF_MS = 3000            -- within this long
-- The stick let go and the keyboard's key up: where a turn of the key by hand begins
function HAND.keyRest(pad)
  if cfg.key_ignition ~= "" and HAS.key_down then
    local ok, down = pcall(vh.key_down, cfg.key_ignition)
    if ok and down then return false end
  end
  local lx, ly = pad and pad.lx or 0, pad and pad.ly or 0
  return type(lx) ~= "number" or type(ly) ~= "number" or lx * lx + ly * ly < HAND.KEY_REST ^ 2
end
-- Each frame, before the engine's own rules: the key turned back?
function HAND.keyOffTick(now, car, pad, busy, speed, throttle, brake)
  if not HAND.KEYS.proved then HAND.keyProve(car, speed, throttle) end
  local parked = cfg.ignition_off and not S.stalled and not S.engineCut and not busy and not S.shy and not S.bike and
                 S.onWheels and speed < HAND.KEY_STILL and throttle < 0.05 and brake < 0.05 and HAND.keyed(pad)
  -- (frames the gearbox didn't run for, a pause or the mod switched off, don't count as standing)
  local gap = S.keySeen ~= nil and now - S.keySeen > 250
  S.keySeen = now
  if not parked or gap then
    if S.keyArmed then S.keyAng, S.keyPrev, S.keyFrom = 0, nil, nil end  -- a turn under way is dropped
    S.keyParkAt, S.keyArmed = nil, false
    return
  end
  S.keyParkAt = S.keyParkAt or now
  if not S.keyArmed then
    if now - S.keyParkAt < HAND.KEY_PARK or not HAND.keyRest(pad) then return end
    S.keyArmed = true
    S.keyAng, S.keyPrev, S.keyFrom = 0, nil, nil
  end
  if not HAND.keyTurned(pad, now, false, HAND.KEY_OFF_TURN, HAND.KEY_OFF_MS) then return end
  S.keyParkAt, S.keyArmed = nil, false
  S.stalled, S.keyOff, S.keyWait, S.stallSince, S.crankUntil = true, true, true, nil, nil
  HAND.engine(car, false)
  HAND.keySay("the key turned with the car standing: the engine is off (gear %d)", S.gear)
end
-- Is there a key to turn here? Not on a motorbike or a quad: his word, Dec 24, "Bikes and quads should have the
-- kickstart only" (Vice Wheelie's, which holds the engine off until it is kicked over; its lever is the left stick,
-- as the key is). So nothing here ever touches a bike's engine: a stall is the mod's own there, with the game's
-- engine running on, and is over by itself in the right gear.
function HAND.keyed(pad)
  local K = HAND.KEYS
  return cfg.ignition and not S.bike and not K.off and not broken[K.ENGINE] and
         (pad ~= nil or (cfg.key_ignition ~= "" and HAS.key_down))
end
function HAND.engine(car, on)
  -- (the vehicle, running or not, at once, and whether the game may not start it by itself)
  -- A dead engine asked for on is left off, and the game's own to start if it can after all (HAND.engineDead)
  if on and HAND.engineDead(car) then
    try(HAND.KEYS.ENGINE, car, false, true, false)
  else
    try(HAND.KEYS.ENGINE, car, on, true, not on)
  end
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
      local dead = catches and HAND.engineDead(car)
      if dead then
        -- a wreck, or a car under water: the key starts nothing, and the engine is the game's from here
        S.stalled, S.keyOff, S.keyHoldUntil, S.starterUntil = false, false, nil, nil
        HAND.engine(car, true)
        HAND.keySay("the key turned: %s: nothing is started, and the engine is the game's from here", dead)
        if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 150, 160) end
      elseif catches then
        S.stalled, S.keyOff, S.keyStartedAt = false, false, now
        if cfg.starter_sound then
          try(HAND.KEYS.ENGINE, car, true, false, false)  -- the game's own start: not at once, its starter turns
          S.engineCut, S.starterUntil = false, now + HAND.KEY_STARTER
        else
          S.starterUntil = nil
          HAND.engine(car, true)
        end
        S.keyHoldUntil = (S.starterUntil or now) + HAND.KEY_HOLD
        HAND.keySay("the key turned: the engine %s (gear %d, %.0f km/h, throttle %.0f %%)",
          cfg.starter_sound and "is on the game's starter" or "started", S.gear, speed * 3.6, throttle * 100)
      else
        S.keyNoCatch = now  -- turned over, didn't catch: in gear, the clutch out
        HAND.keySay("the key turned: no start in gear %d with the clutch out (first or second starts it)", S.gear)
        if cfg.limiter_buzz then try("PAD::SET_CONTROL_SHAKE", 0, 150, 160) end
      end
    end
  elseif S.keyWait then
    -- switched off by hand: the stick is let go before the next turn counts
    if HAND.keyRest(pad) then S.keyWait = nil end
  elseif HAND.keyTurned(pad, now, busy) then
    S.crankUntil = now + (cfg.starter_sound and 0 or HAND.KEY_CRANK)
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
  -- the key being turned back with the engine running (HAND.keyOffTick), past the half: all its dots lit, going
  -- out as the stick goes on round to the full circle that switches the engine off
  local back = S.keyArmed and not S.engineCut and math.abs(S.keyAng or 0) >= HAND.KEY_TURN
  if not (S.engineCut or started or back) or S.shy then return end
  S.drew = true
  local cx, cy, r = K.X, K.Y, K.R
  local function at(a, rr) return cx + g.W(rr or r) * math.cos(a), cy - g.H(rr or r) * math.sin(a) end
  local green = not back and (started or S.crankUntil)
  local done = green and 1 or math.min(1, math.abs(S.keyAng or 0) / HAND.KEY_TURN)
  if back then done = clamp(2 - math.abs(S.keyAng) / HAND.KEY_TURN, 0, 1) end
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

-- (TURN and MS: how far round and within how long; the start's half circle when left out)
function HAND.keyTurned(pad, now, busy, turn, ms)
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
  if not S.keyPrev or now - (S.keyFrom or now) > (ms or HAND.KEY_MS) then
    S.keyAng, S.keyPrev, S.keyFrom = 0, a, now
    return false
  end
  local d = (a - S.keyPrev + math.pi) % (2 * math.pi) - math.pi
  S.keyPrev = a
  -- a flick across the middle, not a turn (a quick turn still counts when the mod misses a frame of it)
  if math.abs(d) > HAND.KEY_FLICK then S.keyAng, S.keyFrom = 0, now return false end
  -- one way only: turning back undoes it
  S.keyAng = S.keyAng + d
  if math.abs(S.keyAng) >= (turn or HAND.KEY_TURN) then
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
    -- just got into a standing car, with a key to turn: the engine is off until it is turned. Not a dead one's:
    -- there is nothing for the key to start (HAND.engineDead)
    S.armKey = false
    if HAND.keyed(pad) and speed < 2 then
      local dead = HAND.engineDead(car)
      if dead then
        HAND.keySay("got into a standing car: %s: no key to turn, its engine is the game's", dead)
      else
        S.stalled, S.keyOff, S.keyWait = true, true, nil
      end
    end
  end
  if HAND.nativeOn(now) then
    S.neutral, S.stood = false, nil  -- (the game's own gearbox has none)
    return HAND.nativeTick(now, dt, car, pad, speed, busy)
  end
  if HAND.NATIVE.live then HAND.NATIVE.live, S.wantBest = false, true end  -- back on the mod's own gears
  S.holdGear = 0
  if S.n ~= S.simN and S.simN then S.n = S.simN S.gear = clamp(S.gear, 1, S.n) end
  if S.wantBest then S.gear, S.wantBest, S.limiting, S.limCap, S.neutral = bestGear(speed), false, false, nil, false end
  -- how long the car has stood, for Neutral: counted in frames, so that one that comes late isn't a wait
  if cfg.neutral and HAND.neutralOn() then
    S.stood = speed < HAND.N.IN and (S.stood or 0) + math.min(dt, 0.033) * 1000 or nil
  elseif S.neutral or S.stood then
    S.neutral, S.stood = false, nil  -- (switched off in the menu while in it: first)
  end
  if S.wantUp then shiftUp(now, clutch) end
  if S.wantDown then shiftDown(now, clutch) end
  S.wantUp, S.wantDown = false, false
  if S.neutral then clutch = true end  -- out of gear for as long as it is selected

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
  HAND.keyOffTick(now, car, pad, busy, speed, throttle, brake)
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
      S.stalled, S.stallSince, S.kickUntil, S.shock, S.keyWait = true, nil, 0, nil, nil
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
  -- the brake let go, it goes with more power, fading out. Not on the starter: after the key's turn the mod's own
  -- engine counts as running at once, but the game's is still being started (KEY_STARTER), and a launch armed and
  -- let go in that time spent its power on an engine that wasn't running yet (the review of Dec 24).
  local launch = false
  local starting = S.starterUntil ~= nil and now < S.starterUntil
  if cfg.launch_control and g == 1 and not clutch and not busy and not dead and not starting and S.onWheels and
     not S.reversing and throttle > 0.8 then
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
  if S.neutral and throttle < 0.05 and brake < 0.05 then
    -- Neutral with both pedals out: nothing drives, so there is nothing to hold. The car rolls down a hill and gives
    -- way to a push (with the brake in, the cap keeps the game from backing the car up on it)
    S.coastCap, cap = nil, nil
  elseif clutch then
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
    vh.log(TAG .. ": ViceShift.asi didn't answer: no drift camera, no in-car view, no speed-cap limiter and no " ..
      "hidden buttons this run. Is it in the mods folder next to ViceHook.dll?")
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
    -- >>> dev
    if cfg.cam_debug and stood >= 2000 and S.standSaid < 8 and now - (S.standSaidAt or -20000) >= 20000 then
      S.standSaid, S.standSaidAt = S.standSaid + 1, now
      local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
      vh.log(string.format("%s: standing: building %s, the game's camera %s, faded %s ago", TAG, tostring(i),
        ok and tostring(g) or "?", S.fadedAt and (now - S.fadedAt) .. " ms" or "never"))
    end
    -- <<< dev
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
  -- >>> dev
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
  -- <<< dev
end
function HAND.gun(me, now, pad)
  if not (cfg.put_gun_away and cfg.drift_cam and S.camOk) or S.phoneAside then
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
  local showing = S.one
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
-- (The mod's menu still opens by its combo, R1 and an arrow pressed together or R1 first: HAND.holdTick.)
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
-- The ground at a spawn point far off (the review's point 2, Dec 24). The game keeps the ground's shape loaded only
-- round the player, so a car put down across the map could be on nothing for a moment and fall through. So the
-- ground there is asked for, and for a quarter of a second after the car is put down the game is asked whether the
-- ground round it is loaded. Told that it isn't, the car is kept at the spot, standing, until it is: then it is put
-- down afresh, as it was there, with its speed. A spawn point near by (the use it was made for: a drift line again
-- and again) has its ground loaded, and nothing waits: the car arrives exactly as before.
-- None of these calls is proven in his game, so: what the game says of the ground is believed only once it has said
-- "loaded" where the car was driving (proved); the wait ends by itself after WAIT_MS, and after one such wait the
-- spawn point no longer waits in this run (off); a call that fails is "nothing told", and the car arrives at once.
-- Nothing of this is asked on a frame without a respawn.
HAND.SPAWN = {WATCH_MS = 250, WAIT_MS = 5000, FRAME_MS = 100, STILL = {x = 0, y = 0, z = 0}}

-- the car put at the spawn point SP, moving as VEL says; what the mod knows of its motion starts again from there
-- (not taken for the game's own respawn, nor for a push that went wrong)
function HAND.spawnPut(car, sp, vel)
  try("ENTITY::SET_ENTITY_COORDS", car, sp.pos, false, false, false, false, -1.0)
  try("ENTITY::SET_ENTITY_ROTATION", car, sp.rot, 2, true)
  try("ENTITY::SET_ENTITY_VELOCITY", car, vel)
  try("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", car, {x = 0, y = 0, z = 0})
  S.prevPos, S.respawnAt, S.pushed, S.twisted, S.prevSpeed = nil, nil, nil, false, nil
  S.vx, S.vy, S.tvx, S.tvy = vel.x, vel.y, vel.x, vel.y
  S.heading, S.prevNose, S.noseRate = nil, nil, 0
  S.stallSince = nil  -- (and no stall is counted for a car kept standing in a high gear)
end

-- the car arrives at the spawn point as it was there: its speed, its gear, its engine, the camera behind it
function HAND.spawnArrive(car, sp)
  HAND.spawnPut(car, sp, sp.vel)
  local gear = math.tointeger(tonumber(sp.gear))
  if gear and gear >= 1 and gear <= (S.n or gear) then S.gear = gear end
  S.neutral, S.stood = false, nil  -- (gone back to from Neutral: in gear, as the gear says)
  -- its engine running, as it was there: a stall on the way (the ignition has it off) isn't brought along, or
  -- every try at the line after one would start at speed with a dead engine and the key to turn
  if S.stalled and not sp.off then
    S.stalled, S.keyOff, S.crankUntil = false, false, nil
    if S.engineCut then HAND.engine(car, true) end
  end
  -- the camera: behind the car at once, its swing and hold started afresh (the plugin's begin anew with them)
  S.swing, S.easedAim, S.holdAt, S.holdT = nil, nil, nil, nil
  scoreReset()
end

-- a frame of the watch, or of the wait, after the car was put down (W = S.spawnWait)
function HAND.spawnWaitTick(car, now, W)
  local G = HAND.SPAWN
  if W.car ~= car then S.spawnWait = nil return end
  W.ms, W.at = W.ms + math.min(now - W.at, G.FRAME_MS), now  -- (a frame the loading held up isn't counted whole)
  local there = try("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY", car)
  if not W.held then
    if there ~= false then
      if W.ms >= G.WATCH_MS then S.spawnWait = nil end
      return
    end
    W.held, W.ms = true, 0
    vh.notify("Spawn point: waiting for the map to load there")
    vh.log(TAG .. ": the ground at the spawn point isn't loaded yet: the car is kept there until it is")
  elseif there ~= false or W.ms >= G.WAIT_MS then
    S.spawnWait = nil
    HAND.spawnArrive(car, W.sp)
    if there ~= false then
      vh.log(string.format("%s: the ground at the spawn point is there after %.1f s: the car is let go", TAG,
        W.ms / 1000))
    else
      G.off = true
      vh.log(string.format("%s: the game still says the ground at the spawn point isn't loaded after %.0f s: " ..
        "the car is let go, and the spawn point doesn't wait again in this run", TAG, W.ms / 1000))
    end
    return
  end
  try("STREAMING::REQUEST_COLLISION_AT_COORD", W.sp.pos)
  HAND.spawnPut(car, W.sp, G.STILL)
end

function HAND.spawnTick(car, now)
  if S.spawnWait then HAND.spawnWaitTick(car, now, S.spawnWait) end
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
  -- the ground there is asked for; and where the car drives now the game must say the ground is loaded, or what it
  -- says of the ground isn't believed (HAND.SPAWN)
  local G = HAND.SPAWN
  if not G.off and not G.proved and try("ENTITY::HAS_COLLISION_LOADED_AROUND_ENTITY", car) == true then
    G.proved = true
  end
  try("STREAMING::REQUEST_COLLISION_AT_COORD", sp.pos)
  HAND.spawnArrive(car, sp)
  if G.proved and not G.off then
    S.spawnWait = {car = car, sp = sp, at = now, ms = 0}
    HAND.spawnWaitTick(car, now, S.spawnWait)
  end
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
    S.spawnWait = nil
    if S.one then camOff() end
    if not S.allOff then
      S.allOff = true
      scoreReset()
      S.aside, S.stoodSince, S.fadedAt, S.prevPos = nil, nil, nil, nil
    end
    S.wantUp, S.wantDown = false, false
    return
  elseif S.allOff then
    S.allOff, S.wantBest, S.camWait = false, true, nil
    S.gunCar = nil  -- (a weapon out is looked at afresh, and put away before the camera starts: HAND.gun)
  end
  local me = vh.native("PLAYER::PLAYER_PED_ID")
  local car = me and vh.native("PED::GET_VEHICLE_PED_IS_USING", me, false)

  if car ~= S.car then
    release(S.car, now)
    camOff()
    S.car, S.ready, S.camWait, S.spawnWait = car, false, nil, nil
    -- (what the plugin said of the game's gearbox was the last car's: its next word, in a moment, is this one's)
    HAND.NATIVE.ok, HAND.NATIVE.skipUntil = false, now + 150
    S.aside, S.stoodSince, S.fadedAt, S.inside, S.insideAt = nil, nil, nil, false, nil
    scoreReset()
  end
  if not car then
    S.wantUp, S.wantDown, S.afoot = false, false, true
    if now >= S.takeNext and cfg.ignition then HAND.takeTick(me, now) end  -- (whose car is he getting into?)
    return
  end

  local seat = try("VEHICLE::GET_PED_IN_VEHICLE_SEAT", car, -1)
  local driving = seat == me and (S.ready or try("PED::IS_PED_SITTING_IN_ANY_VEHICLE", me) ~= false)
  if not driving then
    release(car, now)
    if S.one then camOff() end
    S.ready, S.wantUp, S.wantDown, S.camWait, S.spawnWait = false, false, false, nil, nil
    S.afoot = true  -- (seen out of the driver's seat: the next car he drives is one he got into)
    -- another at the wheel of the car he is getting into: a car taken from its driver (setUp: no key for it)
    if seat ~= nil and seat ~= 0 and seat ~= me then
      S.taken, S.takenAt, S.takenHow = car, now, "at the wheel"
    elseif now >= S.takeNext and cfg.ignition then
      HAND.takeTick(me, now)
    end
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
    if speed < HAND.BACK.REST then S.restAt = now end
    if sv > 0.7 and fl > 0.1 then
      S.slipCos = (S.vx * fv.x + S.vy * fv.y) / (sv * fl)
      S.slipSin = (fv.x * S.vy - fv.y * S.vx) / (sv * fl)  -- (> 0: the car goes to the left of its nose)
      S.reversing = HAND.backing(S.slipCos < HAND.BACK.COS, now)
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
    if S.one then camOff() end
  elseif HAND.inside(now) then
    if S.one then camOff() end
    S.insideWas = true
  else
    if S.insideWas then S.insideWas, S.camWait = nil, nil end  -- the drift camera: straight back
    rideTick()
    HAND.gun(me, now, pad)
    -- >>> dev
    HAND.lap("reading the car")
    -- <<< dev
    if not S.gunHold or S.one then camTick(pos, fv, S.camDt or dt, pad, now) end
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

local function keep(key, value)
  if cfg[key] == value then return false end
  cfg[key] = value
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  t[key] = value
  HAND.menuLine(t, key)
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

-- The buttons and keys, changed from the menu (his ask, Dec 24: "Changing buttons from the menu"; they were in
-- config.lua only). The Buttons page has a row for each, and a page for the keyboard's keys: press the row, then the
-- new button. BTN.on is the setting whose row waits, WAIT ms at most; then all is as it was. What is taken is kept
-- like any menu value, and works at once (btnApply).
--
-- While a row waits, the other rows can't be stood on (they are drawn as words), so the arrows and Cross work nothing
-- in the menu; Circle is a button like the others and doesn't leave the page; the menu's own pair doesn't close it;
-- the game gets none of the buttons (S.capHide: L1, R1, L3 and R3, beside those the open menu keeps from it anyway)
-- until they are let go; and the keys that are bound do nothing.
--
-- Not every button can be taken, for each has its work in the game. Cross is the handbrake. Triangle gets out of the
-- car, so it is the one that says "none" here (Delete on the keyboard, as in Vodka's own key page). The arrows are the
-- phone and the game's hold menus: only as the last of a pair, where the plugin keeps them from the game. A shift
-- button isn't part of a pair, nor is a button two quick buttons would both be pressed with. One that is refused is
-- told why, and the row goes on waiting.
-- Shift up, shift down and the clutch change places when one is given another's button, so turning Circle and Square
-- round is one press.
HAND.BTN = {WAIT = 8000, SAID = 6000,
  PADS = {{"pad_up", "Shift up"}, {"pad_down", "Shift down"}, {"pad_clutch", "Clutch"}, {"pad_menu", "This menu", true},
    {"pad_view", "In-car view", true}, {"pad_toggle", "Automatic/manual", true}},
  KEYS = {{"key_up", "Shift up"}, {"key_down", "Shift down"}, {"key_clutch", "Clutch"}, {"key_menu", "This menu"},
    {"key_view", "In-car view"}, {"key_toggle", "Automatic/manual"}, {"key_ignition", "Start the engine"}},
  NAME = {},  -- (each setting's row name, filled below)
  SWAP = {pad_up = "pad", pad_down = "pad", pad_clutch = "pad", key_up = "key", key_down = "key", key_clutch = "key"},
  ARROW = {up = true, down = true, left = true, right = true},
  ORDER = {"lb", "rb", "ls", "rs", "x", "b", "y", "a", "left", "right", "up", "down"},
  HIDE = (1 << SDL_BUTTON.lb) | (1 << SDL_BUTTON.rb) | (1 << SDL_BUTTON.ls) | (1 << SDL_BUTTON.rs),
  -- keys with work of their own: the menu's (it moves by them), Vodka's (F5 and F7 are its views: his word, Dec 23,
  -- "that's the original one for vodka, so let's just leave it alone"), ViceMenu's, ViceHook's, and driving
  MENU_KEY = {UP = true, DOWN = true, LEFT = true, RIGHT = true},
  VODKA_KEY = {F5 = true, F6 = true, F7 = true, F8 = true, F9 = true, F10 = true},
  HOOK_KEY = {F4 = true, INSERT = true, ["0xC0"] = true},
  GAME_KEY = {W = true, A = true, S = true, D = true, SPACE = true},
  KEY_NAME = {["0x10"] = "SHIFT", ["0x11"] = "CTRL", ["0x12"] = "ALT", ["0xA0"] = "LEFT SHIFT",
    ["0xA1"] = "RIGHT SHIFT", ["0xA2"] = "LEFT CTRL", ["0xA3"] = "RIGHT CTRL", ["0xA4"] = "LEFT ALT",
    ["0xA5"] = "RIGHT ALT"},
  -- pairs that open another of his mods, where it is installed too
  OTHERS = {["rb+up"] = "ViceRally's menu", ["rb+ls"] = "ViceRally's stage button",
    ["rb+down"] = "Vice Wheelie's menu"},
  TIPS = {
    {"This menu:", "Two buttons, held together, open and close it"},
    {"In-car view:", "Two buttons: hold one, press the other"},
    {"Automatic/manual:", "Two buttons: hold one, press the other"},
    {"Keyboard >", "The same for the keyboard's keys"},
    {"Reset buttons", "Every button and key as config.lua has it"},
    {"Sure? Press again", "The buttons and keys you changed will be lost"},
    {"Back", "Back to the page before"},
    {"", "Press this row, then the new button"},
  },
  KEY_TIPS = {{"Back", "Back to the Buttons page"}, {"", "Press this row, then the new key"}},
}
for _, list in ipairs({HAND.BTN.PADS, HAND.BTN.KEYS}) do
  for _, r in ipairs(list) do HAND.BTN.NAME[r[1]] = r[2] end
end
function HAND.btnSays(key)
  local v = cfg[key]
  if key:sub(1, 4) == "pad_" then
    local off = key == "pad_view" and not cfg.view_combo or key == "pad_toggle" and not cfg.toggle_combo
    return HAND.padSays(v) .. (v ~= "" and off and " (off)" or "")
  end
  return v == "" and "none" or HAND.BTN.KEY_NAME[v] or v
end
-- A line at the page's foot for a while, in the tip's place (another mod's name in it may be long: cut to fit)
function HAND.btnTell(text, now)
  if #text > 50 then text = text:sub(1, 47) .. "..." end
  HAND.BTN.said, HAND.BTN.saidAt = text, now
end
-- The buttons as they are now, wherever they are read: after a change here, and after the menu's reset.
function HAND.btnApply()
  checkButtons(cfg)
  HAND.bindAll()
  S.badClutchKey = false
  -- what is held in this moment was pressed for the row that waited: no shift, no quick button, no menu
  S.padUp, S.padDown = true, true
  for _, V in ipairs(HAND.QUICK) do V.was = nil end
  S.comboKeep, S.comboSince, S.comboDone = nil, nil, true
end
function HAND.btnStart(key, now, keys, pair)
  local B = HAND.BTN
  B.on, B.at, B.keys, B.pair, B.first, B.was, B.typed, B.said = key, now, keys, pair, nil, nil, nil, nil
  if keys and not B.hears then  -- (asked for the first time a key is changed: vh.on_key can't be taken off again)
    B.hears = true
    vh.on_key(function(name, down)
      if down and B.on and B.keys then B.typed = B.typed or name end
    end)
  end
end
-- EAT: the frame it ended in, whose Circle, Cross or Escape is still not the menu's
function HAND.btnEnd(now)
  local B = HAND.BTN
  B.on, B.eat, B.first, B.was, B.typed = nil, now, nil, nil, nil
end
-- Why KEY's can't be LAST alone (FIRST nil), FIRST held and LAST pressed, or a pair that begins with FIRST (LAST
-- nil). nil: it can.
function HAND.btnWhy(key, first, last)
  local B, name = HAND.BTN, PAD_NAME
  if first == "a" or last == "a" then return "Cross is the handbrake" end
  if not first then return B.ARROW[last] and "The arrows open the game's own menus" or nil end
  if B.ARROW[first] then return "Two arrows can't be held together" end
  for _, b in ipairs({first, last}) do
    if b == cfg.pad_up or b == cfg.pad_down then return name[b] .. " shifts" end
    if cfg.clutch and b == cfg.pad_clutch and (b == first or key == "pad_menu") then
      return name[b] .. " is the clutch"
    end
  end
  if not last then return nil end
  if cfg.spawn_point and first == "lb" and (last == "up" or last == "down") then
    return "L1 with that arrow is the spawn point's"
  end
  -- (the same as checkButtons says of config.lua's: the whole pair, the button pressed of the two quick ones, the
  -- menu's arrow)
  for _, q in ipairs({{"pad_view", cfg.view_combo}, {"pad_toggle", cfg.toggle_combo}, {"pad_menu", cfg.menu_combo}}) do
    local k, its = q[1], q[2]
    if k ~= key and its then
      local what = B.NAME[k]:sub(1, 1):lower() .. B.NAME[k]:sub(2)
      if pairInPair({first, last}, its) then return "That pair is for " .. what end
      local menus = k == "pad_menu" or key == "pad_menu"
      for _, b in ipairs(its) do
        if b == last and (menus and B.ARROW[b] or not menus and b == its.last) then
          return name[b] .. " is for " .. what
        end
      end
    end
  end
  return nil
end
-- KEY gets VALUE; the one of the gears' three that had it gets KEY's old one. Says what else that changes.
function HAND.btnTake(key, value, now)
  local B, old = HAND.BTN, cfg[key]
  HAND.btnEnd(now)
  if value == old then return end
  local other
  if value ~= "" and B.SWAP[key] then
    for k, kind in pairs(B.SWAP) do
      if k ~= key and kind == B.SWAP[key] and cfg[k] == value then other = k end
    end
  end
  keep(key, value)
  if other then keep(other, old) end
  HAND.btnApply()
  local pad = key:sub(1, 4) == "pad_"
  local tell
  if other and (not other:find("clutch") or cfg.clutch) then
    tell = B.NAME[other] .. " is " .. HAND.btnSays(other) .. " now"
  end
  if HAND.BOUND.with[key] then tell = "Also used by " .. HAND.BOUND.with[key] end
  if pad and B.OTHERS[value] then tell = "Also " .. B.OTHERS[value] .. ", if you have it" end
  if pad and B.SWAP[key] and value ~= "" then
    for _, k in ipairs({"pad_menu", "pad_view", "pad_toggle"}) do
      local combo = k == "pad_menu" and cfg.menu_combo or k == "pad_view" and cfg.view_combo or
                    k == "pad_toggle" and cfg.toggle_combo
      if cfg[k] ~= "" and not combo then
        tell = B.NAME[k] .. ": its pair is off, " .. PAD_NAME[value] .. " shifts"
      elseif combo and key ~= "pad_clutch" and ("+" .. table.concat(combo, "+") .. "+"):find("+" .. value .. "+", 1,
             true) then
        tell = PAD_NAME[value] .. " also begins a pair: it shifts then too"
      end
    end
  end
  vh.log(string.format("%s: %s is %s now%s", TAG, key, HAND.btnSays(key), other and ", " .. other .. " " ..
    HAND.btnSays(other) or ""))
  if tell then HAND.btnTell(tell, now) end
end
function HAND.btnKey(key, name, now)
  local B = HAND.BTN
  name = name:upper():gsub("^0X", "0x")
  if name == "PRIOR" then name = "PAGEUP" elseif name == "NEXT" then name = "PAGEDOWN" end
  if name == "RETURN" then return end  -- (the key that pressed the row, held down)
  local vk = HAND.vkOf(name) or 0
  -- (the mouse's buttons, the pad's, the Windows keys and what is no key at all)
  if vk < 8 or vk == 0x5B or vk == 0x5C or (vk >= 0xC3 and vk <= 0xDA) or vk > 0xE5 then return end
  if name == "ESCAPE" or name == "BACK" then return HAND.btnEnd(now) end
  if name == "DELETE" then
    if key == "key_menu" then return HAND.btnTell("The menu needs a key", now) end
    return HAND.btnTake(key, "", now)
  end
  if B.MENU_KEY[name] then return HAND.btnTell("The menu moves by that key", now) end
  if B.VODKA_KEY[name] then return HAND.btnTell(name .. " is Vodka's own key", now) end
  if B.HOOK_KEY[name] then return HAND.btnTell("ViceHook has that key", now) end
  if B.GAME_KEY[name] then return HAND.btnTell("The game drives with that key", now) end
  for _, r in ipairs(B.KEYS) do
    local k = r[1]
    if k ~= key and cfg[k] ~= "" and HAND.vkOf(cfg[k]) == vk then
      if k == "key_menu" then return HAND.btnEnd(now) end  -- (the menu's own key: he wants out)
      if not (B.SWAP[k] and B.SWAP[key]) then
        return HAND.btnTell(name .. " is for " .. r[2]:sub(1, 1):lower() .. r[2]:sub(2), now)
      end
      name = cfg[k]  -- (its name as it is written there, so the two change places)
    end
  end
  -- (vh.key_down takes the names vh.hotkey takes: one it doesn't know would leave the row without a key)
  if not pcall(vh.key_down, name) then return HAND.btnTell("ViceHook can't use that key", now) end
  HAND.btnTake(key, name, now)
end
-- Each frame a row waits, and after it until the buttons pressed for it are let go. Before the buttons' other work.
function HAND.btnTick(now)
  local B = HAND.BTN
  local pad = HAS.pad and HAND.pad() or nil
  if B.on and not S.menuOpen then HAND.btnEnd(now) end  -- (a pause, the map: HAND.menuShut)
  if not B.on then
    if not (S.menuOpen and pad and (pad.lb or pad.rb or pad.ls or pad.rs)) then S.capHide = nil end
    return
  end
  S.capHide = B.HIDE
  if now - B.at >= B.WAIT then
    HAND.btnTell("Nothing pressed: as it was", now)
    return HAND.btnEnd(now)
  end
  if B.keys then
    local name = B.typed
    B.typed = nil
    if name then HAND.btnKey(B.on, name, now) end
    return
  end
  if not pad then return end
  local was = B.was
  if not was then  -- (held as the row was pressed, Cross for one: no press for it until let go)
    was = {}
    for b in pairs(PAD_READ) do was[b] = pad[b] == true end
    B.was = was
    return
  end
  if B.first and pad[B.first] ~= true then B.first = nil end
  local pressed
  for _, b in ipairs(B.ORDER) do
    local down = pad[b] == true
    if down and not was[b] and not pressed then
      -- (a pair's first: held, it waits for the other. Cross and Triangle have their say alone; two buttons in one
      -- frame: the first of ORDER is the one held)
      if B.pair and not B.first and b ~= "y" and b ~= "a" then
        local why = not B.ARROW[b] and HAND.btnWhy(B.on, b) or nil
        if why then HAND.btnTell(why, now) else B.first = b end
      else
        pressed = b
      end
    end
    was[b] = down
  end
  if not pressed then return end
  local first, last = B.pair and B.first or nil, pressed
  if last == "y" then return HAND.btnTake(B.on, "", now) end
  if first and B.ARROW[first] and not B.ARROW[last] then first, last = last, first end
  local why = HAND.btnWhy(B.on, first, last)
  if why then return HAND.btnTell(why, now) end
  HAND.btnTake(B.on, first and first .. "+" .. last or last, now)
end
-- The page's rows
function HAND.btnRows(list, keys)
  local B, now = HAND.BTN, HAND.F.now
  for _, r in ipairs(list) do
    local key, name = r[1], r[2]
    if (cfg.clutch or not key:find("clutch")) and (cfg.ignition or key ~= "key_ignition") then
      if B.on == key then
        local left = math.max(0, math.ceil((B.at + B.WAIT - now) / 1000))
        vh.ui.button(string.format("%s: %s (%d)", name, keys and "press a key" or not B.pair and "press a button" or
          B.first and HAND.padSays(B.first) .. " + ..." or "hold one, press another", left))
      else
        local says = name .. ": " .. HAND.btnSays(key)
        if B.on then
          vh.ui.label(says)
        elseif vh.ui.button(says) and B.eat ~= now then
          HAND.btnStart(key, now, keys, r[3])
        end
      end
    end
  end
end
-- Every button and key back to config.lua's: the menu's values for them are let go
function HAND.btnReset()
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  for k in pairs(HAND.BTN.NAME) do
    t[k] = nil
    if type(t._file) == "table" then t._file[k] = nil end
  end
  vh.store.set("menu", t)
  local file = loadConfig()
  for k in pairs(HAND.BTN.NAME) do cfg[k] = file[k] end
  HAND.btnApply()
end
-- A button that asks for a second press within PRE.SURE ms: true at that one. WHERE keeps the moment of the first.
function HAND.sure(where, says, ask)
  local now, at = HAND.F.now, where.sure
  local sure = at ~= nil and now - at < HAND.PRE.SURE
  if not vh.ui.button(sure and ask or says) then return false end
  where.sure = not sure and now or nil
  return sure
end
-- The line under the page: what the waiting row wants, what was wrong with the last button, or the row's own tip
function HAND.btnTip(keys)
  local B, now = HAND.BTN, HAND.F.now
  if B.said and now - B.saidAt < (B.on and 2500 or B.SAID) then
    vh.ui.label(B.said, WARN)
  elseif B.on then
    vh.ui.label(keys and "Delete: none. Escape: as it was" or "Triangle: none. Wait: as it was", HAND.UI.BLUSH)
  else
    HAND.tip(keys and B.KEY_TIPS or B.TIPS)
  end
end

-- The menu's pages. His asks (Dec 22, 12:07 AM): "drift camera settings can be like a secondary menu that you click
-- into", "gearing, braking, just break the menu into more sub menus to keep it less dense". The main page has the
-- switches and a button for each page; a page has its settings and Back. Escape, Backspace or the pad's Circle on a
-- page go back to the main page as well (on the main page they close the menu).
-- The in-car view's settings have pages of their own inside its page (his word, Dec 23: "make the in-car view camera
-- settings a sub menu within the sub menu, to fit stuff"): HAND.PARENT says which page Back, Escape and Circle go to.
HAND.PAGES = {gearing = "GEARING", braking = "BRAKING", camera = "DRIFT CAMERA", inside = "IN-CAR VIEW",
  inside_follow = "IN-CAR VIEW: FOLLOWING", inside_head = "IN-CAR VIEW: HEAD AND POSITION",
  buttons = "BUTTONS", keys = "BUTTONS: KEYBOARD"}
HAND.PARENT = {inside_follow = "inside", inside_head = "inside", keys = "buttons"}
HAND.PAGE_ROWS = {main = 20, gearing = 14, braking = 4, camera = 6, inside = 8, inside_follow = 10, inside_head = 8,
  buttons = 10, keys = 9, dev = 22}  -- about what's under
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
    if checkbox("ignition", "Ignition start") then HAND.bindAll() end
    if cfg.ignition then
      checkbox("starter_sound", "Starter sound")
      checkbox("ignition_off", "Engine off by hand")
    end
    checkbox("rev_match", "Rev-match downshifts")
    checkbox("neutral", "Neutral under 1st")
    local where = cfg.pad_clutch ~= "" and PAD_NAME[cfg.pad_clutch] or (cfg.key_clutch ~= "" and cfg.key_clutch)
    if checkbox("clutch", "Clutch" .. (where and " on " .. where or ": no button set")) then HAND.bindAll() end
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
    -- at the bottom, "just in case": every preset as it came. Two presses, so a slip of the thumb loses nothing
    if HAND.sure(HAND.PRE, "Reset presets to default", "Sure? Press again") then
      HAND.presetReset()
      vh.notify(TAG .. ": in-car presets back to default")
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
  elseif page == "buttons" then
    HAND.btnRows(HAND.BTN.PADS)
    if HAND.BTN.on then  -- (words, while a row waits for its button)
      vh.ui.label("Keyboard >")
      vh.ui.label("Reset buttons")
    else
      if vh.ui.button("Keyboard >") then HAND.menuGo("keys") end
      if HAND.sure(HAND.BTN, "Reset buttons", "Sure? Press again") then
        HAND.btnReset()
        vh.notify(TAG .. ": buttons back to config.lua's")
      end
    end
  elseif page == "keys" then
    HAND.btnRows(HAND.BTN.KEYS, true)
  else
    slider("cam_swing", "Swing")
    slider("cam_lag", "Swing speed")
    slider("cam_distance", "Distance")
    slider("cam_height", "Height")
    slider("cam_fov", "Field of view")
    checkbox("cam_reverse", "Reverse view")
  end
  local buttons = page == "buttons" or page == "keys"
  if buttons and HAND.BTN.on then vh.ui.label("Back") elseif vh.ui.button("Back") then HAND.menuBack() end
  if buttons then HAND.btnTip(page == "keys") else HAND.tip(page == "inside" and HAND.PRESET_TIPS or nil) end
  return regear
end

-- One column, worked the same with the keyboard, the mouse or a pad: a short main page, and a page each for the
-- gears, the brakes and the drift camera (HAND.menuPage).
-- What is set once and left (the bikes' gears, mph, the panel's size, hiding the buttons) is in config.lua only.
local function menu()
  local regear, tinted = false, 0
  local waits = HAND.BTN.on ~= nil or HAND.BTN.eat == HAND.F.now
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
    if vh.ui.button("Buttons >") then HAND.menuGo("buttons") end
    vh.ui.separator()
    -- (in race mode too: his word, Dec 23, 3:43 AM, "I just want race mode to get rid of the Drift Torque and then
    -- have the chase cam still on")
    local short = cfg.drift_cam and (S.plugin == false or (S.plugin and not HAND.oneOk())) and HAND.oneWhy() or nil
    if checkbox("drift_cam", short and "Drift camera (" .. short .. ")" or "Drift camera") then
      S.camWait = nil
      if not cfg.drift_cam then camOff() end
    end
    if cfg.drift_cam and vh.ui.button("Drift camera settings >") then HAND.menuGo("camera") end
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
    do  -- every setting and every in-car preset back to the file's: two presses, as "Reset presets" asks, so a slip
      -- of the thumb loses nothing (the review's point 5, Dec 24: one press wiped them all)
      local now = vh.ticks()
      local sure = S.resetSure and now - S.resetSure < HAND.PRE.SURE
      if vh.ui.button(sure and "Sure? Reset everything" or "Reset to config.lua") then
        if sure then
          S.resetSure = nil
          vh.store.delete("menu")
          vh.store.delete("presets")
          local was = S.on
          cfg = loadConfig()
          HAND.presetLoad()
          S.on = was
          setOn(cfg.enabled)
          if not cfg.drift_cam then camOff() end
          HAND.btnApply()
          regear = true
          vh.notify(TAG .. ": back to config.lua's values")
        else
          S.resetSure = now
        end
      end
    end
    -- the Developer page (dev.lua, beside main.lua: HAND.devLoad), a row of its own above Close
    if HAND.dev and vh.ui.button("Developer >") then
      S.devPage, S.menuTop, S.menuAt = true, true, nil
      HAND.ROWS.from.dev, HAND.ROWS.name.dev = HAND.ROWS.n, HAND.ROWS.btn
    end
    if vh.ui.button("Close (" .. (cfg.key_menu ~= "" and cfg.key_menu or "Esc") .. ")") then S.closeMenu = true end
    HAND.tip(HAND.quickTip())
  end)
  if tinted > 0 then vh.ui.pop_color(tinted) end
  if not ok then error(open, 0) end
  if regear then S.ready = false end  -- the gears are spread again for this car on the next frame
  if not open and waits then
    -- (a row waits for a button, or got it in this frame: Circle is that button, Escape and Backspace end the wait)
    local pad = HAS.pad and HAND.pad() or nil
    if HAND.BTN.on and (HAND.BTN.keys or not (pad and pad.b)) then HAND.btnEnd(HAND.F.now) end
    vh.ui.focus(MENU)
  elseif not open and (S.page or S.devPage) and not S.closeMenu then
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
  -- (not over the pause menu, the map or one of the game's hold menus: HAND.menuShut, HAND.holdTick)
  if (S.paused or S.shy) and not S.menuOpen then return end
  S.menuOpen = not S.menuOpen
  if HAND.BTN.on then HAND.btnEnd(HAND.F.now) end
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
  if HAND.BTN.on then HAND.btnEnd(HAND.F.now) end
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
HAND.SHY = {MS = 2000, GAP = 400, KEY = "ESCAPE"}
function HAND.shy(now)
  local Y = HAND.SHY
  local gap = S.frameAt and now - S.frameAt or 0
  S.frameAt = now
  local stale = gap > Y.GAP  -- (the mod wasn't run for a while: for HAND.quick too)
  S.stale = stale
  local down
  local pad = HAS.pad and HAND.pad() or nil
  -- >>> dev
  local was = S.holdWhy  -- (for the log below: the arrow that kept the mod off the screen as its frames stopped)
  -- <<< dev
  local hold = HAND.holdTick(now, pad, stale)  -- (the game's hold menus: the D-pad's arrows)
  if pad then
    if pad.start == true then down = "Options" elseif pad.back == true then down = "Share" end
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
  if stale then
    -- >>> dev
    vh.log(string.format("%s dev: the mod wasn't run for %.1f s (the pause menu, the map, or the game out of view); " ..
      "its picture was %s%s", TAG, gap / 1000, S.drewLast and "STILL UP when that came" or "off the screen by then",
      S.shyWhy and string.format(": %s seen %d frames before", S.shyWhy, S.shyFrames or 0) or
      (was and ": " .. was .. " was held" or "")))
    -- <<< dev
    S.shyUntil, S.shyWhy, S.shyWait = nil, nil, down ~= nil
  end
  if S.shyWait then
    if down then return hold end
    S.shyWait = false
  end
  if down then
    if not S.shyUntil then S.shyWhy, S.shyFrames = down, 0 end
    S.shyUntil = now + Y.MS
  elseif S.shyUntil and now >= S.shyUntil then
    S.shyUntil, S.shyWhy = nil, nil
  end
  if S.shyUntil then S.shyFrames = (S.shyFrames or 0) + 1 end
  return S.shyUntil ~= nil or hold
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

-- The game's hold menus. His word, Dec 23, 11:19 PM: "Make sure no aspect of the shift mod UI is left open during
-- any pause. So there's the pause, there's the map, there's the hold down, hold right, hold left, and that's that.
-- In any of those menus, there can't be any UI stuff from the mod." The D-pad's down, right and left arrows held
-- open menus of the game's (down is its Quick Navigation: HAND.navTick). The game's scripts run on under them, so
-- the mod sees the arrow in the frame it goes down, before the menu comes: from that frame nothing of the mod's is
-- drawn (HAND.shy: no panel, no key dial, no score) and its menu doesn't open, for as long as the game is getting
-- the arrow, and after it is let go for as long again as it was held, HOLD.TAIL at most, while the game's menu
-- closes. A tap takes the panel away for a blink.
--
-- An arrow is the game's unless the mod has it: the plugin is keeping it from the game (the mod's menu is open and
-- the arrows work it; L1 is held with it, for the spawn point; it is a shift button), or the menu's combo takes it.
-- An arrow the mod has had stays kept from the game until it is let go (S.arrowHide, part of every button mask):
-- closing the mod's menu with its combo, or letting go of L1 before the arrow, handed the game an arrow held down,
-- and up came its hold menu.
--
-- The menu's combo (R1 and the right arrow). With its other buttons down first, its arrow is kept from the game
-- before it is pressed (as the spawn point's arrows are from L1 on: an arrow kept only once it is seen reaches the
-- game for a frame), so the game's hold menu doesn't come up under the opening of the mod's. With the arrow down
-- first, the combo takes it when its other buttons follow within HOLD.GRACE: the game saw a tap. Later than that the
-- arrow is the game's until it is let go, and the combo opens nothing over the game's menu.
-- With the phone, another mod's menu or a shop up the arrows work those: nothing is hidden for them, nothing taken.
HAND.HOLD = {ARROWS = {"down", "left", "right"}, NONE = {}, NAME = {down = "the down arrow",
  left = "the left arrow", right = "the right arrow"}, TAIL = 500, GRACE = 350, st = {}}
-- Is every button of the menu's combo down but SKIP, one of its arrows?
function HAND.comboRest(pad, skip)
  local combo, n, has = cfg.menu_combo, 0, false
  if not combo then return false end
  for _, b in ipairs(combo) do
    if b == skip then
      has = true
    elseif pad[b] ~= true then
      return false
    else
      n = n + 1
    end
  end
  return has and n > 0
end
-- The game's menu closes for as long as the arrow was the game's, TAIL at most: nothing is drawn till then.
function HAND.holdTail(now, seen)
  local till = now + math.min(HAND.HOLD.TAIL, now - seen)
  if not S.arrowUntil or till > S.arrowUntil then S.arrowUntil = till end
end
-- (The phone is asked after only with an arrow or the combo's buttons down: nothing is asked of the game for this
-- in a frame with none.)
function HAND.holdElsewhere() return S.viceMenu == true or S.aside ~= nil or HAND.phoneOpen() end
-- Once a frame, before anything is drawn. STALE: the mod wasn't run for a while (a pause, the map), so what it knew
-- of the arrows and of what the plugin keeps from the game is old: arrows held now are looked at afresh.
-- True while the mod is to keep off the screen for one of the game's hold menus.
function HAND.holdTick(now, pad, stale)
  local O = HAND.HOLD
  if S.paused or not pad then
    -- (the pause menu's, or no pad: nothing is kept from the game for this and nothing counted)
    if next(O.st) then O.st = {} end
    S.arrowHide, S.arrowUntil, S.holdWhy = 0, nil, nil
    return false
  end
  if stale and next(O.st) then O.st = {} end
  local sent = stale and 0 or (S.sentHide or 0)
  local elsewhere  -- (nil: not asked yet)
  local hide, why, game, had = 0, nil, false, 0
  -- (nearly every frame: no arrow down, and none was before: none to go through)
  local arrows = (pad.down or pad.left or pad.right or next(O.st)) and O.ARROWS or O.NONE
  -- (the arrows the game has had since before this frame: with one of them held every button is its menu's, and
  -- the combo takes no other arrow)
  for _, name in ipairs(arrows) do
    local st = O.st[name]
    if st and not st.mine and pad[name] == true then had = had + 1 end
  end
  for _, name in ipairs(arrows) do
    local bit = 1 << SDL_BUTTON[name]
    local st = O.st[name]
    if pad[name] == true then
      if elsewhere == nil then elsewhere = HAND.holdElsewhere() end
      local others = had - ((st and not st.mine) and 1 or 0)
      if not st then
        st = {at = now, mine = S.menuOpen == true or sent & bit ~= 0}
        O.st[name] = st
      end
      -- the game's so far, and the mod's from here: the plugin keeps it from the game since the last frame (L1 came
      -- down with it, for the spawn point), or the menu's combo takes it (the arrow a moment before the rest).
      -- The game saw a tap.
      if not st.mine and (sent & bit ~= 0 or (others == 0 and not elsewhere and now - st.at <= O.GRACE and
                                              HAND.comboRest(pad, name))) then
        st.mine = true
        if st.seen then HAND.holdTail(now, st.seen) end
        st.seen = nil
      end
      if st.mine then
        hide = hide | bit
      else
        game = true
        if not elsewhere then
          st.seen = st.seen or now
          why = why or O.NAME[name]
        end
      end
    elseif st then
      if st.seen then
        HAND.holdTail(now, st.seen)
        -- >>> dev
        if now - st.seen >= 300 and (O.said or 0) < 40 then
          O.said = (O.said or 0) + 1
          vh.log(string.format("%s dev: %s was the game's for %.1f s (its hold menu): nothing of the mod's was " ..
            "drawn from the frame it went down, nor for %.1f s after", TAG, O.NAME[name], (now - st.seen) / 1000,
            math.min(O.TAIL, now - st.seen) / 1000))
        end
        -- <<< dev
      end
      O.st[name] = nil
    end
  end
  -- the combo's arrow before it is pressed (not with an arrow of the game's held: every button is its menu's then)
  local combo = cfg.menu_combo  -- (neither of its first two down: no arrow is all that is missing)
  if combo and (pad[combo[1]] or pad[combo[2]]) and not (game or elsewhere or S.menuOpen) then
    for _, name in ipairs(O.ARROWS) do
      if not O.st[name] and HAND.comboRest(pad, name) then
        if elsewhere == nil then elsewhere = HAND.holdElsewhere() end
        if elsewhere then break end
        hide = hide | (1 << SDL_BUTTON[name])
      end
    end
  end
  S.arrowHide = hide
  if why then
    S.holdWhy = why
    return true
  end
  if S.arrowUntil and now < S.arrowUntil then return true end
  S.arrowUntil, S.holdWhy = nil, nil
  return false
end

-- The quick buttons: two pad buttons, the first held and then the last one pressed, that switch something while
-- driving. The in-car view has one (pad_view, R1 + R3 as the mod comes) and the gears have one (pad_toggle, R1 + L1).
--
-- The in-car view's: a LibertyCity comment on 1.6.0, "I don't know how to switch from 1st to 3rd person once inside
-- the car"; the menu's "In-car view" row was the only way. The gears': his ask, Dec 24, "a quick switch between
-- automatic and manual". Each is its menu row's setting, kept as the menu keeps it. At the press, not after a hold.
-- Only while the player drives a car it can work in, with the mod's menu shut; not over the game's pause menu, map or
-- hold menus, nor with the phone, a shop or another mod's menu up, nor with L1 held for the spawn point (whose
-- arrows up and down are): the buttons are theirs then.
--
-- Why these pairs: R1 with the D-pad's up arrow held opens his ViceRally's menu (his word, Dec 24, 1:03 PM: "r1 and
-- arrow up held open the vicerally mod we made"), and R1 goes with every other arrow and with L3 in his mods as well:
-- down is Vice Wheelie's menu, right this mod's, left another menu's, L3 ViceRally's stage button. R3 and L1 with R1
-- are no other mod's. The menu's Buttons page changes them.
--
-- The game has work for the button pressed (R3 looks behind; L1 is the weapons'; an arrow is the phone's or a hold
-- menu's), and it does it at the press. So from the frame the first is held the plugin keeps the last from the game
-- (as it does the spawn point's arrows from L1 on, and the menu combo's arrow): pressed then, the game never sees it.
-- Both pressed in one frame, or the last a moment (QUICK.GRACE) before the first, work all the same, but the game has
-- had the press by then (a glance behind; with the up arrow the phone may come up). So: the first one first. Not so
-- L1: a tap of it takes out a weapon, so an L1 the game has had is the game's, and so is every L1 while the player
-- aims or has a weapon out (R1 held is then a shot, not the start of this).
-- A button the plugin kept from the game at its press stays kept until it is let go, whatever it was kept for (R1
-- or L1 let go before the arrow handed the game an arrow held down). An arrow of the game's hold menus as the last
-- button (rb+left) takes R1 first every time: pressed before R1 it is the game's (HAND.holdTick).
-- A button pressed for one is nothing else of the mod's until it is let go: it is taken out of the frame's HAND.pad(),
-- so R3 is no look behind, and L1 no clutch, no spawn point and no game's wheel for the camera to stand aside for.
-- A key can do the same (key_view, key_toggle; none as the mod comes).
HAND.QUICK = {GRACE = 200, {combo = "view_combo"}, {combo = "toggle_combo"}}
-- Does the player drive a car the in-car view can show in? (The plugin makes the view, and keeps the button.)
function HAND.viewCan()
  return cfg.mod_on and S.plugin == true and S.car ~= nil and S.ready == true and S.camOk == true and
         not S.twoWheels and not S.menuOpen and not S.paused
end
-- ... one with gears to switch? (Not one that stays automatic, nor a bike whose gears are Vice Bike's.)
function HAND.gearsCan()
  return cfg.mod_on and S.plugin == true and S.car ~= nil and S.ready == true and not S.skip and
         not ((S.twoWheels or S.viceBikeHas) and HAND.F.now - (S.viceBikeAt or -10000) <= 2000) and
         not S.menuOpen and not S.paused
end
-- Does the player aim, or have a weapon out? (Asked only with a quick button's first button held.)
function HAND.armed()
  if S.gunOut then return true end
  local player = try("PLAYER::GET_PLAYER_INDEX")
  return player ~= nil and try("PLAYER::IS_PLAYER_FREE_AIMING", player) == true
end
-- Is the button the mod's to take for it now? (Asked only with one of them down: the phone is asked after.)
function HAND.quickFree(V, pad, name)
  if S.shy or not V.can() then return false end
  if cfg.spawn_point and pad.lb == true and (name == "up" or name == "down") then return false end
  if name == "lb" and HAND.armed() then return false end
  return not HAND.holdElsewhere()
end
function HAND.quickSay(V, text, ...)
  if (V.said or 0) >= 20 then return end
  V.said = (V.said or 0) + 1
  vh.log(TAG .. ": " .. string.format(text, ...))
end
function HAND.viewSwitch(how)
  keep("cam_inside", not cfg.cam_inside)
  HAND.quickSay(HAND.QUICK[1], "the in-car view was switched %s with %s", cfg.cam_inside and "on" or "off", how)
end
-- (the menu's "Manual gears" row: setOn picks the gear for the car's speed on the way to manual, and gives the car
-- back to the game's automatic on the way out)
function HAND.gearsSwitch(how)
  keep("enabled", not S.on)
  setOn(not S.on)
  HAND.quickSay(HAND.QUICK[2], "the gears were switched to %s with %s", S.on and "manual" or "automatic", how)
end
HAND.QUICK[1].can, HAND.QUICK[1].go = HAND.viewCan, HAND.viewSwitch
HAND.QUICK[2].can, HAND.QUICK[2].go = HAND.gearsCan, HAND.gearsSwitch
-- One of them, COMBO its buttons (checkButtons).
function HAND.quick(V, combo, pad, now)
  if not (pad and combo) then
    V.was, V.mine, V.its, V.at, V.free, V.done = nil, nil, nil, nil, nil, nil
    return
  end
  local name, bit = combo.last, combo.bit
  local down, rest = pad[name] == true, true
  for i = 1, #combo - 1 do
    if pad[combo[i]] ~= true then rest = false break end
  end
  if V.was == nil or S.stale then
    -- (the first frame, or the first after a pause or the map, where the button worked the game's screen: held
    -- now, it is no press, and the game's until it is let go)
    V.was, V.mine, V.its, V.at, V.free, V.done = down, nil, nil, now, false, nil
  end
  if not down then
    V.was, V.mine, V.its, V.done = false, nil, nil, nil
    -- with the rest held, the button is kept from the game before it is pressed
    if rest and HAND.quickFree(V, pad, name) then S.arrowHide = (S.arrowHide or 0) | bit end
    return
  end
  if not V.was then  -- pressed in this frame
    local sent = (S.stale or (S.sentHide or 0) < 0) and 0 or S.sentHide
    V.was, V.at = true, now
    -- MINE: the plugin kept the press from the game, and goes on keeping the button until it is let go (not a
    -- clutch pressed by itself: that one is HAND.hideNow's; nor an R3 for the look behind: HAND.lookTick's). ITS:
    -- pressed with the rest held, for this.
    V.look = name == "rs" and HAND.LOOK.kept
    V.mine = sent & bit ~= 0 and (rest or not (V.look or HAND.ours(name)))
    V.free = HAND.quickFree(V, pad, name) and (V.mine or name ~= "lb")
    V.its = V.mine and V.free and rest
  end
  if V.free and not V.done and rest and (V.mine or now - V.at <= HAND.QUICK.GRACE) and V.can() then
    V.done = true
    -- >>> dev
    if not (V.mine or V.look) then
      vh.log(string.format("%s dev: the quick button %s reached the game before the rest was held: the game had " ..
        "the press too", TAG, PAD_NAME[name] or name))
    end
    -- <<< dev
    V.mine, V.its = true, true
    V.go("its button")
  end
  if V.mine then S.arrowHide = (S.arrowHide or 0) | bit end
  if V.its then pad[name] = false end  -- (this frame's own copy: HAND.pad)
end
-- Once a frame, after HAND.shy (HAND.holdTick has made S.arrowHide for this frame: the buttons' bits join it).
function HAND.quickTick(now)
  local view, gears = cfg.view_combo, cfg.toggle_combo
  local pad = HAS.pad and not S.paused and HAND.pad() or nil
  local V, G = HAND.QUICK[1], HAND.QUICK[2]
  -- (nearly every frame: neither's first button nor its last is down, and none was before)
  if not (pad and view and gears and V.was == false and G.was == false and not S.stale) or
     pad[view[1]] or pad[gears[1]] or pad[view.last] or pad[gears.last] then
    HAND.quick(V, view, pad, now)
    HAND.quick(G, gears, pad, now)
  end
  HAND.lookTick(pad, now)
end
-- R3 while the drift camera shows: the mod's look behind, and kept from the game. His words, Dec 24, 5:17 PM: "the
-- reverse cam is an actual camera switch and he's not following the 0 FPS rules. At least it seems like the camera
-- switch only happens when R3 is held down. If it's just from reverse, it doesn't seem like it's happening."
-- The game has a look behind of its own on R3, and it got the press as well as the mod did: its camera cut round at
-- once under the view the plugin places over it. That is the one thing the two looks differed in: backing up, nothing
-- is pressed, and the game's camera stays as it is under the view's swing. (Why a cut nobody sees costs frames is a
-- guess: upscaling and the frames made in between start anew at a cut, wherever the view is.) So from before it is
-- pressed, for as long as the drift camera shows, the plugin keeps R3 from the game, and R3 held is the very move
-- that backing up is, at the same pace (HAND.BACK_S).
-- A press is whose it was as it began, until it is let go: one the plugin kept stays kept, the camera standing aside
-- or not (the phone opened over a look: the game's camera would cut at once), and one the game has had stays the
-- game's (R3 held as the camera comes back).
-- R3 is the game's as ever where it has other work: with one of its hold menus up (S.navLook: it sets Quick
-- Navigation's direction), and with L3, both sticks clicked being its Focus Mode: L3 held first, or no later than BOTH
-- after R3. That is no look of the mod's either. L3 later than that is the horn, under a look that goes on.
-- PAD: this frame's (nil: a pause, or none). KEPT: the plugin keeps the press, or the next one, from the game.
HAND.LOOK = {BIT = 1 << SDL_BUTTON.rs, BOTH = 250}
function HAND.lookTick(pad, now)
  local L = HAND.LOOK
  if not (pad and pad.rs) then
    if L.at then
      -- >>> dev
      if (L.said or 0) < 40 then
        L.said = (L.said or 0) + 1
        vh.log(string.format("%s dev: R3 held for %.1f s: %s", TAG, (now - L.at) / 1000, L.both and
          "the game's, clicked together with L3 or over one of its menus" or L.kept and
          "the look behind, and the game never had the press" or "the game had the press too"))
      end
      -- <<< dev
      L.at, L.both = nil, nil
    end
    L.kept = S.one and pad and not (S.navLook or pad.ls or HAND.ONE.cant or (cfg.rs_shifts and S.on and not S.skip))
    if L.kept then S.arrowHide = S.arrowHide | L.BIT end
    return
  end
  if not L.at or S.stale then  -- pressed in this frame (or held over a pause, where it worked the game's screen)
    L.at = now
    if S.stale or S.navLook then L.kept = false end  -- (its own screen, or one of its menus come up just before)
  end
  if pad.ls and not (L.kept and now - L.at > L.BOTH) then L.kept, L.both = false, true end
  if L.kept then S.arrowHide = S.arrowHide | L.BIT end
end
-- The main page's rows for the two say their quick buttons too, where there are any and the line fits the window
function HAND.quickTip()
  local tips = {}
  local function add(combo, row, says)
    if not combo then return end
    says = says .. " Quick: " .. HAND.padSays(table.concat(combo, "+"))
    if #says <= 50 then tips[#tips + 1] = {row, says} end
  end
  for _, t in ipairs(HAND.TIPS) do  -- (its label begins as the view's own row does)
    if t[1] == "In-car view settings >" then tips[1] = t end
  end
  add(cfg.view_combo, "In-car view", "First person at the wheel.")
  add(cfg.toggle_combo, "Manual gears", "You shift.")
  return tips
end
-- A button, or a pair as config.lua writes it ("rb+rs"), as the menu says it
function HAND.padSays(text)
  if text == "" then return "none" end
  return (text:gsub("%s", ""):gsub("[^+]+", function(b) return PAD_NAME[b] or b end):gsub("%+", " + "))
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
  if HAND.BTN.on or HAND.BTN.eat == now then  -- (a menu row waits for a button: nothing pressed for it is the combo)
    S.comboKeep, S.comboSince, S.comboDone = nil, nil, true
    return
  end
  local combo = cfg.menu_combo
  local pad = combo and HAS.pad and not S.paused and HAND.pad() or nil
  -- (nearly every frame: neither of its first two is down)
  if not pad or not (pad[combo[1]] or pad[combo[2]] or combo[3]) then
    S.comboKeep, S.comboSince, S.comboDone = nil, nil, false
    return
  end
  local all, works = true, false
  for _, b in ipairs(combo) do
    all = all and pad[b] == true
    works = works or (pad[b] == true and HAND.MENU_WORKS[b] == true)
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
    -- >>> dev
    if S.shy and not S.menuOpen then
      vh.log(TAG .. " dev: the menu's combo was held while a game menu's button or arrow was down" ..
        (S.holdWhy and " (" .. S.holdWhy .. ", the game's)" or "") .. ": the mod's menu isn't opened over it")
    end
    -- <<< dev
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
      -- >>> dev
      if cfg.cam_debug then
        vh.log(string.format("%s: slow motion: the game's time at %.0f %% (frames of %.1f ms in ticks of %d)", TAG,
          ft / math.max(step, 1) * 100, ft, step))
      end
      -- <<< dev
    end
    if S.slowMo then S.slowMo.back = 0 end
  else
    S.slowN = 0
    local M = S.slowMo
    if M then
      if gms ~= nil and step >= 10 and gms >= step * 0.7 then M.back = M.back + 1 end
      if M.back >= 3 or gms == nil or ft == nil or ft <= 0.05 then
        S.frameMs, S.frameSlow = M.frameMs, M.frameSlow
        -- >>> dev
        if cfg.cam_debug then vh.log(string.format("%s: slow motion over after %d ms", TAG, now - M.at)) end
        -- <<< dev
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
  F.on, F.now, F.pad, F.phone, F.gtAsked, F.swAsked = true, now, nil, nil, false, false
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
  if ok and (HAND.BTN.on or S.capHide) then ok, err = pcall(HAND.btnTick, now) end
  if ok then ok, err = pcall(HAND.quickTick, now) end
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
  if ok and S.menuOpen ~= HAND.MENUS.told then ok, err = pcall(HAND.menuTold) end
  if ok then ok, err = pcall(HAND.shownSay, now) end
  -- >>> dev
  HAND.lap("the menu")
  HAND.lapSay()
  -- <<< dev
  -- out of a car (or out of manual) the gearbox doesn't tell the plugin anything: the menu's buttons, then none
  if ok and not S.sentThisFrame and not S.paused then
    local hide = (S.menuOpen and MENU_HIDE | (S.capHide or 0) or 0) | (S.arrowHide or 0)
    if hide ~= 0 or S.sentHide ~= 0 then ok, err = pcall(sendState, now, 0, hide) end
  end
  if not ok then
    S.failed = true
    pcall(release, S.car, now)
    pcall(camOff)
    if S.menuOpen then pcall(vh.ui.focus, nil) end
    pcall(HAND.menuTell, false)
    vh.log(TAG .. ": stopped after an error: " .. tostring(err))
    vh.notify(TAG .. " stopped after an error (see ViceHook.log). Save config.lua to start it again.")
  end
  F.on = false
end)

-- ---- keys, events --------------------------------------------------------------------------------------------------

-- Virtual-key codes for the key names vh.hotkey takes, for vh.input_claim (which says who else uses a key).
HAND.VK = {PAGEUP = 0x21, PRIOR = 0x21, PAGEDOWN = 0x22, NEXT = 0x22, END = 0x23, HOME = 0x24, INSERT = 0x2D,
  DELETE = 0x2E, SPACE = 0x20, TAB = 0x09, LEFT = 0x25, UP = 0x26, RIGHT = 0x27, DOWN = 0x28, RETURN = 0x0D,
  ENTER = 0x0D, ESCAPE = 0x1B, BACK = 0x08, MULTIPLY = 0x6A, ADD = 0x6B, SUBTRACT = 0x6D, DECIMAL = 0x6E, DIVIDE = 0x6F}
function HAND.vkOf(name)
  name = name:upper()
  local f = name:match("^F(%d+)$")
  if f and tonumber(f) >= 1 and tonumber(f) <= 24 then return 0x6F + tonumber(f) end
  if name:match("^%u$") or name:match("^%d$") then return name:byte() end
  local np = name:match("^NUMPAD(%d)$")
  if np then return 0x60 + tonumber(np) end
  local hex = name:match("^0[xX](%x+)$")
  if hex then return tonumber(hex, 16) end
  return HAND.VK[name]
end

-- Binds the mod's keys, and says which keys and pad buttons it uses, for ViceMenu's Keys in use page; ViceHook.log
-- names any other mod or plugin using the same one (BOUND.with: what it says of each setting's). Run as the mod
-- loads, and again when the menu has changed one: what was bound and said before is given back first (and on
-- unload), so neither a change nor a reload clashes with itself.
HAND.BOUND = {keys = {}, claims = {}, with = {}}
function HAND.bindAll()
  local B = HAND.BOUND
  for _, key in ipairs(B.keys) do pcall(vh.hotkey, key, nil) end
  for _, id in ipairs(B.claims) do pcall(vh.input_release, id) end
  B.keys, B.claims, B.with = {}, {}, {}
  local function claim(setting, label, codes)
    if not (HAS.claim and #codes > 0) then return end
    local ok, id, with = pcall(vh.input_claim, codes, label)
    if ok and id then
      B.claims[#B.claims + 1] = id
      if type(with) == "string" and with ~= "" then B.with[setting] = with end
    end
  end
  local function key(setting, label, fn)
    local name = cfg[setting]
    if type(name) ~= "string" or name == "" then return end
    if fn then
      -- (while a row of the Buttons page waits for a key, the key pressed is that row's and does nothing else)
      local ok, err = pcall(vh.hotkey, name, function() if not (HAND.BTN.on and HAND.BTN.keys) then fn() end end)
      if not ok then
        vh.log(TAG .. ": can't use key " .. name .. ": " .. tostring(err))
        return
      end
      B.keys[#B.keys + 1] = name
    end
    claim(setting, label, {HAND.vkOf(name)})
  end
  key("key_up", "shift up", function() S.wantUp = true end)
  key("key_down", "shift down", function() S.wantDown = true end)
  key("key_menu", "menu", toggleMenu)
  key("key_toggle", "automatic / manual", function() HAND.gearsSwitch("its key") end)
  key("key_view", "in-car view", function() if HAND.viewCan() then HAND.viewSwitch("its key") end end)
  if cfg.ignition then key("key_ignition", "start the engine") end  -- (looked at while there is something to start)
  if cfg.clutch then key("key_clutch", "clutch") end
  -- the pad's: the shift buttons, the clutch, and the pairs (up to three buttons held together, as it takes them)
  local function pad(setting, label)
    local codes = {}
    for b in cfg[setting]:gmatch("[^+%s]+") do if #codes < 3 then codes[#codes + 1] = PAD_VK[b] end end
    claim(setting, label, codes)
  end
  pad("pad_up", "shift up")
  pad("pad_down", "shift down")
  if cfg.clutch then pad("pad_clutch", "clutch") end
  pad("pad_menu", "menu")
  if cfg.view_combo then pad("pad_view", "in-car view") end
  if cfg.toggle_combo then pad("pad_toggle", "automatic / manual") end
end
HAND.bindAll()

-- Whose menu is open (S.viceMenu: another's than this mod's). ViceMenu says "menu_opened" and "menu_closed" of
-- itself. ViceRally says the same two of its own menu, with {by = "vice-rally"} in them, and "vicerally:menu" with
-- {open = true or false}. This mod says its own the same way, as {by = "vice-shift"} and as "viceshift:menu": his
-- list, Dec 24, "Vice Shift's own menu sends no open or closed event, so other mods can't tell when it is open".
-- Two rules, for whoever goes by the last of the two alone (this mod did, up to 1.6.0):
--   * a mod whose menu is still open says "menu_opened" once more when it hears another's "menu_closed", or that a
--     mod was just loaded (ViceRally does, and so does this one). So any "menu_closed" is the end of every menu but
--     those that say so again, and none can be taken for open for ever.
--   * ViceMenu alone doesn't say it again. So with ViceMenu open this mod's "menu_closed" waits for ViceMenu's.
-- The pad's buttons that shut the menu are still down in that moment: it is said to be shut once they are let go, so
-- the press isn't taken for one of the other mod's. Nothing of this is said or asked in a frame of driving.
HAND.MENUS = {open = {}, told = false, owed = false}
function HAND.menuSay(open) pcall(vh.emit, open and "menu_opened" or "menu_closed", {by = "vice-shift"}) end
function HAND.menuTell(open)
  local M = HAND.MENUS
  if M.told == open then return end
  M.told, M.owed = open, false
  pcall(vh.emit, "viceshift:menu", {open = open})
  if open or not M.open.ViceMenu then HAND.menuSay(open) else M.owed = true end
end
-- Once a frame, after the menu: opened, or shut and its buttons let go?
function HAND.menuTold()
  local open = S.menuOpen == true
  if HAND.MENUS.told == open then return end
  if not open and not S.paused then
    local pad = HAS.pad and HAND.pad() or nil
    for b in pairs(pad and HAND.MENU_WORKS or {}) do
      if pad[b] == true then return end
    end
  end
  HAND.menuTell(open)
end
function HAND.menuHeard(v, open)
  local M = HAND.MENUS
  local by = type(v) == "table" and type(v.by) == "string" and v.by or "ViceMenu"
  if by == "vice-shift" then return end
  if open then
    M.open[by] = true
  else
    M.open = by ~= "ViceMenu" and M.open.ViceMenu and {ViceMenu = true} or {}
  end
  S.viceMenu = next(M.open) ~= nil
  if open then return end
  if M.told then
    HAND.menuSay(true)
  elseif M.owed and not M.open.ViceMenu then
    M.owed = false
    HAND.menuSay(false)
  end
end
vh.on("menu_opened", function(_, v) HAND.menuHeard(v, true) end)
vh.on("menu_closed", function(_, v) HAND.menuHeard(v, false) end)
-- (ViceRally leaves its "menu_closed" out while it takes another's menu for open; this one it always says)
vh.on("vicerally:menu", function(_, v)
  if type(v) ~= "table" or v.open ~= false then return end
  HAND.MENUS.open["vice-rally"] = nil
  S.viceMenu = next(HAND.MENUS.open) ~= nil
end)
vh.on("mod_loaded", function() if HAND.MENUS.told then HAND.menuSay(true) end end)
vh.on("viceshift:plugin", function(_, v)
  local first, was = S.plugin ~= true, S.hooked
  local info = type(v) == "table" and v or {}
  S.plugin, S.pluginInfo, S.hooked = true, info, info.hooked == true
  if first then HAND.ONE.dead, HAND.ONE.told = nil, nil end  -- (a plugin just loaded: the drift camera is tried again)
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
    if info.rule == true and info.looks ~= true then  -- (the plugin of Dec 23's first frame-by-frame camera)
      vh.log(TAG .. ": the ViceShift.asi in the game's memory is an older one: looks behind and to the sides are " ..
        "cuts until the game is started again")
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
  pcall(camOff)
  pcall(release, S.car)
  if S.menuOpen then pcall(vh.ui.focus, nil) end
  pcall(HAND.menuTell, false)
  for _, id in ipairs(HAND.BOUND.claims) do pcall(vh.input_release, id) end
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
