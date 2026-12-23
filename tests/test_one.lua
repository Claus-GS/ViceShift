-- The chase cam worked out frame by frame (cam_one): with a ViceShift.asi that says "rule", the drift camera is the
-- game's own camera, placed by the plugin on every frame drawn, its view worked out there with this mod's rule. This
-- side says the rule's numbers on each of its frames, and its own swing (worked out as ever) for the plugin's to begin
-- from; there are no script cameras. When the plugin can't, the two blended script cameras are used as before.
-- (The rule there and the placing are the plugin's: plugin/chasefx.h, plugin/test/hook_test.cpp.)
local H = dofile("tests/support/sim.lua")
local CHASE = '{"version":2,"build":"1.5.0","hooked":true,"native":true,"inside":true,"back":true,"chase":true,' ..
  '"rule":true}'
-- the plugin of the first one camera (Dec 23): it places the camera, with this side's swing carried on between frames
local FIRST = '{"version":2,"build":"1.5.0","hooked":true,"native":true,"inside":true,"back":true,"chase":true}'
local OLD = '{"version":2,"build":"1.5.0","hooked":true,"native":true,"inside":true,"back":true}'
local PLACED, NONE = '{"ok":true,"frames":30,"calls":60,"first":false,"lens":true,"far":0}',
  '{"ok":true,"frames":0,"calls":60,"first":false,"lens":true,"far":0}'

-- the "viceshift:chase" events since the test began
local function said()
  local t = {}
  for _, e in ipairs(fake.emitted) do
    if e.name == "viceshift:chase" then
      local v = {}
      for k, n in e.json:gmatch('"(%w+)":(%-?[%d%.]+e?[%+%-]?%d*)') do v[k] = tonumber(n) end
      t[#t + 1] = v
    end
  end
  return t
end
local function last() local t = said() return t[#t] end
local function wrapDeg(a) return (a + 180) % 360 - 180 end

local function start(changes, hello)
  local c = {drift_cam = true}
  for k, v in pairs(changes or {}) do c[k] = v end
  local w = H.sim({config = H.with(c), pluginJson = hello or CHASE})
  fake.enter(w.car)
  return w
end
-- driving for N frames, the plugin answering ANSWER twice a second (nil: it says nothing)
local function drive(w, n, answer, throttle)
  for i = 1, n do
    if answer and i % 30 == 1 then fake.event("viceshift:chased", answer) end
    w.step(1, throttle or 1)
  end
end
-- one frame more: is the view the plugin's on it (asked of it, and no script camera)?
local function plugins(w)
  local n = #said()
  w.step(1, 1)
  local t = said()
  return #t == n + 1 and t[#t].on == 1 and #w.st.cams == 0
end
-- a slide: the nose 45 degrees left of where the car goes, which has turned 20 degrees with it (tests/test_camera.lua)
local function slide(w)
  w.st.steady = true
  w.st.travel = {x = math.cos(math.rad(110)), y = math.sin(math.rad(110))}
  w.st.fwd = {x = math.cos(math.rad(155)), y = math.sin(math.rad(155))}
end

test("with the plugin's one camera: no script camera at all, the view said on every frame", function()
  local w = start()
  drive(w, 120, PLACED)
  eq(#w.st.cams, 0, "no script camera is made")
  eq(w.st.rendering, nil, "the game's own camera shows")
  local t = said()
  ok(#t >= 110, "said on every frame of driving: " .. #t)
  local a = t[#t]
  eq(a.on, 1, "on")
  ok(math.abs(wrapDeg(math.deg(a.yaw) - 90)) < 0.5, "straight: the view looks along the nose (90): " .. math.deg(a.yaw))
  ok(math.abs(a.rate) < 0.01, "and doesn't turn")
  eq(a.dist, 5.5, "the menu's distance") eq(a.fov, 62, "its field of view")
  ok(math.abs(a.height - 1.6) < 1e-9, "its height")
  -- the plugin is asked to work the view out itself, and is given the rule's numbers and where this side's swing is
  eq(a.rule, 1, "the rule is the plugin's to work out") eq(a.look, 0, "no look held")
  eq(a.swing, 0.9, "cam_swing") eq(a.lag, 5, "cam_lag") eq(a.ease, 8, "the aim's ease")
  ok(math.abs(a.dead - math.rad(8)) < 1e-9 and a.din == 0.8 and a.still == 0.7,
    "the dead point, its catch-up, the rest")
  ok(math.abs(a.quiet - math.rad(2.5)) < 1e-9 and math.abs(a.turn - math.rad(8)) < 1e-9 and
     math.abs(a.dslide - math.rad(6)) < 1e-9 and math.abs(a.straight - math.rad(1)) < 1e-9 and
     math.abs(a.doff - math.rad(1)) < 1e-9 and math.abs(a.far - math.rad(120)) < 1e-9,
    "and the rest of the hold's numbers")
  local tv = math.sqrt(a.tvx * a.tvx + a.tvy * a.tvy)
  ok(math.abs(tv - w.st.speed) < 0.5 and a.tvy > 0 and math.abs(a.tvx) < 0.1,
    "the car's travel as this side has it: " .. a.tvx .. ", " .. a.tvy)
  eq(a.anew, 1, "this side's swing begun once")
  ok(math.abs(a.aim - 0.7) < 1e-9, "looking at the car's middle, 0.7 m up, as the script cameras did")
  ok(w.logged("the game's own camera, placed by ViceShift.asi"), "the log says which camera it is, once")
  local n = #said()
  fake.enter(nil)
  w.step(5)
  t = said()
  eq(t[#t].on, 0, "out of the car: off")
  w.step(30)
  eq(#said(), #t, "and nothing more is said")
  ok(#t - n <= 2, "(once)")
end)

-- the view a slide swings to, with the one camera and with the script cameras, on the very same drive
local VIEW = {}
test("a slide swings the view, between where the car goes and the nose", function()
  local w = start()
  drive(w, 120, PLACED)
  slide(w)
  drive(w, 60 * 3, PLACED)
  VIEW.one = math.deg(last().yaw)
  ok(VIEW.one > 111 and VIEW.one < 132, "between the travel (110) and the nose (155), nearer the travel: " .. VIEW.one)
  eq(#w.st.cams, 0, "with no script camera")
end)
test("the same rule as the script cameras: the same slide swings both to the same view", function()
  local w = start(nil, OLD)
  drive(w, 120)
  slide(w)
  drive(w, 60 * 3)
  ok(#w.st.cams >= 2 and #said() == 0, "(without the plugin's one camera: the script cameras, nothing said)")
  local at = w.st.placed()
  local theirs = math.deg(math.atan(w.car.pos.y - at.y, w.car.pos.x - at.x))
  ok(VIEW.one and math.abs(wrapDeg(VIEW.one - theirs)) < 1.5, "within a degree and a half of the script cameras' " ..
    "view: " .. tostring(VIEW.one) .. " and " .. theirs)
end)

test("the swing goes on from frame to frame: no jump in the view, and its turning speed is said with it", function()
  local w = start()
  drive(w, 120, PLACED)
  slide(w)
  local n = #said()
  drive(w, 90, PLACED)
  local t = said()
  local worst, off = 0, 0
  for i = n + 2, #t do
    local step = wrapDeg(math.deg(t[i].yaw - t[i - 1].yaw))
    worst = math.max(worst, math.abs(step))
    -- the turning speed said is the step that follows it
    off = math.max(off, math.abs(step - math.deg(t[i].rate) * H.DT))
  end
  ok(worst < 1.5, "no frame turns the view more than a degree and a half: " .. worst)
  ok(worst > 0.1, "(and it does turn)")
  ok(off < 0.05, "the turning speed said matches the turn: " .. off)
end)

test("a look behind and to the side are the view turned at once, and back at once", function()
  local w = start()
  drive(w, 120, PLACED)
  local ahead = math.deg(last().yaw)
  fake.pad_state.rs = true
  drive(w, 3, PLACED)
  ok(math.abs(wrapDeg(math.deg(last().yaw) - ahead - 180)) < 0.5, "R3: from in front of the car, at once")
  drive(w, 20, PLACED)
  fake.pad_state.rs = false
  drive(w, 3, PLACED)
  ok(math.abs(wrapDeg(math.deg(last().yaw) - ahead)) < 0.5, "let go: behind the car again, at once")
  fake.pad_state.rx = 1
  drive(w, 3, PLACED)
  local side = wrapDeg(math.deg(last().yaw) - ahead)
  ok(math.abs(side) > 60 and math.abs(side) < 120, "the right stick: a side view: " .. side)
  fake.pad_state.rx = 0
  drive(w, 3, PLACED)
  ok(math.abs(wrapDeg(math.deg(last().yaw) - ahead)) < 0.5, "and back")
  eq(#w.st.cams, 0, "still no script camera")
end)

test("the menu's distance, height and field of view go to the plugin", function()
  local w = start({cam_distance = 7, cam_height = 2.2, cam_fov = 75})
  drive(w, 60, PLACED)
  local a = last()
  eq(a.dist, 7, "distance") eq(a.height, 2.2, "height") eq(a.fov, 75, "field of view")
end)

test("it stands aside for the phone as the script cameras did, and is straight back", function()
  local w = start()
  drive(w, 120, PLACED)
  fake.phone_open = true
  drive(w, 5, PLACED)
  eq(last().on, 0, "the phone out: off")
  local n = #said()
  drive(w, 60, PLACED)
  eq(#said(), n, "and nothing said while it is out")
  fake.phone_open = false
  drive(w, 5, PLACED)
  eq(last().on, 1, "put away: straight back")
  eq(last().anew, 2, "this side's swing begun anew: the plugin's begins there too")
  eq(#w.st.cams, 0, "with no script camera in between")
end)
test("race mode keeps the game's camera", function()
  local w = start({race = true})
  drive(w, 120, PLACED)
  eq(#said(), 0, "nothing asked of the plugin")
  eq(#w.st.cams, 0, "and no script camera")
end)
test("the drift camera switched off: nothing asked", function()
  local w = start({drift_cam = false})
  drive(w, 120, PLACED)
  eq(#said(), 0, "nothing asked of the plugin")
  eq(#w.st.cams, 0, "and no script camera")
end)
test("the in-car view: the one camera isn't asked for while it is there", function()
  local w = start({cam_inside = true})
  for k = 1, 120 do
    if k % 12 == 1 then fake.event("viceshift:view", '{"ok":true,"first":true}') end
    w.step(1, 1)
  end
  local t = said()
  ok(#t == 0 or t[#t].on == 0, "not asked for: " .. #t)
  eq(#w.st.cams, 0, "and no script camera")
end)

test("the plugin can't: the two script cameras, and the log says why", function()
  local w = start()
  drive(w, 90, '{"ok":false,"why":"another mod already works the game\'s third-person camera"}')
  ok(w.logged("the one camera can't be used (another mod already works"), "told why, in the log")
  drive(w, 60)
  ok(#w.st.cams >= 2 and w.st.rendering ~= nil, "the script cameras show")
  local t = said()
  eq(t[#t].on, 0, "the plugin was told off")
  local n = #t
  drive(w, 120)
  eq(#said(), n, "and isn't asked again")
end)
test("the plugin doesn't answer: the two script cameras after two seconds", function()
  local w = start()
  drive(w, 60 * 3)
  ok(w.logged("ViceShift.asi doesn't answer"), "no answer for two seconds: said")
  drive(w, 60)
  ok(w.st.rendering ~= nil, "the script cameras show")
end)
-- His first drive on the one camera (Dec 23, 1:38 AM): 9.6 s in the pause menu's Options, and on the first frame
-- back "ViceShift.asi doesn't answer": the two cameras for the rest of the drive. The mod isn't run in the pause
-- menu, on the map or with the game out of front, and the plugin, hearing nothing, says nothing.
for _, away in ipairs({450, 1600, 9600, 600000}) do  -- (ms; 9600 is his pause)
  test("back from the pause menu, the map or the game out of front, " .. away .. " ms: the camera stays the plugin's",
    function()
      local w = start()
      drive(w, 60 * 4, PLACED)
      ok(plugins(w), "the one camera shows")
      fake.now = fake.now + away  -- (the mod isn't run, the clock goes on)
      ok(plugins(w), "the first frame back: still the plugin's")
      ok(not w.logged("the one camera can't be used"), "nothing given up")
      drive(w, 60 * 4, PLACED)  -- (it answers again, as it does once it hears)
      ok(plugins(w), "and it stays so: no script camera")
      fake.now = fake.now + away  -- (and a second time)
      drive(w, 60 * 4, PLACED)
      ok(plugins(w) and not w.logged("the one camera can't be used"), "nor the second time")
    end)
end
test("a plugin that stays silent after the pause is still found out, two seconds on", function()
  local w = start()
  drive(w, 60 * 4, PLACED)
  fake.now = fake.now + 9600
  drive(w, 100)  -- (1.6 s back, nothing heard: still waited for)
  ok(plugins(w) and not w.logged("ViceShift.asi doesn't answer"), "waited for anew, for two seconds")
  drive(w, 60)
  ok(w.logged("ViceShift.asi doesn't answer"), "then said")
  drive(w, 60)
  ok(w.st.rendering ~= nil, "and the script cameras show")
end)
test("a long frame is no pause: the plugin's answers still count as they came", function()
  local w = start()
  drive(w, 60 * 4, PLACED)
  for _ = 1, 20 do  -- (frames of a third of a second, as a loading stutter: under the gap, the answers go on)
    fake.now = fake.now + 300
    fake.event("viceshift:chased", PLACED)
    w.step(1, 1)
  end
  ok(plugins(w) and not w.logged("the one camera can't be used"), "nothing given up")
end)
test("the plugin answers but places no frame, with the game's own camera showing: the two script cameras", function()
  local w = start()
  drive(w, 60 * 5, NONE)
  ok(w.logged("the game's own camera wasn't reached"), "no frame placed for two seconds: said")
  drive(w, 60)
  ok(w.st.rendering ~= nil, "the script cameras show")
end)
test("no frame placed because the game is in first person (the runner's own view): no fault", function()
  local w = start()
  drive(w, 60 * 6, '{"ok":true,"frames":0,"calls":60,"first":true,"lens":true,"far":0}')
  ok(not w.logged("the one camera can't be used"), "first person: left as it is")
  eq(#w.st.cams, 0, "no script camera")
end)
test("nor in a cutscene, where another camera of the game's shows", function()
  local w = start()
  drive(w, 120, PLACED)
  w.cutscene(true)
  drive(w, 60 * 6, NONE)
  ok(not w.logged("the one camera can't be used"), "a cutscene: left as it is")
  w.cutscene(false)
  drive(w, 60, PLACED)
  eq(last().on, 1, "and on afterwards")
  eq(#w.st.cams, 0, "no script camera")
end)

test("cam_one = false: the two script cameras as before", function()
  local w = start({cam_one = false})
  drive(w, 120, PLACED)
  eq(#said(), 0, "nothing asked of the plugin")
  ok(#w.st.cams >= 2 and w.st.rendering ~= nil, "the script cameras show")
end)
test("an older ViceShift.asi: the two script cameras as before", function()
  local w = start(nil, OLD)
  drive(w, 120)
  eq(#said(), 0, "nothing asked")
  ok(w.st.rendering ~= nil, "the script cameras show")
end)
test("no ViceShift.asi: the two script cameras as before", function()
  local w = H.sim({config = H.with({drift_cam = true}), plugin = false})
  fake.enter(w.car)
  w.step(60 * 4, 1)
  eq(#said(), 0, "nothing asked")
  ok(w.st.rendering ~= nil, "the script cameras show")
end)

-- his word (Dec 23, 1:51 AM): "let's keep the original one ... the dual cam that has been working"; 1:52 AM: the names
-- we tell them apart by aren't the menu's
-- 2:44 AM: "put the old camera in the developers ... find a name to call for the old camera ... and make the frame
-- by frame the main camera"
test("the Developer page's Classic chase cam switch: ticked, the two script cameras as they were; unticked again; kept",
function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = CHASE})
  fake.enter(w.car)
  drive(w, 120, PLACED)
  eq(#w.st.cams, 0, "frame by frame as it comes")
  fake.press("F12")
  w.step(2, 1)
  ok(w.click("Developer >"), "the Developer page")
  w.step(2, 1)
  ok(w.label("Camera: frame by frame (the main one)"), "the page says which camera shows")
  ok(not w.label("One camera") and not w.label("NeckFX swing") and not w.has("Frame-by-frame chase cam"),
    "one switch for the camera, the old one's, under a name of its own")
  ok(w.click("Classic chase cam"), "its switch")
  drive(w, 120, PLACED)
  ok(#w.st.cams >= 2 and w.st.rendering ~= nil, "ticked: the script cameras show")
  eq(last().on, 0, "and the plugin was told off")
  ok(w.has("Camera: classic, steady in the world") or w.has("Camera: classic, with the car"), "the page says so")
  ok(w.store():find('"CLASSIC":true', 1, true), "kept: " .. w.store())
  ok(w.click("Classic chase cam"), "unticked again")
  drive(w, 120, PLACED)
  eq(w.st.rendering, nil, "the game's own camera shows again")
  eq(last().on, 1, "and the plugin is asked") eq(last().rule, 1, "for its own working out")
  ok(w.label("Camera: frame by frame (the main one)"), "and the page says so")
  ok(not w.store():find("CLASSIC", 1, true), "kept: " .. w.store())
end)
test("the switch of the build before (off, kept as FRAME_OFF) isn't carried over: the main camera is the main one",
function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = CHASE,
                   store = '{"dev":{"FRAME_OFF":true}}'})
  fake.enter(w.car)
  drive(w, 120, PLACED)
  eq(#w.st.cams, 0, "no script camera") eq(last().on, 1, "the plugin is asked")
end)
test("the main camera given up (the plugin went silent): the page says so, and unticking the classic one tries again",
function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = CHASE})
  fake.enter(w.car)
  drive(w, 60 * 3)  -- (no answer for two seconds)
  ok(w.logged("ViceShift.asi doesn't answer"), "given up")
  fake.press("F12")
  w.step(2, 1)
  ok(w.click("Developer >"), "the Developer page")
  w.step(2, 1)
  ok(w.label("Camera: classic (the main one stopped, the log says why)"), "the page says which, and why")
  ok(w.click("Classic chase cam"), "ticked")
  ok(w.click("Classic chase cam"), "and unticked")
  drive(w, 120, PLACED)
  eq(w.st.rendering, nil, "the game's own camera shows again")
  ok(w.label("Camera: frame by frame (the main one)"), "and the page says so")
end)
test("the first one camera's switch isn't carried over: with it off in the store, the new camera is on", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = CHASE,
                   store = '{"dev":{"ONE_OFF":true,"NECK":true,"DEAD":10,"DEAD_IN":0.55,"EASE_AIM":7.5}}'})
  fake.enter(w.car)
  drive(w, 120, PLACED)
  eq(#w.st.cams, 0, "no script camera") eq(last().on, 1, "the plugin is asked")
  -- and the Developer page's own numbers are the ones the plugin's rule gets
  local a = last()
  ok(math.abs(a.dead - math.rad(10)) < 1e-9, "his dead point, 10 degrees: " .. math.deg(a.dead))
  eq(a.din, 0.55, "his catch-up") eq(a.ease, 7.5, "his aim ease")
end)
test("the menu's swing and lag go to the plugin's rule", function()
  local w = start({cam_swing = 0.6, cam_lag = 8})
  drive(w, 60, PLACED)
  eq(last().swing, 0.6, "cam_swing") eq(last().lag, 8, "cam_lag")
end)
test("a held look goes to the plugin as a look of its own, on top of this side's swing", function()
  local w = start()
  drive(w, 120, PLACED)
  local ahead = last().yaw
  fake.pad_state.rs = true  -- R3: the look behind
  drive(w, 5, PLACED)
  ok(math.abs(math.abs(last().look) - math.pi) < 1e-6, "a look behind: " .. tostring(last().look))
  ok(math.abs(wrapDeg(math.deg(last().yaw - last().look - ahead))) < 0.5, "the yaw less the look is the swing itself")
  eq(last().anew, 1, "the swing isn't begun anew for a look")
  fake.pad_state.rs = false
  drive(w, 5, PLACED)
  eq(last().look, 0, "let go")
end)
test("the plugin of the first one camera, before a restart: the two script cameras, and the switch says to restart",
function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = FIRST})
  fake.enter(w.car)
  drive(w, 120, PLACED)
  eq(#said(), 0, "nothing asked of that plugin: its way is out of this build")
  ok(#w.st.cams >= 2 and w.st.rendering ~= nil, "the script cameras show")
  fake.press("F12")
  w.step(2, 1)
  ok(w.click("Developer >"), "the Developer page")
  w.step(2, 1)
  ok(w.label("Camera: classic (restart the game for the main one)"), "says so")
  ok(w.label("Classic chase cam"), "and the switch is there, unticked")
end)
test("no plugin at all: the switch says what it needs", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), plugin = false})
  fake.enter(w.car)
  w.step(120, 1)
  fake.press("F12")
  w.step(2, 1)
  ok(w.click("Developer >"), "the Developer page")
  w.step(2, 1)
  ok(w.label("Camera: classic (the main one needs ViceShift.asi)"), "says so")
end)

-- his word (Dec 23, 1:40 AM): the recorder on for his test of the new camera. It only wrote with a script camera.
test("the recorder (cam_debug) writes with the one camera too: the view asked for and what the game showed", function()
  local w = start({cam_debug = true})
  drive(w, 60 * 14, PLACED)
  eq(#w.st.cams, 0, "no script camera")
  ok(w.logged("camdebug-banshee.csv written"), "logged")
  local csv = fake.files["camdebug-banshee.csv"] or ""
  ok(csv:find("^ms,dt_ms,speed"), "header")
  local head, rows = nil, {}
  for line in csv:gmatch("[^\n]+") do
    local t = {}
    for cell in (line .. ","):gmatch("([^,]*),") do t[#t + 1] = cell end
    if not head then head = t else rows[#rows + 1] = t end
  end
  ok(#rows > 500, "rows: " .. #rows)
  local col = {}
  for i, name in ipairs(head) do col[name] = i end
  local r = rows[#rows]
  eq(#r, #head, "as many cells as columns")
  eq(r[col.cam_x], "", "no script camera's place")
  eq(tonumber(r[col.moved]), 0, "no blend") eq(tonumber(r[col.blend_ms]), 0, "of any length")
  local wx, wy = tonumber(r[col.want_x]), tonumber(r[col.want_y])
  ok(math.abs(math.sqrt(wx * wx + wy * wy) - 5.5) < 0.01,
    "the view asked for, at the camera's distance: " .. wx .. ", " .. wy)
  ok(wy < -5, "behind the car on a straight")
  ok(tonumber(r[col.clock]) and tonumber(r[col.rot_z]) and tonumber(r[col.frame]),
    "the clock, the view shown, the frame")
  ok(not w.logged("failed"), "no game call failed")
end)

-- his report (Dec 23, 2:49 AM): "with the frame by frame chase cam, I lose about 20 FPS. What is the reason for that?"
-- The plugin's own time is in the developer's log from now on, with the camera it was measured on.
test("the developer's meter asks the plugin once a second, and its ten seconds' line has the plugin's numbers and " ..
     "the camera that showed", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), pluginJson = CHASE})
  fake.enter(w.car)
  local spent = '{"cam":0.40,"camMost":3.0,"camN":50,"tick":2.50,"tickMost":9.0,"tickN":50,"guard":800.0,' ..
    '"guardMost":1300.0,"guardN":2,"quick":0.35,"quickMost":1.5,"quickN":250,"lensN":50}'
  for i = 1, 700 do
    if i % 30 == 1 then fake.event("viceshift:chased", PLACED) end
    if i % 60 == 0 then fake.event("viceshift:spent", spent) end
    w.step(1, 1)
  end
  local asked = 0
  for _, e in ipairs(fake.emitted) do if e.name == "viceshift:meter" then asked = asked + 1 end end
  ok(asked >= 10 and asked <= 13, "asked about once a second in 11.7 s: " .. asked)
  local line
  for _, l in ipairs(fake.logs) do
    if tostring(l):find("Vice Shift dev: perf, the plugin, camera", 1, true) then line = tostring(l) end
  end
  ok(line, "the plugin's line is written with the meter's")
  ok(line:find("camera frame by frame", 1, true), "it says which camera showed: " .. line)
  ok(line:find("its camera work 0.40 us a call (3 at most,", 1, true), "the camera's time, the calls weighed: " .. line)
  ok(line:find("its script 2.50 us a tick (9 at most,", 1, true), "the script's: " .. line)
  ok(line:find("guarded reads of 800 us (1300 at most)", 1, true), "the guarded reads: " .. line)
  ok(line:find("quick page checks of 0.35 us (1.5 at most)", 1, true), "and the quick page checks: " .. line)
end)

test("the meter's line names the two cameras when they show, and the game's own with the drift camera off", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim({config = H.with({drift_cam = true}), plugin = false})
  fake.enter(w.car)
  w.step(700, 1)
  ok(w.logged("the plugin, camera two cameras"), "the two script cameras")
  fake.logs = {}
  local v = H.sim({config = H.with({drift_cam = false}), plugin = false})
  fake.enter(v.car)
  v.step(700, 1)
  ok(v.logged("the plugin, camera the game's own 100 %"), "no camera of the mod's")
end)
