-- ViceShift: manual gears, an engine that starts with a key, a drift camera, a drift score and an in-car view, for
-- GTA VI story mode (MIT licence).
--
-- How it is put together:
--   settings.lua  every setting, one table for all of them
--   core.lua      what the player is on, who may turn its engine off, the one word to ViceShift.asi, and when to
--                 keep off the screen
--   beside.lua    the other Vice mods: who has the gears, the cameras and the menu when several are installed
--   gears.lua     cars: all of it. Motorbikes and quads: the gears only
--   menu.lua      the one menu (buttons.lua: its pages for the buttons and the keys)
--   keys.lua      the keys and the buttons, bound and said in one place
-- A part that fails is stopped, gives back what it held and is said to be off.
--
-- A ViceHook Lua mod (it runs under ViceLua or ViceMenu), with a small native plugin, ViceShift.asi.
local C = require("core")
local SET = require("settings")
local keys = require("keys")
local buttons = require("buttons")
local cfg, try = SET.cfg, C.try
local TAG = C.TAG

-- The parts, in the order of a frame.
local PARTS = {{file = "gears", what = "the gears' side"}}

local menu
local function off(part, err)
  if part.mod then pcall(part.mod.stop) end
  part.mod, part.failed = nil, true
  if menu then menu.drop(part.file) end
  vh.log(string.format("%s: %s stopped after an error: %s", TAG, part.what, tostring(err)))
  C.note(string.format("%s: %s stopped after an error (see ViceHook.log)", TAG, part.what))
end

for _, part in ipairs(PARTS) do
  local ok, mod = pcall(require, part.file)
  if ok and type(mod) == "table" and type(mod.frame) == "function" then part.mod = mod else off(part, mod) end
end
menu = require("menu")
local beside = require("beside")
local function tellMenu() menu.use(PARTS[1].mod) end
tellMenu()
keys.bind()
do
  menu.failed = function(name, err)
    for _, part in ipairs(PARTS) do if part.file == name then off(part, err) end end
  end
end

-- Switched off in its menu the mod does nothing at all. Once in a run it says so, the first time the player is then
-- seen getting into something: a slip of the thumb turns it off, and nothing else would ever say why nothing works.
local foot, looked, said = false, -1e9, false
local function offNote(now)
  if cfg.mod_on then foot = false return end
  if said or now - looked < 1000 then return end
  looked = now
  local me = try("PLAYER::PLAYER_PED_ID")
  local car = me and try("PED::GET_VEHICLE_PED_IS_USING", me, false)
  if not car or car == 0 then foot = true return end
  if not foot then return end  -- (in it already as the mod went off: he has just been told)
  said = true
  local with = C.opener()
  C.note(TAG .. " is switched off" .. (with and ": " .. with .. " opens its menu" or ""))
end

-- ViceUnleashed is there: everything is given back, once, and nothing is done or said from then on but the one line
-- that says so.
local resting = false
local function rests(now)
  if not resting then
    resting = true
    for _, part in ipairs(PARTS) do if part.mod then pcall(part.mod.stop) end end
    menu.shut()
    C.menuTold(true)
    keys.free()
    C.hide, C.arrowHide, C.arrowWait, C.drive, C.capHide = {}, 0, 0, nil, nil
  end
  C.drawNote(now)
  C.finish(now)
end

local failed = false
local function frame()
  local now = vh.ticks()
  C.begin(now)
  beside.frame(now)
  if C.rival then return rests(now) end
  buttons.tick(now)
  local gears = PARTS[1].mod
  if gears then  -- (first: a button pressed for one of its pairs is nothing else in this frame)
    local ok, err = pcall(gears.quick, now)
    if not ok then
      off(PARTS[1], err)
      tellMenu()
    end
  end
  menu.combo(now)
  if not C.paused then offNote(now) end
  for _, part in ipairs(PARTS) do
    if part.mod then
      local ok, err = pcall(part.mod.frame, now)
      if not ok then
        off(part, err)
        tellMenu()
      end
    end
  end
  if C.paused or C.shy then menu.shut() end
  menu.draw()
  C.menuTold()
  C.drawNote(now)
  beside.tell(now, PARTS[1].mod)
  C.finish(now)
end

vh.on_frame(function()
  if failed then return end
  local ok, err = pcall(frame)
  if ok then return end
  failed = true
  for _, part in ipairs(PARTS) do if part.mod then pcall(part.mod.stop) end end
  pcall(menu.shut)
  pcall(C.menuTold, true)
  C.stopped = true
  vh.log(TAG .. ": stopped after an error: " .. tostring(err))
  vh.notify(TAG .. " stopped after an error (see ViceHook.log). Save config.lua to start it again.")
end)

vh.on_unload(function()
  for _, part in ipairs(PARTS) do if part.mod then pcall(part.mod.unload or part.mod.stop) end end
  pcall(menu.unload)
  pcall(C.menuTold, true)
  pcall(keys.free)
end)

-- What the mod is doing, for other mods and the offline tests: a copy, so nothing can change it from outside.
vh.exports.state = function()
  local G = PARTS[1].mod
  local v = G and G.S.car and C.nowOn(G.S.car)
  return {version = C.VERSION, vehicle = v and v.name, kind = v and v.kind, sure = v and v.sure,
    menu = C.menuOpen, drew = C.drewLast == true, stopped = C.stopped,
    note = C.said and C.said.text, noteAt = C.said and C.said.at,
    gear = G and G.S.on and not G.S.skip and G.S.gear or nil, keyOff = G and G.S.engineCut == true,
    aside = C.rival, rest = C.gearsRest == true,
    staging = C.staging, locked = C.locked}
end

vh.log(string.format("%s %s loaded: the key %s in cars, manual gears %s in cars and %s on bikes, menu on %s", TAG,
  C.VERSION, cfg.ignition and "on" or "off", cfg.manual_cars and "on" or "off", cfg.manual_bikes and "on" or "off",
  C.opener() or "nothing"))
