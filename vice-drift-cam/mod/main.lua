-- Vice Drift Cam: a drift chase camera and an in-car view for GTA VI story mode, and nothing else.
-- They are the cameras of Vice Shift 1.7.0 (https://github.com/Claus-GS/ViceShift, MIT licence), number for number,
-- without its gearbox. Why the numbers are what they are: that repository's docs/HOW-IT-WORKS.md.
--
-- A ViceHook Lua mod with a small native plugin beside it, ViceDriftCam.asi, which places the game's own cameras on
-- every frame the game draws. This side says which camera is wanted, the settings, and the looks. It never touches how
-- a car drives.
--
-- D-pad up held for about half a second while driving goes to the next camera: the game's own, the drift chase camera,
-- the in-car view. A tap of it is the game's (the phone). The plugin tells the two apart (upButton there).

local VERSION = "1.0.0"
local TAG = "Vice Drift Cam"
local MENU = "Vice Drift Cam " .. VERSION  -- the in-game window's title

-- ---- settings ------------------------------------------------------------------------------------------------------

local DEFAULTS = {
  camera = "chase",          -- "game", "chase" or "inside": what D-pad up and the menu's Camera row change
  dpad_up = true,            -- D-pad up held while driving goes to the next camera
  key_next = "F11",          -- a key for the same; "" for none
  key_menu = "F12",
  pad_menu = "rb+right",     -- these pad buttons held together for half a second open and close the menu; "" for none
  -- the drift chase camera
  cam_swing = 0.9,           -- how far the camera follows the slide instead of the car's nose (0 to 1)
  cam_lag = 5.0,             -- how quickly it swings round: lower is lazier
  cam_distance = 5.5,        -- metres behind
  cam_follow_road = true,    -- config only: on a hill the camera keeps its height over the road (false: level)
  cam_height = 1.6,          -- metres up, the same above the road on low and high cars
  cam_fov = 62.0,            -- field of view, degrees
  cam_reverse = true,        -- the view swings round while the car is backed up on purpose
  -- the in-car view: NeckFX's options, with its values
  neck_slide = true, neck_slide_amount = 0.5, neck_slide_speed = 1, neck_slide_from = 1,
  neck_track = true, neck_track_amount = 0.7, neck_track_speed = 1,
  neck_track_distance = 20,  -- metres ahead
  neck_steering = 0.7, neck_steer_speed = 1,                    -- with track following off
  neck_lean = 1, neck_tilt = 1, neck_push = 1, neck_bumps = 1,  -- shares of NeckFX's own movement
  neck_view = 1,             -- 1 the driver's seat, 2 over the hood, 3 ahead of the bumper; the places below in metres
  neck_seat_height = 0, neck_seat_forward = 0,
  neck_hood_height = 0, neck_hood_forward = 0, neck_bumper_height = 0, neck_bumper_forward = 0,
  perf_log = false,          -- a line in ViceHook.log every 10 s of driving: the frame rate and the mod's own time
}

-- Allowed ranges. The menu's sliders use the same, so opening the menu never changes a value by itself.
local RANGES = {
  cam_swing = {0, 1}, cam_lag = {1, 12}, cam_distance = {2.5, 12}, cam_height = {0.5, 4}, cam_fov = {40, 100},
  neck_slide_amount = {0.1, 1}, neck_track_amount = {0.3, 1}, neck_track_distance = {10, 40}, neck_steering = {0, 2},
  neck_lean = {0, 2}, neck_tilt = {0, 2}, neck_push = {0, 2}, neck_bumps = {0, 2},
  neck_seat_height = {-0.15, 0.15}, neck_seat_forward = {-0.2, 0.3},
  neck_slide_speed = {0.25, 4}, neck_slide_from = {0, 2}, neck_track_speed = {0.25, 4}, neck_steer_speed = {0.25, 4},
  neck_view = {1, 3}, neck_hood_height = {-0.5, 0.5}, neck_hood_forward = {-1, 1},
  neck_bumper_height = {-0.5, 0.5}, neck_bumper_forward = {-1, 1},
}
local CHOICES = {camera = {game = true, chase = true, inside = true}}

-- What the menu changes, kept with vh.store on top of config.lua's values: all but the keys and buttons
local MENU_KEYS = {}
for k in pairs(DEFAULTS) do MENU_KEYS[k] = true end
for _, k in ipairs({"dpad_up", "key_next", "key_menu", "pad_menu", "cam_follow_road", "perf_log"}) do
  MENU_KEYS[k] = nil
end

-- SDL_GamepadButton numbers, for the plugin (which buttons to keep from the game), and winuser.h's VK_GAMEPAD_*
-- codes, for vh.input_claim. The names are those vh.pad() reads.
local SDL_BUTTON = {a = 0, b = 1, x = 2, y = 3, ls = 7, rs = 8, lb = 9, rb = 10, up = 11, down = 12, left = 13,
  right = 14}
local PAD_VK = {a = 0xC3, b = 0xC4, x = 0xC5, y = 0xC6, rb = 0xC7, lb = 0xC8, up = 0xCB, down = 0xCC, left = 0xCD,
  right = 0xCE, ls = 0xD1, rs = 0xD2}

-- Takes one setting, from the file or the menu's store, if it is one and makes sense.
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

-- What is made from the settings: which camera, in the words the rest of the file goes by, and the menu's buttons.
-- (The chase camera is on under the in-car view too: it shows where that can't, on a motorbike for one.)
local function derive(cfg)
  cfg.drift_cam, cfg.cam_inside = cfg.camera ~= "game", cfg.camera == "inside"
  local combo, good = {}, true
  for b in cfg.pad_menu:gmatch("[^+%s]+") do
    combo[#combo + 1] = b
    good = good and SDL_BUTTON[b] ~= nil
  end
  if cfg.pad_menu ~= "" and not (good and #combo >= 2) then
    vh.log(TAG .. ": pad_menu \"" .. cfg.pad_menu .. "\" isn't two or more pad buttons with + between them " ..
      "(rb+right, ls+rs, ...): back to R1 + D-pad right")
    cfg.pad_menu, combo = DEFAULTS.pad_menu, {"rb", "right"}
  end
  cfg.menu_combo = cfg.pad_menu ~= "" and combo or nil
end

-- config.lua's values with the menu's over them. Beside its values the menu keeps what config.lua said of each at the
-- time (_file): a line edited since wins over the menu's older value, and that one is let go.
local function loadConfig()
  local cfg = {}
  for k, v in pairs(DEFAULTS) do cfg[k] = v end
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
  derive(cfg)
  return cfg
end

local cfg = loadConfig()

-- ---- vehicles ------------------------------------------------------------------------------------------------------

local function set(list)
  local s = {}
  for _, n in ipairs(list) do s[n] = true end
  return s
end

-- By their spawn-list names (GTA VI 1.0.2.1). No in-car view on two wheels or a quad; no camera of the mod's on boats,
-- aircraft and trains.
local BICYCLES = set({"aphid", "bmx", "cruiser", "crusher", "eboost", "erode", "lombike", "mobilityscooter", "nimbe",
  "scorcher", "tribike", "wheelchair"})
local NOT_DRIVEN = set({
  "cretacean", "fortune", "hemming", "inflatableflamingo", "inflatabletowring", "kayak", "marquis", "bombora",
  "dinghy", "lurepredator", "skivvy", "tao", "blade500", "clarion", "nepa", "rhode", "speeder700gt", "squalo", "azure",
  "seashark", "sedna", "airgator", "seacab", "flatdeck", "pontoon", "calder", "dibnah", "seaenchantress", "shasa",
  "torlan", "yakuruna",
  "216cstreamer", "buzzard", "dodo", "duster", "duster2", "dzy", "dzy200", "dzy80", "jet", "jet2", "mallard",
  "mammatus", "maverick", "nimbus", "seasparrow", "shamal", "supervolito", "swift", "volatus",
  "airmule", "freight", "freightcar", "freightgrain", "metromule", "metrotrain2", "tankercar", "train", "traincar2",
})
local QUADS = set({"blast", "blazer", "blazer2", "blazer3", "blazer4", "blazer5", "verus"})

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

-- A native whose failure only matters to the caller.
local function call(name, ...)
  local ok, r = pcall(vh.native, name, ...)
  return ok, r
end

local INPUT_BRAKE = vh.joaat("INPUT_VEH_BRAKE")

-- ---- state ---------------------------------------------------------------------------------------------------------

local S = {
  car = nil, ready = false, camOk = false, twoWheels = false, name = nil, speed = 0, onWheels = true, tvx = 0, tvy = 0,
  prevPos = nil, lastNow = nil, frames = 0, faded = false,
  clock = nil, frameMs = 1000 / 60, clockBy = 1, clockSaid = 0,  -- the frame clock (frameClock)
  clockSums = {n = 0, ticks = 0, ft = 0, ftN = 0, gm = 0, gmN = 0},
  viceMenu = false, menuOpen = false, failed = false, paused = false,
  plugin = nil, hooked = false, sentHide = 0, sentUp = 0, sentAt = 0, arrowHide = 0,
  gameplayKnown = nil, camWait = nil, gameTime = nil, gameTimeAt = 0, gameTimeMoves = 0,
  phoneAside = false, phoneSaid = false,
  aside = nil, stoodSince = nil, fadedAt = nil, inside = false, insideAt = nil,  -- standAside
}
local HAS = {
  phone = vh.has("phone.is_open"), pad = vh.has("pad"), ui = vh.has("ui.window"), perf = vh.has("perf"),
  claim = vh.has("input_claim"), game_time = vh.has("game_time"), key_down = vh.has("key_down"),
  tint = vh.has("ui.push_color"), styled = vh.has("text_style") and vh.has("draw.text_styled"),
}

local function clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- The cameras' numbers and functions
local CAM = {}
CAM.MOTORBIKES = set({"akuma", "alvinov1", "avarus", "bagger", "bati", "bati2", "bf400", "carbonrs", "chimera",
  "cliffhanger", "daemon", "daemon2", "defiler", "diablous", "diablous2", "double", "enduro", "esskey", "faggio",
  "faggio2", "faggio3", "fcr", "fcr2", "gargoyle", "hakuchou", "hakuchou2", "hexer", "innovation", "lectro",
  "manchez", "manchez2", "manchez3", "nemesis", "nightblade", "nightblade2", "pcj", "powersurge", "pulsebike",
  "ragno", "ratbike", "reever", "rrocket", "ruffian", "sanchez", "sanchez2", "sanctus", "sfb1000", "shinobi",
  "shotaro", "sovereign", "sovereign107", "stryder", "thrust", "vader", "vindicator", "vortex", "wolfsbane",
  "zombiea", "zombieb"})

-- What the plugin is told of the pad: the buttons to keep from the game (HIDE), and whether D-pad up is the camera's
-- button when it is held (UP). On every change, and five times a second while there is anything to say: the plugin
-- gives every button back after 0.4 s of silence.
local function sendState(now, hide, up)
  if hide ~= S.sentHide or up ~= S.sentUp or ((hide ~= 0 or up ~= 0) and now - S.sentAt >= 200) then
    vh.emit("vicedriftcam:state", {hide = hide, up = up})
    S.sentHide, S.sentUp, S.sentAt = hide, up, now
  end
end

-- While the menu is open, the buttons that work it and the other face buttons are kept from the game.
local MENU_HIDE = 0
for _, b in ipairs({"up", "down", "left", "right", "a", "b", "x", "y"}) do
  MENU_HIDE = MENU_HIDE | (1 << SDL_BUTTON[b])
end

-- ---- the chase camera ----------------------------------------------------------------------------------------------

-- Ends the chase camera: the plugin eases the view back to the game's own. The swing starts anew with the next one.
local function camOff()
  S.swing, S.easedAim, S.prevNose, S.snap, S.lookS = nil, nil, nil, nil, nil
  if S.one then
    S.one = nil
    pcall(vh.emit, "vicedriftcam:chase", {on = 0})
  end
end

-- The camera's height is kept above the road, the same on every car: the car's ride height is measured on its wheels
-- under 8 m/s, the median of sixty frames to the nearest 5 cm, and remembered for each model. It never follows the
-- body's bounce.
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

-- The view's rule. The plugin works it out on every frame drawn (plugin/chasefx.h, number for number); it is worked
-- out here as well, for the plugin's to begin from. The swing is never further behind its aim than FAR, or past half a
-- turn it would go round the other way.
CAM.FAR = math.rad(120)

-- A critically damped spring on an angle, solved exactly, so a long frame can't make it overshoot: at Y with speed V,
-- pulled towards TARGET for DT seconds at stiffness K.
local function spring(y, v, target, k, dt)
  local x = wrap(y - target)
  local e = math.exp(-k * dt)
  local c = v + k * x
  return wrap(target + (x + c * dt) * e), (v - k * c * dt) * e
end

-- At drift speeds the aim is eased into the spring, a lag of 1 / EASE_AIM seconds: a swing starts and ends softly.
CAM.EASE_AIM = 8

-- The road's slope (S.grade: its rise for each metre east and north), learnt from how much the car climbs as it goes,
-- not from how it leans: the camera's height goes with it. Corrected along the way driven over about GRADE_LEN metres,
-- no quicker than GRADE_RATE (GRADE_FAST above 30 m/s, so dips don't move the view); across it, forgotten over
-- GRADE_FADE.
local GRADE_LEN, GRADE_RATE, GRADE_FADE = 4, 3, 30  -- metres, a second, metres
CAM.GRADE_FAST = 1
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
  local far = 5 + (S.speed or 0) * 1.0
  if not S.onWheels or d2 > far * far then  -- in the air, or put somewhere else: nothing to learn from that step
    G.at, G.t = {x = pos.x, y = pos.y, z = pos.z}, 0
    if d2 > far * far then G.x, G.y = 0, 0 end
    return
  end
  if d2 < 0.01 then return end  -- a tenth of a metre at a time
  local d = math.sqrt(d2)
  local rate = GRADE_RATE + (CAM.GRADE_FAST - GRADE_RATE) * clamp(((S.speed or 0) - 20) / 10, 0, 1)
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

-- Where the camera looks along: from the car's nose towards its travel (VX, VY), so behind where the car is going in a
-- slide. It fades in with speed and out as the car turns past sideways, so the aim never jumps. Also returns the
-- slide's angle and the share of the nose's turning the aim turns with.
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

-- The camera holds still while the aim stays within DEAD of where it last rested: a wobble or a lane change moves the
-- car in the picture and no camera. Past that it goes with the aim, making up the angle over DEAD_IN seconds. It rests
-- again once the car has settled and the aim has kept to one direction for DEAD_STILL seconds; resting a little off
-- behind a car that goes straight, it goes back behind it the same soft way (DEAD_STRAIGHT, DEAD_OFF).
CAM.DEAD, CAM.DEAD_IN, CAM.DEAD_STILL, CAM.DEAD_QUIET = math.rad(8), 0.8, 0.7, math.rad(2.5)
CAM.DEAD_TURN = math.rad(8)  -- a second: the nose turning faster than this, the car hasn't settled
CAM.DEAD_SLIDE = math.rad(6)  -- nor has it while it slides by more than this
CAM.SIDE, CAM.SIDE_IN, CAM.SIDE_OUT = math.rad(90), 0.6, 0.35  -- the side look: its angle, and the stick past
-- Seconds a look to a side, and the view behind (R3, or backing up), take to swing round.
CAM.LOOK_S, CAM.BACK_S = 0.3, 0.5
CAM.DEAD_STRAIGHT, CAM.DEAD_OFF = math.rad(1), math.rad(1)
function CAM.dead(aim, rate, dt, settled)
  if not S.one or not S.holdAt then
    S.holdAt, S.holdT, S.holdRef, S.holdStill = aim, nil, aim, 0
  end
  if not S.holdT then
    local off = wrap(aim - S.holdAt)
    if math.abs(off) <= CAM.DEAD then
      if not settled or math.abs(off) <= CAM.DEAD_OFF or math.abs(wrap(aim - S.holdRef)) > CAM.DEAD_STRAIGHT then
        S.holdRef, S.holdStill = aim, 0
        return S.holdAt, 0
      end
      S.holdStill = S.holdStill + dt
      if S.holdStill < CAM.DEAD_STILL then return S.holdAt, 0 end
    end
    S.holdT, S.holdOff, S.holdRef, S.holdStill = 0, off, aim, 0
  end
  S.holdT = S.holdT + dt
  if not settled or math.abs(wrap(aim - S.holdRef)) > CAM.DEAD_QUIET then
    S.holdRef, S.holdStill = aim, 0
  else
    S.holdStill = S.holdStill + dt
  end
  local u = clamp(S.holdT / CAM.DEAD_IN, 0, 1)
  if u >= 1 and S.holdStill >= CAM.DEAD_STILL then
    S.holdAt, S.holdT = aim, nil
    return aim, 0
  end
  return wrap(aim - S.holdOff * (1 - u * u * (3 - 2 * u))), rate + S.holdOff * 6 * u * (1 - u) / CAM.DEAD_IN
end

-- May the chase camera start now? Not while another camera shows (a cutscene's), when the game says so.
local function camAllowed(now)
  if S.camWait and now < S.camWait then return false end
  if S.gameplayKnown then
    local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
    if ok and g == false then S.camWait = now + 100 return false end  -- asked again soon: back as soon as it can
  elseif S.gameplayKnown == nil then
    local ok, g = call("CAM::IS_GAMEPLAY_CAM_RENDERING")
    if ok and g == false and not S.askedOut then
      S.askSince = S.askSince or now
      if now - S.askSince < 1500 then
        S.camWait = now + 50
        return false
      end
    end
    S.askedOut = S.askSince ~= nil
  end
  S.camWait = nil
  return true
end

-- ---- the in-car view -----------------------------------------------------------------------------------------------

-- All of the movement is the plugin's: it puts the game in first person and moves the game's own camera on every frame
-- drawn. This side says when it is wanted, whether the head may turn, and the options, five times a second; the plugin
-- gives the view back when it hears nothing for a second. Where it can't, the chase camera shows and the log says why.
-- The views: the menu's name, the settings that move each, the plugin's number for it.
CAM.VIEWS = {{"Driver's seat", "neck_seat_height", "neck_seat_forward", 0},
  {"Hood", "neck_hood_height", "neck_hood_forward", 1}, {"Bumper", "neck_bumper_height", "neck_bumper_forward", 2}}
-- Ready-made settings, from the calmest to the keenest: PRESET_KEYS says which value is which. Standard is NeckFX's
-- own.
CAM.PRESET_KEYS = {"neck_slide", "neck_slide_amount", "neck_slide_speed", "neck_slide_from", "neck_track",
  "neck_track_amount", "neck_track_speed", "neck_track_distance", "neck_steering", "neck_steer_speed", "neck_lean",
  "neck_tilt", "neck_push", "neck_bumps"}
CAM.PRESETS = {
  {"Steady",        false, 0.5, 1, 1,     false, 0.7, 1, 20,     0, 1,      0, 0, 0, 0},
  {"Race",          true, 0.3, 1, 1.5,    true, 0.5, 1, 20,      0.7, 1,    0.5, 0.25, 0.5, 0.5},
  {"Standard",      true, 0.5, 1, 1,      true, 0.7, 1, 20,      0.7, 1,    1, 1, 1, 1},
  {"Rally",         true, 0.6, 1.5, 0.75, true, 0.6, 1.5, 15,    0.7, 1,    0.75, 0.5, 0.75, 1.5},
  {"Drift",         true, 0.8, 2.5, 0.5,  false, 0.7, 1, 20,     1, 1.5,    1, 0.75, 1, 1},
  {"Drift, sharp",  true, 1, 4, 0,        false, 0.7, 1, 20,     1.2, 2,    1, 1, 1, 1},
}
CAM.PRESET_TIPS = {
  {"Preset: Steady", "A fixed view: nothing turns or moves"},
  {"Preset: Race", "Calm: a little look into the bend, little movement"},
  {"Preset: Standard", "NeckFX's own values"},
  {"Preset: Rally", "Quicker, looks into slides and bends, more bumps"},
  {"Preset: Drift, sharp", "The fastest and furthest look into a slide"},
  {"Preset: Drift", "Follows the slide fast and far, and the wheels"},
  {"Reset presets", "Every preset back to its built-in values"},
  {"Sure? Press again", "Your own preset values will be lost"},
}
-- Each preset keeps what the player changed in it: SEL is the chosen one, OWN[its name] the values that differ from
-- the built-in ones, in the store under "presets".
CAM.PRE = {own = {}, sel = 3, SURE = 3000}
CAM.PRESET_KEY = {}
for k, key in ipairs(CAM.PRESET_KEYS) do CAM.PRESET_KEY[key] = k end
function CAM.presetSame(a, b)
  if type(b) == "boolean" then return a == b end
  return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.004
end

function CAM.presetValue(i, k)
  local p = CAM.PRESETS[i]
  local own = CAM.PRE.own[p[1]]
  if own and own[CAM.PRESET_KEYS[k]] ~= nil then return own[CAM.PRESET_KEYS[k]] end
  return p[k + 1]
end

function CAM.presetSave()
  local own, any = {}, false
  for name, t in pairs(CAM.PRE.own) do own[name], any = t, true end
  vh.store.set("presets", {sel = CAM.PRESETS[CAM.PRE.sel][1], own = any and own or nil})
end

function CAM.presetOwn()
  local P = CAM.PRE
  local p = CAM.PRESETS[P.sel]
  local mine, any, was = {}, false, P.own[p[1]]
  local changed = false
  for k, key in ipairs(CAM.PRESET_KEYS) do
    if not CAM.presetSame(cfg[key], p[k + 1]) then mine[key], any = cfg[key], true end
    if (was and was[key]) ~= mine[key] then changed = true end
  end
  P.own[p[1]] = any and mine or nil
  if changed then CAM.presetSave() end
  return changed
end

-- At the start and after a reset: what is kept, read with care, and the chosen preset; none chosen yet, the nearest
-- one.
function CAM.presetLoad()
  local P = CAM.PRE
  P.own, P.sel, P.sure = {}, nil, nil
  local t = vh.store.get("presets", nil)
  for i, p in ipairs(CAM.PRESETS) do
    if type(t) == "table" and t.sel == p[1] then P.sel = i end
    local o = type(t) == "table" and type(t.own) == "table" and t.own[p[1]]
    if type(o) == "table" then
      local mine = {}
      for k, key in ipairs(CAM.PRESET_KEYS) do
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
    for i, p in ipairs(CAM.PRESETS) do
      local n = 0
      for k, key in ipairs(CAM.PRESET_KEYS) do
        if not CAM.presetSame(cfg[key], p[k + 1]) then n = n + 1 end
      end
      if not least or n < least then P.sel, least = i, n end
    end
  end
  CAM.presetOwn()
end

-- Beside a value the menu keeps: what config.lua says of that setting now (loadConfig).
function CAM.menuLine(t, key)
  if type(t._file) ~= "table" then t._file = {} end
  t._file[key], t._version = cfg.file_lines[key] or "-", VERSION
end

function CAM.presetSet(i)
  if not CAM.PRESETS[i] then return end
  CAM.PRE.sel = i
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  for k, key in ipairs(CAM.PRESET_KEYS) do
    local v = CAM.presetValue(i, k)
    cfg[key], t[key] = v, v
    CAM.menuLine(t, key)
  end
  vh.store.set("menu", t)
  CAM.presetSave()
end

function CAM.presetReset()
  CAM.PRE.own, CAM.PRE.sure = {}, nil
  CAM.presetSet(CAM.PRE.sel)
end

CAM.presetLoad()
-- leftAt: the view was given back then, and the plugin hasn't said yet that the game is in third person again.
CAM.IN = {WAIT = 4000, LEAVE = 1000}
function CAM.insideTick(now)
  local I = CAM.IN
  if not I.want then
    if I.since then
      I.since = nil
      vh.emit("vicedriftcam:neck", {["in"] = 0, look = 0})
    end
    return
  end
  if not I.since then I.since, I.sentAt, I.goodAt, I.ok, I.first, I.why = now, nil, nil, nil, nil, nil end
  local look = 1
  if CAM.phoneOpen() then
    look = 0
  else
    local pad = HAS.pad and CAM.pad() or nil
    if not pad or pad.rb == true or pad.lb == true then
      local player = try("PLAYER::GET_PLAYER_INDEX")
      if player and try("PLAYER::IS_PLAYER_FREE_AIMING", player) == true then look = 0 end
    end
  end
  if look ~= I.look or not I.sentAt or now - I.sentAt >= 200 then
    I.look, I.sentAt = look, now
    local view = CAM.VIEWS[cfg.neck_view] or CAM.VIEWS[1]
    vh.emit("vicedriftcam:neck", {["in"] = 1, look = look, slide = cfg.neck_slide and cfg.neck_slide_amount or 0,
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
      (not S.plugin and "ViceDriftCam.asi is missing") or
      "ViceDriftCam.asi doesn't answer"
    vh.log(TAG .. ": the in-car view isn't there: " .. I.told)
    vh.notify(TAG .. ": no in-car view: " .. I.told)
  end
end

-- Is the view the in-car one now, or about to be, so that the chase camera keeps out of the way?
function CAM.inside(now)
  local I = CAM.IN
  if I.leftAt then
    if now >= I.leftAt and now - I.leftAt < I.LEAVE then return true end
    I.leftAt = nil
  end
  return I.want and I.since ~= nil and I.ok == true and (I.first or now - (I.goodAt or I.since) < I.WAIT)
end

-- ---- the chase camera on each frame --------------------------------------------------------------------------------

-- The chase camera is the game's own third-person camera, placed by the plugin on every frame drawn. This side sends
-- it the numbers and the looks on each of its own frames and is answered twice a second. An answer is waited for WAIT
-- ms, anew after a gap of GAP ms in which this side wasn't run (a pause).
CAM.ONE = {WAIT = 2000, GAP = 400}
function CAM.oneOk() return S.plugin == true end
-- Why the camera isn't placed: in a few words for the menu, and in full for the log.
function CAM.oneWhy()
  local O = CAM.ONE
  if S.plugin == nil then return nil end  -- (ViceDriftCam.asi is still being asked for)
  if S.plugin == false then return "needs ViceDriftCam.asi", "ViceDriftCam.asi is missing" end
  if O.dead then return "not on this game", O.dead end
  if O.cant then return "not placed, see the log", O.cant end
end

-- SW: this side's swing (its yaw and turning speed). SNAP: a held look's angle, or nil.
function CAM.one(now, sw, snap)
  local O = CAM.ONE
  if not CAM.oneOk() or O.dead then
    if S.one then camOff() end
    local _, why = CAM.oneWhy()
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
      vh.log(TAG .. ": the drift camera is the game's own camera, placed by ViceDriftCam.asi on every frame drawn, " ..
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
  m.looks = S.lookS or CAM.LOOK_S  -- (seconds the view takes to swing round to a look, or back from it)
  m.dist, m.height, m.aim, m.fov = cfg.cam_distance, camH(), aimAt().z, cfg.cam_fov
  m.gx, m.gy, m.tvx, m.tvy = G and G.x or 0, G and G.y or 0, S.tvx or 0, S.tvy or 0
  m.swing, m.lag, m.ease, m.far = cfg.cam_swing, cfg.cam_lag, CAM.EASE_AIM, CAM.FAR
  m.dead, m.din, m.still, m.quiet = CAM.DEAD, CAM.DEAD_IN, CAM.DEAD_STILL, CAM.DEAD_QUIET
  m.turn, m.dslide, m.straight, m.doff = CAM.DEAD_TURN, CAM.DEAD_SLIDE, CAM.DEAD_STRAIGHT, CAM.DEAD_OFF
  vh.emit("vicedriftcam:chase", m)
  if O.why then
    O.dead = O.why
    camOff()
    return
  end
  local why
  if now - O.since >= O.WAIT then
    if not O.heard or now - O.heard > 1500 then
      why = "ViceDriftCam.asi doesn't answer"
    elseif O.idle >= 4 then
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

-- The chase camera on this side: whether it may show, the looks, this side's swing, and the word to the plugin. It
-- stands aside for the phone and for the game's wheel (L1 held).
local function camTick(pos, fv, dt, pad, now)
  if not (cfg.drift_cam and S.camOk and pos and fv) then
    if S.one then camOff() end
    return
  end
  local wheel = pad and pad.lb == true
                and not S.nav  -- (in the game's Quick Navigation L1 is no wheel: CAM.navTick)
  if wheel then S.wheelSince = S.wheelSince or now else S.wheelSince = nil end
  local phone = CAM.phoneOpen()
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
  local sx = pad and not S.navLook and pad.rx or 0  -- (an arrow held: the stick is the game's, CAM.navTick)
  if math.abs(sx) >= CAM.SIDE_IN then
    S.side = sx > 0 and -1 or 1  -- (stick left shows the left side)
  elseif math.abs(sx) < CAM.SIDE_OUT then
    S.side = 0
  end
  if not S.one and not camAllowed(now) then return end
  local tw, slide = swingTarget(nose, S.tvx, S.tvy)
  tw = CAM.dead(tw, 0, dt, math.abs(slide) < CAM.DEAD_SLIDE and math.abs(S.noseRate or 0) < CAM.DEAD_TURN)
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
  local r3 = pad ~= nil and pad.rs == true and not S.comboSince and not S.navLook and not CAM.LOOK.both
  local behind = r3 ~= (S.autoBack == true)
  local snap = behind and math.pi or (S.side or 0) ~= 0 and S.side * CAM.SIDE or nil
  if snap ~= S.snap or not S.lookS then
    S.lookS = (behind or S.snap == math.pi) and CAM.BACK_S or CAM.LOOK_S
    S.snap = snap
  end
  local sw = S.swing
  if not S.one or not sw or not S.easedAim then
    S.easedAim = tw
  else
    S.easedAim = wrap(S.easedAim + wrap(tw - S.easedAim) * (1 - math.exp(-dt * CAM.EASE_AIM)))
  end
  local ease = clamp((tv - 4) / 8, 0, 1)
  ease = ease * ease * (3 - 2 * ease)
  tw = wrap(tw + wrap(S.easedAim - tw) * ease)
  if not S.one or not sw then
    sw = {y = tw, v = 0}
    S.swing = sw
  else
    sw.y, sw.v = spring(sw.y, sw.v, tw, cfg.cam_lag, dt)
    local far = wrap(tw - sw.y)  -- (CAM.FAR: carried along from there)
    if math.abs(far) > CAM.FAR then sw.y = wrap(tw - (far > 0 and CAM.FAR or -CAM.FAR)) end
  end
  CAM.one(now, sw, snap)
end

-- ---- the plugin, a pause, a shop -----------------------------------------------------------------------------------

-- The plugin answers a hello; asked every 2 s for half a minute, as either side may start first.
local function hello(now)
  if S.plugin == true or S.hellos >= 15 or now - S.helloAt <= 2000 then return end
  S.hellos, S.helloAt = S.hellos + 1, now
  vh.emit("vicedriftcam:hello", {})
  if S.hellos == 15 then
    S.plugin = false
    vh.log(TAG .. ": ViceDriftCam.asi didn't answer: no cameras this run. Is it in the mods folder next to " ..
      "ViceHook.dll?")
  end
end

-- The game's clock stops while it is paused. Trusted once it has been seen to move.
local function pausedNow(now)
  if not HAS.game_time then return false end
  local gt = CAM.gameTime()
  if type(gt) ~= "number" then return false end
  if gt ~= S.gameTime then
    if S.gameTime then S.gameTimeMoves = math.min(S.gameTimeMoves + 1, 10) end
    S.gameTime, S.gameTimeAt = gt, now
  end
  return S.gameTimeMoves >= 3 and now - S.gameTimeAt > 150
end

-- In a shop or a garage the game takes the car and shows its own camera: the mod stands aside while the car stands
-- inside a building, or after the screen faded, until it drives off.
local ASIDE_STILL_MS = 700  -- standing this long inside a building
local ASIDE_FADE_MS = 4000  -- or standing within this long of a fade
local ASIDE_GO = 2.5        -- m/s: driving again (or half that, with the throttle in)
local AFTER_FADE = "standing after a fade"
local function standAside(now, car, speed, pad)
  if S.faded then S.fadedAt = now end
  if speed < 0.5 then S.stoodSince = S.stoodSince or now else S.stoodSince = nil end
  local throttle = pad and type(pad.rt) == "number" and pad.rt or 0
  if S.aside then
    if not S.faded and (speed > ASIDE_GO or (speed > ASIDE_GO / 2 and throttle > 0.3) or
                        (S.aside == AFTER_FADE and throttle > 0.3)) then
      vh.log(TAG .. ": driving again: the mod is back")
      S.aside, S.fadedAt, S.camWait = nil, nil, nil
    end
    return
  end
  if not S.stoodSince then return end
  local stood = now - S.stoodSince
  if stood >= ASIDE_STILL_MS and (not S.insideAt or now - S.insideAt >= 500) then
    local i = try("INTERIOR::GET_INTERIOR_FROM_ENTITY", car)
    S.inside, S.insideAt = type(i) == "number" and i ~= 0, now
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

-- The D-pad's arrows held are menus of the game's, which the right stick, L1, R1 and R3 work: no look of the mod's
-- then.
function CAM.navTick(pad)
  local down = pad ~= nil and pad.down == true
  local side = pad ~= nil and (pad.left == true or pad.right == true)
  if not (down or side) then
    S.navFree = nil
  elseif S.navFree == nil then
    S.navFree = pad.lb ~= true
  end
  S.nav = S.navFree == true or nil  -- L1 is no wheel then
  S.navLook = S.nav or side or nil  -- no look from the stick or R3
end

-- ---- which camera --------------------------------------------------------------------------------------------------

-- Back out of a page, the cursor goes to the row that opened it. ViceHook has no call for that, so the mod counts the
-- rows as it draws them.
CAM.ROWS = {n = 0, from = {}, name = {}}
function CAM.rowsCounted()
  local R = CAM.ROWS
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

function CAM.menuGo(page)
  CAM.ROWS.from[page], CAM.ROWS.name[page] = CAM.ROWS.n, CAM.ROWS.btn
  S.page, S.menuTop, S.menuAt = page, true, nil
end

function CAM.menuBack()
  local from = S.page
  S.page = from and CAM.PARENT[from] or nil
  S.menuTop, S.menuAt = true, from and CAM.ROWS.on and CAM.ROWS.from[from] or nil
  CAM.ROWS.want, CAM.ROWS.watch = S.menuAt and CAM.ROWS.name[from] or nil, nil
end

local function keep(key, value)
  if cfg[key] == value then return false end
  cfg[key] = value
  local t = vh.store.get("menu", {})
  if type(t) ~= "table" then t = {} end
  t[key] = value
  CAM.menuLine(t, key)
  vh.store.set("menu", t)
  if CAM.PRESET_KEY[key] then CAM.presetOwn() end  -- (a setting of the in-car view's preset: now that preset's own)
  return true
end

CAM.CAMERAS = {{"game", "Game's own"}, {"chase", "Drift chase"}, {"inside", "In-car"}}
function CAM.cameraNow()
  for i, c in ipairs(CAM.CAMERAS) do if c[1] == cfg.camera then return i end end
  return 1
end

-- After the settings changed: the camera they ask for
function CAM.apply()
  derive(cfg)
  S.camWait = nil
  if not cfg.drift_cam then camOff() end
end

function CAM.cameraSet(i)
  if keep("camera", CAM.CAMERAS[i][1]) then CAM.apply() end
end

-- The next one that this vehicle can have: there is no in-car view on two wheels or a quad.
function CAM.cameraNext(how)
  if not (S.car and S.ready and S.camOk) or S.paused then return end
  local i = CAM.cameraNow() % #CAM.CAMERAS + 1
  if S.twoWheels then i = cfg.camera == "game" and 2 or 1 end
  CAM.cameraSet(i)
  if (CAM.said or 0) < 20 then
    CAM.said = (CAM.said or 0) + 1
    vh.log(TAG .. ": " .. how .. ": the camera is " .. CAM.CAMERAS[i][2]:lower() .. " now")
  end
end

-- Is D-pad up the camera's button when held? Only while he drives something the cameras are for; with the phone, a
-- menu or a shop up the arrow works those.
function CAM.upWanted()
  return cfg.dpad_up and S.car ~= nil and S.ready and S.camOk and not S.menuOpen and not S.viceMenu and
         not S.aside and not S.faded and not CAM.phoneOpen()
end

-- ---- each frame ---------------------------------------------------------------------------------------------------

local function setUp(car, me)
  local key = vh.model_key and vh.model_key(car)
  local name = key and vh.model_name and vh.model_name(key)
  S.name = name
  S.camOk = not (name and NOT_DRIVEN[name])
  S.twoWheels = try("PED::IS_PED_ON_ANY_BIKE", me) == true or
                (name and (QUADS[name] or CAM.MOTORBIKES[name] or BICYCLES[name])) == true
  S.prevPos, S.grade, S.easedAim = nil, nil, nil
  S.tvx, S.tvy, S.prevNose, S.noseRate, S.autoBack, S.backSince, S.stillSince, S.stopped =
    0, 0, nil, 0, false, nil, nil, nil
  S.ride, S.rideDone, S.rideAt = rideKnown(name), false, nil
  S.ready = true
end

local function tick(now, dt)
  local paused = pausedNow(now)
  S.paused = paused
  if paused then return end
  CAM.IN.want = false  -- (said again below, driving)
  hello(now)
  local next = S.wantNext
  S.wantNext = nil
  local me = vh.native("PLAYER::PLAYER_PED_ID")
  local car = me and vh.native("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if car ~= S.car then
    camOff()
    S.car, S.ready, S.camWait = car, false, nil
    S.aside, S.stoodSince, S.fadedAt, S.inside, S.insideAt = nil, nil, nil, false, nil
  end
  if not car then return end
  local seat = try("VEHICLE::GET_PED_IN_VEHICLE_SEAT", car, -1)
  local driving = seat == me and (S.ready or try("PED::IS_PED_SITTING_IN_ANY_VEHICLE", me) ~= false)
  if not driving then
    if S.one then camOff() end
    S.ready, S.camWait = false, nil
    return
  end
  if not S.ready then setUp(car, me) end
  if next then CAM.cameraNext(next) end

  local speed = vh.native("ENTITY::GET_ENTITY_SPEED", car) or 0
  if speed ~= speed or speed < 0 then speed = 0 end
  local pos = vh.native("ENTITY::GET_ENTITY_COORDS", car, true)
  local fv = vh.native("ENTITY::GET_ENTITY_FORWARD_VECTOR", car)
  S.speed = speed
  if S.prevPos and pos and fv then
    local mx, my = pos.x - S.prevPos.x, pos.y - S.prevPos.y
    local moved = math.sqrt(mx * mx + my * my)
    local hspeed = math.min(speed, 200)
    if moved > 0.02 and moved < (hspeed + 5) * 0.25 then
      local vx, vy = mx / moved * hspeed, my / moved * hspeed
      S.tvx = S.tvx + (vx - S.tvx) * math.min(1, dt * 20)  -- quicker, for the camera (its spring smooths it)
      S.tvy = S.tvy + (vy - S.tvy) * math.min(1, dt * 20)
    elseif speed < 0.5 then
      S.tvx, S.tvy = 0, 0
    end
  end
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
        vh.log(string.format("%s: the car was put back on the road (%.0f m away, turned %.0f degrees)", TAG, far,
          math.deg(turned)))
      end
      S.respawnAt = now
      S.tvx, S.tvy = 0, 0
    end
  end
  S.prevPos, S.posAt, S.speedWas, S.yawWas = pos, now, speed, yaw
  S.onWheels = try("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", car) ~= false
  S.frames = S.frames + 1
  if S.frames % 10 == 1 then S.faded = try("CAM::IS_SCREEN_FADED_OUT") == true end

  local pad = HAS.pad and CAM.pad() or nil
  CAM.navTick(pad)
  standAside(now, car, speed, pad)
  gradeTick(pos, dt)
  CAM.IN.want = cfg.cam_inside and S.camOk and not S.twoWheels and not S.aside
  do
    -- the in-car view just left, the game in first person at the plugin's asking: the chase camera waits for the
    -- plugin's word that the game's own view is in third person again, a second at most (CAM.inside)
    local I = CAM.IN
    if not I.want and I.since and I.ok and I.first and not I.leftAt then I.leftAt = now end
  end
  if S.faded or S.aside then
    if S.one then camOff() end
  elseif CAM.inside(now) then
    if S.one then camOff() end
    S.insideWas = true
  else
    if S.insideWas then S.insideWas, S.camWait = nil, nil end  -- the chase camera: straight back
    rideTick()
    camTick(pos, fv, S.camDt or dt, pad, now)
  end
  if cfg.perf_log then CAM.perf() end
end

-- perf_log: the frame rate, the longest frame, the mod's own time and the plugin's, every ten seconds of driving
CAM.PERF = {ms = 0, frames = 0, ticks = 0, longest = 0, askedAt = 0, views = {}}
function CAM.perf()
  local F, ms = CAM.PERF, (S.camDt or 0) * 1000
  local now = CAM.F.now
  if now - F.askedAt >= 1000 then
    F.askedAt = now
    vh.emit("vicedriftcam:meter", {})
  end
  F.ms, F.frames, F.ticks = F.ms + ms, F.frames + (S.tickFrames or 1), F.ticks + 1
  F.longest = math.max(F.longest, S.frameTime or 0)
  local view = S.one and "chase" or (CAM.IN.since and CAM.IN.ok and CAM.IN.first and "in-car") or "the game's own"
  F.views[view] = (F.views[view] or 0) + 1
  if F.ms < 10000 then return end
  local avg, most = 0, 0
  if HAS.perf then avg, most = vh.perf() end
  local views = {}
  for k, n in pairs(F.views) do views[#views + 1] = string.format("%s %.0f %%", k, n / F.ticks * 100) end
  table.sort(views)
  local p = F.spent or {}
  vh.log(string.format("%s: perf, camera %s: %.1f fps, the longest frame %.1f ms; the mod %.2f ms a frame, %.2f at " ..
    "most; the plugin %.1f us a camera frame, %.1f a tick", TAG, table.concat(views, ", "), F.frames / F.ms * 1000,
    F.longest, avg or 0, most or 0, tonumber(p.cam) or 0, tonumber(p.tick) or 0))
  F.ms, F.frames, F.ticks, F.longest, F.views = 0, 0, 0, 0, {}
end

-- ---- the menu ------------------------------------------------------------------------------------------------------

local STEPS = {
  cam_swing = 0.05, cam_lag = 0.5, cam_distance = 0.25, cam_height = 0.1, cam_fov = 1, neck_track_distance = 5,
  neck_seat_height = 0.01, neck_seat_forward = 0.01, neck_hood_height = 0.05, neck_hood_forward = 0.05,
  neck_bumper_height = 0.05, neck_bumper_forward = 0.05,
}
local DIM, WARN = 0xE8BFD4FF, 0xFFB000FF
CAM.UI = {
  WHITE = 0xFFF4F8FF, SUN = 0xFFD45AFF, BLUSH = 0xFFB3D4FF,
  -- the window's own colours, while this mod draws it
  MENU = {bg = 0x1C0B26EC, bar = 0x4A1640FF, accent = 0xD81B78FF, hot = 0xFF4FA338, box = 0x5A2A55FF,
          dim = 0xE8BFD4FF},
  HOT = 0x3E9AFF55,  -- the window's own colour for the row the cursor is on, where this mod's can't be set
}

-- ViceHook's window draws its rows with this mod's own vh.draw.text: stood in for while the window draws, for the
-- lettering and to note the row the cursor is on (CAM.tip), and put back straight after.
function CAM.UI.window(...)
  local U, plain, box = CAM.UI, vh.draw.text, vh.draw.rect
  U.hotRow, U.hotNext = nil, false
  local function text(t, x, y, size, color, align)
    if U.hotNext then U.hotNext, U.hotRow = false, t end
    if t == MENU and HAS.styled then
      if U.titleStyle == nil then
        U.titleStyle = vh.text_style({size = size * 1.15, font = 1, color = U.SUN, gradient = U.WHITE,
                                      outline = 0.0018, outline_color = 0x12061AFF}) or false
      end
      if U.titleStyle then return vh.draw.text_styled("VICE DRIFT CAM", x, y - size * 0.15, 0, 0, U.titleStyle) end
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

-- A row's description, at the page's foot: {how the row's label begins, what it says}. The first that fits is taken.
CAM.TIPS = {
  {"Camera:", "Hold D-pad up while driving to change it"},
  {"Drift camera settings >", "How the drift camera sits and swings"},
  {"In-car view settings >", "The view, presets, following, head and position"},
  {"Reset everything", "Every setting and preset back to config.lua"},
  {"Sure? Reset everything", "Every setting and preset you changed will be lost"},
  {"Close", "Closes the menu"},
  {"Back", "Back to the page before"},
  {"Swing speed", "How quickly the camera follows a slide"},
  {"Swing", "How far the camera swings out in a slide"},
  {"Distance", "How far behind the car the camera sits"},
  {"Height", "How high above the car the camera sits"},
  {"Field of view", "Wider shows more and feels faster"},
  {"Reverse view", "The view turns round while you back up"},
  {"View:", "Where the camera sits: seat, hood or bumper"},
  {"Following >", "How the view turns with the slide and the road"},
  {"Head and position >", "The head's movement, and where the camera sits"},
  {"Slide following", "The head turns to where the car slides"},
  {"Slide amount", "How far the head turns in a slide"},
  {"Slide speed %", "How fast the view follows a slide. 100: NeckFX"},
  {"Slide starts at %", "How much slide before the view turns. 0: at once"},
  {"Track following", "The head turns into the bend you are on"},
  {"Track amount", "How far the head turns into a bend"},
  {"Track speed %", "How fast the view turns into a bend"},
  {"Track distance", "How many metres ahead it looks"},
  {"Steering following", "How far the head turns with the front wheels"},
  {"Steering speed %", "How fast the view follows the front wheels"},
  {"Lean in corners %", "How far the head is pushed sideways in a corner"},
  {"Head tilt %", "How much the view tilts with that lean"},
  {"Braking and power %", "How far the head goes forward and back"},
  {"Bumps %", "How much the head bobs over bumps"},
  {"Seat height", "The head higher or lower, in metres"},
  {"Seat forward", "The head forward or back, in metres"},
  {"Hood view height", "The hood camera higher or lower, in metres"},
  {"Hood view forward", "The hood camera forward or back, in metres"},
  {"Bumper view height", "The bumper camera higher or lower, in metres"},
  {"Bumper view forward", "The bumper camera forward or back, in metres"},
}
function CAM.tip(more)
  local row, says = CAM.UI.hotRow, ""
  if type(row) == "string" then
    for _, list in ipairs({more or {}, CAM.TIPS}) do
      for _, t in ipairs(list) do
        if row:sub(1, #t[1]) == t[1] then says = t[2] break end
      end
      if says ~= "" then break end
    end
  end
  vh.ui.label(says, CAM.UI.BLUSH)
end

-- A value is only kept when the player moved the slider, never because the menu was opened.
local function slider(key, label)
  local r, step, v = RANGES[key], STEPS[key], cfg[key]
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

-- A share, shown in percent.
function CAM.percent(key, label)
  local r = RANGES[key]
  local shown = clamp(math.floor(cfg[key] * 20 + 0.5) * 5, math.floor(r[1] * 100 + 0.5), math.floor(r[2] * 100 + 0.5))
  local got = vh.ui.slider(label, shown, math.floor(r[1] * 100 + 0.5), math.floor(r[2] * 100 + 0.5), 5)
  if math.abs(got - shown) >= 1 then keep(key, math.floor(got + 0.5) / 100) end
end

-- A button that asks for a second press within PRE.SURE ms: true at that one. WHERE keeps the moment of the first.
function CAM.sure(where, says, ask)
  local now, at = CAM.F.now, where.sure
  local sure = at ~= nil and now - at < CAM.PRE.SURE
  if not vh.ui.button(sure and ask or says) then return false end
  where.sure = not sure and now or nil
  return sure
end

-- The pages: the main one, one for each camera, and the in-car view's two under its own
CAM.PAGES = {camera = "DRIFT CAMERA", inside = "IN-CAR VIEW", inside_follow = "IN-CAR VIEW: FOLLOWING",
  inside_head = "IN-CAR VIEW: HEAD AND POSITION"}
CAM.PARENT = {inside_follow = "inside", inside_head = "inside"}
CAM.PAGE_ROWS = {main = 8, camera = 8, inside = 8, inside_follow = 10, inside_head = 8}  -- about what's under
function CAM.menuPage(page)
  vh.ui.label(CAM.PAGES[page], CAM.UI.SUN)
  if page == "camera" then
    slider("cam_swing", "Swing")
    slider("cam_lag", "Swing speed")
    slider("cam_distance", "Distance")
    slider("cam_height", "Height")
    slider("cam_fov", "Field of view")
    checkbox("cam_reverse", "Reverse view")
  elseif page == "inside" then
    if CAM.IN.told then vh.ui.label("Not working: ViceHook.log says why", WARN) end
    do  -- where the camera sits
      local was = cfg.neck_view
      local pick = math.floor(vh.ui.slider("View: " .. CAM.VIEWS[was][1], was, 1, #CAM.VIEWS, 1) + 0.5)
      if pick ~= was and CAM.VIEWS[pick] then keep("neck_view", pick) end
    end
    do  -- ready-made settings, the calmest first; each keeps what the player changed in it ("yours")
      local was = CAM.PRE.sel
      local name = CAM.PRESETS[was][1]
      local pick = math.floor(vh.ui.slider("Preset: " .. name .. (CAM.PRE.own[name] and " (yours)" or ""), was, 1,
        #CAM.PRESETS, 1) + 0.5)
      if pick ~= was and CAM.PRESETS[pick] then CAM.presetSet(pick) end
    end
    if vh.ui.button("Following >") then CAM.menuGo("inside_follow") end
    if vh.ui.button("Head and position >") then CAM.menuGo("inside_head") end
    if CAM.sure(CAM.PRE, "Reset presets to default", "Sure? Press again") then CAM.presetReset() end
  elseif page == "inside_follow" then
    checkbox("neck_slide", "Slide following")
    if cfg.neck_slide then
      CAM.percent("neck_slide_amount", "Slide amount %")
      CAM.percent("neck_slide_speed", "Slide speed %")
      CAM.percent("neck_slide_from", "Slide starts at %")
    end
    checkbox("neck_track", "Track following")
    if cfg.neck_track then
      CAM.percent("neck_track_amount", "Track amount %")
      CAM.percent("neck_track_speed", "Track speed %")
      slider("neck_track_distance", "Track distance")
    else
      CAM.percent("neck_steering", "Steering following")
      CAM.percent("neck_steer_speed", "Steering speed %")
    end
  elseif cfg.neck_view == 2 then
    vh.ui.label("The hood view: fixed to the car", DIM)
    slider("neck_hood_height", "Hood view height")
    slider("neck_hood_forward", "Hood view forward")
  elseif cfg.neck_view == 3 then
    vh.ui.label("The bumper view: fixed to the car", DIM)
    slider("neck_bumper_height", "Bumper view height")
    slider("neck_bumper_forward", "Bumper view forward")
  else
    CAM.percent("neck_lean", "Lean in corners %")
    CAM.percent("neck_tilt", "Head tilt %")
    CAM.percent("neck_push", "Braking and power %")
    CAM.percent("neck_bumps", "Bumps %")
    slider("neck_seat_height", "Seat height")
    slider("neck_seat_forward", "Seat forward")
  end
  if vh.ui.button("Back") then CAM.menuBack() end
  CAM.tip(page == "inside" and CAM.PRESET_TIPS or nil)
end

function CAM.mainPage()
  local was = CAM.cameraNow()
  local pick = math.floor(vh.ui.slider("Camera: " .. CAM.CAMERAS[was][2], was, 1, #CAM.CAMERAS, 1) + 0.5)
  if pick ~= was and CAM.CAMERAS[pick] then CAM.cameraSet(pick) end
  local why = cfg.drift_cam and CAM.oneWhy() or nil
  if why then
    vh.ui.label("No camera: " .. why, WARN)
  elseif cfg.dpad_up and S.plugin and not S.hooked then
    vh.ui.label("D-pad up can't be used on this pad" .. (cfg.key_next ~= "" and ": " .. cfg.key_next or ""), WARN)
  end
  if vh.ui.button("Drift camera settings >") then CAM.menuGo("camera") end
  if vh.ui.button("In-car view settings >") then CAM.menuGo("inside") end
  vh.ui.separator()
  if CAM.sure(CAM.ROWS, "Reset everything", "Sure? Reset everything") then
    vh.store.delete("menu")
    vh.store.delete("presets")
    cfg = loadConfig()
    CAM.presetLoad()
    CAM.apply()
  end
  if vh.ui.button("Close (" .. (cfg.key_menu ~= "" and cfg.key_menu or "Esc") .. ")") then S.closeMenu = true end
  CAM.tip()
end

local function menu()
  local tinted = 0
  CAM.rowsCounted()
  if HAS.tint then
    for name, c in pairs(CAM.UI.MENU) do vh.ui.push_color(name, c) tinted = tinted + 1 end
  end
  local ok, open = CAM.UI.window(MENU, 0.04, 0.02, 0.27, function()
    -- ViceHook keeps a window's cursor where it was left, and has no call to move it. But a cursor whose row can't
    -- be stood on moves to the next row that can: so a page's first frame has one such row, where the cursor is to
    -- be (the top one, or coming back from a page the row that opened it), and empty rows round it.
    local R = CAM.ROWS
    if R.watch == 2 then  -- the frame before drew the page he came back to: is the button where the cursor was put?
      if R.found and R.found ~= R.placed and not S.menuTop then S.menuTop, S.menuAt = true, R.found end
      R.watch, R.want, R.found = nil, nil, nil
    elseif R.watch == 1 then
      R.watch, R.found = 2, nil
    end
    R.n = 0
    if S.menuTop then
      local at = S.menuAt or 1
      if S.menuAt and R.want then R.placed, R.watch = at, 1 end
      S.menuTop, S.menuAt = false, nil
      for _ = 1, at - 1 do vh.ui.label("") end
      vh.ui.button(" ")
      for _ = at, CAM.PAGE_ROWS[S.page or "main"] do vh.ui.label("") end
      return
    end
    if S.page then CAM.menuPage(S.page) else CAM.mainPage() end
  end)
  if tinted > 0 then vh.ui.pop_color(tinted) end
  if not ok then error(open, 0) end
  if not open and S.page and not S.closeMenu then
    CAM.menuBack()  -- (backed out of a page: Escape, Backspace, the pad's Circle)
    vh.ui.focus(MENU)
  elseif not open or S.closeMenu then
    S.menuOpen, S.closeMenu = false, false
    vh.ui.focus(nil)
  end
end

local function toggleMenu()
  if S.other then return end
  if not HAS.ui then return vh.notify(TAG .. ": this ViceHook has no in-game windows (needs 0.12 or newer)") end
  if (S.paused or S.shy) and not S.menuOpen then return end  -- (not over the pause menu, the map or a hold menu)
  S.menuOpen = not S.menuOpen
  S.menuTop, S.page, S.menuAt = S.menuOpen, nil, nil  -- the main page, the cursor on its top row, every time
  CAM.ROWS.watch, CAM.ROWS.want = nil, nil
  vh.ui.focus(S.menuOpen and MENU or nil)
end

-- The game paused: the menu leaves the screen and gives the keys and the pad back.
function CAM.menuShut()
  if not S.menuOpen then return end
  S.menuOpen, S.closeMenu, S.page, S.comboKeep = false, false, nil, nil
  pcall(vh.ui.focus, nil)
end

-- The pause menu and the map hold the game's scripts, and ViceHook goes on showing the last picture a mod drew: so the
-- mod's menu has to be gone before such a screen comes. From the frame Options, Share or Escape is pressed it is shut,
-- for MS; the plugin holds such a press back until it is ("shown", "hold"). No frames for GAP: such a screen was up.
CAM.SHY = {MS = 2000, GAP = 400, KEY = "ESCAPE"}
function CAM.shy(now)
  local Y = CAM.SHY
  local gap = S.frameAt and now - S.frameAt or 0
  S.frameAt = now
  local stale = gap > Y.GAP  -- (the mod wasn't run for a while)
  S.stale = stale
  local down
  local pad = HAS.pad and CAM.pad() or nil
  local hold = CAM.holdTick(now, pad, stale)  -- (the game's hold menus: the D-pad's arrows)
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

function CAM.shownSay(now)
  local on = S.drew and 1 or 0
    if S.plugin ~= true then return end
  if on ~= (S.sentShown or 0) or (on == 1 and now - (S.shownAt or 0) >= 150) then
    vh.emit("vicedriftcam:shown", {on = on})
    S.sentShown, S.shownAt = on, now
  end
end

-- The D-pad's down, left and right arrows held open menus of the game's: the mod's menu doesn't open over one. An
-- arrow the mod has had (its menu was open as it went down, or the menu's buttons take it) is kept from the game
-- until it is let go, so no hold menu comes up under the mod's or after it. With the other buttons of the menu's pair
-- down first, its arrow is kept from the game before it is pressed; the arrow first is taken for the pair within
-- GRACE ms. (D-pad up is the plugin's: upButton.)
CAM.HOLD = {ARROWS = {"down", "left", "right"}, NONE = {}, GRACE = 350, st = {}}
function CAM.comboRest(pad, skip)  -- is every button of the menu's pair down but SKIP, its arrow?
  local combo, n, has = cfg.menu_combo, 0, false
  if not combo then return false end
  for _, b in ipairs(combo) do
    if b == skip then has = true elseif pad[b] ~= true then return false else n = n + 1 end
  end
  return has and n > 0
end

function CAM.holdElsewhere() return S.viceMenu == true or S.aside ~= nil or CAM.phoneOpen() end
function CAM.holdTick(now, pad, stale)
  local O = CAM.HOLD
  if S.paused or not pad then
    if next(O.st) then O.st = {} end
    S.arrowHide = 0
    return false
  end
  if stale and next(O.st) then O.st = {} end
  local sent, hide, game = stale and 0 or S.sentHide, 0, false
  local arrows = (pad.down or pad.left or pad.right or next(O.st)) and O.ARROWS or O.NONE
  for _, name in ipairs(arrows) do
    local bit, st = 1 << SDL_BUTTON[name], O.st[name]
    if pad[name] == true then
      if not st then
        st = {at = now, mine = S.menuOpen == true}
        O.st[name] = st
      end
      st.mine = st.mine or sent & bit ~= 0 or
                (now - st.at <= O.GRACE and CAM.comboRest(pad, name) and not CAM.holdElsewhere())
      if st.mine then hide = hide | bit else game = true end
    elseif st then
      O.st[name] = nil
    end
  end
  local combo = cfg.menu_combo
  if combo and (pad[combo[1]] or pad[combo[2]]) and not (game or S.menuOpen) then
    for _, name in ipairs(O.ARROWS) do
      if not O.st[name] and CAM.comboRest(pad, name) and not CAM.holdElsewhere() then
        hide = hide | (1 << SDL_BUTTON[name])
      end
    end
  end
  S.arrowHide = hide
  return game and not CAM.holdElsewhere()
end

-- R3 while the chase camera shows is the mod's look behind, kept from the game: its own look behind would cut the
-- camera round under the view. A press belongs to whoever had it as it began. With L3 (Focus Mode) or an arrow held it
-- is the game's.
CAM.LOOK = {BIT = 1 << SDL_BUTTON.rs, BOTH = 250}
function CAM.lookTick(pad, now)
  local L = CAM.LOOK
  if not (pad and pad.rs) then
    if L.at then
      L.at, L.both = nil, nil
    end
    L.kept = S.one and pad and not (S.navLook or pad.ls or CAM.ONE.cant)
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

-- The menu from the pad: pad_menu's buttons held together for half a second open it, and close it again. Closing it so,
-- the arrow of the two also moves the slider under the cursor: what the menu holds is noted before it does, and put
-- back.
local PAD_MENU_MS = 500
CAM.MENU_WORKS = {up = true, down = true, left = true, right = true, a = true, b = true}
local function padMenu(now)
  local combo = cfg.menu_combo
  local pad = combo and HAS.pad and not S.paused and CAM.pad() or nil
  if not pad or not (pad[combo[1]] or pad[combo[2]] or combo[3]) then
    S.comboKeep, S.comboSince, S.comboDone = nil, nil, false
    return
  end
  local all, works = true, false
  for _, b in ipairs(combo) do
    all = all and pad[b] == true
    works = works or (pad[b] == true and CAM.MENU_WORKS[b] == true)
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
        if back.pre == nil then vh.store.delete("presets") else vh.store.set("presets", back.pre) end
        CAM.presetLoad()
        CAM.apply()
      end
    end
    S.comboKeep = nil
  end
end

-- ---- the frame -----------------------------------------------------------------------------------------------------

-- Asked of ViceHook once a frame at most, however many parts of the mod want it.
CAM.F = {on = false}
function CAM.pad()
  local F = CAM.F
  if not F.on then return vh.pad() end
  if F.pad == nil then F.pad = vh.pad() or false end
  return F.pad or nil
end

function CAM.phoneOpen()
  if not HAS.phone then return false end
  local F = CAM.F
  if not F.on then return vh.phone.is_open() == true end
  if F.phone == nil then F.phone = vh.phone.is_open() == true end
  return F.phone
end

function CAM.gameTime()
  local F = CAM.F
  if not F.on then return vh.game_time() end
  if not F.gtAsked then F.gtAsked, F.gt = true, vh.game_time() end
  return F.gt
end

local CLOCK_BY = {"the game's frame time", "the game's timer", "ViceHook's clock"}
-- The frame clock (S.clock, ms; the frame's length in seconds is returned). vh.ticks() moves in steps of 15.6 ms, so
-- the game's own frame time is used, checked against vh.ticks(), with the game's timer and then vh.ticks() to fall
-- back on. Frames the mod wasn't run on are counted, and slow motion goes by the game's time.
local function frameClock(now)
  local step = S.lastNow and now - S.lastNow or 1000 / 60
  S.lastNow = now
  local ft = try("MISC::GET_FRAME_TIME")
  ft = type(ft) == "number" and ft == ft and ft * 1000 or nil
  local gt = HAS.game_time and CAM.gameTime() or nil
  local gms = type(gt) == "number" and type(S.lastGt) == "number" and gt - S.lastGt or nil
  S.lastGt, S.frameTime = gt, ft
  local slow = ft ~= nil and ft > 0.05 and gms ~= nil and gms > 0 and step >= 10 and
               step <= (S.slowMo and 250 or 100) and ft < step * 0.45 and gms < step * 0.45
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
  if slow then
    S.slowN = math.min((S.slowN or 0) + 1, 3)
    if S.slowN == 3 and not S.slowMo then
      S.slowMo = {frameMs = S.frameMs, frameSlow = S.frameSlow, at = now, back = 0}
      S.frameMs = clamp(ft, 1, 60)  -- (the frames are this short now, on the game's time; a blend is whole ms)
      S.frameSlow = S.frameMs
    end
    if S.slowMo then S.slowMo.back = 0 end
  else
    S.slowN = 0
    local M = S.slowMo
    if M then
      if gms ~= nil and step >= 10 and gms >= step * 0.7 then M.back = M.back + 1 end
      if M.back >= 3 or gms == nil or ft == nil or ft <= 0.05 then
        S.frameMs, S.frameSlow = M.frameMs, M.frameSlow
        S.slowMo = nil
      else
        slow = true
      end
    end
  end
  if ft and ((ft <= 2 and not slow) or ft >= 250) then ft = nil end
  local paused = gms == 0  -- (the game's timer stands still in the pause menu: nothing to judge by)
  if gms and (gms <= 2 or gms >= 250) then gms = nil end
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
  local byFt = ft and (frames == 1 and ft or (gms and math.abs(gms - step) <= 24 and gms) or ft * frames)
  if not paused and not gap and step <= 100 and not slow then
    local w = S.clockSums
    w.n, w.ticks = w.n + 1, w.ticks + step
    if ft then w.ft, w.ftN, w.ftT = w.ft + ft * frames, w.ftN + 1, (w.ftT or 0) + step end
    if gms then w.gm, w.gmN, w.gmT = w.gm + gms, w.gmN + 1, (w.gmT or 0) + step end
    if w.n >= (S.clockBy == 1 and 240 or 60) then
      local function keepsTime(sum, n, ticks) return n >= w.n * 0.9 and math.abs(sum - ticks) < ticks * 0.08 end
      local by = keepsTime(w.ft, w.ftN, w.ftT or 0) and 1 or (keepsTime(w.gm, w.gmN, w.gmT or 0) and 2 or 3)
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
    S.frameSlow = math.max(S.frameMs, math.min(one, S.frameMs * 1.6), (S.frameSlow or 0) - S.frameMs * 0.1)
  end
  S.tickFrames = frames
  S.camDt = math.min(ms, 250) / 1000  -- (the camera keeps time through a run of frames the mod wasn't run on)
  return math.min(ms, 100) / 1000
end

vh.on_frame(function()
  if S.failed or S.other then return end
  local now = vh.ticks()
  local F = CAM.F
  F.on, F.now, F.pad, F.phone, F.gtAsked = true, now, nil, nil, false
  local dt = frameClock(now)
  S.drew = false
  local ok, err = pcall(CAM.shy, now)
  S.shy = ok and err == true
  if S.shy then CAM.menuShut() end
  if ok then ok, err = pcall(CAM.lookTick, HAS.pad and not S.paused and CAM.pad() or nil, now) end
  if ok then ok, err = pcall(padMenu, now) end
  if ok then ok, err = pcall(tick, now, dt) end
  if ok then ok, err = pcall(CAM.insideTick, now) end
  if ok and (S.paused or S.shy) then CAM.menuShut() end
  if ok and S.menuOpen then
    S.drew = true
    ok, err = pcall(menu)
  end
  if ok then ok, err = pcall(CAM.shownSay, now) end
  if ok then
    ok, err = pcall(function()
      if S.paused then return sendState(now, 0, 0) end
      sendState(now, (S.menuOpen and MENU_HIDE or 0) | S.arrowHide, CAM.upWanted() and 1 or 0)
    end)
  end
  if not ok then
    S.failed = true
    CAM.leave()
    vh.log(TAG .. ": stopped after an error: " .. tostring(err))
    vh.notify(TAG .. " stopped after an error (see ViceHook.log). Save config.lua to start it again.")
  end
  F.on = false
end)
-- Everything given back: the cameras, the buttons, the keys the menu had
function CAM.leave()
  pcall(camOff)
  pcall(vh.emit, "vicedriftcam:neck", {["in"] = 0, look = 0})
  pcall(sendState, vh.ticks(), 0, 0)
  if S.menuOpen then pcall(vh.ui.focus, nil) end
end

-- ---- keys, events --------------------------------------------------------------------------------------------------

-- Virtual-key codes for the key names vh.hotkey takes, for vh.input_claim.
CAM.VK = {PAGEUP = 0x21, PRIOR = 0x21, PAGEDOWN = 0x22, NEXT = 0x22, END = 0x23, HOME = 0x24, INSERT = 0x2D,
  DELETE = 0x2E, SPACE = 0x20, TAB = 0x09, LEFT = 0x25, UP = 0x26, RIGHT = 0x27, DOWN = 0x28, RETURN = 0x0D,
  ENTER = 0x0D, ESCAPE = 0x1B, BACK = 0x08, MULTIPLY = 0x6A, ADD = 0x6B, SUBTRACT = 0x6D, DECIMAL = 0x6E, DIVIDE = 0x6F}
function CAM.vkOf(name)
  name = name:upper()
  local f = name:match("^F(%d+)$")
  if f and tonumber(f) >= 1 and tonumber(f) <= 24 then return 0x6F + tonumber(f) end
  if name:match("^%u$") or name:match("^%d$") then return name:byte() end
  local np = name:match("^NUMPAD(%d)$")
  if np then return 0x60 + tonumber(np) end
  local hex = name:match("^0[xX](%x+)$")
  if hex then return tonumber(hex, 16) end
  return CAM.VK[name]
end

-- The mod's keys, and which keys and buttons it uses, for ViceMenu's Keys in use page
CAM.CLAIMS = {}
do
  local function claim(label, codes)
    if not (HAS.claim and #codes > 0) then return end
    local ok, id = pcall(vh.input_claim, codes, label)
    if ok and id then CAM.CLAIMS[#CAM.CLAIMS + 1] = id end
  end
  local function key(setting, label, f)
    local name = cfg[setting]
    if name == "" then return end
    local ok, err = pcall(vh.hotkey, name, f)
    if not ok then return vh.log(TAG .. ": can't use key " .. name .. ": " .. tostring(err)) end
    claim(label, {CAM.vkOf(name)})
  end
  key("key_menu", "menu", toggleMenu)
  key("key_next", "next camera", function() if not S.menuOpen then S.wantNext = cfg.key_next end end)
  local codes = {}
  for _, b in ipairs(cfg.menu_combo or {}) do if #codes < 3 then codes[#codes + 1] = PAD_VK[b] end end
  claim("menu", codes)
  if cfg.dpad_up then claim("next camera (held)", {PAD_VK.up}) end
end

vh.on("menu_opened", function() S.viceMenu = true end)  -- (the loader's own menu: the arrows work it)
vh.on("menu_closed", function() S.viceMenu = false end)
vh.on("vicedriftcam:next", function() S.wantNext = "D-pad up" end)
vh.on("vicedriftcam:plugin", function(_, v)
  local first, info = S.plugin ~= true, type(v) == "table" and v or {}
  S.plugin, S.hooked = true, info.hooked == true
  local other = type(info.other) == "string" and info.other ~= "" and info.other or nil
  if other and not S.other then  -- (that mod has the same cameras: the plugin's otherMod)
    CAM.leave()
    S.menuOpen = false
    vh.log(TAG .. ": " .. other .. " is installed and has these cameras: this mod is off beside it")
    vh.notify(TAG .. " is off: " .. other .. " has the same cameras")
  end
  S.other = other
  if first then
    CAM.ONE.dead, CAM.ONE.told = nil, nil  -- (a plugin just loaded: the chase camera is tried again)
    vh.log(TAG .. ": ViceDriftCam.asi " .. tostring(info.build or "?") .. " is there")
    if info.build ~= VERSION then
      vh.log(TAG .. ": ViceDriftCam.asi isn't from the same release as this script (" .. VERSION .. "): copy in the " ..
        "one that came with it, then start the game again")
    end
  end
end)
vh.on("vicedriftcam:chased", function(_, v)
  local O = CAM.ONE
  if type(v) ~= "table" or not S.one then return end
  O.heard = vh.ticks()
  if v.ok ~= true then O.why = tostring(v.why or "?") return end
  O.calls, O.far = tonumber(v.calls), tonumber(v.far)
  if (tonumber(v.frames) or 0) > 0 or v.first == true then O.idle = 0 else O.idle = (O.idle or 0) + 1 end
end)
vh.on("vicedriftcam:hold", function() S.shyAsk = true end)  -- (the plugin holds a pause or map press back: CAM.shy)
vh.on("vicedriftcam:view", function(_, v)
  local I = CAM.IN
  if type(v) ~= "table" then return end
  if v.back == true then I.leftAt = nil return end  -- (given back: the game's own view again)
  if not I.since then return end
  I.ok, I.first = v.ok == true, v.ok == true and v.first == true
  I.why = not I.ok and tostring(v.why or "?") or nil
end)
vh.on("vicedriftcam:spent", function(_, v) CAM.PERF.spent = type(v) == "table" and v or nil end)
vh.on_unload(function()
  CAM.leave()
  for _, id in ipairs(CAM.CLAIMS) do pcall(vh.input_release, id) end
end)
S.helloAt, S.hellos = vh.ticks(), 0
vh.emit("vicedriftcam:hello", {})
-- (ViceHook sets its screen hooks up at a mod's first question about the phone, which takes about half a second: asked
-- here it falls in the game's loading, not in the first seconds of a drive)
if HAS.phone then pcall(vh.phone.is_open) end
vh.log(string.format("%s %s loaded: the camera is %s, %s%s opens the menu", TAG, VERSION,
  CAM.CAMERAS[CAM.cameraNow()][2]:lower(), cfg.dpad_up and "D-pad up held changes it, " or "",
  cfg.key_menu ~= "" and cfg.key_menu or "no key"))
