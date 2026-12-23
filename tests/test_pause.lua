-- Out of the way of the game's own screens (HAND.shy). His word, Dec 22: "any menu and submenu and anything related
-- to the mod that is left open when it's paused or goes into a pause menu is off ... every time that the map is open
-- and all that stuff, or you pause the game, that it closes all the menus and overlays on top of the screen."
-- The pause menu and the map hold the game's scripts, so no frame of the mod's runs while they are up, and ViceHook
-- goes on showing the last picture the mod drew. Here that is: the clock moves on with no frame (hold), and what is
-- "on screen" through it is fake.draws of the last frame that ran. So the last frame before a hold must be empty.
local H = dofile("tests/support/sim.lua")

local function run(w, n, throttle)
  for _ = 1, n do
    fake.game_time = fake.game_time + 16
    w.step(1, throttle or 1)
  end
end
local function open(w)
  fake.press("F12")
  run(w, 2)
end
-- the game's own screen is up for MS: nothing of the mod's runs
local function hold(ms) fake.now = fake.now + ms end
local function readFile(p)
  local f = assert(io.open(p, "rb"))
  local s = f:read("a")
  f:close()
  return s
end
local function drive(config, files)
  fake.reset()
  for name, text in pairs(files or {}) do fake.files[name] = text end
  local w = H.sim({config = H.with(config or {drift_cam = true})})
  fake.enter(w.car)
  run(w, 60 * 3)
  return w
end
-- what the plugin was told about the mod's picture, oldest first: {on = 0 or 1, at = the message's place}
local function shown()
  local t = {}
  for i, e in ipairs(fake.emitted) do
    if e.name == "viceshift:shown" then t[#t + 1] = {on = tonumber(e.json:match('"on":(%d)')), at = i} end
  end
  return t
end

test("Options (the pause menu): the menu shuts and nothing of the mod's is drawn from the frame it is pressed",
  function()
  local w = drive()
  ok(w.gear(), "the gear panel shows")
  open(w)
  run(w, 5)
  ok(w.label("Manual gears"), "the menu is open")
  ok(w.st.hide & (1 << 11) ~= 0, "its buttons kept from the game")
  fake.pad_state.start = true
  run(w, 1)
  eq(#fake.draws, 0, "nothing on screen in the frame of the press")
  eq(w.st.hide & (1 << 11), 0, "the menu's buttons are the game's again")
  run(w, 4)
  eq(#fake.draws, 0, "nor while the button is down")
  fake.pad_state.start = false
  run(w, 20)
  eq(#fake.draws, 0, "nor while the game's screen comes up")
  hold(8000)
  run(w, 1)
  ok(w.gear(), "the panel is back with the first frame after the pause")
  eq(w.label("Manual gears"), nil, "the menu stays shut")
  ok(w.logged("its picture was off the screen by then: Options seen"), "the log says the picture was gone in time")
  ok(not w.logged("STILL UP"), "and never that it stayed")
  open(w)
  run(w, 3)
  ok(w.label("Manual gears"), "it opens again as usual, on the main page")
end)

test("Share (the map): the same from every page of the menu", function()
  for _, page in ipairs({"Gearing >", "Braking >", "Drift camera settings >", "In-car view settings >",
    "Developer >"}) do
    local w = drive({drift_cam = true, cam_inside = true}, {["dev.lua"] = readFile("mod/dev.lua")})
    open(w)
    run(w, 3)
    ok(w.click(page), page .. " is on the main page")
    run(w, 3)
    ok(#fake.draws > 0 and not w.label("Manual gears"), page .. ": its page is open")
    fake.pad_state.back = true
    run(w, 1)
    eq(#fake.draws, 0, page .. ": nothing on screen in the frame Share is pressed")
    fake.pad_state.back = false
    run(w, 6)
    eq(#fake.draws, 0, page .. ": nor after")
    hold(5000)
    run(w, 2)
    ok(w.gear(), page .. ": the panel is back after the map")
    ok(not w.label("Manual gears") and not w.label("Main menu"), page .. ": no menu after the map")
    open(w)
    run(w, 3)
    ok(w.label("Manual gears"), page .. ": the main page first when it is opened again")
  end
end)

test("every overlay goes: each of the six gear panels with the drift score's box, and the key's dial", function()
  for style = 1, 6 do
    local w = drive({hud_style = style, drift_score = true})
    w.st.travel = {x = math.sin(math.rad(35)), y = math.cos(math.rad(35))}
    for _ = 1, 90 do
      w.st.speed = 20
      run(w, 1, 0)
    end
    local score
    for _, t in ipairs(w.texts()) do if t.text:match("^x%d$") then score = true end end
    ok(score and w.gear(), "panel " .. style .. ": the panel and the score's box show")
    fake.pad_state.start = true
    run(w, 1, 0)
    eq(#fake.draws, 0, "panel " .. style .. ": nothing on screen in the frame of the press")
    fake.pad_state.start = false
    hold(3000)
    run(w, 2, 0)
    ok(w.gear(), "panel " .. style .. ": back after the pause")
  end
  for _, hud in ipairs({true, false}) do
    fake.reset()
    local w = H.sim({config = H.with({ignition = true, hud = hud})})
    fake.pad_state = {lx = 0, ly = 0}
    w.step(2, 0)
    fake.enter(w.car)
    run(w, 10, 0)
    ok(w.label("L"), "the key's dial shows (panel " .. tostring(hud) .. ")")
    fake.pad_state.back = true
    run(w, 1, 0)
    eq(#fake.draws, 0, "the dial is gone in the frame of the press (panel " .. tostring(hud) .. ")")
    fake.pad_state.back = false
    hold(3000)
    run(w, 2, 0)
    ok(w.label("L"), "and back after the map")
  end
end)

test("no screen came after all: the panel is back two seconds after the button was let go, the menu stays shut",
  function()
  local w = drive()
  open(w)
  run(w, 3)
  fake.pad_state.start = true
  run(w, 6)
  fake.pad_state.start = false
  run(w, 110)  -- 1.8 s
  eq(#fake.draws, 0, "still nothing 1.8 s after")
  run(w, 20)
  ok(w.gear(), "the panel is back")
  eq(w.label("Manual gears"), nil, "the menu isn't")
  ok(not w.logged("the mod wasn't run"), "and nothing is said about a pause that wasn't")
end)

test("the menu doesn't open while the game's screen is coming: not with its key, not with the pad", function()
  local w = drive()
  fake.pad_state.start = true
  run(w, 2)
  fake.press("F12")
  run(w, 3)
  eq(#fake.draws, 0, "its key")
  fake.pad_state.start = false
  fake.pad_state.rb, fake.pad_state.right = true, true
  run(w, 60)
  fake.pad_state.rb, fake.pad_state.right = false, false
  eq(#fake.draws, 0, "the pad's combo")
  run(w, 130)
  ok(w.gear() and not w.label("Manual gears"), "the panel alone is back afterwards")
end)

test("the pause closed with Options still held: the panel is back at once and stays; the next press clears again",
  function()
  local w = drive()
  fake.pad_state.start = true
  run(w, 2)
  eq(#fake.draws, 0, "cleared for the pause")
  fake.pad_state.start = false
  run(w, 3)
  hold(6000)
  fake.pad_state.start = true  -- the press that closed the pause menu, still down as the game runs again
  run(w, 1)
  ok(w.gear(), "the panel is back with the first frame")
  run(w, 30)
  ok(w.gear(), "and stays while the button is held")
  fake.pad_state.start = false
  run(w, 150)
  ok(w.gear(), "and after it is let go")
  fake.pad_state.start = true
  run(w, 1)
  eq(#fake.draws, 0, "a new press clears the screen again")
end)

test("Escape: with the menu shut it clears the screen; in the menu it goes back a page as before", function()
  local w = drive()
  open(w)
  run(w, 3)
  ok(w.click("Braking >"), "on a page")
  run(w, 3)
  fake.key("ESCAPE", true)
  run(w, 4)
  ok(w.label("Manual gears"), "Escape on a page: the main page, as before")
  run(w, 20)
  ok(w.label("Manual gears") and w.gear(), "held on: the menu and the panel stay")
  fake.key("ESCAPE", false)
  run(w, 3)
  fake.key("ESCAPE", true)
  run(w, 2)
  eq(w.label("Manual gears"), nil, "Escape on the main page closes the menu, as before")
  run(w, 20)
  ok(w.gear(), "and the panel stays while that press is held: it was the menu's")
  fake.key("ESCAPE", false)
  run(w, 3)
  fake.key("ESCAPE", true)
  run(w, 1)
  eq(#fake.draws, 0, "Escape with the menu shut: nothing on screen")
  fake.key("ESCAPE", false)
  hold(4000)
  run(w, 2)
  ok(w.gear(), "back after the pause")
end)

test("the plugin is told whether the mod has a picture up: often while it has, and at once when it goes", function()
  local w = drive()
  local t = shown()
  ok(#t >= 10 and t[#t].on == 1, "told while the panel shows: " .. #t .. " messages in three seconds")
  local before = #fake.emitted
  run(w, 60)
  local n = 0
  for _, m in ipairs(shown()) do if m.at > before and m.on == 1 then n = n + 1 end end
  ok(n >= 5 and n <= 8, "five times a second or so, not every frame: " .. n)
  before = #fake.emitted
  fake.pad_state.back = true
  run(w, 1)
  t = shown()
  ok(t[#t].on == 0 and t[#t].at > before, "told in the frame of the press that it is gone")
  before = #fake.emitted
  run(w, 30)
  for _, m in ipairs(shown()) do ok(m.at <= before, "and not again while nothing shows") end
  fake.pad_state.back = false
  hold(3000)
  run(w, 2)
  t = shown()
  ok(t[#t].on == 1, "and that it is back")
  -- on foot with nothing drawn, nothing is said
  fake.reset()
  local w2 = H.sim()
  run(w2, 120, 0)
  eq(#shown(), 0, "on foot with nothing on screen: no message")
  -- without the plugin there is nobody to tell
  fake.reset()
  local w3 = H.sim({plugin = false})
  fake.enter(w3.car)
  run(w3, 120)
  eq(#shown(), 0, "no plugin: no message")
  fake.pad_state.start = true
  run(w3, 1)
  eq(#fake.draws, 0, "and the screen is cleared all the same")
end)

test("a press the plugin held back (the touchpad, which the pad's reading doesn't give) clears the screen too",
  function()
  local w = drive()
  open(w)
  run(w, 3)
  fake.event("viceshift:hold", '{"button":20}')
  run(w, 1)
  eq(#fake.draws, 0, "nothing on screen in the frame the plugin's word comes")
  eq(w.label("Manual gears"), nil, "the menu shut")
  hold(2500)
  run(w, 2)
  ok(w.gear() and not w.label("Manual gears"), "the panel back after it, the menu not")
end)

test("the menu open on foot goes for the pause as well", function()
  fake.reset()
  local w = H.sim()
  run(w, 30, 0)
  open(w)
  run(w, 3, 0)
  ok(w.label("Manual gears"), "open on foot")
  fake.pad_state = fake.pad_state or {}
  fake.pad_state.start = true
  run(w, 1, 0)
  eq(#fake.draws, 0, "gone in the frame of the press")
end)

test("a pause that came with no button seen is told in the log (the developer's build)", function()
  local w = drive()
  hold(5000)
  run(w, 2)
  ok(w.logged("its picture was STILL UP when that came"), "said so")
  ok(w.gear(), "and the mod goes on as before")
end)
