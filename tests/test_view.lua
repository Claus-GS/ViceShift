-- The in-car view's quick button (pad_view: R1 held, then the D-pad's up arrow pressed; key_view): HAND.viewTick.
-- A LibertyCity comment on 1.6.0: "I don't know how to switch from 1st to 3rd person once inside the car".
-- What the game gets of the pad is the plugin's mask (w.st.hide): the up arrow is the phone's button, so the test of
-- "the game never saw it" is that the arrow's bit is in the mask from before the press until it is let go.
local H = dofile("tests/support/sim.lua")
local PLUGIN = '{"version":2,"build":"1.6.0","hooked":true,"native":true,"inside":true,"back":true,"chase":true,' ..
  '"rule":true,"looks":true}'
local UP, LEFT, RS = 1 << 11, 1 << 13, 1 << 8

local function run(w, n, throttle)
  for _ = 1, n do
    fake.game_time = fake.game_time + 16
    w.step(1, throttle or 0.6)
  end
end
-- driving for a second, the in-car view off as the mod comes
local function drive(changes, opts)
  fake.reset()
  local c = {drift_cam = true}
  for k, v in pairs(changes or {}) do c[k] = v end
  opts = opts or {}
  opts.config, opts.pluginJson = H.with(c), opts.pluginJson or PLUGIN
  local w = H.sim(opts)
  fake.pad_state = fake.pad_state or {}
  fake.enter(w.car)
  run(w, 60)
  return w
end
-- what the plugin was last asked: 1 for the in-car view, 0 for the view given back, nil for never asked
local function asked()
  local v
  for _, e in ipairs(fake.emitted) do
    if e.name == "viceshift:neck" then v = tonumber(e.json:match('"in":(%d)')) end
  end
  return v
end
local function kept(w) return w.store():match('"cam_inside":(%a+)') end
local function switches(w) return w.count("the in-car view was switched") end
-- R1 held for N frames, then the arrow tapped; all let go
local function tap(w, first, last, n)
  fake.pad_state[first or "rb"] = true
  run(w, n or 3)
  fake.pad_state[last or "up"] = true
  run(w, 3)
  fake.pad_state[last or "up"] = false
  run(w, 2)
  fake.pad_state[first or "rb"] = false
  run(w, 2)
end

test("R1 held, then the up arrow: the in-car view comes on, and goes off at the next press; the game never gets " ..
  "the arrow", function()
  local w = drive()
  eq(asked(), nil, "off as the mod comes")
  eq(w.st.hide & UP, 0, "the up arrow is the game's")
  fake.pad_state.rb = true
  run(w, 1)
  eq(w.st.hide & UP, UP, "from the frame R1 is held the arrow is kept from the game")
  eq(switches(w), 0, "R1 alone switches nothing")
  run(w, 5)
  fake.pad_state.up = true
  run(w, 1)
  eq(asked(), 1, "the press: the plugin is asked for the in-car view in the same frame")
  eq(kept(w), "true", "kept as the menu's row keeps it")
  ok(w.logged("the in-car view was switched on with its button"), "and the log says so")
  for i = 1, 90 do
    run(w, 1)
    if w.st.hide & UP == 0 then error("frame " .. i .. ": the game got the arrow held down") end
  end
  eq(switches(w), 1, "held for a second and a half: one switch")
  eq(asked(), 1, "still on")
  fake.pad_state.rb = false
  for i = 1, 20 do
    run(w, 1)
    if w.st.hide & UP == 0 then error("R1 let go first, frame " .. i .. ": the game got the arrow held down") end
  end
  fake.pad_state.up = false
  run(w, 2)
  eq(w.st.hide & UP, 0, "the arrow let go: the game's again")
  -- the next press: off
  tap(w)
  eq(asked(), 0, "pressed again: the view is given back")
  eq(kept(w), "false", "kept")
  ok(w.logged("the in-car view was switched off with its button"), "the log")
  -- R1 kept held, the arrow tapped twice: on and off
  fake.pad_state.rb = true
  run(w, 2)
  for _, want in ipairs({1, 0}) do
    fake.pad_state.up = true
    run(w, 2)
    fake.pad_state.up = false
    run(w, 2)
    eq(asked(), want, "R1 held, a tap: " .. want)
  end
  eq(switches(w), 4, "four switches in all")
  eq(w.count("reached the game before the rest was held"), 0, "the game had none of the presses")
end)

test("both in one frame, or the arrow a moment before R1: the view switches all the same; the arrow long before " ..
  "R1 is the phone's", function()
  local w = drive()
  fake.pad_state.rb, fake.pad_state.up = true, true
  run(w, 1)
  eq(asked(), 1, "both in one frame: switched")
  eq(w.st.hide & UP, UP, "and the arrow is kept from the game from here")
  ok(w.logged("the in-car view's button (D-pad up) reached the game before the rest was held"),
    "the developer's log says the game had the press")
  run(w, 30)
  eq(switches(w), 1, "once")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
  -- the arrow first, R1 five frames (80 ms) after
  fake.pad_state.up = true
  run(w, 5)
  eq(w.st.hide & UP, 0, "the arrow alone: the game's")
  eq(switches(w), 1, "and nothing switched")
  fake.pad_state.rb = true
  run(w, 1)
  eq(asked(), 0, "R1 a moment after: switched (off again)")
  eq(w.st.hide & UP, UP, "the arrow kept from the game from here")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
  -- the arrow held for the phone, R1 a third of a second after: the phone's
  fake.pad_state.up = true
  run(w, 20)
  fake.pad_state.rb = true
  for i = 1, 60 do
    run(w, 1)
    if w.st.hide & UP ~= 0 then error("frame " .. i .. ": the arrow was taken from the game") end
  end
  eq(switches(w), 2, "nothing switched")
  -- let go and pressed again with R1 still held: the mod's
  fake.pad_state.up = false
  run(w, 2)
  eq(w.st.hide & UP, UP, "the arrow let go with R1 held: kept from the game for the next press")
  fake.pad_state.up = true
  run(w, 1)
  eq(asked(), 1, "pressed again: switched")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
  -- the arrow alone, tapped and held: never the mod's
  for _, n in ipairs({2, 40}) do
    fake.pad_state.up = true
    for i = 1, n do
      run(w, 1)
      if w.st.hide & UP ~= 0 then error("the arrow alone, frame " .. i .. ": taken from the game") end
    end
    fake.pad_state.up = false
    run(w, 3)
  end
  eq(switches(w), 3, "and it switched nothing")
end)

test("only at the wheel of a car the view can show in: not on foot, on a bike, with the mod off or without " ..
  "ViceShift.asi", function()
  local function nothing(w, what)
    for _, order in ipairs({"R1 first", "together"}) do
      fake.pad_state.rb = true
      if order == "R1 first" then
        run(w, 3)
        eq(w.st.hide & UP, 0, what .. ": the arrow isn't kept from the game with R1 held")
      end
      fake.pad_state.up = true
      for i = 1, 40 do
        run(w, 1)
        if w.st.hide & UP ~= 0 then error(what .. ", frame " .. i .. ": the arrow was taken from the game") end
      end
      fake.pad_state.rb, fake.pad_state.up = false, false
      run(w, 3)
    end
    eq(switches(w), 0, what .. ": nothing switched")
    eq(kept(w), nil, what .. ": nothing kept")
  end
  local w = drive()
  fake.enter(nil)
  run(w, 5)
  nothing(w, "on foot")
  fake.enter(w.car)
  run(w, 5)
  tap(w)
  eq(asked(), 1, "back at the wheel it works")
  nothing(drive(nil, {bike = true}), "a bike")
  nothing(drive({mod_on = false}), "the whole mod off")
  w = drive(nil, {plugin = false})
  nothing(w, "no ViceShift.asi")
  -- a passenger
  w = drive()
  w.st.driver = false
  run(w, 5)
  nothing(w, "a passenger")
end)

test("the gearbox switched off, race mode, no drift camera: the button works all the same", function()
  for _, c in ipairs({{enabled = false}, {race = true}, {drift_cam = false}, {block_buttons = false}}) do
    local w = drive(c)
    tap(w)
    eq(asked(), 1, "on: " .. next(c))
    eq(w.count("reached the game before the rest was held"), 0, "the game didn't get the arrow: " .. next(c))
    tap(w)
    eq(asked(), 0, "off: " .. next(c))
  end
end)

test("the buttons are someone else's: the mod's menu, the phone, another mod's menu, L1 for the spawn point",
  function()
  -- the mod's menu: the arrow moves its cursor
  local w = drive()
  fake.press("F12")
  run(w, 3)
  ok(w.label("Manual gears"), "the menu is open")
  fake.pad_state.rb = true
  run(w, 3)
  fake.pad_state.up = true
  run(w, 3)
  eq(switches(w), 0, "the menu open: nothing switched")
  ok(w.label("Manual gears"), "and the menu stays")
  -- closed with the arrow still down: the game doesn't get an arrow held down
  fake.press("F12")
  for i = 1, 20 do
    run(w, 1)
    if w.st.hide & UP == 0 then error("the menu closed, frame " .. i .. ": the game got the arrow held down") end
  end
  eq(switches(w), 0, "nor does the view switch for it")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
  eq(w.st.hide & UP, 0, "let go: the game's")
  -- the phone
  fake.phone_open = true
  run(w, 3)
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & UP, 0, "the phone up: the arrow works the phone")
  fake.pad_state.up = true
  run(w, 5)
  eq(w.st.hide & UP, 0, "pressed: the phone's")
  eq(switches(w), 0, "nothing switched")
  fake.pad_state.rb, fake.pad_state.up = false, false
  fake.phone_open = false
  run(w, 3)
  -- another mod's menu
  fake.event("menu_opened", "{}")
  run(w, 2)
  fake.pad_state.rb = true
  run(w, 3)
  fake.pad_state.up = true
  run(w, 5)
  eq(w.st.hide & UP, 0, "another mod's menu: the arrow is its")
  eq(switches(w), 0, "nothing switched")
  fake.pad_state.rb, fake.pad_state.up = false, false
  fake.event("menu_closed", "{}")
  run(w, 3)
  -- L1 held for the spawn point, R1 too: the arrow is the spawn point's
  fake.notes = {}
  fake.pad_state.lb, fake.pad_state.rb = true, true
  run(w, 3)
  fake.pad_state.up = true
  run(w, 40)
  eq(switches(w), 0, "L1 held: nothing switched")
  ok(fake.noted("No spawn point yet"), "and the spawn point's half second ran as ever")
  -- L1 and R1 let go before the arrow: the game doesn't get an arrow held down
  fake.pad_state.lb, fake.pad_state.rb = false, false
  for i = 1, 20 do
    run(w, 1)
    if w.st.hide & UP == 0 then error("L1 let go, frame " .. i .. ": the game got the arrow held down") end
  end
  fake.pad_state.up = false
  run(w, 3)
  tap(w)
  eq(asked(), 1, "afterwards the button works")
end)

test("not over the game's own screens: a hold menu's arrow held, Options pressed, and back from a pause with the " ..
  "buttons down", function()
  local w = drive()
  -- the game's Quick Navigation is up (the down arrow held): R1 works it
  fake.pad_state.down = true
  run(w, 40)
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & UP, 0, "a hold menu up: the up arrow isn't kept from the game")
  fake.pad_state.up = true
  run(w, 5)
  eq(switches(w), 0, "and nothing switches")
  fake.pad_state.down, fake.pad_state.rb, fake.pad_state.up = false, false, false
  run(w, 60)
  -- Options: the pause menu is coming
  fake.pad_state.start = true
  run(w, 1)
  fake.pad_state.start = false
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & UP, 0, "Options just pressed: the arrow isn't kept from the game")
  fake.pad_state.up = true
  run(w, 5)
  eq(switches(w), 0, "nothing switches")
  -- the pause menu was up for three seconds; R1 and the arrow worked it and are still down as it closes
  fake.now = fake.now + 3000
  for i = 1, 30 do
    run(w, 1)
    if w.st.hide & UP ~= 0 then error("after the pause, frame " .. i .. ": the arrow was taken from the game") end
  end
  eq(switches(w), 0, "held through the pause: no press, nothing switched")
  fake.pad_state.up = false
  run(w, 2)
  fake.pad_state.up = true
  run(w, 2)
  eq(asked(), 1, "let go and pressed anew: switched")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
end)

test("the menu's own combo (R1 and the right arrow) is as it was: neither does the other's work", function()
  local w = drive()
  fake.pad_state.rb = true
  run(w, 3)
  fake.pad_state.right = true
  run(w, 40)
  ok(w.label("Manual gears"), "R1 and right held half a second: the menu")
  eq(switches(w), 0, "no view switched")
  fake.pad_state.right = false
  fake.pad_state.rb = false
  run(w, 3)
  fake.press("F12")
  run(w, 3)
  eq(w.label("Manual gears"), nil, "shut again")
  fake.pad_state.rb = true
  run(w, 3)
  fake.pad_state.up = true
  run(w, 60)
  eq(asked(), 1, "R1 and up: the view")
  eq(w.label("Manual gears"), nil, "and no menu, however long they are held")
  fake.pad_state.rb, fake.pad_state.up = false, false
  run(w, 3)
end)

test("pad_view in config.lua: none, other buttons, and what it can't be", function()
  -- none
  local w = drive({pad_view = '""'})
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & UP, 0, 'pad_view = "": the arrow isn\'t kept from the game')
  fake.pad_state.up = true
  run(w, 5)
  eq(switches(w), 0, "and nothing switches")
  fake.pad_state.rb, fake.pad_state.up = false, false
  -- not buttons: back to R1 + D-pad up, and the log says so
  for _, bad in ipairs({'"rb"', '"rb+nope"', '"rb+rb"', '"start+up"'}) do
    w = drive({pad_view = bad})
    ok(w.logged("isn't two or more different pad buttons with + between them (rb+up, lb+rs, ...): back to R1 + " ..
      "D-pad up"), bad .. ": the log")
    tap(w)
    eq(asked(), 1, bad .. ": R1 and up switch the view")
  end
  -- buttons the mod has other work for: no quick button, and the log says why
  for _, c in ipairs({
    {'"rb+right"', "its last button is one of the menu's (pad_menu)", "rb", "right"},
    {'"rb+b"', "its last button is a shift or clutch button", "rb", "b"},
    {'"rb+lb"', "its last button is a shift or clutch button", "rb", "lb"},
    {'"lb+up"', "L1 with that arrow is the spawn point's", "lb", "up"}}) do
    w = drive({pad_view = c[1]})
    ok(w.logged("pad_view " .. c[1] .. ": " .. c[2] .. ": no quick button for the in-car view"), c[1] .. ": the log")
    tap(w, c[3], c[4])
    eq(switches(w), 0, c[1] .. ": nothing switches")
  end
  -- L1 + up with the spawn point off: fine
  w = drive({pad_view = '"lb+up"', spawn_point = false})
  tap(w, "lb", "up")
  eq(asked(), 1, "lb+up with no spawn point: switched")
  -- both sticks: L3 held, R3 pressed
  w = drive({pad_view = '"ls+rs"'})
  fake.pad_state.ls = true
  run(w, 2)
  eq(w.st.hide & RS, RS, "ls+rs: R3 is kept from the game with L3 held")
  fake.pad_state.rs = true
  run(w, 2)
  eq(asked(), 1, "ls+rs: switched")
  fake.pad_state.ls, fake.pad_state.rs = false, false
  run(w, 3)
  eq(w.st.hide & RS, 0, "let go: the game's")
  tap(w)
  eq(switches(w), 1, "R1 and up are nothing then")
  -- three buttons: the first two held, the last pressed
  w = drive({pad_view = '"lb+rb+up"', spawn_point = false})
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & UP, 0, "lb+rb+up: R1 alone doesn't keep the arrow")
  fake.pad_state.up = true
  run(w, 20)
  eq(switches(w), 0, "nor switch")
  fake.pad_state.up = false
  fake.pad_state.lb = true
  run(w, 3)
  eq(w.st.hide & UP, UP, "both held: the arrow is kept")
  fake.pad_state.up = true
  run(w, 2)
  eq(asked(), 1, "and its press switches")
  fake.pad_state.lb, fake.pad_state.rb, fake.pad_state.up = false, false, false
  run(w, 3)
end)

test("an arrow of the game's hold menus as the button (rb+left): R1 first switches with the panel up; the arrow " ..
  "first is the game's", function()
  local w = drive({pad_view = '"rb+left"'})
  fake.pad_state.rb = true
  run(w, 3)
  eq(w.st.hide & LEFT, LEFT, "R1 held: the left arrow is kept from the game")
  fake.pad_state.left = true
  for i = 1, 40 do
    run(w, 1)
    if not w.gear() then error("frame " .. i .. ": the panel went, as for a hold menu") end
    if w.st.hide & LEFT == 0 then error("frame " .. i .. ": the game got the arrow") end
  end
  eq(asked(), 1, "switched")
  eq(switches(w), 1, "once")
  fake.pad_state.rb, fake.pad_state.left = false, false
  run(w, 3)
  -- the arrow first: the game's hold menu, nothing of the mod's
  fake.pad_state.left = true
  run(w, 3)
  fake.pad_state.rb = true
  for i = 1, 40 do
    run(w, 1)
    if #fake.draws ~= 0 then error("frame " .. i .. ": something of the mod's is drawn over the game's menu") end
    if w.st.hide & LEFT ~= 0 then error("frame " .. i .. ": the arrow was taken from the game") end
  end
  eq(switches(w), 1, "nothing switched")
  fake.pad_state.rb, fake.pad_state.left = false, false
  run(w, 40)
  ok(w.gear(), "the panel is back afterwards")
end)

test("key_view: a key switches the in-car view while driving, and not on foot or with the menu open", function()
  local w = drive({key_view = '"F9"'})
  ok(fake.press("F9"), "the key is bound")
  run(w, 2)
  eq(asked(), 1, "on")
  ok(w.logged("the in-car view was switched on with its key"), "the log")
  fake.press("F9")
  run(w, 2)
  eq(asked(), 0, "off")
  fake.press("F12")
  run(w, 3)
  fake.press("F9")
  run(w, 2)
  eq(switches(w), 2, "the menu open: nothing")
  fake.press("F12")
  run(w, 3)
  fake.enter(nil)
  run(w, 5)
  fake.press("F9")
  run(w, 2)
  eq(switches(w), 2, "on foot: nothing")
  -- none as the mod comes
  drive()
  eq(fake.press("F9"), false, "no key as the mod comes")
end)

-- the description at the foot of the page for the row the cursor is on, and that row's label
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
local function tips(w)
  local found = {}
  fake.press("F12")
  run(w, 3)
  for _ = 1, 24 do
    local label = hot()
    if label then found[label] = tip(w) end
    fake.key("DOWN", true) run(w, 1) fake.key("DOWN", false) run(w, 1)
  end
  fake.press("F12")
  run(w, 3)
  return found
end

test("the menu's In-car view row says its quick button; its settings row keeps its own description", function()
  local w = drive({cam_inside = true})
  local t = tips(w)
  eq(t["In-car view"], "First person at the wheel. Quick: R1 + D-pad up", "the row")
  eq(t["In-car view settings >"], "The view, presets, following, head and position", "the settings row")
  ok(#t["In-car view"] <= 50, "fits the window")
  eq(t["Drift camera"], "A chase camera that swings out in a slide", "another row's as before")
  -- other buttons; too long a line, and no button: the plain description
  eq(tips(drive({pad_view = '"ls+rs"'}))["In-car view"], "First person at the wheel. Quick: L3 + R3", "ls+rs")
  eq(tips(drive({pad_view = '"lb+rb+left"'}))["In-car view"], "First person at the wheel, like NeckFX",
    "three buttons don't fit")
  eq(tips(drive({pad_view = '""'}))["In-car view"], "First person at the wheel, like NeckFX", "no button")
end)
