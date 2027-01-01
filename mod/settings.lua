-- Every setting of the mod in one place: the values it starts with, what each may be, and which ones the menu keeps.
-- One table (settings.cfg) is shared by the whole mod: every part of it reads it, so nothing
-- is set in two places. It is filled from three layers: the defaults here, then config.lua, then what the
-- player changed in the menu (store.json, "menu").
local M = {}

local TAG = "ViceShift"
M.VERSION = "1.9.0"
-- What the config.lua the mod comes with is told by, kept beside the menu's values: the version, and with it a count
-- that goes up when a test build of that version changes a line the menu may hold a value of
M.SHIPPED = M.VERSION .. "/1"

M.DEFAULTS = {
  -- the whole mod
  mod_on = true, key_menu = "F12", pad_menu = "rb+right", units = "kmh",
  skip_models = {}, bike_models = {}, quad_models = {}, car_models = {}, unknown_models = true,
  -- starting the engine
  ignition = true, key_ignition = "", starter_sound = true, ignition_off = true,
  -- gears
  manual_cars = true, manual_bikes = true, gears = 6, bike_gears = 5, car_gears = false, gears_by_model = {},
  spacing = 0.75, top_speed_scale = 1.0, shift_time = 0.12, lug = true, stall = true, protect_downshift = true,
  rev_match = true, downshift_braking = 7.0, engine_braking = 1.5, low_gear_torque = 1.4, race = false, power = 1.0,
  native_gears = false, hard_limiter = false, clutch = false, clutch_kick = 1.5,
  launch_control = true, launch_boost = 1.6, neutral = false,
  -- drifting and brakes (cars)
  handbrake_assist = true, left_foot_brake = 3.5, brake_strength = 1.0, drift_score = true,
  spawn_point = true, spawn_fix = true,
  -- buttons and keys
  pad_up = "b", pad_down = "x", pad_clutch = "lb", key_clutch = "", key_up = "PAGEUP", key_down = "PAGEDOWN",
  pad_view = "rb+rs", key_view = "", pad_toggle = "rb+lb", key_toggle = "", block_buttons = true,
  limiter_buzz = true, buzz_strength = 3.0, buzz_peak = 180,
  -- the drift camera and the in-car view (cars)
  drift_cam = false, cam_swing = 0.9, cam_lag = 5.0, cam_distance = 5.5, cam_follow_road = true, cam_height = 1.6,
  cam_fit = true, cam_fov = 62.0, cam_reverse = true, put_gun_away = true,
  cam_smooth = 0.45,  -- (every vehicle's cameras: seconds a change of view takes)
  cam_look_speed = 1.0, cam_aim_speed = 1.0,  -- (the right stick with the drift camera: looking round, a weapon out)
  cam_look_invert = false, cam_orbit_tune = {},  -- (config.lua only)
  cam_walls = true,   -- (the drift, bike, boat and wheelie cameras, and the air camera, keep out of the world)
  cam_walls_tune = {},  -- (numbers for that, said to the plugin: for tuning while the game runs. config.lua only)
  cam_arrive_tune = {},  -- (and for the drift camera as it comes in: how long its swing round the car takes)
  -- (the in-car view's are its preset "Inertia": gears.lua, HAND.PRESETS)
  cam_inside = false, neck_slide = true, neck_slide_amount = 0.6, neck_track = false, neck_track_amount = 0.7,
  neck_track_distance = 20, neck_steering = 0, neck_lean = 1, neck_tilt = 1, neck_push = 1, neck_bumps = 1,
  neck_seat_height = 0, neck_seat_forward = 0, neck_slide_speed = 1.5, neck_slide_from = 0.75, neck_track_speed = 1,
  neck_steer_speed = 1, neck_view = 1, neck_hood_height = 0, neck_hood_forward = 0, neck_bumper_height = 0,
  neck_bumper_forward = 0, neck_inertia = 1, neck_smooth = 1,
  neck_tune = {},  -- (numbers for the head by inertia, said to the plugin: for tuning it while the game runs)
  -- the cameras on bikes and in boats
  bike_view = 1, bike_cam_distance = 4.2, bike_cam_height = 1.3,
  bike_neck_tune = {},  -- (numbers for first person on a bike, said to the plugin: gears.lua, HAND.BIKE_NECK)
  boat_view = 1, boat_cam_distance = 5.0, boat_cam_height = 1.2, boat_cam_steady = 70,
  boat_bow_height = 0, boat_bow_forward = 0,
  -- what is shown
  gear_panel = true, panel_style = 1, panel_x = 0.80, panel_y = 0.80, panel_scale = 1.0,
  -- for reports
  perf_log = false,
}

-- ViceDrag's wheelie camera, as ViceDrag says it (beside.lua): no settings of this mod's
M.INNER = {drag_cam = false, drag_cam_angle = 30, drag_cam_distance = 5.5, drag_cam_height = 0.5}

-- What each number may be. The menu's sliders use the same, so opening the menu never changes a value by itself.
M.RANGES = {
  gears = {2, 10}, bike_gears = {2, 10}, spacing = {0.4, 1.2}, top_speed_scale = {0.5, 1.5},
  shift_time = {0, 0.5}, power = {1, 5}, engine_braking = {0, 6}, downshift_braking = {1, 30},
  low_gear_torque = {1, 2.5}, cam_swing = {0, 1}, cam_lag = {1, 12}, cam_distance = {2.5, 12},
  cam_height = {0.5, 4}, cam_fov = {40, 100}, cam_smooth = {0, 1.5},
  cam_look_speed = {0.3, 2.5}, cam_aim_speed = {0.3, 2.5}, clutch_kick = {0, 3}, launch_boost = {1, 3},
  left_foot_brake = {0, 8}, brake_strength = {0.5, 2},
  neck_slide_amount = {0.1, 1}, neck_track_amount = {0.3, 1}, neck_track_distance = {10, 40}, neck_steering = {0, 2},
  neck_lean = {0, 2}, neck_tilt = {0, 2}, neck_push = {0, 2}, neck_bumps = {0, 2}, neck_inertia = {0, 2},
  neck_smooth = {0, 2},
  neck_seat_height = {-0.15, 0.15}, neck_seat_forward = {-0.2, 0.3},
  neck_slide_speed = {0.25, 4}, neck_slide_from = {0, 2}, neck_track_speed = {0.25, 4}, neck_steer_speed = {0.25, 4},
  neck_view = {1, 3}, neck_hood_height = {-0.5, 0.5}, neck_hood_forward = {-1, 1},
  neck_bumper_height = {-0.5, 0.5}, neck_bumper_forward = {-1, 1},
  bike_view = {1, 3}, bike_cam_distance = {2, 10}, bike_cam_height = {0.3, 3},
  boat_view = {1, 4}, boat_cam_distance = {2, 15}, boat_cam_height = {0, 5}, boat_cam_steady = {0, 100},
  boat_bow_height = {-1.5, 1.5}, boat_bow_forward = {-5, 2},
  buzz_strength = {0.25, 3}, buzz_peak = {1, 255},
  panel_x = {0, 0.95}, panel_y = {0, 0.95}, panel_scale = {0.5, 2}, panel_style = {1, 6},
  drag_cam_angle = {-90, 90}, drag_cam_distance = {3, 12}, drag_cam_height = {0, 3},
}
local CHOICES = {units = {kmh = true, mph = true}}
local WHOLE = {"gears", "bike_gears", "panel_style", "neck_view", "bike_view", "boat_view", "boat_cam_steady"}

-- What the menu changes and store.json keeps. Anything else in the store's "menu" is passed over.
M.MENU_KEYS = {}
for k in ([[mod_on units ignition starter_sound ignition_off
  manual_cars manual_bikes gears bike_gears
  car_gears spacing top_speed_scale shift_time lug stall rev_match engine_braking low_gear_torque race clutch
  clutch_kick neutral
  handbrake_assist brake_strength drift_score spawn_fix limiter_buzz buzz_strength
  drift_cam cam_swing cam_lag cam_distance cam_height cam_fit cam_fov cam_reverse cam_inside cam_smooth cam_walls
  cam_look_speed cam_aim_speed
  neck_slide neck_slide_amount neck_track neck_track_amount neck_track_distance neck_steering neck_lean neck_tilt
  neck_push neck_bumps neck_seat_height neck_seat_forward neck_slide_speed neck_slide_from neck_track_speed
  neck_steer_speed neck_view neck_hood_height neck_hood_forward neck_bumper_height neck_bumper_forward
  neck_inertia neck_smooth
  bike_view bike_cam_distance bike_cam_height
  boat_view boat_cam_distance boat_cam_height boat_cam_steady boat_bow_height boat_bow_forward
  gear_panel panel_style
  pad_up pad_down pad_clutch pad_menu pad_view pad_toggle key_up key_down key_clutch key_menu key_view key_toggle
  key_ignition]]):gmatch("%S+") do
  M.MENU_KEYS[k] = true
end

-- The one rumble slider, 0 to 1. Every rumble of the mod's, new ones too, is asked for through this, and
-- none when it is 0.
function M.rumble() return M.cfg.limiter_buzz and math.min(M.cfg.buzz_strength / 3, 1) or 0 end

-- the buttons vh.pad() reads (Options and Share aren't among them), and the numbers the plugin knows them by
M.PAD_READ = {a = true, b = true, x = true, y = true, lb = true, rb = true, ls = true, rs = true, up = true,
  down = true, left = true, right = true}
M.SDL_BUTTON = {a = 0, b = 1, x = 2, y = 3, back = 4, start = 6, ls = 7, rs = 8, lb = 9, rb = 10, up = 11,
  down = 12, left = 13, right = 14}
M.PAD_NAME = {a = "Cross", b = "Circle", x = "Square", y = "Triangle", lb = "L1", rb = "R1", up = "D-pad up",
  down = "D-pad down", left = "D-pad left", right = "D-pad right", start = "Options", back = "Share", ls = "L3",
  rs = "R3"}
-- (an Xbox pad's own words for them; which pad it is the plugin says: C.padKind)
M.XBOX_NAME = {a = "A", b = "B", x = "X", y = "Y", lb = "LB", rb = "RB", ls = "LS", rs = "RS"}

M.cfg = {}
local cfg = M.cfg
M.trouble = nil  -- (config.lua has a mistake: said on the screen once the mod can)

local function accept(k, v, from)
  local d = M.DEFAULTS[k]
  if d == nil then
    vh.log(TAG .. ": " .. from .. ": unknown setting " .. tostring(k) .. " (ignored)")
  elseif type(v) ~= type(d) then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " should be a " .. type(d) .. " (ignored)")
  elseif v ~= v then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " is not a number (ignored)")
  elseif CHOICES[k] and not CHOICES[k][v] then
    vh.log(TAG .. ": " .. from .. ": " .. k .. " can't be \"" .. v .. "\" (ignored)")
  else
    local r = M.RANGES[k]
    if r then v = math.max(r[1], math.min(r[2], v)) end
    cfg[k] = v
    return true
  end
  return false
end

local function menuStore()
  local t = vh.store.get("menu", {})
  return type(t) == "table" and t or {}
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
M.pairInPair = pairInPair

-- The quick buttons, the cameras' and automatic / manual's: the first buttons held, then the last one pressed
-- (gears.lua, HAND.quick). OTHER: the one before. The clutch's button may be the last one: with the others held, a
-- press of it is the quick button's and not the clutch's.
local function quick(key, what, other)
  local function split(text)
    local t, twice, fine = {}, {}, true
    for b in text:gmatch("[^+%s]+") do
      fine = fine and M.PAD_READ[b] == true and not twice[b]
      t[#t + 1], twice[b] = b, true
    end
    return t, fine and #t >= 2
  end
  if cfg[key] == "" then return nil end
  local t, fine = split(cfg[key])
  if not fine then
    vh.log(TAG .. ": " .. key .. " \"" .. cfg[key] .. "\" isn't two or more different pad buttons with + between " ..
      "them (rb+rs, rb+up, ...): back to " .. M.DEFAULTS[key]:gsub("%a+", M.PAD_NAME):gsub("+", " + "))
    cfg[key] = M.DEFAULTS[key]
    t = split(cfg[key])
  end
  -- the button pressed can't be one the mod has other work for: a press of it would do both (the menu's own pair
  -- is held, so a button of it may be this one's too; not its arrow, which core.lua keeps from the game)
  local last, why = t[#t], nil
  if cfg.menu_combo and pairInPair(t, cfg.menu_combo) then why = "its buttons are the menu's (pad_menu)" end
  for _, b in ipairs(cfg.menu_combo or {}) do
    if b == last and (b == "up" or b == "down" or b == "left" or b == "right") then
      why = "its last button is one of the menu's (pad_menu)"
    end
  end
  local reset = split("rb+ls")  -- (ViceRally's, which may run beside this mod)
  if #reset >= 2 and pairInPair(t, reset) then why = "its buttons are a rally stage's (ViceRally)" end
  if last == cfg.pad_up or last == cfg.pad_down then why = "its last button is a shift button" end
  if other and pairInPair(t, other) then why = "its buttons are the cameras' (pad_view)" end
  if other and last == other.last then why = "its last button is the cameras' (pad_view)" end
  if cfg.spawn_point and (last == "up" or last == "down") then
    for i = 1, #t - 1 do
      if t[i] == "lb" then why = "L1 with that arrow is the spawn point's" end
    end
  end
  if why then
    vh.log(TAG .. ": " .. key .. " \"" .. cfg[key] .. "\": " .. why .. ": no quick button for " .. what)
    return nil
  end
  t.last, t.bit = last, 1 << M.SDL_BUTTON[last]
  return t
end

-- The buttons: a name that isn't one, or one button with two jobs, goes back to what the mod comes with. What the
-- rest of the mod reads is made here: menu_combo, view_combo and toggle_combo (nil: none).
-- Run as the settings are loaded, and again when the menu has changed a button.
local function checkButtons()
  for _, k in ipairs({"pad_up", "pad_down", "pad_clutch"}) do
    if cfg[k] ~= "" and not M.PAD_READ[cfg[k]] then
      vh.log(TAG .. ": " .. k .. " \"" .. cfg[k] .. "\" isn't a pad button name (b, x, y, a, lb, rb, up, ...)")
      cfg[k] = M.DEFAULTS[k]
    end
  end
  if cfg.pad_up ~= "" and cfg.pad_up == cfg.pad_down then
    vh.log(TAG .. ": pad_up and pad_down are the same button: back to Circle and Square")
    cfg.pad_up, cfg.pad_down = M.DEFAULTS.pad_up, M.DEFAULTS.pad_down
  end
  if cfg.pad_clutch ~= "" and (cfg.pad_clutch == cfg.pad_up or cfg.pad_clutch == cfg.pad_down) then
    vh.log(TAG .. ": pad_clutch is a shift button too: no clutch button")
    cfg.pad_clutch = ""
  end
  -- the menu's buttons on the pad: two or more, held together
  local combo, good = {}, true
  for b in cfg.pad_menu:gmatch("[^+%s]+") do
    combo[#combo + 1] = b
    good = good and M.PAD_READ[b] == true
  end
  if cfg.pad_menu ~= "" and not (good and #combo >= 2) then
    vh.log(TAG .. ": pad_menu \"" .. cfg.pad_menu .. "\" isn't two or more pad buttons with + between them " ..
      "(rb+up, ls+rs, ...): back to R1 + D-pad right")
    cfg.pad_menu, combo = M.DEFAULTS.pad_menu, {"rb", "right"}
  end
  cfg.menu_combo = cfg.pad_menu ~= "" and combo or nil
  cfg.view_combo = quick("pad_view", "the cameras")
  cfg.toggle_combo = quick("pad_toggle", "automatic / manual", cfg.view_combo)
  -- R3 shifts or is the clutch: then it is no look behind (gears.lua, HAND.lookTick)
  cfg.rs_shifts = cfg.pad_up == "rs" or cfg.pad_down == "rs" or cfg.pad_clutch == "rs"
end
M.check = checkButtons

-- What config.lua says of each setting, as a text ("-" below: no line for it), and beside a value the menu keeps (T:
-- the store's "menu") what it said then: so a line edited later is told, and wins.
local lines = {}
local function lineText(v)
  local ty = type(v)
  if ty == "number" then return "n:" .. string.format("%.14g", v) end
  if ty == "boolean" or ty == "string" then return ty:sub(1, 1) .. ":" .. tostring(v) end
  return "?:" .. ty
end
local function noteLine(t, key)
  if type(t._file) ~= "table" then t._file = {} end
  t._file[key], t._version = lines[key] or "-", M.SHIPPED
end

-- The menu's values, over the file's. Of a setting whose line in config.lua was edited since the menu kept a value,
-- the menu's is let go, and the log and a note say so. Nothing is taken for an edit on the first run of a version: an
-- update's zip brings its own config.lua. (Nor on the first run of a test build that changed such lines: SHIPPED.)
local function menuOver()
  local menu = menuStore()
  local fresh = type(menu._file) ~= "table" or menu._version ~= M.SHIPPED
  local was, wrote, won = fresh and {} or menu._file, false, {}
  for k in pairs(M.MENU_KEYS) do
    local v = menu[k]
    if v ~= nil then
      local line = lines[k] or "-"
      if was[k] == nil then
        was[k], wrote = line, true
      elseif was[k] ~= line then
        local function says(l) return l:sub(3) == "" and "nothing" or l:sub(3) end
        vh.log(string.format("%s: config.lua's %s was changed since the menu set it (it says %s now, %s then): the " ..
          "file's value is used, and the menu's (%s) is let go", TAG, k, says(line), says(was[k]), tostring(v)))
        menu[k], was[k], wrote, v = nil, nil, true, nil
        won[#won + 1] = k
      end
      if v ~= nil then accept(k, v, "menu") end
    end
  end
  if wrote then
    menu._file, menu._version = was, M.SHIPPED
    vh.store.set("menu", menu)
  end
  if #won > 0 then
    table.sort(won)
    M.trouble = M.trouble or TAG .. ": config.lua's new " .. table.concat(won, ", ", 1, math.min(#won, 3)) ..
      (#won > 3 and " and " .. (#won - 3) .. " more" or "") .. (#won > 1 and " are used" or " is used")
  end
end

function M.load()
  for k in pairs(cfg) do cfg[k] = nil end
  for _, t in ipairs({M.INNER, M.DEFAULTS}) do for k, v in pairs(t) do cfg[k] = v end end
  lines = {}
  local text = vh.read_file("config.lua")
  if text then
    local chunk, err = load(text, "=config.lua", "t", {math = math})
    local ok, t = false, err
    if chunk then ok, t = pcall(chunk) end
    if ok and type(t) == "table" then
      for k, v in pairs(t) do
        accept(k, v, "config.lua")
        lines[k] = lineText(v)
      end
    else
      M.trouble = TAG .. ": config.lua has a mistake, using the defaults"
      vh.log(TAG .. ": config.lua: " .. tostring(t))
    end
  end
  menuOver()
  for _, k in ipairs(WHOLE) do cfg[k] = math.floor(cfg[k] + 0.5) end
  checkButtons()
end

-- A setting changed in the menu: in force at once, and kept. Says whether it changed anything.
M.watchers = {}  -- functions told of every change: (key, value)
function M.keep(key, value)
  if cfg[key] == value then return false end
  cfg[key] = value
  local t = menuStore()
  t[key] = value
  noteLine(t, key)
  vh.store.set("menu", t)
  for _, f in ipairs(M.watchers) do f(key, value) end
  return true
end
-- Several at once (a preset), nobody told
function M.keepAll(values)
  local t = menuStore()
  for k, v in pairs(values) do
    cfg[k], t[k] = v, v
    noteLine(t, k)
  end
  vh.store.set("menu", t)
end

-- The settings as they are, to be put back (closing the menu with the pad's buttons moves the row under the cursor)
function M.snapshot()
  local c = {}
  for k, v in pairs(cfg) do if type(v) ~= "table" then c[k] = v end end
  local menu = {}
  for k, v in pairs(menuStore()) do menu[k] = v end
  if type(menu._file) == "table" then
    local file = {}
    for k, v in pairs(menu._file) do file[k] = v end
    menu._file = file
  end
  return {cfg = c, menu = menu, presets = vh.store.get("presets", nil)}
end
function M.restore(was)
  local moved = false
  for k, v in pairs(was.cfg) do
    if cfg[k] ~= v then cfg[k], moved = v, true end
  end
  if not moved then return false end
  vh.store.set("menu", was.menu)
  if was.presets == nil then vh.store.delete("presets") else vh.store.set("presets", was.presets) end
  return true
end
-- These settings back to config.lua's: the menu's values for them are let go
function M.forget(keys)
  local t = menuStore()
  for _, k in ipairs(keys) do
    t[k] = nil
    if type(t._file) == "table" then t._file[k] = nil end
  end
  vh.store.set("menu", t)
  M.load()
end
function M.reset()
  vh.store.delete("menu")
  vh.store.delete("presets")
  M.load()
end

-- What ViceShift up to 1.7.0 kept, under the names used here (done once: the old names are taken away)
local OLD_NAMES = {enabled = {"manual_cars", "manual_bikes"}, hud = {"gear_panel"}, hud_style = {"panel_style"}}
local function carryOver()
  local t, moved = menuStore(), false
  for was, names in pairs(OLD_NAMES) do
    if t[was] ~= nil then
      for _, name in ipairs(names) do if t[name] == nil then t[name] = t[was] end end
      t[was], moved = nil, true
    end
  end
  if moved then
    vh.store.set("menu", t)
    vh.log(TAG .. ": the settings of the older ViceShift are taken over")
  end
end

carryOver()
M.load()
return M
