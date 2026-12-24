-- The ignition: a stall really turns the engine off, and so does getting into a standing car; a half turn of the left
-- stick, like a key, cranks it, and it catches in first or second or with the clutch in.
local H = dofile("tests/support/sim.lua")

local ENGINE = "VEHICLE::SET_VEHICLE_ENGINE_ON"
local function engine(on)
  local n = 0
  for _, c in ipairs(fake.called(ENGINE)) do
    if c.args[2] == on then n = n + 1 end
  end
  return n
end
local function lastEngine()
  local t = fake.called(ENGINE)
  return t[#t] and t[#t].args or {}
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

-- the panel says why the engine is off, and STARTING while it cranks
local function shows(w, word)
  return w.label(word) or w.label("STARTING")
end

-- the player on foot beside the car, seen there by the mod: the car he gets into next is one he got into
local function sim(opts)
  opts = opts or {}
  opts.config = opts.config or H.with({ignition = true})
  local w = H.sim(opts)
  if not opts.noPad then fake.pad_state = {lx = 0, ly = 0} end
  w.step(2, 0)
  return w
end
-- the same with Starter sound off: the key's start puts the engine on at once, as it did before there was a starter
local function simQuiet(opts)
  opts = opts or {}
  opts.config = H.with({ignition = true, starter_sound = false})
  return sim(opts)
end

test("getting into a standing car: the engine is off until the stick is turned half a circle", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "the panel says the engine is off")
  ok(w.label("L"), "the key's dial shows the left stick")
  ok(not w.label("KEY") and not w.has("TURN"), "and no words")
  eq(engine(false), 10, "the game is asked to keep the engine off on every frame")
  local a = lastEngine()
  ok(a[2] == false and a[3] == true and a[4] == true, "off at once, and not to be started by the game itself")
  w.step(60, 1)
  ok(w.st.speed < 0.5 and not w.st.engine, "the throttle does nothing: " .. w.kmh())
  turnKey(w, math.pi / 3, 20)
  w.step(60, 0)
  ok(shows(w, "ENGINE OFF"), "a sixth of a turn isn't enough")
  turnKey(w, math.pi * 1.1, 30)
  w.step(2, 0)
  ok(not shows(w, "ENGINE OFF"), "started, for the mod: the gear is on the panel")
  eq(engine(true), 1, "the game's engine asked on, once")
  a = lastEngine()
  ok(a[2] == true and a[3] == false and a[4] == false, "its own start (not at once), the game free to start it again")
  ok(not w.st.engine and w.st.starters == 1, "the game's starter turns")
  w.step(48, 0)
  ok(w.st.engine and not w.st.starterCut, "and the engine runs when the starter has had its time")
  w.step(60, 0)
  ok(not w.label("L"), "the dial goes")
  local offs = engine(false)
  w.step(120, 1)
  ok(w.st.speed > 5, "and away: " .. w.kmh())
  eq(engine(false), offs, "the engine never asked off again once it runs")
  local ons = engine(true)
  w.step(120, 1)
  eq(engine(true), ons, "and left alone altogether three seconds after the start")
  ok(not w.logged("didn't stay off"), "nothing given up on")
end)

-- Dec 24: a LibertyCity commenter's word, which he took up: "turning the stick to ignite the engine it now does not
-- have an ignition sound any longer ... The starter sound is what makes it cool". The key's start was "at once",
-- which skips the game's starter.
test("the key's start is the game's own: the starter turns for its own time, nothing cuts it short, and the car " ..
  "pulls away on the held throttle as soon as the engine runs", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)  -- (the half turn is complete on its last frames)
  w.step(2, 1)
  local a = lastEngine()
  ok(a[2] == true and a[3] == false and a[4] == false, "the game's own start is asked for, not at once")
  eq(w.st.starters, 1, "the starter turns")
  local ons = engine(true)
  w.step(36, 1)  -- 0.6 s on: the starter still turns (0.7 s in the stand-in)
  ok(not w.st.engine and not w.st.starterCut, "still on the starter")
  eq(engine(true), ons, "nothing more is asked of the engine meanwhile")
  ok(w.st.speed < 0.5, "the car stands, the throttle down: " .. w.kmh())
  ok(w.gear() == "1" and not shows(w, "ENGINE OFF"), "the panel shows the gear")
  w.step(10, 1)
  ok(w.st.engine and not w.st.starterCut, "the engine runs: the starter had its time")
  ok(math.abs(w.st.starterRan - 700) <= 32, "all of it: " .. tostring(w.st.starterRan) .. " ms")
  w.step(60, 1)
  ok(w.st.speed > 2, "and it pulls away on the held throttle: " .. w.kmh())
  eq(w.st.starters, 1, "one start")
  eq(w.count("stopped after an error"), 0, "no error")
end)

test("a game whose own start doesn't bring the engine on: on at once a second and a half after the turn, and held " ..
  "on as before", function()
  local w = sim({starterNever = true})
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)
  w.step(2, 1)
  eq(w.st.starters, 1, "the starter asked for")
  w.step(85, 1)  -- 1.4 s
  ok(not w.st.engine, "a second and a half are the starter's")
  w.step(10, 1)
  ok(w.st.engine, "then the engine is put on at once")
  local a = lastEngine()
  ok(a[2] == true and a[3] == true and a[4] == false, "at once, the game free to start it again")
  -- held on: a game that takes it off again has it back on the next frame
  w.step(20, 1)
  w.st.engine, w.st.noAutoStart = false, true
  w.step(1, 1)
  ok(w.st.engine, "taken off by the game: on again the next frame")
  w.step(120, 1)
  ok(w.st.speed > 5, "and it drives off: " .. w.kmh())
  local ons = engine(true)
  w.st.engine, w.st.noAutoStart = false, true
  w.step(30, 1)
  eq(engine(true), ons, "left alone three seconds after the turn")
end)

test("a starter slower than a second and a half is cut there: the wait for the engine has an end", function()
  local w = sim({starterMs = 4000})
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)
  w.step(100, 1)
  ok(w.st.engine and w.st.starterCut, "running, the starter cut")
  ok(math.abs(w.st.starterRan - 1500) <= 48, "after a second and a half: " .. tostring(w.st.starterRan) .. " ms")
end)

test("a stall while the starter still turns: the engine is off at once, and the key starts it again", function()
  local w = sim({starterMs = 1200})
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)
  w.step(3, 0)
  ok(not w.st.engine and w.st.starters == 1, "on the starter")
  w.press("b") w.press("b")  -- into third, standing, the clutch out
  w.step(40, 1)
  ok(shows(w, "STALLED") and not w.st.engine and w.st.starterCut, "stalled: the starter stops, the engine off")
  w.st.starterCut = nil
  w.step(120, 1)
  ok(not w.st.engine and w.st.speed < 0.5, "and it stays off, the mod asking nothing on: " .. w.kmh())
  w.press("x") w.press("x")
  turnKey(w, math.pi * 1.1, 30)
  w.step(10, 0)
  ok(not w.st.engine and w.st.starters == 2, "the key again: the starter again")
  w.step(80, 0)  -- (1.2 s in this stand-in)
  ok(w.st.engine and not w.st.starterCut, "and it runs")
end)

test("Starter sound off: the key's start is at once, as it was", function()
  local w = simQuiet()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.1, 30)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "cranking")
  w.step(40, 0)
  ok(not shows(w, "ENGINE OFF"), "started")
  local a = lastEngine()
  ok(a[2] == true and a[3] == true and a[4] == false, "on at once, the game free to start it again")
  eq(w.st.starters, 0, "no starter")
  ok(w.logged("the key turned: the engine started (gear 1"), "the log says so")
  w.step(60, 0)
  w.step(120, 1)
  ok(w.st.speed > 5, "and away: " .. w.kmh())
  local ons = engine(true)
  w.step(120, 1)
  eq(engine(true), ons, "and left alone altogether a second and a half after the start")
end)

-- His word, Dec 22, 4:01 AM: "the engine starts sometimes if the surface is too light, you can't really see it". The
-- dial was white alone: lost on a pale road, on sand and against the sky.
test("the key's dial shows on light ground: every white mark has a dark rim drawn under it", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  fake.draws = {}
  w.step(1, 0)
  local function dark(c) return c >> 8 == 0x12061A and c & 0xFF >= 0x80 end
  local function white(c) return c >> 8 == 0xFFFFFF end
  local dots, rimmed, arrow, arrowRim = 0, 0, false, false
  local under = {}  -- the dark marks drawn so far, by where their middle is
  local function key(x, y) return string.format("%.4f,%.4f", x, y) end
  for _, d in ipairs(fake.draws) do
    if d.kind == "gradient" and math.abs(d.x + d.w / 2 - 0.68) < 0.05 and math.abs(d.y + d.h / 2 - 0.72) < 0.08 then
      local k = key(d.x + d.w / 2, d.y + d.h / 2)
      if dark(d.from) then
        under[k] = math.max(under[k] or 0, d.h)
      elseif white(d.from) then
        dots = dots + 1
        if under[k] and under[k] > d.h then rimmed = rimmed + 1 end
      end
    elseif d.kind == "poly" and math.abs(d.points[1] - 0.68) < 0.05 and math.abs(d.points[2] - 0.72) < 0.08 then
      if dark(d.color) then arrowRim = true elseif white(d.color) then arrow = arrowRim end
    end
  end
  ok(dots >= 15, "the arc's dots, the stick's ring and its cap are drawn: " .. dots)
  eq(rimmed, dots, "each over a bigger dark one")
  ok(arrow, "and the arrowhead over a dark one, drawn first")
end)

test("Starter sound off: the key turned, the engine catches within a quarter of a second (it took 0.6 s more)",
function()
  local w = simQuiet()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)  -- (the half turn is complete on its last frames)
  ok(shows(w, "ENGINE OFF") and not w.st.engine, "on the starter as the turn ends")
  w.step(15, 1)  -- a quarter of a second, the throttle held
  ok(w.st.engine and not shows(w, "ENGINE OFF"), "running")
  w.step(60, 1)
  ok(w.st.speed > 2, "and it pulls away on the held throttle: " .. w.kmh())
end)

test("Starter sound off: for a second and a half after the key's start the engine is kept on: a game that takes " ..
  "it off again (its own starter) has it back on the next frame", function()
  -- (his word, Dec 22, 1:16 AM, the throttle held all the way after a stall: "sometimes it goes and then it seems
  -- like it stops and then it gets turned on again")
  local w = simQuiet()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.02, 30)
  w.step(15, 1)
  ok(w.st.engine, "started")
  for _, after in ipairs({1, 20, 60}) do  -- frames after that: the game takes the engine off, not to start by itself
    w.step(after == 1 and 1 or 19, 1)
    w.st.engine, w.st.noAutoStart = false, true
    w.step(1, 1)
    ok(w.st.engine, "taken off " .. after .. " frames after the start: on again the next frame")
  end
  w.step(60, 1)
  ok(w.st.speed > 5, "and it drives off: " .. w.kmh())
  -- a second and a half on, the engine is the game's own again: the mod asks nothing more of it
  w.step(60, 1)
  local ons = engine(true)
  w.st.engine, w.st.noAutoStart = false, true
  w.step(30, 1)
  eq(engine(true), ons, "left alone after that")
  ok(not w.st.engine, "(the game's own doing stands)")
end)

test("a stall, a turn of the key that doesn't start it and one that does each say a line in the log", function()
  local w = sim()
  fake.enter(w.car)
  w.step(5, 0)
  turnKey(w, math.pi * 1.1, 30)
  w.step(50, 0)
  ok(w.logged("the key turned: the engine is on the game's starter (gear 1"), "the first start is in the log")
  w.press("b") w.press("b")
  w.step(60 * 2, 1)
  ok(shows(w, "STALLED"), "stalled")
  ok(w.logged("stalled in gear 3 at"), "the stall is in the log")
  turnKey(w, math.pi * 1.1, 30)
  w.step(60, 0)
  ok(w.logged("the key turned: no start in gear 3"), "and the turn that didn't start it")
  eq(w.count("stopped after an error"), 0, "no error")
end)

test("a stalled car keeps Circle and Square from the game, however long it stands: only the phone or a menu " ..
  "gets them", function()
  -- (his word, Dec 22, 1:15 AM: "when the car is stalled, circle and square are active. So let's make sure that
  -- doesn't work"; they were the game's again after a second at a standstill with the throttle out)
  local w = sim()
  fake.enter(w.car)
  w.step(5, 0)
  turnKey(w, math.pi * 1.1, 30)
  w.step(50, 0)
  w.press("b") w.press("b")
  w.step(60 * 2, 1)
  ok(shows(w, "STALLED") and w.st.speed < 0.5, "stalled, standing")
  w.step(60 * 4, 0)
  eq(w.st.hide & 6, 6, "four seconds stalled with the throttle out: Circle and Square still kept from the game")
  w.press("x")
  w.step(3, 0)
  eq(w.gear(), "2", "and the mod still shifts by them: down to second, to start it")
  eq(w.st.hide & 6, 6, "kept")
  fake.phone_open = true
  w.step(10, 0)
  eq(w.st.hide, 0, "the phone open: the game's")
  fake.phone_open = false
  w.step(10, 0)
  eq(w.st.hide & 6, 6, "the phone away: kept again")
  fake.press("F12")
  w.step(5, 0)
  ok(w.label("Manual gears") and w.st.hide & 6 == 6, "the mod's own menu takes the pad's buttons itself")
  fake.press("F12")
  w.step(5, 0)
  turnKey(w, math.pi * 1.1, 30)
  w.step(30, 0)
  ok(not shows(w, "STALLED"), "started in second")
  eq(w.st.hide & 6, 6, "and kept as ever")
end)

test("the turn counts either way", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, -math.pi * 1.1, 30, 0)
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF"), "turned the other way: started")
end)

test("a quick turn counts though the mod misses frames of it", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  turnKey(w, math.pi * 1.1, 2)  -- half a circle in three frames: 100 degrees between two of them
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF"), "started")
end)

test("a quick flick across the middle isn't a turn", function()
  local w2 = sim()
  fake.enter(w2.car)
  w2.step(10, 0)
  ok(shows(w2, "ENGINE OFF"), "off")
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
  local offs = engine(false)
  w.step(60 * 2, 1)
  ok(shows(w, "STALLED"), "stalled")
  ok(engine(false) > offs and not w.st.engine, "the engine off again")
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

test("a moving car keeps its engine", function()
  local w = sim()
  w.st.speed = 20
  fake.enter(w.car)
  w.step(10, 1)
  ok(not shows(w, "ENGINE OFF"), "running")
  eq(engine(false), 0, "never turned off")
end)

test("the car the player sits in as the mod loads keeps its engine (a reload costs no turn of the key)", function()
  local w = H.sim({config = H.with({ignition = true})})
  fake.pad_state = {lx = 0, ly = 0}
  fake.enter(w.car)
  w.step(30, 0)
  ok(not shows(w, "ENGINE OFF"), "running")
  eq(engine(false), 0, "never turned off")
  w.step(120, 1)
  ok(w.st.speed > 5, "drives: " .. w.kmh())
end)

test("getting out with the engine off leaves it off, the game free to start it; getting in again, the key again",
function()
  local w2 = sim()
  fake.enter(w2.car)
  w2.step(10, 0)
  fake.enter(nil)
  w2.step(5, 0)
  local a = lastEngine()
  ok(a[2] == false and a[4] == false, "left off, and the game may start it by itself")
  eq(engine(true), 0, "not started by the mod")
  fake.enter(w2.car)
  w2.step(10, 0)
  ok(shows(w2, "ENGINE OFF"), "in again: the key again")
end)

test("the mod switched off with the engine off: the engine runs again, and no key when it is switched back on",
function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "off")
  fake.press("F12") w.step(3, 0)
  fake.key("RETURN", true) w.step(1, 0) fake.key("RETURN", false) w.step(3, 0)  -- the top row: Vice Shift (everything)
  ok(w.logged("Vice Shift OFF") or fake.noted("Vice Shift OFF"), "switched off")
  local a = lastEngine()
  ok(a[2] == true and a[4] == false and w.st.engine, "the engine handed back running: he still sits in it")
  fake.key("RETURN", true) w.step(1, 0) fake.key("RETURN", false) w.step(3, 0)
  fake.press("F12") w.step(3, 0)
  ok(not shows(w, "ENGINE OFF"), "switched on again: no key")
  w.step(120, 1)
  ok(w.st.speed > 5, "drives: " .. w.kmh())
end)

test("the gears spread again from the menu with the engine off: it stays off, and the key still starts it", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  fake.press("F12") w.step(3, 0)
  local before = w.count(" gears, top speeds")
  -- (down to Gearing and into its page, and one row down there: the cursor is on Gears)
  for _ = 1, 4 do fake.key("DOWN", true) w.step(1, 0) fake.key("DOWN", false) w.step(1, 0) end
  fake.key("RETURN", true) w.step(1, 0) fake.key("RETURN", false) w.step(3, 0)
  ok(w.label("Gears"), "the gears' page")
  fake.key("DOWN", true) w.step(1, 0) fake.key("DOWN", false) w.step(1, 0)
  fake.key("RIGHT", true) w.step(1, 0) fake.key("RIGHT", false) w.step(3, 0)
  ok(w.count(" gears, top speeds") > before, "the gears were spread again")
  fake.press("F12") w.step(3, 0)
  ok(shows(w, "ENGINE OFF") and not w.st.engine, "still off")
  eq(engine(true), 0, "never started meanwhile")
  turnKey(w, math.pi * 1.1, 30)
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF") and w.st.engine, "the key starts it")
end)

test("a pause keeps an engine that is off, off", function()
  local w = sim()
  fake.enter(w.car)
  for _ = 1, 30 do fake.game_time = fake.game_time + 16 w.step(1, 0) end  -- the game's clock runs
  ok(shows(w, "ENGINE OFF"), "off")
  local offs = engine(false)
  w.step(30, 0)  -- the game's clock stops: paused
  ok(engine(false) < offs + 15, "the mod leaves the car alone while paused")
  for _ = 1, 30 do fake.game_time = fake.game_time + 16 w.step(1, 0) end
  eq(engine(true), 0, "not started by the pause")
  ok(shows(w, "ENGINE OFF") and not w.st.engine, "still off after it")
end)

test("a keyboard alone has no key to turn: the engine is the game's", function()
  local w = sim({noPad = true})
  fake.enter(w.car)
  w.step(10, 0)
  ok(not shows(w, "ENGINE OFF") and not w.label("L"), "no engine off, no dial")
  eq(engine(false), 0, "never turned off")
  w.st.keyThrottle = true
  w.step(120, 1)
  ok(w.st.speed > 5, "drives: " .. w.kmh())
end)

test("a keyboard with key_ignition set: that key starts it", function()
  local w = sim({noPad = true, config = H.with({ignition = true, key_ignition = '"K"'})})
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "off")
  fake.key("K", true) w.step(2, 0) fake.key("K", false)
  w.step(50, 0)
  ok(not shows(w, "ENGINE OFF") and w.st.engine, "started")
end)

test("a game that doesn't keep the engine off: given up on, twice and the key is left out for the run", function()
  local w = sim({engineStaysOn = true, plugin = false})
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "the mod takes it for off")
  w.step(200, 1)
  ok(w.logged("didn't stay off"), "the car drove off on the throttle: said so")
  ok(not shows(w, "ENGINE OFF") and not w.label("L"), "the panel and the dial follow")
  ok(w.st.speed > 5, "and it drives: " .. w.kmh())
  -- the second car
  w.st.speed = 0
  fake.enter(nil) w.step(5, 0)
  fake.enter(w.car) w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "tried once more")
  w.step(200, 1)
  ok(w.logged("again this run"), "given up on for the run")
  w.st.speed = 0
  fake.enter(nil) w.step(5, 0)
  fake.enter(w.car) w.step(10, 0)
  ok(not shows(w, "ENGINE OFF"), "no key any more")
end)

test("with ignition off nothing changes: no engine calls", function()
  local w = H.sim()
  fake.pad_state = {lx = 0, ly = 0}
  w.step(2, 0)
  fake.enter(w.car)
  w.step(30, 1)
  eq(engine(false) + engine(true), 0, "no calls")
  ok(not w.label("L"), "no key's dial")
  ok(w.st.speed > 2, "drives away")
end)

-- (his rule: no camera added and no camera switch anywhere: the key must cost the drift camera none)
test("the key costs the drift camera nothing: it starts, shows and looks as without it", function()
  local function drive(ignition)
    fake.reset()
    local w = H.sim({config = H.with({ignition = ignition, drift_cam = true})})
    fake.pad_state = {lx = 0, ly = 0}
    w.step(2, 0)
    fake.enter(w.car)
    w.step(30, 0)
    if ignition then
      ok(shows(w, "ENGINE OFF"), "the engine is off")
      turnKey(w, math.pi * 1.1, 30)
    else
      w.step(31, 0)
    end
    w.step(60, 0)
    w.step(60 * 6, 1)
    ok(w.st.speed > 10, "driving: " .. w.kmh())
    return {cams = #w.st.cams, starts = w.starts(), offs = w.st.camOffs, on = w.camOn(), look = w.st.chase.look}
  end
  local with, without = drive(true), drive(false)
  eq(with.cams, 0, "no script camera with the key") eq(without.cams, 0, "nor without it")
  eq(with.starts, without.starts, "camera starts")
  eq(with.offs, without.offs, "times the drift camera went off")
  ok(with.on and without.on, "the drift camera shows in both")
  eq(with.look, without.look, "and looks the same way")
end)

-- his word (Dec 23, 12:59 AM): "let's add in gearing switchable on off for the ignition start"
test("the Gearing page's Ignition start switch: off, the engine is back at once and stays on; kept; on again, the key",
function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF") and not w.st.engine, "in a standing car with the ignition: the engine off")
  fake.press("F12")
  w.step(2, 0)
  ok(w.click("Gearing >"), "the Gearing page")
  w.step(2, 0)
  ok(w.label("Ignition start"), "has the switch")
  ok(w.click("Ignition start"), "switched off")
  w.step(5, 0)
  ok(w.store():find('"ignition":false', 1, true), "kept: " .. w.store())
  ok(w.st.engine and not shows(w, "ENGINE OFF"), "the engine is running again, no key turned")
  fake.press("F12")
  w.step(3, 0)
  ok(not w.label("L"), "no key dial")
  w.step(120, 1)
  ok(w.st.speed > 5, "drives: " .. w.kmh())
  -- out and in again: no key
  w.step(60, 0)
  fake.enter(nil)
  w.step(5, 0)
  fake.enter(w.car)
  w.step(10, 0)
  ok(not shows(w, "ENGINE OFF"), "getting in again: the engine as the game has it")
  -- on again
  fake.press("F12")
  w.step(2, 0)
  ok(w.click("Gearing >"), "the Gearing page again")
  w.step(2, 0)
  ok(w.click("Ignition start"), "switched on")
  w.step(3, 0)
  ok(w.store():find('"ignition":true', 1, true), "kept: " .. w.store())
end)

test("the Gearing page's Starter sound switch: under Ignition start and only with it; off, the key's start is at " ..
  "once; kept", function()
  local w = sim()
  fake.enter(w.car)
  w.step(10, 0)
  fake.press("F12")
  w.step(2, 0)
  ok(w.click("Gearing >"), "the Gearing page")
  w.step(2, 0)
  ok(w.label("Starter sound"), "has the switch")
  ok(w.click("Starter sound"), "switched off")
  w.step(3, 0)
  ok(w.store():find('"starter_sound":false', 1, true), "kept: " .. w.store())
  ok(w.click("Ignition start"), "Ignition start off")
  w.step(3, 0)
  ok(not w.label("Starter sound"), "without the key there is no starter to switch")
  ok(w.click("Ignition start"), "and on again")
  w.step(3, 0)
  ok(w.label("Starter sound"), "the switch is back")
  fake.press("F12")
  w.step(3, 0)
  -- (the key was switched off and on: the engine is the game's until the car is got into again)
  fake.enter(nil)
  w.step(5, 0)
  fake.enter(w.car)
  w.step(10, 0)
  ok(shows(w, "ENGINE OFF"), "got in again: the engine off")
  turnKey(w, math.pi * 1.1, 30)
  w.step(20, 0)
  ok(w.st.engine and w.st.starters == 0, "the key's start: at once, no starter")
end)
