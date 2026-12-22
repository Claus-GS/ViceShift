-- The ignition: a stall really turns the engine off, and so does getting into a standing car; a half turn of the left
-- stick, like a key, cranks it, and it catches in first or second or with the clutch in.
local H = dofile("tests/support/sim.lua")

local function engine(on)
  local n = 0
  for _, c in ipairs(fake.called("VEHICLE::SET_VEHICLE_ENGINE_ON")) do
    if c.args[2] == on then n = n + 1 end
  end
  return n
end

-- the left stick turned round from START (radians) by TURN, in STEPS frames
local function turnKey(w, turn, steps, start)
  start = start or -math.pi / 2
  for i = 0, steps do
    local a = start + turn * i / steps
    fake.pad_state.lx, fake.pad_state.ly = math.cos(a), math.sin(a)
    w.step(1, 0)
  end
  fake.pad_state.lx, fake.pad_state.ly = 0, 0
end

-- the panel names why the engine is off in turn with how to start it ("SPIN L-STICK"), and says STARTING cranking
local function shows(w, word)
  return w.label(word) or w.label("SPIN L-STICK") or w.label("STARTING")
end

local function sim()
  local w = H.sim({config = H.with({ignition = true})})
  fake.pad_state = {lx = 0, ly = 0}
  return w
end

test("getting into a standing car: the engine is off until the stick is turned half a circle", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "the panel says the engine is off")
  local seen = {}
  for _ = 1, 120 do
    w.step(1, 0)
    for _, k in ipairs({"ENGINE OFF", "SPIN L-STICK"}) do if w.label(k) then seen[k] = true end end
  end
  ok(seen["ENGINE OFF"] and seen["SPIN L-STICK"], "ENGINE OFF in turn with SPIN L-STICK")
  ok(engine(false) >= 1, "the game's engine turned off")
  w.step(60, 1)
  ok(w.st.speed < 0.5, "the throttle does nothing: " .. w.kmh())
  turnKey(w, math.pi / 3, 20)
  w.step(60, 0)
  ok(shows(w, "ENGINE OFF"), "a sixth of a turn isn't enough")
  turnKey(w, math.pi * 1.1, 30)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "cranking")
  w.step(40, 0)
  ok(not shows(w, "ENGINE OFF"), "started")
  eq(engine(true), 1, "the game's engine on, once")
  w.step(120, 1)
  ok(w.st.speed > 5, "and away: " .. w.kmh())
end)

test("the turn counts either way", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, -math.pi * 1.1, 30, 0)
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF"), "turned the other way: started")
end)

test("a quick flick across the middle isn't a turn", function()
  local w2 = sim()
  fake.enter(w2.car)
  w2.step(10, 0)
  for _ = 1, 4 do
    fake.pad_state.lx, fake.pad_state.ly = 1, 0 w2.step(2, 0)
    fake.pad_state.lx, fake.pad_state.ly = -1, 0 w2.step(2, 0)
  end
  fake.pad_state.lx = 0
  w2.step(60, 0)
  ok(shows(w2, "ENGINE OFF"), "steering left and right doesn't start it")
end)

test("a stall turns the engine off; the key starts it again in second, not in third", function()
  local w = sim()
  fake.enter(w.car)
  w.step(5, 0)
  turnKey(w, math.pi * 1.1, 30)
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF"), "running")
  w.press("b") w.press("b")
  eq(w.gear(), "3", "in third")
  w.step(60 * 2, 1)
  ok(shows(w, "STALLED"), "stalled")
  local offs = engine(false)
  ok(offs >= 2, "the engine off again")
  turnKey(w, math.pi * 1.1, 30)
  w.step(60, 0)
  ok(shows(w, "STALLED"), "in third with the clutch out it turns over but doesn't catch")
  w.press("x")
  turnKey(w, math.pi * 1.1, 30)
  w.step(60, 0)
  ok(not shows(w, "STALLED"), "in second it starts")
  w.step(120, 1)
  ok(w.st.speed > 5, "and away: " .. w.kmh())
end)

test("a moving car (the mod loaded mid-drive) keeps its engine", function()
  local w = sim()
  w.st.speed = 20
  fake.enter(w.car)
  w.step(10, 1)
  ok(not shows(w, "ENGINE OFF"), "running")
  eq(engine(false), 0, "never turned off")
end)

test("getting out with the engine off hands it back on", function()
  local w2 = sim()
  fake.enter(w2.car)
  w2.step(10, 0)
  fake.enter(nil)
  w2.step(5, 0)
  eq(engine(true), 1, "the engine handed back on as the player gets out")
end)

test("with ignition off nothing changes: no engine calls", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(30, 1)
  eq(engine(false) + engine(true), 0, "no calls")
  ok(w.st.speed > 2, "drives away")
end)
