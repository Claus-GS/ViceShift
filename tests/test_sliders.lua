-- Every slider of the menu, on every page. A press moves it one step, down as well as up, over its whole range, by
-- the pad and by the keys; the saved value shows again when the mod loads, and steps on from there both ways; and
-- closing the menu with the pad's combo leaves the slider under the cursor as it was.
--
-- His report (Dec 22): a slider of his developer page went up in whole steps and never down (its value was rounded
-- as a whole number), and his word on it: "Make sure that doesn't happen on any other slider or test them all."
-- The second way a slider only ever went up was found by this file: the combo that closes the menu has D-pad right
-- in it, a step up for the slider under the cursor.
local H = dofile("tests/support/sim.lua")

-- {the row's label, lowest, highest, step, the setting}; page: the main page's button that opens the row's page;
-- sub: the button on that page that opens a page inside it; with: settings the page needs to show the row; share:
-- shown in percent, kept as a share of 1
local PAGES = {
  {rows = {
    {"Shift rumble", 0, 3, 0.25},
    {"Gear panel:", 0, 6, 1, starts = true},  -- (its label ends with the panel's name)
  }},
  {page = "Gearing >", rows = {
    {"Gears", 2, 10, 1, key = "gears"},
    {"Gear spread", 0.4, 1.2, 0.05, key = "spacing"},
    {"Gear length", 0.5, 1.5, 0.05, key = "top_speed_scale"},
    {"Drift torque", 1, 2.5, 0.1, key = "low_gear_torque"},
    {"Shift time", 0, 0.5, 0.02, key = "shift_time"},
    {"Clutch kick", 0, 3, 0.1, key = "clutch_kick"},
  }},
  {page = "Braking >", rows = {
    {"Brake strength", 0.5, 2, 0.1, key = "brake_strength"},
    {"Engine braking", 0, 6, 0.25, key = "engine_braking"},
  }},
  {page = "Drift camera settings >", rows = {
    {"Swing", 0, 1, 0.05, key = "cam_swing"},
    {"Swing speed", 1, 12, 0.5, key = "cam_lag"},
    {"Distance", 2.5, 12, 0.25, key = "cam_distance"},
    {"Height", 0.5, 4, 0.1, key = "cam_height"},
    {"Field of view", 40, 100, 1, key = "cam_fov"},
  }},
  -- (the view from its highest: a step down is a change to keep)
  {page = "In-car view settings >", with = {neck_view = 3}, rows = {
    {"View:", 1, 3, 1, key = "neck_view", starts = true},  -- (its label ends with the view's name)
    {"Preset:", 1, 6, 1, starts = true},  -- (its label ends with the preset's name; from Standard, the defaults)
  }},
  {page = "In-car view settings >", sub = "Following >", rows = {
    {"Slide amount %", 10, 100, 5, key = "neck_slide_amount", share = true},
    {"Slide speed %", 25, 400, 5, key = "neck_slide_speed", share = true},
    {"Slide starts at %", 0, 200, 5, key = "neck_slide_from", share = true},
    {"Track amount %", 30, 100, 5, key = "neck_track_amount", share = true},
    {"Track speed %", 25, 400, 5, key = "neck_track_speed", share = true},
    {"Track distance", 10, 40, 5, key = "neck_track_distance"},
  }},
  {page = "In-car view settings >", sub = "Following >", with = {neck_track = false, neck_slide = false}, rows = {
    {"Steering following", 0, 200, 5, key = "neck_steering", share = true},
    {"Steering speed %", 25, 400, 5, key = "neck_steer_speed", share = true},
  }},
  {page = "In-car view settings >", sub = "Head and position >", rows = {
    {"Lean in corners %", 0, 200, 5, key = "neck_lean", share = true},
    {"Head tilt %", 0, 200, 5, key = "neck_tilt", share = true},
    {"Braking and power %", 0, 200, 5, key = "neck_push", share = true},
    {"Bumps %", 0, 200, 5, key = "neck_bumps", share = true},
    {"Seat height", -0.15, 0.15, 0.01, key = "neck_seat_height"},
    {"Seat forward", -0.2, 0.3, 0.01, key = "neck_seat_forward"},
  }},
  {page = "In-car view settings >", sub = "Head and position >", with = {neck_view = 2}, rows = {
    {"Hood view height", -0.5, 0.5, 0.05, key = "neck_hood_height"},
    {"Hood view forward", -1, 1, 0.05, key = "neck_hood_forward"},
  }},
  {page = "In-car view settings >", sub = "Head and position >", with = {neck_view = 3}, rows = {
    {"Bumper view height", -0.5, 0.5, 0.05, key = "neck_bumper_height"},
    {"Bumper view forward", -1, 1, 0.05, key = "neck_bumper_forward"},
  }},
}

-- a fresh game with the menu open (one game at a time on the rig), every slider's row showing
local function world(p, store)
  fake.reset()
  local config = H.with(p.with or {}, H.with({drift_cam = true, clutch = true, cam_inside = true}))
  local w = H.sim({config = config, store = store or "{}"})
  fake.enter(w.car)
  w.step(6, 1)
  fake.press("F12")
  w.step(3, 1)
  return w
end
local function page(w, p)
  if p.page then ok(w.click(p.page), "the main page has no " .. p.page) end
  if p.sub then
    w.step(2, 1)
    ok(w.click(p.sub), p.page .. " has no " .. p.sub)
  end
end
local function rowOf(w, r)
  return r.starts and w.has(r[1]) or w.label(r[1])
end
-- the cursor on the slider's row (the mouse over it, not pressed)
local function onto(w, r)
  local b = rowOf(w, r)
  ok(b, "no row " .. r[1])
  fake.mouse_state = {x = b.x + 0.01, y = b.y + 0.005, left = false, inside = true}
  w.step(1, 1)
end
-- the number the slider shows, on its row's right
local function shown(w, r)
  local b = rowOf(w, r)
  ok(b, "no row " .. r[1])
  for _, d in ipairs(w.texts()) do
    if d ~= b and d.y and math.abs(d.y - b.y) < 1e-9 and tonumber(d.text) then return tonumber(d.text) end
  end
  error("the row " .. r[1] .. " shows no number")
end
local function press(w, dir, how)
  if how == "pad" then
    fake.pad_state[dir] = true w.step(1, 1) fake.pad_state[dir] = false w.step(1, 1)
  else
    fake.key(dir:upper(), true) w.step(1, 1) fake.key(dir:upper(), false) w.step(1, 1)
  end
end
local function near(a, b) return math.abs(a - b) < 0.0051 end
local function steps(r) return math.floor((r[3] - r[2]) / r[4] + 0.5) end
-- the setting as the store has it
local function kept(w, r)
  local v = tonumber(w.store():match('"' .. r.key .. '":([%-%d%.eE]+)'))
  return v and r.share and v * 100 or v
end

-- N + 2 presses one way: each moves the slider a step till its end, where it stays. Says how many moved it.
local function run(w, r, dir, how)
  local by = dir == "left" and -r[4] or r[4]
  local last = dir == "left" and r[2] or r[3]
  local v, moves = shown(w, r), 0
  for _ = 1, steps(r) + 2 do
    press(w, dir, how)
    local now = shown(w, r)
    local what = string.format("%s, %s by the %s from %.4g", r[1], dir, how, v)
    if near(v, last) then
      ok(near(now, v), what .. " (its end): it moved to " .. now)
    else
      ok(near(now, v + by), what .. ": " .. now .. ", not " .. (v + by))
      moves = moves + 1
      if r.key then
        local k = kept(w, r)
        ok(k and math.abs(k - (v + by)) < 1e-6, what .. ": kept as " .. tostring(k))
      end
    end
    v = now
  end
  ok(near(v, last), r[1] .. ": " .. dir .. " ends at " .. v .. ", not " .. last)
  return moves
end

test("this file lists every slider the menu's pages show", function()
  for _, p in ipairs(PAGES) do
    local w = world(p)
    page(w, p)
    local found = 0
    for _, d in ipairs(w.texts()) do
      if d.align == 2 and tonumber(d.text) then  -- a slider's number, on its row's right
        local label
        for _, l in ipairs(w.texts()) do
          if l ~= d and l.y and math.abs(l.y - d.y) < 1e-9 and not tonumber(l.text) then label = l.text end
        end
        local listed = false
        for _, r in ipairs(p.rows) do
          listed = listed or label == r[1] or (r.starts and label and label:sub(1, #r[1]) == r[1]) or false
        end
        ok(listed, "a slider this file doesn't walk: " .. tostring(label))
        found = found + 1
      end
    end
    eq(found, #p.rows, "sliders on the page " .. (p.sub or p.page or "main"))
    if p.page then ok(w.click("Back"), "Back") end
  end
end)

for _, how in ipairs({"pad", "keys"}) do
  test("every slider goes one step a press, down to its lowest, up to its highest and down again, by the " .. how,
    function()
    for _, p in ipairs(PAGES) do
      for _, r in ipairs(p.rows) do
        local w = world(p)
        page(w, p)
        onto(w, r)
        run(w, r, "left", how)
        eq(run(w, r, "right", how), steps(r), r[1] .. ": steps up over the whole range")
        eq(run(w, r, "left", how), steps(r), r[1] .. ": steps down over the whole range")
        ok(not w.logged("stopped after an error"), r[1] .. ": no error")
      end
    end
  end)
end

-- The store as the game may give it back: as written, with whole numbers as integers (1.0 comes back as 1: Drift
-- torque stuck there, Dec 21), and with whole numbers as floats.
local function stores(text)
  local out = {text}
  local ints = text:gsub("(%d)%.0([,}%]])", "%1%2")
  if ints ~= text then out[#out + 1] = ints end
  local floats = text:gsub("([:%[,])(%-?%d+)([,}%]])", "%1%2.0%3")
  if floats ~= text then out[#out + 1] = floats end
  return out
end

test("saved at its lowest, its highest or any whole number, a slider shows that value when the mod loads again " ..
  "and steps down and up from it", function()
  for _, p in ipairs(PAGES) do
    for _, r in ipairs(p.rows) do
      local w = world(p)
      page(w, p)
      onto(w, r)
      for _ = 1, steps(r) + 2 do press(w, "left", "pad") end
      local saved = {}
      for k = 0, steps(r) do
        local v = shown(w, r)
        if k == 0 or k == steps(r) or near(v, math.floor(v + 0.5)) then
          saved[#saved + 1] = {v = v, text = w.store()}
        end
        press(w, "right", "pad")
      end
      for _, s in ipairs(saved) do
        for n, text in ipairs(stores(s.text)) do
          local what = string.format("%s saved at %.4g (store %d)", r[1], s.v, n)
          local w2 = world(p, text)
          page(w2, p)
          onto(w2, r)
          ok(near(shown(w2, r), s.v), what .. ": loaded again it shows " .. shown(w2, r))
          local low = math.max(r[2], s.v - r[4])
          press(w2, "left", "pad")
          ok(near(shown(w2, r), low), what .. ": a step down gave " .. shown(w2, r))
          press(w2, "right", "pad")
          press(w2, "right", "pad")
          local high = math.min(r[3], low + 2 * r[4])
          ok(near(shown(w2, r), high), what .. ": then two steps up gave " .. shown(w2, r) .. ", not " .. high)
          ok(not w2.logged("stopped after an error"), what .. ": no error")
        end
      end
    end
  end
end)

-- A store's values in the keys' order (the rig writes a table's keys in no fixed order, and a preset is many keys)
local function canon(json)
  local t = {}
  for pair in json:gmatch('"[%w_]+":[^,{}]+') do t[#t + 1] = pair end
  table.sort(t)
  return table.concat(t, ",")
end

-- The pad's combo that closes the menu: which of its two buttons lands first, and by how much
local ORDERS = {
  {"both in one frame", function() fake.pad_state.rb, fake.pad_state.right = true, true end},
  {"R1 a frame first", function(w) fake.pad_state.rb = true w.step(1, 1) fake.pad_state.right = true end},
  {"the arrow a frame first", function(w) fake.pad_state.right = true w.step(1, 1) fake.pad_state.rb = true end},
  {"the arrow five frames first", function(w) fake.pad_state.right = true w.step(5, 1) fake.pad_state.rb = true end},
}

test("closing the menu with the pad's combo leaves the slider under the cursor as it was, whichever of the combo's " ..
  "buttons lands first; what was set before stays", function()
  for _, p in ipairs(PAGES) do
    for _, r in ipairs(p.rows) do
      for _, o in ipairs(ORDERS) do
        local w = world(p)
        page(w, p)
        onto(w, r)
        press(w, "left", "pad")
        press(w, "left", "pad")  -- (set by the player: this stays)
        local before, store = shown(w, r), w.store()
        ok(store ~= "{}", r[1] .. ": the two steps down were kept")
        fake.mouse_state = {x = 0.9, y = 0.9}  -- (the mouse away: the cursor stays on the row)
        w.step(1, 1)
        o[2](w)
        w.step(40, 1)
        fake.pad_state.rb, fake.pad_state.right = false, false
        w.step(3, 1)
        local what = r[1] .. ", " .. o[1]
        ok(not w.label("Manual gears") and not w.label("Back"), what .. ": the menu closed")
        eq(canon(w.store()), canon(store), what .. ": the store")
        fake.press("F12")
        w.step(3, 1)
        page(w, p)
        ok(near(shown(w, r), before), what .. ": " .. before .. " before, " .. shown(w, r) .. " after")
      end
    end
  end
end)

test("a press of the combo's arrow alone still moves a slider, however long it is held, and a short tap of the " ..
  "whole combo doesn't close the menu", function()
  local p = PAGES[2]
  local r = p.rows[2]  -- Gear spread
  local w = world(p)
  page(w, p)
  onto(w, r)
  fake.mouse_state = {x = 0.9, y = 0.9}
  w.step(1, 1)
  local v = shown(w, r)
  fake.pad_state.right = true
  w.step(60, 1)  -- (a second: no R1, no closing)
  fake.pad_state.right = false
  w.step(2, 1)
  ok(w.label("Gear spread"), "still open")
  ok(near(shown(w, r), v + r[4]), "one step up, and it stays: " .. shown(w, r))
  -- R1 held (a finger resting on it) while the left arrow, not in the combo, steps down: kept
  fake.pad_state.rb = true
  w.step(2, 1)
  press(w, "left", "pad")
  press(w, "left", "pad")
  ok(near(shown(w, r), v - r[4]), "two steps down with R1 held: " .. shown(w, r))
  -- a short tap of both: under half a second the menu stays, and so does the arrow's step (he sees it)
  fake.pad_state.right = true
  w.step(10, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(w.label("Gear spread"), "still open after a short tap")
  ok(near(shown(w, r), v), "the tap's step up stays: " .. shown(w, r))
end)
