-- The spawn point: L1 + D-pad down held a second keeps where the car is; L1 + D-pad up held half a second puts it back.
local H = dofile("tests/support/sim.lua")
local CAM = H.with({drift_cam = true})

-- the car's turn, speed and repairs as the game would take them (the sim has no rotation or velocity of its own)
local function world(w)
  local N, st = fake.natives, w.st
  st.fixed = 0
  N["ENTITY::GET_ENTITY_ROTATION"] = function()
    return {x = 0, y = 0, z = math.deg(math.atan(st.fwd.y, st.fwd.x)) - 90}
  end
  N["ENTITY::SET_ENTITY_ROTATION"] = function(_, r)
    local h = math.rad(r.z + 90)
    st.fwd = {x = math.cos(h), y = math.sin(h)}
  end
  N["ENTITY::SET_ENTITY_VELOCITY"] = function(_, v) st.speed = math.sqrt(v.x * v.x + v.y * v.y) end
  N["VEHICLE::SET_VEHICLE_FIXED"] = function() st.fixed = st.fixed + 1 end
end

local function hold(w, buttons, frames, throttle)
  for b in pairs(buttons) do fake.pad_state[b] = true end
  w.step(frames, throttle)
  for b in pairs(buttons) do fake.pad_state[b] = false end
end

test("L1 + down held a second sets the spawn point; L1 + up takes the car back, facing the same way, at its speed",
  function()
  local w = H.sim({config = CAM})
  world(w)
  fake.enter(w.car)
  w.step(60 * 3, 1)
  hold(w, {lb = true, down = true}, 64, 1)
  local at, speed, gear = {x = w.car.pos.x, y = w.car.pos.y}, w.st.speed, w.gear()
  ok(fake.noted("Spawn point set"), "said")
  ok(fake.blocked[#fake.blocked] == "pad" or #fake.blocked > 0, "the pad kept from the game while held")
  -- drive off and turn
  w.step(60 * 2, 1)
  w.st.fwd = {x = 1, y = 0}
  w.step(60, 1)
  local cams, renders = #w.st.cams, w.st.renderOffs
  hold(w, {lb = true, up = true}, 33, 0)
  ok(math.abs(w.car.pos.x - at.x) < 3 and math.abs(w.car.pos.y - at.y) < 3,
    string.format("back where it was set: %.1f, %.1f against %.1f, %.1f", w.car.pos.x, w.car.pos.y, at.x, at.y))
  ok(math.abs(w.st.fwd.x) < 0.01 and w.st.fwd.y > 0.99, "facing the same way")
  ok(math.abs(w.st.speed - speed) < speed * 0.2, "about the speed it had: " .. w.st.speed .. " against " .. speed)
  eq(w.gear(), gear, "in the gear it had")
  eq(w.st.fixed, 1, "repaired once")
  eq(#w.st.cams, cams, "no camera made")
  eq(w.st.renderOffs, renders, "the drift camera stayed on")
  ok(w.st.rendering ~= nil, "and shows")
  w.step(30, 1)
  ok(math.abs(w.st.yawOf() - 90) < 15, "the view behind the car at once: " .. w.st.yawOf())
  ok(not w.logged("cam change"), "no change of camera kind")
  ok(not w.logged("put back on the road"), "not taken for the game's own respawn")
  -- once for each hold
  hold(w, {lb = true, up = true}, 120, 0)
  eq(w.st.fixed, 2, "one more going back for a long hold, not one a frame")
end)

test("without a spawn point L1 + up says how to set one; a short hold does nothing; with the fix off, no repair",
  function()
  local w = H.sim({config = H.with({drift_cam = true, spawn_fix = false})})
  world(w)
  fake.enter(w.car)
  w.step(60, 1)
  hold(w, {lb = true, up = true}, 40, 1)
  ok(fake.noted("No spawn point yet"), "told")
  hold(w, {lb = true, down = true}, 30, 1)
  ok(not fake.noted("Spawn point set"), "half a second isn't enough to set it")
  hold(w, {lb = true, down = true}, 70, 1)
  ok(fake.noted("Spawn point set"), "a second is")
  w.step(60, 1)
  hold(w, {lb = true, up = true}, 40, 1)
  eq(w.st.fixed, 0, "no repair with the fix off")
end)

test("L1 held with an arrow isn't taken for the game's wheel: the drift camera stays", function()
  local w = H.sim({config = CAM})
  world(w)
  fake.enter(w.car)
  w.step(60 * 3, 1)
  ok(w.st.rendering ~= nil, "showing")
  hold(w, {lb = true, down = true}, 70, 1)
  ok(w.st.rendering ~= nil, "still showing after the hold")
  eq(w.st.renderOffs, 0, "never off")
end)

test("from the moment L1 is down, D-pad up and down are kept from the game (the phone), then given back",
  function()
  local w = H.sim({config = CAM})
  world(w)
  fake.enter(w.car)
  w.step(60, 1)
  local UPDOWN = (1 << 11) | (1 << 12)
  eq(w.st.hide & UPDOWN, 0, "the arrows are the game's while driving")
  fake.pad_state.lb = true
  w.step(3, 1)
  eq(w.st.hide & UPDOWN, UPDOWN, "kept while L1 is down, before any arrow")
  fake.pad_state.lb = false
  w.step(3, 1)
  eq(w.st.hide & UPDOWN, 0, "and given back")
end)

test("the spawn point is kept through a reload of the mod", function()
  local w = H.sim({config = CAM})
  world(w)
  fake.enter(w.car)
  w.step(60, 1)
  hold(w, {lb = true, down = true}, 64, 0)
  ok(w.store():find('"spawn"', 1, true), "kept: " .. w.store())
  local kept = w.store()
  fake.reset()  -- (the mod loaded again, its store kept)
  local w2 = H.sim({config = CAM, store = kept})
  world(w2)
  fake.enter(w2.car)
  w2.step(60, 1)
  hold(w2, {lb = true, up = true}, 33, 0)
  ok(not fake.noted("No spawn point yet"), "the kept one is used")
  eq(w2.st.fixed, 1, "and it went back (repaired)")
end)

test("Brake strength: above 1 the brake slows the car more, below 1 less; at 1 nothing is added", function()
  local function stop(strength)
    fake.reset()
    local w = H.sim({config = H.with({brake_strength = strength})})
    fake.enter(w.car)
    w.step(60 * 4, 1)
    local from = w.st.speed
    w.step(30, 0, 1)
    return from - w.st.speed, w
  end
  local normal = stop(1.0)
  local strong = stop(2.0)
  local weak, w = stop(0.5)
  ok(strong > normal * 1.15, string.format("stronger: %.2f against %.2f", strong, normal))
  ok(weak < normal * 0.9 and weak > 0, string.format("weaker, but still braking: %.2f against %.2f", weak, normal))
  ok(w.st.speed >= 0, "never pushed backwards")
end)

test("Brake strength works for a keyboard's brake too (no pedal to read: pressed is the full pedal)", function()
  local function stop(strength)
    fake.reset()
    local w = H.sim({config = H.with({brake_strength = strength}), noPad = true})
    fake.enter(w.car)
    w.st.keyThrottle = true
    w.step(60 * 4, 1)
    w.st.keyThrottle = false
    local from = w.st.speed
    w.st.keyBrake = true
    w.step(30, 0, 1)
    return from - w.st.speed
  end
  local normal, strong = stop(1.0), stop(2.0)
  ok(strong > normal * 1.15, string.format("stronger: %.2f against %.2f", strong, normal))
end)

test("going back to the spawn point brings the engine back running, as it was there (a stall isn't brought along)",
  function()
  local w = H.sim({config = H.with({ignition = true})})
  world(w)
  fake.enter(w.car)  -- (the mod starts with the player at the wheel: the engine runs)
  w.step(10, 0)
  H.upTo(w, 3)
  hold(w, {lb = true, down = true}, 64, 1)
  ok(fake.noted("Spawn point set"), "set, in third at speed")
  local speed = w.st.speed
  -- braked to a stop in third and left there: a stall, and with the ignition the engine is off
  local guard = 0
  while w.st.speed > 0.3 and guard < 2000 do w.step(1, 0, 1) guard = guard + 1 end
  w.step(90, 0, 0)
  eq(w.st.engine, false, "stalled: the engine is off")
  ok(w.has("STALLED"), "the panel says so")
  hold(w, {lb = true, up = true}, 33, 0)
  eq(w.st.engine, true, "back at the spawn point the engine runs")
  ok(not w.has("STALLED") and not w.has("ENGINE OFF"), "and the panel doesn't say stalled")
  eq(w.gear(), "3", "in the gear it had")
  ok(math.abs(w.st.speed - speed) < speed * 0.2, "at about its speed: " .. w.st.speed .. " against " .. speed)
  w.step(60, 1)
  ok(w.st.speed > speed * 0.8, "and it drives on: " .. w.st.speed)
end)

test("a spawn point in store.json with numbers missing (edited by hand) is no spawn point, and nothing stops",
  function()
  local w = H.sim({config = CAM, store = '{"spawn":{"pos":{"x":1,"y":2},"rot":{"x":0,"y":0,"z":0},"vel":{}}}'})
  world(w)
  fake.enter(w.car)
  w.step(60, 1)
  hold(w, {lb = true, up = true}, 40, 1)
  ok(fake.noted("No spawn point yet"), "told there is none")
  w.step(30, 1)
  ok(not fake.noted("stopped after an error"), "still running")
end)
