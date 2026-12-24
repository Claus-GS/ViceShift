-- The Developer page (mod/dev.lua: part of the mod since 1.5.0, his word Dec 22: "keep the developer, for people to
-- mess around, maybe make improvements") and the release's files, cut as scripts/build.sh cuts them: every block
-- between "-- >>> dev" and "-- <<< dev" is the developer's measuring (the frame-rate meter, the timing split, the
-- camera's frame recorder) and never ships. His word (Dec 23, 3:42 AM): "for the Liberty City install version, make
-- sure it doesn't have the frame recorder."
local H = dofile("tests/support/sim.lua")

local function readFile(p)
  local f = assert(io.open(p, "rb"))
  local t = f:read("a")
  f:close()
  return t
end

-- a stand-in for dev.lua: one label, one button back
local DEV = [[
local D = {}
function D.page()
  vh.ui.label("DEV PAGE")
  vh.ui.label("gears " .. tostring(cfg.gears))
  if vh.ui.button("Main menu") then S.devPage, S.menuTop = false, true end
end
return D
]]

-- a file as the release has it
local function cut(path)
  local out, keep = {}, true
  for line in (readFile(path) .. "\n"):gmatch("(.-)\r?\n") do
    if line:match("^ *%-%- >>> dev") then
      keep = false
    elseif line:match("^ *%-%- <<< dev") then
      keep = true
    elseif keep then
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end
-- main.lua as the release has it, in a folder of its own (made once)
local RELEASE = "build/release-test"
local function releaseDir()
  os.execute('mkdir -p "' .. RELEASE .. '"')
  local f = assert(io.open(RELEASE .. "/main.lua", "wb"))
  f:write(cut("mod/main.lua"))
  f:close()
  f = assert(io.open(RELEASE .. "/manifest.ini", "wb"))
  f:write(readFile("mod/manifest.ini"))
  f:close()
  return RELEASE
end

local function click(w, label)
  local b = w.label(label)
  if not b then return false end
  fake.mouse_state = {x = b.x + 0.01, y = b.y + 0.005, left = false, inside = true}
  w.step(1, 1)
  fake.mouse_state.left = true
  w.step(1, 1)
  fake.mouse_state.left = false
  w.step(3, 1)
  return true
end
local function onScreen(what)
  local low = 0
  for _, d in ipairs(fake.draws) do
    if d.y then
      local bottom = d.kind == "text" and d.y + d.size or (d.h and d.y + d.h) or d.y
      if bottom > low then low = bottom end
    end
  end
  ok(low <= 1.0005, what .. ": drawn below the screen, at y " .. low)
end
-- the description at the page's foot, and the words of the row the cursor is on
local function tip(w)
  local t = w.text(function(d) return d.color == 0xFFB3D4FF and d.font == 1 end)
  return t and t.text or nil
end
local function hot()
  local box
  for _, d in ipairs(fake.draws) do
    if d.kind == "rect" and d.color == 0xFF4FA338 then box = d end
  end
  if not box then return nil end
  for _, d in ipairs(fake.draws) do
    if d.kind == "text" and d.y and d.y >= box.y and d.y < box.y + box.h and (d.align or 0) == 0 then return d.text end
  end
end
local function down(w) fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1) end

-- the measuring tools' words: none of them in a file of the release
local MEASURING = {">>> dev", "<<< dev", "HAND.lap", "LAP_MS", "kindSay", "DEV.frame", "dev.frame", "dev: perf",
  "viceshift:meter", "viceshift:spent",
  "a slow frame",
  -- the camera's frame recorder
  "camRecord", "camdebug", "HAND.rec", "cfg.cam_debug", "DEFAULTS.cam_debug", "GET_FINAL_RENDERED_CAM", "write_file"}
-- the Developer page's rows, as mod/dev.lua names them
local ROWS = {"Aim ease (1/s)", "Dead point (deg)", "Dead point catch-up (s)", "Settle before rest (s)",
  "Side look swing (s)", "Look behind swing (s)",
  "Game's own gearbox",
  "Back to built-in", "Main menu", "Close"}
local TITLE = "DEVELOPER: the drift camera's numbers"

test("the release's main.lua and dev.lua have none of the measuring tools, and the Developer page is in them",
  function()
  local main, dev = cut("mod/main.lua"), cut("mod/dev.lua")
  for _, word in ipairs(MEASURING) do
    ok(not main:find(word, 1, true), "main.lua: no \"" .. word .. "\" in it")
    ok(not dev:find(word, 1, true), "dev.lua: no \"" .. word .. "\" in it")
  end
  ok(#main > 100000 and select(2, readFile("mod/main.lua"):gsub(">>> dev", "")) >= 4, "the marks are in main.lua")
  ok(select(2, readFile("mod/dev.lua"):gsub(">>> dev", "")) >= 1, "the meter is marked in dev.lua")
  ok(main:find("HAND.devLoad()", 1, true) and main:find('"Developer >"', 1, true), "the page's hook stays")
  ok(load(main, "=release main.lua", "t", {}), "main.lua compiles")
  ok(load(dev, "=release dev.lua", "t", {}), "dev.lua compiles")
  fake.files["dev.lua"] = dev
  local w = H.sim({dir = releaseDir(), config = H.with({drift_cam = true, clutch = true})})
  fake.enter(w.car)
  ok(w.logged("dev.lua loaded"), "the page's file is read")
  w.step(60 * 25, 1)  -- (the meter, were it there, says its line every ten seconds of driving)
  ok(w.st.speed > 2 and w.gear() ~= nil, "it drives, the panel shows: " .. w.kmh())
  ok(not w.logged("dev: perf") and not w.logged("a slow frame") and not w.logged("camera change"), "no measuring said")
  ok(w.camOn() and #w.st.cams == 0, "the drift camera is the plugin's: no script camera")
  ok(not w.logged("stopped after an error"), "no error")
  fake.press("F12") w.step(3, 1)
  ok(w.label("Reset to config.lua"), "the menu is open")
  local d, c = w.label("Developer >"), w.has("Close (")
  ok(d and c and d.y < c.y, "the Developer row, above Close")
  onScreen("the main page with the Developer row")
  ok(click(w, "Developer >"), "clicked")
  ok(w.label(TITLE) and not w.label("Reset to config.lua"), "the page shows")
  for _, l in ipairs(ROWS) do ok(w.label(l), "on the Developer page: " .. l) end
  ok(w.has("Frame ") and w.label("Drift camera: placed on every frame"), "what the camera does now is said")
  for _, gone in ipairs({"Classic chase cam", "Blend length", "Look back when reversing", "Camera: classic"}) do
    ok(not w.has(gone), "nothing of the chase cam that left the mod: " .. gone)
  end
  onScreen("the Developer page")
  ok(click(w, "Main menu"), "Main menu")
  ok(w.label("Reset to config.lua") and not w.label(TITLE), "back on the main page")
  ok(click(w, "Close (F12)"), "Close clicked")
  ok(not w.label("Reset to config.lua"), "the menu closes")
end)

test("the release has no frame recorder: cam_debug = true in a config.lua kept from before does nothing", function()
  fake.files["dev.lua"] = cut("mod/dev.lua")
  local text = H.with({drift_cam = true}):gsub("return {", "return {\n  cam_debug = true,")
  local w = H.sim({dir = releaseDir(), config = text})
  fake.enter(w.car)
  w.step(60 * 25, 1)
  ok(w.st.speed > 2 and w.camOn(), "it drives, with the drift camera: " .. w.kmh())
  for name in pairs(fake.files) do
    ok(not tostring(name):find("camdebug", 1, true), "no record written: " .. tostring(name))
  end
  ok(not w.logged("camdebug") and not w.logged("cam_debug") and not w.logged("unknown setting"),
    "and nothing is said about the setting")
  -- nor do the files that ship name it
  for _, path in ipairs({"mod/config.lua", "mod/README.md", "README.md"}) do
    ok(not readFile(path):find("cam_debug", 1, true), path .. " doesn't name the recorder")
    ok(not readFile(path):find("camdebug", 1, true), path .. " doesn't name its file")
  end
  -- (the developer's build has it: tests/test_one.lua)
  ok(readFile("mod/main.lua"):find("function HAND.camRecord", 1, true), "(it is there in the developer's build)")
end)

test("the release runs no measuring of a dev.lua's own: the hook for it is cut", function()
  fake.files["dev.lua"] = (DEV:gsub("return D", 'function D.frame() vh.log("DEV TICK") end\nreturn D'))
  local w = H.sim({dir = releaseDir(), config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60, 1)
  ok(not w.logged("DEV TICK"), "not run")
  ok(w.st.speed > 2, "it drives: " .. w.kmh())
  fake.files["dev.lua"] = nil
end)

test("without dev.lua (the file taken out) the menu has no Developer row", function()
  for _, dir in ipairs({false, true}) do
    fake.reset()
    local w = H.sim({dir = dir and releaseDir() or nil, config = H.with({drift_cam = true})})
    fake.enter(w.car)
    w.step(30, 1)
    fake.press("F12") w.step(3, 1)
    ok(w.label("Reset to config.lua"), "the menu is open")
    ok(not w.has("Developer") and w.has("Close ("), "Close, no Developer row")
    ok(not w.logged("dev.lua"), "nothing said")
    ok(not w.logged("stopped after an error"), "no error")
  end
end)

test("with dev.lua, the Developer row above Close opens the page; Main menu, Escape and the pad's Circle go back " ..
  "to the main page, and the menu opens on the main page", function()
  fake.files["dev.lua"] = DEV
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  ok(w.logged("dev.lua loaded"), "loaded")
  w.step(30, 1)
  fake.press("F12") w.step(3, 1)
  local d, c = w.label("Developer >"), w.has("Close (")
  ok(d and c and d.y < c.y, "the Developer row, above Close")
  ok(click(w, "Developer >"), "clicked")
  ok(w.label("DEV PAGE") and not w.label("Reset to config.lua"), "the page shows")
  ok(w.label("gears 6"), "the page reads the settings")
  ok(click(w, "Main menu"), "Main menu")
  ok(not w.label("DEV PAGE") and w.label("Reset to config.lua"), "back on the main menu")
  -- Escape on the page: the main page, the menu still open
  ok(click(w, "Developer >"), "in again")
  fake.key("ESCAPE", true) w.step(1, 1) fake.key("ESCAPE", false) w.step(3, 1)
  ok(not w.label("DEV PAGE") and w.label("Reset to config.lua"), "Escape: the main page again, the menu still open")
  -- the pad's Circle the same
  ok(click(w, "Developer >"), "in again")
  fake.pad_state.b = true w.step(1, 1) fake.pad_state.b = false w.step(3, 1)
  ok(not w.label("DEV PAGE") and w.label("Reset to config.lua"), "Circle: the main page again, the menu still open")
  -- closed on the page: it opens on the main page
  ok(click(w, "Developer >"), "in again")
  fake.press("F12") w.step(3, 1)
  ok(not w.label("DEV PAGE") and not w.label("Reset to config.lua"), "closed")
  fake.press("F12") w.step(3, 1)
  ok(w.label("Reset to config.lua") and not w.label("DEV PAGE"), "opened again: the main page first")
end)

-- The real page (mod/dev.lua as the release has it)
local function devWorld(store)
  fake.reset()
  fake.files["dev.lua"] = cut("mod/dev.lua")
  local w = H.sim({config = H.with({drift_cam = true, clutch = true}), store = store or "{}"})
  fake.enter(w.car)
  w.step(6, 1)
  fake.press("F12") w.step(3, 1)
  ok(click(w, "Developer >"), "the Developer page")
  return w
end
local function hover(w, label)
  local b = assert(w.label(label), "no row " .. label)
  fake.mouse_state = {x = b.x + 0.01, y = b.y + 0.005, left = false, inside = true}
  w.step(1, 1)
end
local function shown(w, label)
  local b = assert(w.label(label), "no row " .. label)
  for _, d in ipairs(w.texts()) do
    if d ~= b and d.y and math.abs(d.y - b.y) < 1e-9 and tonumber(d.text) then return tonumber(d.text) end
  end
  error("no value on the row " .. label)
end
local function press(w, dir)
  fake.pad_state[dir] = true w.step(1, 1) fake.pad_state[dir] = false w.step(1, 1)
end
local function near(a, b) return math.abs(a - b) < 0.0051 end

test("the Developer page: a slider's step is kept and comes back with the game; Back to built-in clears it", function()
  local w = devWorld()
  eq(w.store():find('"dev"', 1, true), nil, "nothing kept before a change")
  local was = shown(w, "Dead point (deg)")
  hover(w, "Dead point (deg)")
  press(w, "right") press(w, "right") press(w, "left")
  ok(near(shown(w, "Dead point (deg)"), was + 0.5), "half a degree up in all: " .. shown(w, "Dead point (deg)"))
  ok(w.logged("Vice Shift dev: DEAD"), "said in the log")
  local aim = shown(w, "Aim ease (1/s)")
  hover(w, "Aim ease (1/s)")
  press(w, "left")
  ok(near(shown(w, "Aim ease (1/s)"), aim - 0.5), "Aim ease half a step down: " .. shown(w, "Aim ease (1/s)"))
  local store = w.store()
  ok(store:find('"dev"', 1, true) and store:find('"DEAD"', 1, true) and store:find("EASE_AIM", 1, true),
    "kept: " .. store)
  ok(not store:find("DEAD_IN", 1, true) and not store:find("LOOK_S", 1, true), "only what was changed is kept")
  -- the game started again with that store
  local w2 = devWorld(store)
  ok(near(shown(w2, "Dead point (deg)"), was + 0.5), "Dead point is back: " .. shown(w2, "Dead point (deg)"))
  ok(near(shown(w2, "Aim ease (1/s)"), aim - 0.5), "Aim ease is back: " .. shown(w2, "Aim ease (1/s)"))
  ok(click(w2, "Back to built-in"), "Back to built-in")
  ok(near(shown(w2, "Dead point (deg)"), was), "Dead point as built: " .. shown(w2, "Dead point (deg)"))
  ok(near(shown(w2, "Aim ease (1/s)"), aim), "Aim ease as built: " .. shown(w2, "Aim ease (1/s)"))
  ok(not w2.store():find('"DEAD"', 1, true), "nothing kept any more: " .. w2.store())
  ok(not w2.logged("stopped after an error"), "no error")
  -- a value from outside its range (a store edited by hand) is left out
  local w3 = devWorld('{"dev":{"DEAD":5000,"EASE_AIM":"fast","LOOK_S":-2}}')
  ok(near(shown(w3, "Dead point (deg)"), was) and near(shown(w3, "Aim ease (1/s)"), aim), "as built")
  ok(near(shown(w3, "Side look swing (s)"), 0.3),
    "a side look's swing as built, 0.3 s: " .. shown(w3, "Side look swing (s)"))
  ok(near(shown(w3, "Look behind swing (s)"), 0.5), "the look behind's, 0.5 s")
  ok(not w3.logged("stopped after an error"), "no error")
end)

test("the Developer page: every row the cursor stands on has a short description, and so has the main page's " ..
  "Developer row", function()
  fake.reset()
  fake.files["dev.lua"] = cut("mod/dev.lua")
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(6, 1)
  fake.press("F12") w.step(3, 1)
  for _ = 1, 24 do
    if hot() == "Developer >" then break end
    down(w)
  end
  eq(hot(), "Developer >", "the cursor reaches the Developer row")
  eq(tip(w), "The drift camera's inner numbers, to tune", "its description")
  down(w)
  ok(tostring(hot()):find("Close (", 1, true), "Close is the row below it: " .. tostring(hot()))
  ok(click(w, "Developer >"), "the page")
  w.step(2, 1)
  local seen, n = {}, 0
  for _ = 1, 26 do
    local label = hot()
    if label and not seen[label] then
      seen[label], n = true, n + 1
      local says = tip(w)
      ok(says and says ~= "", "no description for the row " .. tostring(label))
      ok(#(says or "") <= 50, "too long for the window: " .. tostring(says))
    end
    down(w)
  end
  for _, l in ipairs(ROWS) do ok(seen[l], "the cursor stood on: " .. l) end
  eq(n, #ROWS, "rows stood on")
  onScreen("the Developer page with a description at its foot")
end)

-- a stand-in with one number, a slider for it, and the two functions the menu's pad combo asks for
local DEV_SLIDER = [[
local D = {}
HAND.TRY = 5
function D.page()
  vh.ui.label("DEV PAGE")
  HAND.TRY = vh.ui.slider("Try", HAND.TRY + 0.0, 0, 10, 1)
  vh.ui.label("try is " .. string.format("%d", HAND.TRY))
end
function D.keep() return {TRY = HAND.TRY} end
function D.back(t) HAND.TRY = t.TRY vh.log("dev: put back") end
return D
]]

test("closing the menu with the pad's combo puts the developer page's sliders back as well, whichever button lands " ..
  "first; a page without the two functions is left alone", function()
  for _, first in ipairs({"rb", "right"}) do
    fake.reset()
    fake.files["dev.lua"] = DEV_SLIDER
    local w = H.sim({config = H.with({drift_cam = true})})
    fake.enter(w.car)
    w.step(30, 1)
    fake.press("F12") w.step(3, 1)
    ok(click(w, "Developer >"), "clicked")
    local b = w.label("Try")
    fake.mouse_state = {x = b.x + 0.01, y = b.y + 0.005, left = false, inside = true}
    w.step(1, 1)
    fake.pad_state.left = true w.step(1, 1) fake.pad_state.left = false w.step(1, 1)
    ok(w.label("try is 4"), "a step down with the pad, his own")
    fake.mouse_state = {x = 0.9, y = 0.9}
    w.step(1, 1)
    fake.pad_state[first] = true
    w.step(2, 1)
    fake.pad_state.rb, fake.pad_state.right = true, true
    w.step(3, 1)
    ok(w.label("try is 5"), "the combo's arrow moves the slider under the cursor while the menu is open")
    w.step(40, 1)
    fake.pad_state.rb, fake.pad_state.right = false, false
    w.step(3, 1)
    ok(not w.label("DEV PAGE"), "closed")
    ok(w.logged("dev: put back"), first .. " first: the page was asked to put its values back")
    fake.press("F12") w.step(3, 1)
    ok(click(w, "Developer >"), "open again")
    ok(w.label("try is 4"), first .. " first: as he set it")
  end
  -- the stand-in without keep and back: nothing is asked of it, nothing breaks
  fake.reset()
  fake.files["dev.lua"] = DEV
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(30, 1)
  fake.press("F12") w.step(3, 1)
  ok(click(w, "Developer >"), "clicked")
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(40, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(not w.label("DEV PAGE") and not w.logged("stopped after an error"), "closed, no error")
end)

test("the developer's build: a dev.lua with work of its own each tick (a measuring tool) gets it while driving; " ..
  "one without is left alone",
  function()
  local function ticks()
    local n = 0
    for _, l in ipairs(fake.logs) do if l == "DEV TICK" then n = n + 1 end end
    return n
  end
  fake.files["dev.lua"] = DEV  -- (no work of its own: the page only)
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60, 1)
  ok(not w.logged("stopped after an error"), "no work of its own: nothing stops")
  fake.reset()
  fake.files["dev.lua"] = (DEV:gsub("return D", 'function D.frame() vh.log("DEV TICK") end\nreturn D'))
  w = H.sim({config = H.with({drift_cam = true})})
  w.step(30, 0)
  eq(ticks(), 0, "on foot: not run")
  fake.enter(w.car)
  w.step(60, 1)
  ok(ticks() >= 55 and ticks() <= 60, "run once each tick of driving: " .. ticks())
  ok(not w.logged("stopped after an error"), "nothing stops")
  fake.files["dev.lua"] = nil
end)

test("a dev.lua that doesn't load is said in the log and harms nothing", function()
  fake.files["dev.lua"] = "return 5 +"
  local w = H.sim()
  fake.enter(w.car)
  w.step(30, 1)
  ok(w.logged("dev.lua didn't load"), "said")
  ok(w.st.speed > 2, "the mod drives: " .. w.kmh())
  fake.press("F12") w.step(3, 1)
  ok(not w.has("Developer") and w.has("Close ("), "no Developer row")
end)
