-- The clutch, the limiter's buzz, and the phone.
local H = dofile("tests/support/sim.lua")
local T = H.T
local CLUTCH = H.with({clutch = true})
local L1 = 1 << 9  -- SDL_GAMEPAD_BUTTON_LEFT_SHOULDER

local function toFirstTop(w)
  local guard = 0
  while w.st.speed < T[1] * 0.97 and guard < 60 * 30 do w.step(1, 1) guard = guard + 1 end
end

test("the clutch is off unless turned on: L1 does nothing and stays the game's", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(5, 0)
  fake.pad_state.lb = true
  w.step(60, 1)
  eq(w.st.hide & L1, 0, "L1 not kept from the game")
  ok(w.st.speed > 5, "drives with L1 held: " .. w.kmh())
  ok(not w.label("CLUTCH"), "no CLUTCH on the panel")
end)

test("held, the clutch takes the drive away: the car stays put, and the revs follow the throttle to the limiter",
  function()
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  w.step(5, 0)
  fake.pad_state.lb = true
  w.step(60 * 2, 1)
  ok(w.st.speed < 0.3, "stays put: " .. w.kmh())
  ok(w.label("LIMITER"), "revved to the limiter")
  ok(w.st.hide & L1 ~= 0, "L1 kept from the game")
  w.step(60, 0)
  ok(w.label("CLUTCH"), "off the throttle the panel says CLUTCH")
  ok(w.st.speed < 0.3, "still put")
end)

test("rolling with the clutch in, the car coasts: no drive and nothing holding it back", function()
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  toFirstTop(w)
  fake.pad_state.lb = true
  w.step(2, 1)
  local at = w.st.speed
  w.step(60, 1)
  ok(w.st.speed < at - 0.2 and w.st.speed > at - 1.5,
    string.format("coasts down gently with the throttle in: %.2f -> %.2f", at, w.st.speed))
end)

test("let out with the revs up, the clutch kicks: a moment of extra power, then back", function()
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  w.step(5, 0)
  fake.pad_state.lb = true
  w.step(60, 1)
  fake.pad_state.lb = false
  w.step(2, 1)
  ok(w.st.power > 1.9, "power on the kick: " .. w.st.power)
  w.step(40, 1)
  ok(w.st.power <= 1.4001, "back to normal after: " .. w.st.power)
  ok(w.st.speed > 3, "pulled away: " .. w.kmh())
end)

test("let out with the revs down, or with the kick at 0, there's no kick", function()
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  w.step(5, 0)
  fake.pad_state.lb = true
  w.step(60, 0)
  fake.pad_state.lb = false
  w.step(2, 1)
  ok(w.st.power <= 1.0001, "no kick from idle: " .. w.st.power)
  fake.reset()
  local z = H.sim({config = H.with({clutch = true, clutch_kick = 0.0})})
  fake.enter(z.car)
  z.step(5, 0)
  fake.pad_state.lb = true
  z.step(60, 1)
  fake.pad_state.lb = false
  z.step(2, 1)
  ok(z.st.power <= 1.0001, "no kick at 0: " .. z.st.power)
end)

test("with the clutch held a shift is instant: the car pulls as soon as it's let out", function()
  local w = H.sim({config = H.with({clutch = true, shift_time = 0.5})})
  fake.enter(w.car)
  toFirstTop(w)
  fake.pad_state.lb = true
  w.step(3, 1)
  w.press("b")
  eq(w.gear(), "2", "shifted")
  fake.pad_state.lb = false
  local at = w.st.speed
  w.step(12, 1)
  ok(w.st.speed > at + 0.3, string.format("pulling at once, inside what would be the shift's gap: %.2f -> %.2f", at,
    w.st.speed))
end)

test("the clutch does nothing while the phone is open, and L1 goes back to the game", function()
  local w = H.sim({config = CLUTCH})
  fake.enter(w.car)
  w.step(30, 1)
  fake.phone_open = true
  fake.pad_state.lb = true
  w.step(30, 1)
  eq(w.st.hide, 0, "every button back to the game")
  local at = w.st.speed
  w.step(30, 1)
  ok(w.st.speed > at, "still driving")
  fake.phone_open = false
  w.step(30, 1)
  ok(w.st.hide & L1 ~= 0, "kept again once the phone is away")
end)

test("a keyboard key can be the clutch", function()
  local w = H.sim({config = H.with({clutch = true, key_clutch = '"C"'})})
  fake.enter(w.car)
  w.step(5, 0)
  fake.key("C", true)
  w.step(60, 1)
  ok(w.st.speed < 0.3, "held by the key: " .. w.kmh())
  fake.key("C", false)
  w.step(30, 1)
  ok(w.st.speed > 1, "let out: " .. w.kmh())
end)

test("the clutch's button and key are claimed while it's on", function()
  local w = H.sim({config = H.with({clutch = true, key_clutch = '"C"'})})
  w.step(2)
  local labels = {}
  for _, c in pairs(fake.key_claims) do labels[#labels + 1] = c.keys .. " " .. c.label end
  table.sort(labels)
  eq(table.concat(labels, ", "), "123 menu, 196 shift up, 197 shift down, 200 clutch, 33 shift up, 34 shift down, " ..
    "67 clutch", "claims")
  ok(w.logged("Circle up / Square down, clutch on L1, F12 opens the menu"), "the load line says so")
end)

-- ---- the limiter's buzz

test("on the limiter the pad buzzes in short pulses; not off it, and not with the buzz off", function()
  local function buzzes(w, frames, throttle)
    local n = 0
    for _ = 1, frames do
      for _, name in ipairs(w.calls(throttle)) do if name == "PAD::SET_CONTROL_SHAKE" then n = n + 1 end end
    end
    return n
  end
  local w = H.sim()
  fake.enter(w.car)
  w.step(60 * 12, 1)
  local on = buzzes(w, 60, 1)
  ok(on >= 7 and on <= 9, "about eight pulses a second on the limiter: " .. on)
  for _, c in ipairs(fake.called("PAD::SET_CONTROL_SHAKE")) do
    ok(c.args[3] == 255, "at full strength: " .. tostring(c.args[3]))
  end
  w.step(30, 0)
  eq(buzzes(w, 60, 0), 0, "none off the throttle")
  fake.reset()
  local q = H.sim({config = H.with({limiter_buzz = false})})
  fake.enter(q.car)
  q.step(60 * 12, 1)
  eq(buzzes(q, 60, 1), 0, "none with the buzz off")
end)

test("at the shift point the pad gives one firm tap, before the limiter's pulses: once a gear", function()
  local w = H.sim()
  fake.enter(w.car)
  local taps = 0
  w.step(60 * 12, 1)
  for _, c in ipairs(fake.called("PAD::SET_CONTROL_SHAKE")) do if c.args[2] >= 120 then taps = taps + 1 end end
  ok(taps >= 1, "a tap: " .. taps)
  local first = fake.called("PAD::SET_CONTROL_SHAKE")[1]
  ok(first and first.args[2] >= 120, "the tap comes first, then the pulses")
  -- up a gear and back to the shift point: one more tap
  local before = taps
  w.press("b")
  for _ = 1, 60 * 10 do w.step(1, 1) end
  taps = 0
  for _, c in ipairs(fake.called("PAD::SET_CONTROL_SHAKE")) do if c.args[2] >= 120 then taps = taps + 1 end end
  ok(taps == before + 1, "one more tap in the next gear: " .. before .. " then " .. taps)
end)

-- ---- the phone

test("with the phone open the drift camera stands aside for the game's own, and comes back when it closes", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  ok(w.st.rendering, "the drift camera shows")
  fake.phone_open = true
  w.step(2, 1)
  ok(not w.st.rendering, "the game's camera with the phone open")
  w.step(60, 1)
  ok(not w.st.rendering, "and while it stays open")
  fake.phone_open = false
  w.step(60, 1)
  ok(w.st.rendering, "back once it closes")
  fake.phone_open = true
  w.step(30, 1)
  fake.phone_open = false
  w.step(60, 1)
  ok(w.st.rendering, "and again")
  eq(w.count("the phone is open"), 1, "said once in the log")
end)

-- ---- race mode and the drift camera

test("race mode has no drift camera: the game's own shows, and the drift camera comes back with drift mode", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  ok(w.st.rendering, "the drift camera shows in drift mode")
  fake.press("F12")
  w.step(2, 1)
  ok(w.label("Drift camera"), "its checkbox is in the menu")
  -- tick race mode with the keyboard: the second row that takes input, after the on/off switch
  fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(1, 1)
  ok(w.store():find('"race":true', 1, true), "race mode ticked: " .. w.store())
  w.step(10, 1)
  ok(not w.st.rendering, "the game's own camera in race mode")
  ok(w.label("Drift camera: drift mode only"), "the menu says why")
  ok(not w.label("Swing speed"), "and has no camera sliders")
  fake.reset()
  local d = H.sim({config = H.with({drift_cam = true, race = true})})
  fake.enter(d.car)
  d.step(60 * 2, 1)
  ok(not d.st.rendering, "race mode from config.lua: no drift camera")
  eq(d.count("drift camera on"), 0, "never started")
end)

test("holding L1 for the game's wheel (weapons, healing, outfits) stands the drift camera aside, unless L1 is the " ..
  "clutch", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  ok(w.st.rendering, "the drift camera shows")
  fake.pad_state.lb = true
  w.step(20, 1)
  ok(not w.st.rendering, "the game's camera while L1 is held")
  eq(w.st.hide & L1, 0, "and L1 is the game's")
  fake.pad_state.lb = false
  w.step(60, 1)
  ok(w.st.rendering, "back after")
  fake.reset()
  local c = H.sim({config = H.with({drift_cam = true, clutch = true})})
  fake.enter(c.car)
  c.step(60 * 2, 1)
  fake.pad_state.lb = true
  c.step(20, 1)
  ok(c.st.rendering, "with the clutch on L1, L1 is the clutch: the drift camera stays")
end)
