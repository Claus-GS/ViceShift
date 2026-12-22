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

-- His word (Dec 22, 12:09 AM): "on the gear panel rev arc number 3, the shift number is over the 4,000 RPM bar".
test("Rev arc: none of the scale's numbers is under the gear or the speed", function()
  fake.reset()
  local w = H.sim({config = H.with({hud_style = 3})})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  -- the scale's numbers are in the layer of what doesn't move: 0 to 8, small, once each
  local scale, off = {}, {}
  for _, d in ipairs(fake.draws) do
    if d.kind == "layer" then off[d.layer] = {d.dx or 0, d.dy or 0} end
  end
  for id, layer in pairs(fake.layers) do
    if layer and off[id] then
      for _, d in ipairs(layer) do
        if d.kind == "text" and tostring(d.text):match("^[0-8]$") and (d.size or 1) < 0.02 then
          scale[#scale + 1] = {text = d.text, x = d.x + off[id][1], y = d.y + off[id][2], size = d.size}
        end
      end
    end
  end
  eq(#scale, 9, "the scale's nine numbers")
  -- what moves: the gear (big) and the speed's digits. A letter is about 0.6 of its height wide; x is in screen
  -- widths, y and sizes in screen heights
  local wide = 0.6 * 9 / 16
  local n = 0
  for _, d in ipairs(w.texts()) do
    if type(d.text) == "string" and d.text:match("^%d$") and (d.size or 0) >= 0.015 then
      n = n + 1
      for _, k in ipairs(scale) do
        local apartX = math.abs(d.x - k.x) >= (d.size + k.size) * wide / 2
        local apartY = k.y + k.size <= d.y + d.size * 0.12 or k.y >= d.y + d.size
        ok(apartX or apartY, string.format("the scale's %s (%.4f, %.4f) is clear of \"%s\" (%.4f, %.4f, size %.4f)",
          k.text, k.x, k.y, d.text, d.x, d.y, d.size))
      end
    end
  end
  ok(n >= 2, "the gear and the speed were looked at: " .. n)
end)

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

-- (found in the rework, Dec 21: with any indicator but the first, each frame the score box showed made every
-- lettering style again, and ViceHook gives a mod 256 of them: after a few frames all lettering went plain)
for _, style in ipairs({1, 3, 6}) do
  test("indicator " .. style .. " with the drift score showing: no lettering style is made twice", function()
    fake.reset()
    local w = H.sim({config = H.with({hud_style = style, drift_score = true})})
    fake.enter(w.car)
    w.step(60, 1)
    local a = math.rad(30)
    w.st.travel = {x = math.sin(a), y = math.cos(a)}
    for _ = 1, 120 do w.st.speed = 20 w.step(1, 0) end
    ok(w.label("x1"), "the score box shows")
    local made = #fake.text_styles
    for _ = 1, 120 do w.st.speed = 20 w.step(1, 0) end
    ok(#fake.text_styles <= made + 2, "styles made in two more seconds of it: " .. (#fake.text_styles - made))
    ok(#fake.text_styles < 60, "styles in all: " .. #fake.text_styles)
  end)
end

test("going through all six indicators and back: each one's layers are its own", function()
  fake.reset()
  local w = H.sim({config = H.with({hud_style = 1})})
  fake.enter(w.car)
  w.step(30, 1)
  local function firstLayer()  -- how much is in the layer a frame draws first (the indicator's still art)
    for _, d in ipairs(fake.draws) do if d.kind == "layer" then return #fake.layers[d.layer] end end
  end
  local sunset, layersBefore = firstLayer(), #fake.layers
  ok(sunset and sunset > 20, "the sunset panel's art is in a layer: " .. tostring(sunset))
  fake.press("F12") w.step(2, 1)
  local at  -- (down the rows, trying right on each, until the Gear panel row answers)
  for _ = 1, 40 do
    fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
    fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(3, 1)
    if w.has("Gear panel: Analog") then at = true break end
  end
  ok(at, "on the Gear panel row")
  local seen = {}
  for _ = 1, 4 do
    fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(3, 1)
    for _, n in ipairs(NAMES) do if w.has("Gear panel: " .. n) then seen[n] = true end end
    ok(w.gear() ~= nil, "a gear shows")
  end
  ok(seen["Rev arc"] and seen["Minimal"] and seen["Retro LCD"] and seen["Rally bar"], "went through them all")
  for _ = 1, 5 do fake.key("LEFT", true) w.step(1, 1) fake.key("LEFT", false) w.step(3, 1) end
  ok(w.has("Gear panel: Sunset"), "back on the first")
  eq(firstLayer(), sunset, "the sunset panel's own art is in its layer again, not the last indicator's")
  ok(#fake.text_styles < 120, "styles in all: " .. #fake.text_styles)
  local made, freed = #fake.layers - layersBefore, 0
  for i = layersBefore + 1, #fake.layers do if not fake.layers[i] then freed = freed + 1 end end
  -- (a lit layer for each count of lit segments, up to the longest scale's 30, and the shift lights')
  ok(made <= 40 and freed == 0, "layers made going through them all: " .. made .. ", thrown away: " .. freed)
end)
