-- The one menu: short, a page for each thing, and nothing on a page that isn't its own.
local C = dofile("tests/support/carsim.lua")

local function label(s)
  for _, d in ipairs(fake.draws) do
    if (d.kind == "text" or d.kind == "text_styled") and d.text == s then return d end
  end
end
local function has(s)
  for _, d in ipairs(fake.draws) do if type(d.text) == "string" and d.text:find(s, 1, true) then return true end end
  return false
end
local function open(config, more)
  local w = C.sim({config = config or C.CONFIG, store = more})
  fake.enter(w.car)
  w.step(30, 1)
  fake.press("F12")
  w.step(3, 1)
  return w
end
-- every page, by the way to it, with everything on that opens one
local ALL = {{}, {"Cars >"}, {"Cars >", "Gear settings >"}, {"Cars >", "Gear settings >", "Clutch and stalling >"}, {"Cars >", "Brakes and drift >"}, {"Bikes >"},
  {"Camera >"}, {"Camera >", "In-car view settings >"},
  {"Camera >", "In-car view settings >", "Following >"}, {"Camera >", "In-car view settings >", "Head and position >"},
  {"Screen >"}, {"Cars >", "Key settings >"}, {"Options >"}, {"Options >", "Buttons >"},
  {"Options >", "Buttons >", "Keyboard >"}}

test("the first page: what he is in, the places to go and how each stands, and no more", function()
  local w = open()
  local got = table.concat(w.rows(), "|")
  ok(got:find("Car: banshee|Cars: Manual|Bikes: Manual|Camera: Game's own|Screen: km/h|Options|", 1, true), got)
  eq(w.hot(), "Cars: Manual", "where the cursor is")
end)

test("what belongs to a car is only on the Cars page, what belongs to a bike only on the Bikes page", function()
  local w = open()
  w.go("Cars >")
  for _, s in ipairs({"Turn the key to start", "Gears", "Race mode"}) do ok(label(s), "cars: " .. s) end
  for _, s in ipairs({"Kick", "heelie", "hop", "Hop", "Drag"}) do ok(not has(s), "cars: no " .. s) end
  w.go("Bikes >")
  for _, s in ipairs({"Gears", "Number of gears"}) do ok(w.seek(s), "bikes: " .. s) end
  for _, s in ipairs({"key", "Race", "rift", "amera"}) do ok(not has(s), "bikes: no " .. s) end
end)

test("looking through every page changes nothing, every page fits the screen, and every row says what it does", function()
  local w = open(C.with({cam_inside = true, clutch = true, ignition = true}))
  for _, way in ipairs(ALL) do
    ok(w.go(table.unpack(way)), "to " .. (way[#way] or "the first page"))
    -- down through its rows with the keys, once round: each one the cursor is on has a line at the foot
    local first, n = w.hot(), 0
    repeat
      local foot = w.foot()
      ok(foot and #foot >= 6, (way[#way] or "first") .. ", " .. tostring(w.hot()) .. ": " .. tostring(foot))
      for _, d in ipairs(fake.draws) do
        if d.kind == "text" and d.font >= 64 then
          ok(d.y + d.size <= 0.85, (way[#way] or "first") .. ": too low: " .. d.text)
          ok(not d.text:find("%.%.$"), (way[#way] or "first") .. ": cut short: " .. d.text)
        end
      end
      w.key("DOWN")
      n = n + 1
    until w.hot() == first or n > 30
    ok(n >= 2 and n <= 30, (way[#way] or "first") .. ": rows: " .. n)
  end
  eq(w.store(), "", "nothing kept")
end)

test("Back, Escape and Circle's way out: the cursor is on the row that led there", function()
  local w = open()
  fake.mouse_state = nil
  while not w.hot():find("^Bikes") do w.key("DOWN") end
  eq(w.foot(), "Who shifts, and how many gears", "on Bikes")
  w.key("RETURN")
  w.step(2, 1)
  ok(label("Bikes") and label("Gears"), "in")
  eq(w.foot(), "Who shifts: you, or the game", "the cursor on its first row")
  w.key("ESCAPE")
  w.step(3, 1)
  eq(w.foot(), "Who shifts, and how many gears", "out: on Bikes again")
  w.key("DOWN")
  eq(w.foot(), "The drift camera and the in-car view", "and it goes on from there")
end)

test("the camera is one row: two of them can't be on at once", function()
  local w = open()
  w.go("Camera >")
  ok(w.label("Car camera: Game's own"), "as it comes")
  w.key("RIGHT")
  ok(w.label("Car camera: Drift") and label("Drift camera settings"), "one step right, and its settings")
  w.step(60, 1)
  ok(w.camOn(), "it is there")
  w.key("RIGHT")
  ok(w.label("Car camera: In-car") and label("In-car view settings"), "the next")
  ok(w.store():find('"drift_cam":false', 1, true) and w.store():find('"cam_inside":true', 1, true), w.store())
  w.key("RIGHT")
  ok(w.label("Car camera: Game's own") and not has(" settings"), "and round")
  w.key("LEFT")
  ok(w.label("Car camera: In-car"), "the other way")
end)

test("the line at the top says what the vehicle is taken for and why its engine is off", function()
  local w = C.sim({config = C.with({ignition = true})})
  fake.pad_state = {lx = 0, ly = 0}
  fake.press("F12")
  w.step(3, 0)
  ok(label("On foot: get in a car or on a bike"), "on foot")
  fake.press("F12")
  w.step(3, 0)
  fake.enter(w.car)
  w.step(5, 0)
  fake.press("F12")
  w.step(3, 0)
  ok(label("Car: banshee, engine off: turn the key"), "a car")
end)

test("Reset asks once, then puts everything back, on both sides at once", function()
  local w = open(nil, '{"menu":{"gears":4,"units":"mph"}}')
  ok(w.click("Reset all settings"), "pressed")
  ok(label("Sure? Press again") and w.store():find('"gears":4', 1, true), "asked; nothing lost yet")
  ok(w.click("Sure? Press again"), "pressed again")
  ok(not w.store():find('"menu"', 1, true), w.store())
  ok(fake.noted("every setting is back at its default"), "said")
  fake.press("F12")
  w.step(5, 1)
  ok(w.label("/6"), "six gears again")
end)

test("the pad's buttons, held, open it and close it, and closing it so moves no setting", function()
  local w = C.sim()
  fake.enter(w.car)
  w.step(30, 1)
  fake.pad_state.rb = true
  w.step(3, 1)
  fake.pad_state.right = true
  w.step(35, 1)
  ok(w.menuUp(), "open")
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  w.go("Screen >")
  w.step(3, 1)
  ok(w.hot() == "Gear panel: Sunset", "the cursor on a choice")
  fake.pad_state.right = true
  w.step(2, 1)
  fake.pad_state.rb = true
  w.step(35, 1)
  ok(not w.menuUp(), "shut")
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(not w.store():find('"panel_style":2', 1, true), "the choice is as it was: " .. w.store())
end)

test("config.lua has a line for every setting, and settings.lua the same starting value", function()
  local t = assert(load(C.SHIPPED))()
  fake.files["beside.lua"] = [[
    local SET = require("settings")
    for k, v in pairs(SET.DEFAULTS) do
      vh.log("default " .. k .. " = " .. (type(v) == "table" and "table" or tostring(v)))
    end
    return {frame = function() end, tell = function() end}
  ]]
  C.sim()
  local n = 0
  for _, l in ipairs(fake.logs) do
    local k, v = tostring(l):match("default ([%w_]+) = (.*)")
    if k then
      n = n + 1
      ok(t[k] ~= nil, "config.lua has no " .. k)
      local mine = type(t[k]) == "table" and "table" or tostring(t[k])
      ok(mine == v or tonumber(mine) and tonumber(mine) == tonumber(v), k .. ": " .. mine .. " and " .. v)
    end
  end
  ok(n > 60, "looked at " .. n)
end)

test("without its fonts, its pictures or rounded boxes the menu is there all the same, and every row works", function()
  local w = C.sim({config = C.CONFIG})
  fake.mod_vh.font = function() error("no fonts") end
  fake.mod_vh.texture = function() error("no pictures") end
  fake.enter(w.car)
  w.step(30, 1)
  fake.press("F12")
  w.step(3, 1)
  local seen = {}
  for _, d in ipairs(fake.draws) do
    if d.kind == "text" then seen[d.text] = d.font end
    ok(d.kind ~= "image", "no picture")
  end
  eq(seen.Cars, 1, "in the game's letters")
  ok(seen.Close and seen["Car: banshee"], "whole")
  w.key("DOWN", 2)
  w.key("RETURN")
  w.step(3, 1)
  w.key("RIGHT")
  ok(w.store():find('"drift_cam":true', 1, true), "worked: " .. w.store())
end)

test("no page of settings has to be scrolled, whatever is switched on", function()
  local function look(config)
    fake.reset()
    local w = C.sim({config = config})
    fake.enter(w.car)
    w.step(30, 1)
    fake.press("F12")
    w.step(3, 1)
    for _, way in ipairs(ALL) do
      -- (the keyboard's keys are a plain list; a page there is only with something on may not be there now)
      if way[#way] ~= "Keyboard >" and w.go(table.unpack(way)) then
        for _, d in ipairs(fake.draws) do
          ok((d.kind == "gradient" and d.from or d.color) ~= 0x8A4A80FF, (way[#way] or "the first page") .. " scrolls: " ..
            table.concat(w.rows(), "|"))
        end
      end
    end
  end
  look(C.with({cam_inside = true, clutch = true, ignition = true, car_gears = false, lug = true}))
  look(C.with({drift_cam = true, clutch = true, ignition = true}))
end)


test("the settings the older version kept are taken over, once", function()
  local w = C.sim({store = '{"menu":{"enabled":false,"hud":false,"hud_style":3,"gears":4,"units":"mph","_version":' ..
    '"1.7.0","_file":{"gears":"n:6"}},"score":{"best":1234}}'})
  w.step(5)
  local s = w.store()
  for _, x in ipairs({'"manual_cars":false', '"manual_bikes":false', '"gear_panel":false', '"panel_style":3', '"gears":4',
      '"units":"mph"', '"best":1234'}) do ok(s:find(x, 1, true), x .. " in " .. s) end
  for _, x in ipairs({'"enabled"', '"hud"', '"hud_style"'}) do ok(not s:find(x, 1, true), "no " .. x .. " in " .. s) end
  ok(w.logged("the settings of the older ViceShift are taken over"), "said in the log")
end)
