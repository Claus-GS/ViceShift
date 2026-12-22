-- The game's Quick Navigation (the D-pad's down arrow held): the right stick, L1, R1 and R3 are the game's there.
local H = dofile("tests/support/sim.lua")
local CAM = H.with({drift_cam = true})
local CLUTCH = H.with({drift_cam = true, clutch = true})
local L1, R1, R3, UPDOWN = 1 << 9, 1 << 10, 1 << 8, (1 << 11) | (1 << 12)

local function letGo()
  for _, b in ipairs({"down", "up", "lb", "rb", "rs"}) do fake.pad_state[b] = false end
  fake.pad_state.rx = 0
end

test("with the down arrow held the right stick and R3 cut to no look; let go, they look again", function()
  -- (his word, Dec 22, 1:43 AM: "when you hold down the bottom arrow, ... the right thumbstick pushing right or left
  -- shouldn't toggle any of the cameras ... and then R3 to set direction")
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function off() return ((w.st.yawOf() - 90) + 180) % 360 - 180 end  -- the view, from behind the car
  local cuts, cams = w.st.cuts or 0, #w.st.cams
  fake.pad_state.down = true
  w.step(2, 1)
  for _, x in ipairs({1, -1, 1}) do
    fake.pad_state.rx = x
    w.step(20, 1)
    ok(math.abs(off()) < 3, "the stick at " .. x .. ": still behind the car: " .. off())
  end
  fake.pad_state.rx = 0
  fake.pad_state.rs = true
  w.step(20, 1)
  ok(math.abs(off()) < 3, "R3: still behind the car: " .. off())
  fake.pad_state.rx = -1
  w.step(20, 1)
  ok(math.abs(off()) < 3, "both: still behind the car: " .. off())
  eq(w.st.cuts or 0, cuts, "no cut")
  eq(#w.st.cams, cams, "no camera made")
  eq(w.st.renderOffs, 0, "the drift camera never off")
  fake.pad_state.rs, fake.pad_state.rx = false, 0
  fake.pad_state.down = false
  w.step(3, 1)
  eq(w.st.cuts or 0, cuts, "the arrow let go with nothing held: no cut either")
  fake.pad_state.rx = 1
  w.step(2, 1)
  ok(math.abs(math.abs(off()) - 90) < 3, "then the stick looks to the side as before: " .. off())
  fake.pad_state.rx = 0
  fake.pad_state.rs = true
  w.step(2, 1)
  ok(math.abs(off()) > 175, "and R3 behind: " .. off())
  letGo()
end)

test("a look held as the arrow goes down ends there, and comes back when the arrow is let go", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function off() return ((w.st.yawOf() - 90) + 180) % 360 - 180 end
  fake.pad_state.rs = true
  w.step(3, 1)
  ok(math.abs(off()) > 175, "looking behind: " .. off())
  fake.pad_state.down = true
  w.step(3, 1)
  ok(math.abs(off()) < 3, "the arrow down: R3 is the game's now, the view is behind the car: " .. off())
  fake.pad_state.down = false
  w.step(3, 1)
  ok(math.abs(off()) > 175, "let go with R3 still held: looking behind again: " .. off())
  letGo()
end)

test("the arrow first, then L1: no spawn point, the arrows and L1 stay the game's, and L1 is no clutch", function()
  -- (L1 after the arrow used to arm the spawn point: the arrows were taken from the game, which saw the arrow let
  -- go, the pad was blocked, and a second later the spawn point was set)
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  eq(w.st.hide & L1, L1, "L1 is the clutch: kept from the game while driving")
  local blocked, speed = #fake.blocked, w.st.speed
  fake.pad_state.down = true
  w.step(2, 1)
  eq(w.st.hide & (L1 | R1 | R3), 0, "the arrow down: L1, R1 and R3 are the game's")
  fake.pad_state.lb = true
  for i = 1, 90 do
    w.step(1, 1)
    if w.st.hide & (UPDOWN | L1 | R1 | R3) ~= 0 then error("frame " .. i .. ": kept from the game: " .. w.st.hide) end
  end
  ok(not fake.noted("Spawn point set"), "no spawn point after a second and a half")
  eq(#fake.blocked, blocked, "the pad never blocked")
  ok(not w.label("CLUTCH"), "no CLUTCH on the panel")
  ok(w.st.speed >= speed - 0.5, "the car kept its drive: " .. w.kmh())
  fake.pad_state.rb = true
  w.step(30, 1)
  eq(w.st.hide & (UPDOWN | L1 | R1 | R3), 0, "R1 with them: still all the game's")
  ok(not w.st.menuOpen, "no menu of the mod's")
  -- the arrow let go with L1 still held: L1 is the clutch again, and no spawn point comes of it
  fake.pad_state.rb, fake.pad_state.down = false, false
  w.step(3, 0)
  eq(w.st.hide & L1, L1, "the arrow let go: L1 is kept again")
  ok(w.label("CLUTCH"), "and is the clutch")
  w.step(80, 0)
  ok(not fake.noted("Spawn point set"), "still no spawn point")
  letGo()
end)

test("L1 first, then the arrow, is the spawn point's as before", function()
  local w = H.sim({config = CAM})
  fake.natives["ENTITY::GET_ENTITY_ROTATION"] = function() return {x = 0, y = 0, z = 0} end
  fake.enter(w.car)
  w.step(60 * 3, 1)
  fake.pad_state.lb = true
  w.step(3, 1)
  eq(w.st.hide & UPDOWN, UPDOWN, "L1 down: the arrows are kept from the game")
  fake.pad_state.down = true
  w.step(70, 1)
  ok(fake.noted("Spawn point set"), "the spawn point is set")
  eq(w.st.hide & UPDOWN, UPDOWN, "the arrows kept all the while")
  -- and with the stick over meanwhile, the look is the mod's (it is no Quick Navigation)
  local function off() return ((w.st.yawOf() - 90) + 180) % 360 - 180 end
  fake.pad_state.rx = 1
  w.step(2, 1)
  ok(math.abs(math.abs(off()) - 90) < 3, "a side look: " .. off())
  letGo()
end)

test("shift buttons set on R1 and L1 don't shift while the arrow is held, and do again after", function()
  local w = H.sim({config = H.with({pad_up = '"rb"', pad_down = '"lb"', spawn_point = false})})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  local g = w.gear()
  fake.pad_state.down = true
  w.step(2, 1)
  eq(w.st.hide & (L1 | R1), 0, "the arrow down: R1 and L1 are the game's")
  fake.pad_state.rb = true
  w.step(5, 1)
  fake.pad_state.rb = false
  w.step(5, 1)
  eq(w.gear(), g, "R1 shifted nothing")
  fake.pad_state.down = false
  w.step(3, 1)
  eq(w.st.hide & (L1 | R1), L1 | R1, "let go: kept from the game again")
  fake.pad_state.rb = true
  w.step(5, 1)
  fake.pad_state.rb = false
  w.step(30, 1)
  ok(w.gear() ~= g, "and R1 shifts: " .. tostring(w.gear()))
  letGo()
end)
