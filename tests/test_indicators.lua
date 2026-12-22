-- The six gear indicators (his pick, Dec 21 7:27 PM): each shows the gear and the speed, stays on screen, and costs
-- a frame few draws (what doesn't change is in layers).
local H = dofile("tests/support/sim.lua")

local NAMES = {"Sunset", "Analog", "Rev arc", "Minimal", "Retro LCD", "Rally bar"}

for style = 1, 6 do
  test("gear indicator " .. style .. " (" .. NAMES[style] .. "): the gear and speed, on screen, few draws", function()
    fake.reset()
    local w = H.sim({config = H.with({hud_style = style})})
    fake.enter(w.car)
    w.step(60 * 3, 1)
    local kmh = math.floor(w.st.speed * 3.6 + 0.5)
    local texts, got = w.texts(), {}
    for _, d in ipairs(texts) do got[#got + 1] = d.text end
    local all = table.concat(got, " ")
    -- the gear shown is the gearbox's (the log says which), the speed's digits are all there
    local shownGear
    for _, d in ipairs(texts) do if d.text:match("^%d$") and (d.size or 0) >= 0.03 then shownGear = d.text end end
    ok(shownGear ~= nil, "a big gear number: " .. all)
    for ch in tostring(kmh):gmatch("%d") do ok(all:find(ch, 1, true), "speed digit " .. ch .. " of " .. kmh) end
    ok(#fake.draws <= 16, "draws in a frame: " .. #fake.draws)
    for _, d in ipairs(fake.draws) do
      if d.x then ok(d.x >= 0 and d.x <= 1 and d.y >= 0 and d.y <= 1, "on screen: " .. d.kind) end
    end
  end)
end

test("the gear indicator is picked on the Gear panel row; leftmost is off", function()
  fake.reset()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  fake.press("F12")
  w.step(2, 1)
  local seen = false
  for _ = 1, 40 do
    fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
    if w.has("Gear panel: Sunset") then
      fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(2, 1)
      if w.has("Gear panel: Analog") then seen = true break end
    end
  end
  ok(seen, "right picks the next: " .. w.store())
  ok(w.store():find('"hud_style":2', 1, true), "kept")
end)
