-- The game's own gearbox (native_gears): the plugin says what it found, the mod holds the gear asked for through it,
-- and the mod's own gears come back when the plugin can't.
local H = dofile("tests/support/sim.lua")

local function lastState()
  for i = #fake.emitted, 1, -1 do
    local e = fake.emitted[i]
    if e.name == "viceshift:state" then
      return tonumber(e.json:match('"gear":(%d+)')) or -1, tonumber(e.json:match('"native":(%d+)')) or -1,
        tonumber(e.json:match('"cap":([%d%.e%-]+)')) or -1
    end
  end
end

-- the plugin, as it answers: COUNT forward gears, the game in GEAR, revs RPM
local function answer(w, frames, json)
  for _ = 1, frames do fake.event("viceshift:gearbox", json) w.step(1, 0.5) end
end

test("the game's own gearbox: its gear count, the gear held through the plugin, no speed cap", function()
  local w = H.sim({config = H.with({native_gears = true})})
  fake.enter(w.car)
  local four = '{"ok":true,"count":4,"gear":1,"rpm":0.5}'
  answer(w, 10, four)
  local gear, native, cap = lastState()
  eq(native, 1, "asks the plugin for the game's gearbox")
  eq(gear, 1, "holds first")
  eq(cap, 0, "no speed cap of the mod's")
  ok(w.label("/4"), "the panel shows the car's own 4 gears")
  for _ = 1, 5 do w.press("b") answer(w, 3, four) end
  gear = lastState()
  eq(gear, 4, "shifted up to the car's top gear, and no further")
  w.press("x") answer(w, 3, four)
  eq((lastState()), 3, "down to third")
  answer(w, 40, '{"ok":true,"count":4,"gear":3,"rpm":0.99}')
  ok(w.label("LIMITER"), "the game's revs at the redline show as the limiter")
end)

test("when the plugin can't, the mod's own gears carry on", function()
  local w = H.sim({config = H.with({native_gears = true})})
  fake.enter(w.car)
  answer(w, 10, '{"ok":false,"why":"this car has no gears (electric)"}')
  local gear, native = lastState()
  eq(native, 1, "still asking")
  eq(gear, 0, "no gear held")
  ok(w.label("/6"), "the mod's own six gears")
  w.step(60 * 3, 1)
  ok(w.st.cap > 0, "and its own limiter")
end)

test("native_gears off (the default): nothing asked of the plugin", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(20, 1)
  local gear, native = lastState()
  eq(native, 0, "not asked")
  eq(gear, 0, "no gear held")
end)
