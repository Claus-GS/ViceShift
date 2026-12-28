-- Which camera shows, what changes it, and what is left to the game.
local H = dofile("tests/support/world.lua")

local function drive(opts)
  local w = H.sim(opts)
  fake.pad_state = {lx = 0, ly = 0, rx = 0, ry = 0}
  w.step(3, 0)
  fake.enter(w.car)
  w.step(60, 0.6)
  return w
end
local function hold(w) fake.event("vicedriftcam:next", "{}") w.step(30, 0.6) end  -- the plugin's word: D-pad up held
local function up() return tonumber((H.word("state") or ""):match('"up":(%d)')) end
local function inside() return (H.word("neck") or ""):find('"in":1', 1, true) ~= nil end

test("the chase camera shows from the start, and D-pad up held goes round the three", function()
  local w = drive()
  ok(w.camOn() and not inside(), "chase")
  hold(w)
  ok(inside(), "in-car")
  hold(w)
  ok(not w.camOn() and not inside(), "the game's own")
  hold(w)
  ok(w.camOn() and not inside(), "chase again")
  ok(w.store():find('"camera":"chase"', 1, true), "and it is kept")
end)

test("F11 does the same, once a press", function()
  local w = drive()
  fake.press("F11")
  w.step(30, 0.6)
  ok(inside(), "in-car")
  w.step(200, 0.6)
  ok(inside(), "still")
end)

test("on two wheels there is no in-car view: the game's own and the chase camera take turns", function()
  local w = drive({bike = true, name = "bati"})
  ok(w.camOn(), "chase")
  hold(w)
  ok(not w.camOn() and not inside(), "the game's own")
  hold(w)
  ok(w.camOn() and not inside(), "chase")
end)

test("the camera asked for in the car is there again after a reload", function()
  local w = drive()
  hold(w)
  fake.reload()
  fake.event("vicedriftcam:plugin", H.PLUGIN)
  w.step(60, 0.6)
  ok(inside(), "in-car")
end)

test("D-pad up is the game's on foot, with the phone up, in the menu and in a pause", function()
  local w = drive()
  eq(up(), 1, "driving")
  fake.phone_open = true
  w.step(3, 0.6)
  eq(up(), 0, "phone")
  ok(not w.camOn(), "the chase camera stands aside for the phone")
  fake.phone_open = false
  w.step(30, 0.6)
  eq(up(), 1, "driving")
  ok(w.camOn(), "and is back")
  fake.press("F12")
  w.step(5, 0.6)
  eq(up(), 0, "the menu")
  fake.press("F12")
  w.step(30, 0.6)
  eq(up(), 1, "driving")
  fake.enter(nil)
  w.step(5, 0)
  eq(up(), 0, "on foot")
end)

test("a hold that arrives on foot, or in the car after it, changes nothing", function()
  local w = drive()
  fake.enter(nil)
  w.step(10, 0)
  hold(w)
  fake.enter(w.car)
  w.step(60, 0.6)
  ok(w.camOn() and not inside(), "chase still")
end)

test("dpad_up = false leaves D-pad up to the game", function()
  drive({config = H.with({dpad_up = false})})
  ok(up() ~= 1, "never asked for")
end)

test("on foot the mod says nothing to the plugin", function()
  local w = H.sim()
  w.step(60, 0)
  local n = #fake.emitted
  w.step(300, 0)
  eq(#fake.emitted, n, "words")
end)

test("without the plugin: no camera, and the log says why", function()
  local w = H.sim({plugin = false})
  w.step(3, 0)
  fake.enter(w.car)
  w.step(60 * 40, 0.6)
  eq(#w.st.cams, 0, "script cameras")
  ok(w.logged("ViceDriftCam.asi didn't answer"), "said")
end)

test("a plugin from another release is named in the log", function()
  local w = drive({pluginJson = '{"build":"0.9.0","hooked":true}'})
  ok(w.logged("isn't from the same release"), "said")
end)

test("the car is never touched", function()
  local w = drive()
  w.st.travel = {x = math.sin(0.7), y = math.cos(0.7)}
  w.step(300, 1)
  hold(w)
  hold(w)
  w.step(100, 0, 1)
  for _, k in ipairs({"powerSets", "setSpeeds", "pushes", "twists", "brakeOff", "starters"}) do eq(w.st[k], 0, k) end
  eq(w.st.cap, 0, "speed cap")
end)

test("config.lua has every setting, each at its default", function()
  local text = H.CONFIG
  local set = assert(load(text))()
  local main = assert(io.open("mod/main.lua", "rb"))
  local body = main:read("a"):match("local DEFAULTS = (%b{})")
  main:close()
  local defaults = assert(load("return " .. body))()
  for k, v in pairs(defaults) do eq(set[k], v, k) end
  for k in pairs(set) do ok(defaults[k] ~= nil, k .. " is no setting") end
end)

test("beside a mod with the same cameras this one does nothing, and says so once", function()
  local w = drive({pluginJson = '{"build":"1.0.0","hooked":false,"other":"ViceUnleashed"}'})
  local n = #fake.emitted
  fake.press("F12")
  fake.press("F11")
  w.step(300, 0.6)
  eq(#fake.emitted, n, "words to the plugin")
  eq(#fake.draws, 0, "drawn")
  eq(w.count("this mod is off beside it"), 1, "said")
  fake.event("vicedriftcam:plugin", H.PLUGIN)
  w.step(60, 0.6)
  ok(w.camOn(), "the other one gone: the chase camera")
end)
