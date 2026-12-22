-- The developer page (dev.lua: the developer's own file, never in the release) and the release's main.lua, which has
-- the page's hook cut out of it as scripts/build.sh cuts it: every block between "-- >>> dev" and "-- <<< dev".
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
  if vh.ui.button("Main menu") then S.devPage = false end
end
return D
]]

-- main.lua as the release has it, in a folder of its own (made once)
local RELEASE = "build/release-test"
local function cut()
  local out, keep = {}, true
  for line in (readFile("mod/main.lua") .. "\n"):gmatch("(.-)\r?\n") do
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
local function releaseDir()
  os.execute('mkdir -p "' .. RELEASE .. '"')
  local f = assert(io.open(RELEASE .. "/main.lua", "wb"))
  f:write(cut())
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

test("the release's main.lua has no word of the developer page, and runs", function()
  local text = cut()
  for _, word in ipairs({"dev.lua", "devPage", "devLoad", "HAND.dev", "Developer", ">>> dev", "<<< dev"}) do
    ok(not text:find(word, 1, true), "no \"" .. word .. "\" in it")
  end
  ok(#text > 100000 and select(2, readFile("mod/main.lua"):gsub(">>> dev", "")) >= 4, "the marks are in main.lua")
  ok(load(text, "=release main.lua", "t", {}), "it compiles")
  fake.files["dev.lua"] = DEV  -- even with a dev.lua beside it
  local w = H.sim({dir = releaseDir(), config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60, 1)
  ok(w.st.speed > 2 and w.gear() ~= nil, "it drives, the panel shows: " .. w.kmh())
  fake.press("F12") w.step(3, 1)
  ok(w.label("Reset to config.lua"), "the menu is open")
  ok(not w.label("Developer") and w.has("Close ("), "Close in its row, no Developer button")
  ok(not w.logged("dev.lua"), "the file isn't read")
  ok(click(w, "Close (F12)"), "Close clicked")
  ok(not w.label("Reset to config.lua"), "the menu closes")
end)

test("without dev.lua the menu has no Developer button", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(30, 1)
  fake.press("F12") w.step(3, 1)
  ok(w.label("Reset to config.lua"), "the menu is open")
  ok(not w.label("Developer") and w.has("Close ("), "Close, no Developer button")
  ok(not w.logged("dev.lua"), "nothing said")
end)

test("with dev.lua, the Developer button in Close's row opens the page; Main menu goes back", function()
  fake.files["dev.lua"] = DEV
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  ok(w.logged("dev.lua loaded"), "loaded")
  w.step(30, 1)
  fake.press("F12") w.step(3, 1)
  ok(w.label("Developer") and not w.has("Close ("), "the Developer button, in Close's row")
  ok(click(w, "Developer"), "clicked")
  ok(w.label("DEV PAGE") and not w.label("Reset to config.lua"), "the page shows")
  ok(w.label("gears 6"), "the page reads the settings")
  ok(click(w, "Main menu"), "Main menu")
  ok(not w.label("DEV PAGE") and w.label("Reset to config.lua"), "back on the main menu")
  fake.press("F12") w.step(3, 1)
  fake.press("F12") w.step(3, 1)
  ok(w.label("Reset to config.lua") and not w.label("DEV PAGE"), "opened again: the main page first")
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
    ok(click(w, "Developer"), "clicked")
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
    ok(click(w, "Developer"), "open again")
    ok(w.label("try is 4"), first .. " first: as he set it")
  end
  -- the stand-in without keep and back: nothing is asked of it, nothing breaks
  fake.reset()
  fake.files["dev.lua"] = DEV
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(30, 1)
  fake.press("F12") w.step(3, 1)
  ok(click(w, "Developer"), "clicked")
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(40, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(not w.label("DEV PAGE") and not w.logged("stopped after an error"), "closed, no error")
end)

test("a dev.lua with work of its own each tick (a measuring tool) gets it while driving; one without is left alone",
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
  ok(not w.label("Developer") and w.has("Close ("), "no Developer button")
end)
