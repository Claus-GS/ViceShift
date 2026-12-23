-- The in-car view (cam_inside): what the mod asks of the plugin and when, the menu's page of NeckFX's options, and the
-- drift camera out of its way while it is there, and back when it isn't. (The movement itself is the plugin's:
-- plugin/test/hook_test.cpp.)
local H = dofile("tests/support/sim.lua")
local YES, WAIT, NO = '{"ok":true,"first":true}', '{"ok":true,"first":false}', '{"ok":false,"why":"another mod has it"}'
local PLUGIN = '{"version":2,"build":"1.5.0","hooked":true,"native":true,"inside":true}'

-- the "viceshift:neck" events since the test began
local function asked()
  local t = {}
  for _, e in ipairs(fake.emitted) do
    if e.name == "viceshift:neck" then
      local v = {}
      for k, n in e.json:gmatch('"(%w+)":([%d%.e%-]+)') do v[k] = tonumber(n) end
      t[#t + 1] = v
    end
  end
  return t
end
local function last() local t = asked() return t[#t] end

local function start(changes, opts)
  local c = {drift_cam = true, cam_inside = true}
  for k, v in pairs(changes or {}) do c[k] = v end
  opts = opts or {}
  opts.config, opts.pluginJson = H.with(c), opts.pluginJson or PLUGIN
  local w = H.sim(opts)
  fake.enter(w.car)
  return w
end
-- driving for N frames, the plugin answering ANSWER five times a second (nil: it says nothing)
local function drive(w, n, answer)
  for i = 1, n do
    if answer and i % 12 == 1 then fake.event("viceshift:view", answer) end
    w.step(1, 0.6)
  end
end

test("the in-car view is off as the mod comes: the plugin is asked for nothing", function()
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = PLUGIN})
  fake.enter(w.car)
  drive(w, 300)
  eq(#asked(), 0, "nothing sent")
  ok(w.st.rendering ~= nil, "the drift camera shows")
end)

test("the in-car view on: first person asked for while driving, with NeckFX's own values, given back outside",
  function()
  local w = start()
  drive(w, 60, YES)
  local a = last()
  eq(a["in"], 1, "asked for")
  eq(a.look, 1, "the head may turn")
  eq(a.slide, 0.5, "slide following amount")
  eq(a.track, 0.7, "track following amount")
  eq(a.steer, 0, "no steering following while track following is on, as in NeckFX")
  eq(a.far, 20, "track following distance")
  local n = #asked()
  drive(w, 60, YES)
  local more = #asked() - n
  ok(more >= 4 and more <= 6, "about five times a second: " .. more)
  fake.enter(nil)
  w.step(3, 0)
  eq(last()["in"], 0, "out of the car: given back")
  n = #asked()
  w.step(120, 0)
  eq(#asked(), n, "said once")
end)

test("the drift camera waits while the in-car view is there, and is straight back when it is switched off", function()
  local w = start()
  drive(w, 200, YES)
  eq(w.st.rendering, nil, "no script camera: the game's own first person shows")
  ok(w.starts() <= 1, "the drift camera didn't come and go: " .. w.starts())
  local starts = w.starts()
  fake.press("F12")
  w.step(2, 1)
  ok(w.click("In-car view >"), "its page")
  fake.event("viceshift:view", YES)
  ok(w.click("In-car view"), "switched off")
  w.step(20, 1)
  eq(last()["in"], 0, "given back")
  ok(w.st.rendering ~= nil and w.starts() == starts + 1, "the drift camera is back at once")
end)

test("the plugin can't: the drift camera carries on, and the player is told why, once", function()
  local w = start()
  drive(w, 600, NO)
  ok(w.st.rendering ~= nil, "the drift camera shows")
  eq(w.starts(), 1, "without a break")
  eq(w.count("the in-car view isn't there: another mod has it"), 1, "one line in the log")
  ok(fake.noted("no in-car view: another mod has it"), "and on the screen")
  fake.press("F12")
  w.step(2, 1)
  w.click("In-car view >")
  ok(w.label("Not working: ViceHook.log says why"), "the page says so too")
end)

test("an older ViceShift.asi, and none at all", function()
  local w = start(nil, {pluginJson = '{"version":2,"build":"1.4.0","hooked":true}'})
  drive(w, 400)
  ok(w.st.rendering ~= nil and w.starts() == 1, "the drift camera, without a break")
  eq(w.count("older than the script"), 1, "says the plugin is old")
  fake.reset()
  w = start(nil, {plugin = false})
  drive(w, 400)
  ok(w.st.rendering ~= nil, "no plugin: the drift camera")
end)

test("the game stays in third person: the drift camera is back after four seconds, and waits again once it's there",
  function()
  local w = start()
  drive(w, 180, WAIT)
  eq(w.st.rendering, nil, "waiting for first person")
  drive(w, 180, WAIT)
  ok(w.st.rendering ~= nil, "the drift camera is back")
  eq(w.count("the game stays in third person"), 1, "said once")
  drive(w, 30, YES)
  eq(w.st.rendering, nil, "first person after all: the drift camera waits")
end)

test("the head doesn't turn with the phone out or while aiming; L1 as the clutch isn't aiming", function()
  local w = start({clutch = true})
  local aiming = false
  fake.natives["PLAYER::GET_PLAYER_INDEX"] = function() return 7 end
  fake.natives["PLAYER::IS_PLAYER_FREE_AIMING"] = function() return aiming end
  drive(w, 30, YES)
  fake.phone_open = true
  drive(w, 2, YES)
  eq(last().look, 0, "the phone out: no look, said on the very frame")
  fake.phone_open = false
  drive(w, 2, YES)
  eq(last().look, 1, "put away: it looks again")
  aiming = true
  drive(w, 30, YES)
  eq(last().look, 1, "a weapon held at the wheel isn't aimed")
  fake.pad_state.lb = true
  drive(w, 30, YES)
  eq(last().look, 1, "nor with the clutch in")
  fake.pad_state.lb, fake.pad_state.rb = false, true
  drive(w, 2, YES)
  eq(last().look, 0, "aimed: no look")
end)

test("race mode and a drift camera that is off don't matter to it; bikes are left alone", function()
  local w = start({race = true, drift_cam = false})
  drive(w, 30, YES)
  eq(last()["in"], 1, "race mode")
  fake.reset()
  w = start(nil, {bike = true})
  drive(w, 60, YES)
  eq(#asked(), 0, "no in-car view on a bike")
  fake.reset()
  w = start({mod_on = false})
  drive(w, 60, YES)
  eq(#asked(), 0, "nor with the whole mod off")
end)

test("the in-car view's page: NeckFX's options, in percent as NeckFX shows them, kept and sent on", function()
  local w = start()
  drive(w, 30, YES)
  fake.press("F12")
  w.step(2, 1)
  local before = w.store()
  ok(w.click("In-car view >"), "a row on the main page")
  for _, l in ipairs({"IN-CAR VIEW", "In-car view", "Slide following", "Slide amount %", "Track following",
    "Track amount %", "Track distance", "Back"}) do ok(w.label(l), "on the page: " .. l) end
  ok(not w.label("Steering following"), "steering following only without track following, as in NeckFX")
  ok(w.label("50") and w.label("70") and w.label("20"), "NeckFX's own values")
  eq(w.store(), before, "looking at the page changes nothing")
  local function right(n)
    for _ = 1, n do fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1) end
  end
  local function down(n)
    for _ = 1, n do fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1) end
  end
  down(2)
  right(4)
  drive(w, 15, YES)
  eq(last().slide, 0.7, "four steps up: 70 %")
  eq(math.floor((tonumber(w.store():match('"neck_slide_amount":([%d%.]+)')) or 0) * 1000 + 0.5), 700, "and kept")
  down(3)
  right(2)
  drive(w, 15, YES)
  eq(last().far, 30, "the distance goes by 5 m")
  right(9)
  drive(w, 15, YES)
  eq(last().far, 40, "no further than NeckFX's 40")
  ok(w.click("Track following"), "track following off")
  ok(w.label("Steering following") and not w.label("Track distance"), "then steering following is there")
  drive(w, 15, YES)
  eq(last().track, 0, "the plugin is told")
  eq(last().steer, 0.7, "and follows the steering")
  ok(w.click("Slide following"), "slide following off")
  drive(w, 15, YES)
  eq(last().slide, 0, "off")
  ok(not w.label("Slide amount %"), "its amount goes with it")
end)

test("the game paused: the in-car view is still asked for, so it is there when the pause ends", function()
  local w = start()
  local function run(n)  -- (the game's clock runs)
    for i = 1, n do
      fake.game_time = fake.game_time + 16
      if i % 12 == 1 then fake.event("viceshift:view", YES) end
      w.step(1, 0.6)
    end
  end
  run(60)
  local n = #asked()
  w.step(90, 0)  -- it stops: paused, or the map
  ok(#asked() >= n + 5 and last()["in"] == 1, "asked for all through it")
  run(5)
  eq(last()["in"], 1, "and after it")
  eq(w.st.rendering, nil, "and no drift camera in between")
end)
