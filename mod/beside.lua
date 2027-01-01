-- ViceShift beside the other Vice mods. ViceShift, ViceRally, ViceWheelie, ViceDrag and ViceDriftCam run in any
-- mix, ViceManual with all that have no gears of their own, and all step aside for ViceUnleashed, which
-- has everything they have. This file is the same in Shift, Rally, Manual and Wheelie. Who does what:
--   * one mod runs the gears and the key: ViceShift, without it ViceRally, without both ViceManual. ViceRally's own
--     gears rest beside ViceShift (C.gearsRest); ViceManual is nothing but gears, so it rests altogether. The one
--     that does it says so once a second ("vicemods:gears");
--   * one mod has the car's cameras: ViceShift; or ViceDriftCam, with ViceRally's own at rest (C.camsRest); or
--     ViceRally. ViceDrag says how far its launch is ("vicemods:drag"), and ViceShift or ViceRally places its
--     wheelie camera when it has the cameras (else ViceDrag does);
--   * ViceRally says when a stage is on ("vicerally:state"), and that it has just put the car somewhere else
--     ("vicemods:placed"): the others then keep their menus, spawn point and quick button out of the stage;
--   * ViceWheelie is asked whether its bike waits for the kick, so that the gears leave that engine alone;
--   * of these mods' menus only one is open: the one opened last.
-- Every word that has to last is said again and again, and is forgotten when it stops. The time without it is counted
-- in frames that ran: in a pause nobody says anything.
local C = require("core")
local SET = require("settings")
local cfg = SET.cfg
local TAG = C.TAG

local B = {}
local ME = C.ME
local RALLY, MANUAL, BIKES = ME == "vice-rally", ME == "vice-manual", ME == "vice-wheelie"
local LOST = 5000   -- ms of play without a word: it no longer holds
local heard = {}    -- [word] = {v = what it said, ms = play since then}

local function hear(word, v) heard[word] = {v = type(v) == "table" and v or {}, ms = 0} end
local function says(word) return heard[word] and heard[word].v end

-- ---- ViceUnleashed -------------------------------------------------------------------------------------------------

-- NAME has all of this mod built in: this one rests until it is gone and the game is started again.
local function full(name)
  if C.rival then return end
  C.rival = name
  vh.log(string.format("%s: %s is installed too and has all of this built in, so %s does nothing. To use %s " ..
    "instead, take %s out and start the game again", TAG, name, TAG, TAG, name))
  C.note(TAG .. " rests: " .. name .. " has it built in")
end
for _, word in ipairs({"hello", "state", "shown", "plugin"}) do
  vh.on("viceunleashed:" .. word, function() full("ViceUnleashed") end)
end

-- ---- which of them are running -------------------------------------------------------------------------------------

local shift = false    -- (ViceRally only) ViceShift runs
local oldShift = false -- one before 1.8.0, which says nothing of itself but these words
local wheelie = nil    -- ViceWheelie's exports, while it runs
local lookAt, looks = -1e9, 0
local function rest(on)
  if MANUAL and on then return full("ViceShift") end
  if not RALLY or (C.gearsRest == true) == on then return end
  C.gearsRest = on
  vh.log(TAG .. (on and ": ViceShift is there: the gears, the key and the car's cameras are left to it" or
    ": ViceShift is gone: the gears, the key and the car's cameras are " .. TAG .. "'s own again"))
  if B.onRest then B.onRest(on) end
end
local function look()
  local ok, list = pcall(vh.imports)
  if not ok or type(list) ~= "table" then return end
  if list["viceunleashed"] then full("ViceUnleashed") end
  if list["vice-throttle"] then C.oldThere() end
  shift = list["vice-shift"] ~= nil
  wheelie = nil
  if list["vice-wheelie"] and not BIKES then
    local good, w = pcall(vh.import, "vice-wheelie")
    if good and type(w) == "table" and type(w.state) == "function" then wheelie = w end
    -- (before 1.6.0 its menu stays open when another opens)
    local ok2, st = pcall(function() return wheelie.state() end)
    C.staysOpen["vice-wheelie"] = ok2 and type(st) == "table" and st.version == nil and "ViceWheelie" or nil
  end
  if looks <= 3 then pcall(vh.emit, "vicedriftcam:hello", {}) end  -- (it exports nothing: its plugin answers this)
  rest(shift or oldShift)
end
vh.on("mod_loaded", function() looks, lookAt = 0, -1e9 end)
vh.on("mod_unloaded", function() looks, lookAt = 0, -1e9 end)
if RALLY or MANUAL then
  for _, word in ipairs({"hello", "state", "shown"}) do
    vh.on("viceshift:" .. word, function()
      if oldShift then return end
      oldShift = true
      rest(true)
      if MANUAL then return end
      vh.log(TAG .. ": this ViceShift is older than 1.8.0 and knows nothing of " .. TAG .. ": its menu opens in a " ..
        "stage too, and the start lights can't wait for its key. Update it")
      C.note("Update ViceShift to 1.8.0 to use it with " .. TAG)
    end)
  end
end

-- ---- ViceDriftCam ------------------------------------------------------------------------------------------------

-- It knows none of the others but ViceShift and ViceUnleashed, for which it switches itself off ("other"). Its
-- plugin answers a hello, and its menu is open while it keeps all of a menu's buttons from the game.
local DRIFTCAM = "ViceDriftCam"
local MENU_BITS = C.bit("up") | C.bit("down") | C.bit("left") | C.bit("right") | C.bit("a") | C.bit("b")
local camMenu
vh.on("vicedriftcam:plugin", function(_, v)
  local other = type(v) == "table" and type(v.other) == "string" and v.other ~= ""
  local on = not other
  if (C.driftCam == true) == on then return end
  C.driftCam = on or nil
  if RALLY then
    C.camsRest = C.driftCam
    vh.log(TAG .. (on and ": ViceDriftCam is there: the car's cameras are left to it" or
      ": the car's cameras are " .. TAG .. "'s own again"))
  end
  if B.onDriftCam then B.onDriftCam(on) end
end)
vh.on("vicedriftcam:state", function(_, v)
  local open = type(v) == "table" and math.type(v.hide) == "integer" and v.hide & MENU_BITS == MENU_BITS
  camMenu = open and vh.ticks() or nil
  if open ~= C.menuOf("vice-drift-cam") then
    C.staysOpen["vice-drift-cam"] = DRIFTCAM
    C.menuMark("vice-drift-cam", open)
  end
end)

-- ---- what they say -------------------------------------------------------------------------------------------------

vh.on("vicemods:gears", function(_, v)
  if type(v) ~= "table" or v.by == ME then return end
  hear("gears", v)
  if v.by == "vice-shift" then shift = true rest(true)
  elseif MANUAL and v.by == "vice-rally" then full("ViceRally") end
end)
vh.on("vicemods:drag", function(_, v) hear("drag", v) end)
if not RALLY then
  vh.on("vicerally:state", function(_, v)
    if type(v) ~= "table" then return end
    hear("stage", v)
    -- (ViceRally up to 0.6.1 says it only at a change: that one holds until the next)
    heard.stage.stays = v.beat ~= true
  end)
  vh.on("vicemods:placed", function()
    local _, car = C.seat()
    if car then C.placed(car) end
  end)
end

-- The engine: a bike that ViceWheelie holds off until it is kicked over, and with the gears at rest a car whose key
-- the mod that has them holds.
local kick = false
local ownKey, ownPlaced = C.keyWaiting, C.placed
if not BIKES then
  function C.kickWaiting(car) return kick and C.nowOn(car) ~= nil and C.isBike(C.nowOn(car).kind) end
end
if RALLY then
  function C.keyWaiting(car)
    if C.gearsRest then return says("gears") ~= nil and says("gears").off == "key" end
    return ownKey(car)
  end
  function C.placed(car)
    if C.gearsRest then return pcall(vh.emit, "vicemods:placed", {}) end
    return ownPlaced(car)
  end
end

local function number(v, key)
  local r = SET.RANGES[key]
  v = tonumber(v)
  if v and v == v then cfg[key] = math.max(r[1], math.min(r[2], v)) end
end
local askedAt, bikeWheelie = -1e9, false
-- Once a frame, before the gears
function B.frame(now)
  local dt = math.min(math.max(now - (B.at or now), 0), 100)
  B.at = now
  for word, h in pairs(heard) do
    if not h.stays then
      h.ms = h.ms + dt
      if h.ms > LOST then heard[word] = nil end
    end
  end
  -- (every two seconds of the first minute, and of a minute after a mod came or went)
  if looks < 30 and now - lookAt >= 2000 then
    looks, lookAt = looks + 1, now
    look()
  end
  if C.rival then return end
  if camMenu and vh.ticks() - camMenu > 1000 then  -- (it went with its menu open)
    camMenu = nil
    C.menuMark("vice-drift-cam", false)
  end
  if not BIKES then B.others(now) end
  -- a stage of ViceRally's
  if not RALLY then
    local s = says("stage")
    local state = s and s.state
    C.staging = state ~= nil and state ~= "idle" and state ~= "done"
    C.locked = C.staging and state ~= "travel"
    C.noteY = C.staging and 0.36 or 0.05
  end
end

-- ... and for the mods with gears: what the bike and the launch are doing
function B.others(now)
  if C.camsRest then  -- (kept in the store as they are)
    cfg.drift_cam, cfg.cam_inside = false, false
    cfg.bike_view, cfg.boat_view = 1, 1
  end
  -- ViceWheelie, on two wheels only
  if wheelie and C.onTwo() then
    if now - askedAt >= 100 then
      askedAt = now
      local ok, w = pcall(wheelie.state)
      if not ok or type(w) ~= "table" then wheelie, w = nil, {} end
      kick = type(w.kick) == "table" and w.kick.started ~= true
      bikeWheelie = w.wheelie ~= nil
    end
  else
    kick, bikeWheelie = false, false
  end
  -- ViceDrag
  local d = says("drag")
  local run = d and (d.drag == "run" or d.drag == "after") and d.drag or nil
  if run then
    cfg.drag_cam = d.cam == true and not MANUAL and not C.camsRest
    number(d.angle, "drag_cam_angle")
    number(d.distance, "drag_cam_distance")
    number(d.height, "drag_cam_height")
  end
  C.drag, C.dragSet = run, d ~= nil and d.set == true or nil
  C.wheelie = bikeWheelie or run == "run" or d ~= nil and d.up == true
end

-- Once a frame, after the gears: what this mod does for the others, if the gears are its own.
local told, toldAt = nil, -1e9
function B.tell(now, gears)
  if C.gearsRest or C.rival or C.paused then told = nil return end
  local info = C.pluginInfo or {}
  local cams = gears and cfg.mod_on and C.plugin == true and info.chase == true or false
  if MANUAL or C.camsRest then cams = false end
  local car = gears and gears.S.car
  local off = car and C.engineOff(car) or ""
  local clutch = C.clutchIn == true
  local word = tostring(cams) .. off .. tostring(clutch)
  if word == told and now - toldAt < 1000 then return end
  told, toldAt = word, now
  vh.emit("vicemods:gears", {by = ME, cams = cams, clutch = clutch, off = off})
end

look()
return B
