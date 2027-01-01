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
local ALL = {{}, {"Cars >"}, {"Cars >", "Gear settings >"}, {"Cars >", "Gear settings >", "Clutch and stalling >"},
  {"Cars >", "Brakes and drift >"}, {"Cars >", "Starting the car >"}, {"Bikes >"}, {"Screen >"}, {"Options >"},
  {"Options >", "Buttons >"}, {"Options >", "Buttons >", "Keyboard >"}, {"Camera >"}, {"Camera >", "Car camera >"},
  {"Camera >", "Bike camera >"}, {"Camera >", "Boat camera >"}, {"Camera >", "Swing and field of view >"}}
local INSIDE = {{"Camera >", "Car camera >", "Following >"}, {"Camera >", "Car camera >", "Head and position >"}}

test("the first page: what he is in, the places to go and how each stands, and no more", function()
  local w = open()
  local got = table.concat(w.rows(), "|")
  ok(got:find("Car: banshee|Cars: Manual|Bikes: Manual|Camera: Game's own|Screen: Sunset|Options|", 1, true), got)
  eq(w.hot(), "Cars: Manual", "where the cursor is")
end)

test("what belongs to a car is only on the Cars page, what belongs to a bike only on the Bikes page", function()
  local w = open()
  w.go("Cars >")
  for _, s in ipairs({"Starting the car", "Gears", "Race mode"}) do ok(label(s), "cars: " .. s) end
  for _, s in ipairs({"Kick", "heelie", "hop", "Hop", "Drag"}) do ok(not has(s), "cars: no " .. s) end
  w.go("Bikes >")
  for _, s in ipairs({"Gears", "Number of gears"}) do ok(w.seek(s), "bikes: " .. s) end
  for _, s in ipairs({"key", "Race", "rift", "amera"}) do ok(not has(s), "bikes: no " .. s) end
end)

test("looking through every page changes nothing, every page fits the screen, and every row says what it does", function()
  local w = open(C.with({cam_inside = true, clutch = true, ignition = true, bike_view = 2, boat_view = 4}))
  local all = {table.unpack(ALL)}
  for _, way in ipairs(INSIDE) do all[#all + 1] = way end
  for _, way in ipairs(all) do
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
  eq(w.foot(), "Every camera, for cars, bikes and boats", "and it goes on from there")
end)

test("the camera is one row: two of them can't be on at once", function()
  local w = open()
  w.go("Camera >", "Car camera >")
  ok(w.label("Camera: Game's own"), "as it comes")
  w.key("RIGHT")
  ok(w.label("Camera: Drift") and label("Fit to vehicle"), "one step right, and its settings")
  w.step(60, 1)
  ok(w.camOn(), "it is there")
  w.key("RIGHT")
  ok(w.label("Camera: In-car") and label("Preset"), "the next")
  ok(w.store():find('"drift_cam":false', 1, true) and w.store():find('"cam_inside":true', 1, true), w.store())
  w.key("RIGHT")
  ok(w.label("Camera: Game's own") and not label("Preset"), "and round")
  w.key("LEFT")
  ok(w.label("Camera: In-car"), "the other way")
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
  ok(w.hot() == "Dial: Sunset", "the cursor on a choice")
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
    local all = {table.unpack(ALL)}
    for _, way in ipairs(INSIDE) do all[#all + 1] = way end
    for _, way in ipairs(all) do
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
  look(C.with({drift_cam = true, clutch = true, ignition = true, bike_view = 2, boat_view = 2}))
end)

test("nothing is in two places: a page has one way to it, and all that is a camera's is under Camera", function()
  local w = open(C.with({drift_cam = true, bike_view = 2, boat_view = 2}))
  -- (a page's own Camera or Distance row is that camera's own; a setting all share stands once)
  local shared = {["Field of view"] = 0, ["Swing speed"] = 0, ["Avoid walls"] = 0, ["Smooth switching"] = 0,
    ["Bike camera"] = 0, ["Boat camera"] = 0, ["Car camera"] = 0}
  for _, way in ipairs(ALL) do
    ok(w.go(table.unpack(way)), "to " .. tostring(way[#way]))
    local title = way[#way] and way[#way]:sub(1, -3)
    for _, r in ipairs(w.rows()) do
      local name = r:gsub(": .*$", "")
      if shared[name] and name ~= title then shared[name] = shared[name] + 1 end
      if way[1] and way[1] ~= "Camera >" and way[1] ~= "Options >" then
        ok(not name:find("amera"), table.concat(way, " ") .. ": a camera's row: " .. r)
      end
    end
  end
  for name, n in pairs(shared) do eq(n, 1, name .. ": once") end
end)

test("Back from a camera's page is the Camera page, on its row", function()
  local w = open(C.with({drift_cam = true}))
  for _, r in ipairs({"Car camera >", "Bike camera >", "Boat camera >"}) do
    ok(w.go("Camera >", r), r)
    w.key("ESCAPE")
    w.step(2, 1)
    ok(label("Smooth switching") and w.hot():find(r:sub(1, -3), 1, true), "on its row: " .. tostring(w.hot()))
  end
end)

test("the Screen page is two rows: the dial, and the score ", function()
  local w = open()
  ok(w.go("Screen >"), "the page")
  for _, s in ipairs({"Balance dial", "Drift score", "Wheelie length", "Speed in", "Rumble"}) do
    ok(not label(s), "no row for " .. s)
  end
  w.key("LEFT")
  eq(w.hot(), "Dial: Off")
  ok(w.store():find('"gear_panel":false', 1, true), w.store())
  w.key("RIGHT")
  eq(w.hot(), "Dial: Sunset")
  ok(w.store():find('"gear_panel":true', 1, true), w.store())
  ok(w.click("Score"), "the score off")
  ok(w.store():find('"drift_score":false', 1, true), w.store())
  ok(w.click("Score"), "and on")
  ok(w.store():find('"drift_score":true', 1, true), w.store())
  ok(w.go("Options >") and label("Speed in") and label("Rumble"), "the other two are under Options")
end)

test("one row each for the rumble, the gears and too high a gear; all the way left is off", function()
  local w = open()
  local function to(name)
    for _ = 1, 12 do if (w.hot() or ""):find("^" .. name) then return end w.key("DOWN") end
    error("no row " .. name .. ": " .. table.concat(w.rows(), "|"))
  end
  local function kept(s) ok(w.store():find(s, 1, true), s .. " in " .. w.store()) end
  ok(w.go("Options >"), "options") to("Rumble")
  w.key("LEFT", 14) eq(w.hot(), "Rumble: Off") kept('"limiter_buzz":false')
  w.key("RIGHT", 2) eq(w.hot(), "Rumble: 0.5") kept('"limiter_buzz":true') kept('"buzz_strength":0.5')
  ok(w.go("Cars >", "Gear settings >"), "gears") to("Number of gears")
  w.key("LEFT", 10) eq(w.hot(), "Number of gears: Each car's own") kept('"car_gears":true')
  w.key("RIGHT", 3) eq(w.hot(), "Number of gears: 4") kept('"car_gears":false') kept('"gears":4')
  ok(w.go("Cars >", "Gear settings >", "Clutch and stalling >"), "the clutch's page") to("Too high a gear")
  for _ = 1, 3 do if not w.hot():find("No effect", 1, true) then w.key("RIGHT") end end
  kept('"lug":false')
  w.key("RIGHT") eq(w.hot(), "Too high a gear: Bogs") kept('"lug":true') kept('"stall":false')
  w.key("RIGHT") eq(w.hot(), "Too high a gear: Bogs and stalls") kept('"stall":true')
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
