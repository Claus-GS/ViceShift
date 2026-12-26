-- The F12 menu: a main page and a page each for the gears, the brakes, the drift camera and the in-car view. It fits
-- on the screen, opening it changes nothing, its changes are kept, and Reset goes back.
local H = dofile("tests/support/sim.lua")

local function open(w)
  fake.press("F12")
  w.step(2, 1)
end

local function onScreen(what)
  for _, d in ipairs(fake.draws) do
    if d.y == nil then goto continue end
    local bottom = d.kind == "text" and d.y + d.size or (d.h and d.y + d.h) or d.y
    ok(bottom <= 1.0005, what .. ": drawn below the screen at y " .. bottom .. " (" .. tostring(d.text) .. ")")
    ::continue::
  end
end

-- (down N rows with the keyboard; Enter on the row the cursor is on)
local function down(w, n)
  for _ = 1, n do fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1) end
end
local function enter(w)
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(3, 1)
end

test("a short main page in one column that fits a 16:9 screen; the gears, the brakes and the camera have a page each",
  function()
  local w = H.sim({config = H.with({drift_cam = true, clutch = true})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  ok(w.label("Vice Shift (everything)"), "the top switch")
  ok(w.label("Manual gears"), "drawn")
  ok(not w.has("Limiter on"), "no line for a plugin that is fine")
  ok(w.label("banshee: 64, 108, 147, 182, 215, 247 km/h"), "this car's line: each gear's top speed")
  for _, l in ipairs({"Each car's own gear count", "Race mode (no drift torque)", "Gearing >", "Braking >",
    "Drift camera", "Drift camera settings >",
    "In-car view", "Shift rumble", "Gear panel: Sunset", "Drift score", "Reset to config.lua",
    "Close (F12)"}) do
    ok(w.label(l), "on the main page: " .. l)
  end
  for _, l in ipairs({"Gears", "Drift torque", "Clutch on L1", "Brake strength", "Field of view", "Back",
    "Game's own gearbox", "In-car view settings >"}) do
    ok(not w.label(l), "not on the main page: " .. l)
  end
  onScreen("the menu")
  local left, rows = nil, 0
  for _, d in ipairs(fake.draws) do
    if d.kind == "text" and (d.text == "Gearing >" or d.text == "Close (F12)" or d.text == "Reset to config.lua") then
      left = left or d.x
      ok(math.abs(d.x - left) < 1e-6, "one column: " .. d.text)
    end
    if d.kind == "text" and d.x and left and math.abs(d.x - left) < 1e-6 then rows = rows + 1 end
  end
  ok(rows <= 16, "a short page: " .. rows .. " rows with words (it had 27)")
  -- the gears' page
  ok(w.click("Gearing >"), "Gearing clicked")
  for _, l in ipairs({"GEARING", "Gears", "Gear spread", "Gear length", "Drift torque",
    "Shift time",
    "Bog in too high a gear", "Stall in too high a gear", "Rev-match downshifts", "Clutch on L1", "Clutch kick",
    "Back"}) do
    ok(w.label(l), "on the gears' page: " .. l)
  end
  ok(not w.label("Manual gears") and not w.label("Brake strength") and not w.label("Swing"), "and nothing else")
  onScreen("the gears' page")
  ok(w.click("Back"), "Back")
  ok(w.label("Manual gears") and not w.label("Gears"), "the main page again")
  -- the brakes'
  ok(w.click("Braking >"), "Braking clicked")
  for _, l in ipairs({"BRAKING", "Brake strength", "Engine braking", "Handbrake drift assist", "Back"}) do
    ok(w.label(l), "on the brakes' page: " .. l)
  end
  ok(w.click("Back"), "Back")
  -- the camera's
  ok(w.click("Drift camera settings >"), "the camera's settings clicked")
  for _, l in ipairs({"DRIFT CAMERA", "Swing", "Swing speed", "Distance", "Height", "Field of view", "Back"}) do
    ok(w.label(l), "on the camera's page: " .. l)
  end
  ok(not w.label("Manual gears"), "and not the main page's rows")
end)

test("on a page the pad's Circle (or Escape) goes back to the main page; on the main page it closes the menu",
  function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 4, 1)
  open(w)
  ok(w.click("Braking >"), "on the brakes' page")
  ok(w.label("Brake strength"), "its rows")
  w.press("b")
  w.step(3, 1)
  ok(w.label("Manual gears") and not w.label("Brake strength"), "Circle: the main page again, the menu still open")
  eq(w.gear(), "1", "and no shift")
  enter(w)
  ok(w.label("Brake strength") and not fake.noted("Vice Shift OFF"),
     "the cursor is on the row that opened the page: Enter opens it again")
  w.press("b")
  w.step(3, 1)
  ok(w.click("Gearing >"), "on the gears' page")
  fake.key("ESCAPE", true) w.step(1, 1) fake.key("ESCAPE", false) w.step(3, 1)
  ok(w.label("Manual gears") and not w.label("Gear spread"), "Escape: the main page again")
  w.press("b")
  w.step(3, 1)
  eq(w.label("Manual gears"), nil, "Circle on the main page closes the menu")
  open(w)
  ok(w.click("Gearing >"), "a page again")
  open(w)  -- F12 closes the menu from a page
  w.step(3, 1)
  eq(w.label("Gear spread"), nil, "closed")
  open(w)
  ok(w.label("Manual gears") and not w.label("Gear spread"), "and it opens on the main page")
end)

test("a page opens with the cursor on its first row, with the keyboard alone", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  down(w, 5)  -- everything, manual, the game's gearbox, race, Gearing, Braking
  enter(w)
  ok(w.label("Brake strength") and not w.label("Manual gears"), "Enter on Braking opens its page")
  fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
  ok(w.store():find('"brake_strength":1.1', 1, true), "the cursor is on Brake strength: " .. w.store())
  down(w, 3)  -- engine braking, the handbrake's assist, Back
  enter(w)
  ok(w.label("Manual gears") and not w.label("Brake strength"), "Enter on Back: the main page")
end)

-- his word, Dec 23, 12:29 AM: "I wanted each car's own gears count outside under manual gears, and then game's own
-- gearbox in the developer box."
test("Game's own gearbox is a switch on the Developer page, and it's kept", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim()
  fake.enter(w.car)
  w.step(12, 0)
  open(w)
  ok(not w.label("Game's own gearbox"), "not on the main page")
  ok(w.click("Developer >"), "the Developer page")
  w.step(3, 0)
  ok(w.click("Game's own gearbox"), "clicked")
  ok(w.store():find('"native_gears":true', 1, true), "kept: " .. w.store())
  onScreen("the Developer page")
  local four = '{"ok":true,"count":4,"gear":1,"rpm":0.5}'
  for _ = 1, 10 do fake.event("viceshift:gearbox", four) w.step(1, 0.5) end
  ok(w.has("Game's gearbox: 4 gears"), "the plugin answers: the page says so")
  ok(w.click("Main menu"), "back on the main page")
  w.step(3, 0.5)
  ok(w.has("the game's own 4 gears"), "the main page's line says whose gears they are")
  ok(w.click("Developer >"), "the Developer page again")
  w.step(3, 0.5)
  ok(w.click("Game's own gearbox"), "clicked again")
  ok(w.store():find('"native_gears":false', 1, true), "off again, kept: " .. w.store())
  for _ = 1, 10 do fake.event("viceshift:gearbox", four) w.step(1, 0.5) end
  ok(w.click("Main menu"), "the main page")
  w.step(3, 0.5)
  ok(w.has("banshee: 64, 108"), "the mod's own gears again")
end)

test("the car's line lists each gear's top speed, or the ends when there are too many", function()
  local w = H.sim({config = H.with({gears = 10})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  ok(w.label("banshee: 10 gears, 44, ..., 247 km/h"), "ten gears: " .. tostring((w.has("banshee:") or {}).text))
end)

test("the drift camera is turned on from the menu with the keyboard alone", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  down(w, 7)  -- everything, manual, the car's own gears, race, Gearing, Braking, Buttons: the camera's switch
  enter(w)
  ok(w.store():find('"drift_cam":true', 1, true), "turned on and kept: " .. w.store())
  w.step(30, 1)
  ok(w.camOn(), "and the drift camera shows")
  ok(w.label("Drift camera settings >"), "with its settings' button under it")
end)

test("opening and closing the menu changes no setting, even ones off the sliders' steps", function()
  local w = H.sim({config = H.with({spacing = 0.73, cam_fov = 61.5, gears = 9})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  w.step(10, 1)
  fake.press("F12")
  w.step(2, 1)
  eq(w.store():find('"menu"', 1, true), nil, "nothing kept: " .. w.store())
  ok(w.logged("banshee, car, 9 gears"), "nine gears still")
end)

test("the checkbox turns manual off and on, and it's kept", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)  -- past the top switch
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(2, 1)
  ok(fake.noted("Manual gears OFF"), "turned off from the menu")
  eq(w.st.cap, 0, "no cap when off")
  eq(w.st.hide & 6, 6, "Circle and Square still kept while the menu is open, for the menu")
  fake.press("F12")
  w.step(2, 1)
  eq(w.st.hide, 0, "buttons back when off and the menu closed")
  ok(w.store():find('"enabled":false', 1, true), "kept: " .. w.store())
  fake.reload()
  w.step(3, 1)
  eq(w.st.cap, 0, "still off after a reload")
end)

test("a slider moved in the menu is kept, rounded, and regears the car", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  down(w, 4)  -- to Gearing
  enter(w)
  ok(w.label("Gears"), "the gears' page")
  fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
  ok(w.store():find('"gears":7', 1, true), "seven kept: " .. w.store())
  w.step(3, 1)
  ok(w.logged("banshee, car, 7 gears"), "regeared")
end)

test("Each car's own gear count is a switch on the main page, under Manual gears: kept, and the Gears slider " ..
  "gives way to it", function()
  fake.files["dev.lua"] = assert(io.open("mod/dev.lua", "rb")):read("a")
  local w = H.sim()
  fake.enter(w.car)
  w.step(12, 1)
  open(w)
  ok(w.click("Gearing >"), "the gears' page")
  ok(w.label("Gears") and not w.label("Each car's own gear count"), "the slider is there, the switch isn't")
  ok(w.click("Back"), "back")
  w.step(3, 1)
  local a, b = w.label("Manual gears"), w.label("Each car's own gear count")
  ok(b.y > a.y and b.y - a.y < 0.05, "right under Manual gears")
  ok(w.click("Developer >"), "the Developer page")
  w.step(3, 1)
  ok(not w.label("Each car's own gear count"), "not on the Developer page")
  ok(w.click("Main menu"), "the main page")
  w.step(3, 1)
  ok(w.click("Each car's own gear count"), "ticked")
  ok(w.store():find('"car_gears":true', 1, true), "kept: " .. w.store())
  ok(w.click("Gearing >"), "the gears' page")
  ok(not w.label("Gears"), "the Gears slider has given way")
  ok(w.click("Back"), "back")
  w.step(3, 1)
  onScreen("the main page")
  -- the plugin is asked at once (the gears are spread again), and answers
  local four = '{"ok":true,"count":4,"gear":1,"rpm":0.2}'
  for _ = 1, 3 do fake.event("viceshift:gearbox", four) w.step(1, 0.5) end
  ok(w.logged("banshee has 4 gears of its own"), "the car's own four")
  local sixes = w.count("banshee, car, 6 gears")
  ok(w.click("Each car's own gear count"), "unticked")
  ok(w.store():find('"car_gears":false', 1, true), "kept: " .. w.store())
  w.step(3, 0.5)
  ok(w.count("banshee, car, 6 gears") > sixes, "and the menu's six gears")
end)

test("Reset to config.lua asks for a second press, then drops the menu's values", function()
  local w = H.sim({store = '{"menu":{"gears":8,"drift_cam":true}}'})
  fake.enter(w.car)
  w.step(10, 1)
  ok(w.logged("8 gears"), "menu's value on")
  open(w)
  -- one press loses nothing: the button asks
  ok(w.click("Reset to config.lua"), "the button, pressed once")
  ok(w.label("Sure? Reset everything") and not w.label("Reset to config.lua"), "it asks")
  ok(not fake.noted("back to config.lua's values"), "nothing reset")
  ok(w.store():find('"gears":8', 1, true), "the menu's values still kept: " .. w.store())
  -- left alone, it stops asking
  w.step(60 * 4, 1)
  ok(w.label("Reset to config.lua") and not w.label("Sure? Reset everything"), "four seconds on: not asked any more")
  ok(w.store():find('"gears":8', 1, true) and w.camOn(), "and nothing was reset")
  -- two presses
  ok(w.click("Reset to config.lua"), "pressed")
  ok(w.click("Sure? Reset everything"), "and again")
  ok(fake.noted("back to config.lua's values"), "said")
  eq(w.store():find('"menu"', 1, true), nil, "menu values gone: " .. w.store())
  ok(w.logged("banshee, car, 6 gears"), "six again")
  ok(not w.camOn(), "drift camera off again")
  ok(w.label("Reset to config.lua"), "the button as it was")
end)

test("the menu's keys don't shift, and the pad's Circle backs out of it", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(60 * 4, 1)
  open(w)
  w.press("b")
  eq(w.gear(), "1", "no shift while the menu is open")
  w.step(2, 1)
  eq(w.label("Manual gears"), nil, "closed")
  eq(w.st.hide, 6, "buttons hidden again once it closed")
end)

test("the keys and buttons are claimed, and given back on a reload, so a reload doesn't clash with itself", function()
  local w = H.sim()
  w.step(2)
  local labels = {}
  for _, c in pairs(fake.key_claims) do labels[#labels + 1] = c.keys .. " " .. c.label end
  table.sort(labels)
  eq(table.concat(labels, ", "), "123 menu, 196 shift up, 197 shift down, 199,200 automatic / manual, " ..
    "199,206 menu, 199,210 in-car view, 33 shift up, 34 shift down", "claims")
  fake.reload()
  w.step(2)
  local n = 0
  for _ in pairs(fake.key_claims) do n = n + 1 end
  eq(n, 8, "the old run's claims went with it")
end)

test("while the menu is open the d-pad and face buttons work it but are kept from the game (no phone)", function()
  local DPAD_UP, CROSS, CIRCLE = 1 << 11, 1 << 0, 1 << 1
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  w.step(5, 1)
  ok(w.st.hide & DPAD_UP ~= 0 and w.st.hide & CROSS ~= 0 and w.st.hide & CIRCLE ~= 0, "kept while open: " .. w.st.hide)
  fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
  fake.pad_state.down = true w.step(2, 1) fake.pad_state.down = false w.step(2, 1)
  ok(w.label("Manual gears"), "the menu still works with them")
  fake.press("F12")
  w.step(5, 1)
  eq(w.st.hide & DPAD_UP, 0, "the d-pad is the game's again once it's closed")
  ok(w.st.hide & CIRCLE ~= 0, "and Circle is a shift button again (kept, for shifting)")
  fake.enter(nil)
  w.step(10)
  eq(w.st.hide, 0, "on foot, nothing kept")
  open(w)
  w.step(5)
  ok(w.st.hide & DPAD_UP ~= 0, "on foot with the menu open, kept: " .. w.st.hide)
  fake.press("F12")
  w.step(5)
  eq(w.st.hide, 0, "and given back after")
end)

test("the pad opens and closes the menu: R1 and D-pad right held together for half a second, once for each hold",
  function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(10, 1)
  fake.pad_state.rb = true
  w.step(60, 1)
  ok(not w.label("Manual gears"), "R1 alone doesn't open it")
  fake.pad_state.right = true
  w.step(15, 1)
  ok(not w.label("Manual gears"), "not at once")
  w.step(30, 1)
  ok(w.label("Manual gears"), "open after half a second")
  w.step(90, 1)
  ok(w.label("Manual gears"), "still open while they're held: once for each hold")
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(30, 1)
  ok(w.label("Manual gears"), "and open once they're let go")
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(40, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(5, 1)
  ok(not w.label("Manual gears"), "the same hold closes it")
end)

test("while the menu's combo is held the handbrake's assist stays out, whatever the game says of the handbrake",
  function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(240, 1)
  w.st.handbrake = true  -- (a player whose handbrake is on one of the combo's buttons)
  fake.pad_state.right, fake.pad_state.rb, fake.pad_state.lx = true, true, -1
  w.step(20, 1)
  eq(w.st.twist or 0, 0, "the combo held: no handbrake assist")
  fake.pad_state.right, fake.pad_state.rb = false, false
  w.step(6, 1)
  ok((w.st.twist or 0) > 0, "let go, the handbrake still on: its assist turns the car in: " .. tostring(w.st.twist))
end)

test("closing the menu with the combo puts back what its arrow moved in that half second", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(40, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(w.label("Manual gears"), "open")
  down(w, 4)  -- to Gearing, and in: the cursor on its top row, Gears
  enter(w)
  fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
  local before = w.store()
  ok(before:find("gears", 1, true), "on the gears slider: " .. before)
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(2, 1)
  fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)  -- (the arrow works the open menu)
  ok(w.store() ~= before, "the arrow moved it: " .. w.store())
  w.step(40, 1)
  fake.pad_state.rb, fake.pad_state.right = false, false
  w.step(3, 1)
  ok(not w.label("Manual gears") and not w.label("Gears"), "closed")
  local function sorted(json)  -- (the keys of a saved table come in no fixed order)
    local parts = {}
    for part in json:gmatch("[^{},]+") do parts[#parts + 1] = part end
    table.sort(parts)
    return table.concat(parts, ",")
  end
  eq(sorted(w.store()), sorted(before), "and the gears are back as they were")
end)

test("pad_menu (config only) names other buttons, or none; a mistake goes back to R1 + D-pad right", function()
  local w = H.sim({config = H.with({pad_menu = '"ls+rs"'})})
  fake.enter(w.car)
  w.step(10, 0)
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(60, 0)
  ok(not w.label("Manual gears"), "R1 + D-pad right no longer open it")
  fake.pad_state.rb, fake.pad_state.right = false, false
  fake.pad_state.ls, fake.pad_state.rs = true, true
  w.step(40, 0)
  ok(w.label("Manual gears"), "the named buttons do")
  fake.reset()
  w = H.sim({config = H.with({pad_menu = '""'})})
  fake.enter(w.car)
  w.step(10, 0)
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(60, 0)
  ok(not w.label("Manual gears"), "\"\": no buttons open it")
  fake.reset()
  w = H.sim({config = H.with({pad_menu = '"start"'})})
  fake.enter(w.car)
  w.step(10, 0)
  ok(w.logged("pad_menu"), "a mistake is logged")
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(40, 0)
  ok(w.label("Manual gears"), "and R1 + D-pad right open it")
end)

test("the pad's rumble is one slider in the menu: its strength, kept, and 0 turns it off", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  ok(w.label("Shift rumble"), "the slider")
  for _ = 1, 30 do  -- down to it: one step left is 2.75
    fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
    fake.key("LEFT", true) w.step(1, 1) fake.key("LEFT", false) w.step(1, 1)
    if w.store():find('"buzz_strength":2.75', 1, true) then break end
    fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
  end
  ok(w.store():find('"buzz_strength":2.75', 1, true), "kept: " .. w.store())
  for _ = 1, 12 do fake.key("LEFT", true) w.step(1, 1) fake.key("LEFT", false) w.step(1, 1) end
  ok(w.store():find('"limiter_buzz":false', 1, true), "all the way left turns it off: " .. w.store())
  fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
  ok(w.store():find('"limiter_buzz":true', 1, true), "and a step right turns it on again: " .. w.store())
  ok(w.store():find('"buzz_strength":0.25', 1, true), "at its lowest: " .. w.store())
end)

test("the top switch turns everything off at once (gears, camera, panel), and on again; it's kept", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  w.press("b")
  w.step(20, 1)
  eq(w.gear(), "2", "in second")
  ok(w.camOn(), "the drift camera shows")
  open(w)
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(2, 1)
  ok(fake.noted("Vice Shift OFF"), "said so")
  ok(w.store():find('"mod_on":false', 1, true), "kept: " .. w.store())
  ok(w.label("Everything is off: the game as it comes"), "the menu says so")
  ok(not w.label("Manual gears") and not w.label("Drift camera"), "and shows nothing else but Close")
  ok(w.label("Close (F12)"), "Close is there")
  open(w)  -- F12 again closes it
  w.step(30, 1)
  eq(w.gear(), nil, "no gear panel")
  ok(not w.camOn(), "the game's own camera")
  eq(w.st.cap, 0, "no limit on the car")
  eq(w.st.hide, 0, "the buttons are the game's")
  w.press("b")
  w.step(10, 1)
  eq(w.gear(), nil, "Circle shifts nothing")
  open(w)
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(2, 1)
  ok(fake.noted("Vice Shift ON"), "on again")
  open(w)
  w.step(60, 1)
  ok(w.gear() ~= nil, "the panel is back: " .. tostring(w.gear()))
  ok(w.camOn(), "and the drift camera")
  ok(w.label("Manual gears") == nil, "the menu is closed")
end)

test("every time the menu opens the cursor is on the top row, wherever it was left", function()
  local w = H.sim()
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  for _ = 1, 5 do fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1) end
  open(w)  -- closed, the cursor five rows down
  w.step(5, 1)
  open(w)
  ok(w.label("Manual gears"), "open again, the whole page")
  fake.key("RETURN", true) w.step(1, 1) fake.key("RETURN", false) w.step(2, 1)
  ok(fake.noted("Vice Shift OFF"), "Enter is on the top switch")
  ok(not fake.noted("Manual gears OFF"), "and on nothing else")
end)


test("a slider saved at a whole number (Drift torque at 1.0 comes back from the store as 1) still moves", function()
  local w = H.sim({store = '{"menu":{"low_gear_torque":1}}'})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  down(w, 4)  -- to Gearing, and in
  enter(w)
  local moved = false
  for _ = 1, 30 do  -- down the rows, pushing right on each, till Drift torque goes up
    fake.key("DOWN", true) w.step(1, 1) fake.key("DOWN", false) w.step(1, 1)
    fake.key("RIGHT", true) w.step(1, 1) fake.key("RIGHT", false) w.step(1, 1)
    if w.store():find('"low_gear_torque":1.1', 1, true) then moved = true break end
  end
  ok(moved, "up a step from 1: " .. w.store())
end)

test("the pause menu and the map: the menu leaves the screen from any page, and doesn't open over them", function()
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  local function run(n) for _ = 1, n do fake.game_time = fake.game_time + 16 w.step(1, 1) end end
  run(60 * 3)
  open(w)
  run(5)
  ok(w.label("Manual gears"), "open while the game runs")
  ok(w.st.hide & (1 << 11) ~= 0, "its buttons kept from the game")
  w.step(20, 0)  -- the game's clock stops: paused, or the map
  eq(w.label("Manual gears"), nil, "off the screen in the pause")
  eq(w.st.hide, 0, "and every button is the game's")
  fake.press("F12")
  w.step(5, 0)
  eq(w.label("Manual gears"), nil, "its key doesn't open it over the pause")
  fake.pad_state.rb, fake.pad_state.right = true, true
  w.step(60, 0)
  fake.pad_state.rb, fake.pad_state.right = false, false
  eq(w.label("Manual gears"), nil, "nor the pad's combo")
  run(30)
  eq(w.label("Manual gears"), nil, "it stays shut once the game runs again")
  ok(w.gear(), "the gear panel is back")
  open(w)
  run(3)
  ok(w.label("Manual gears"), "and opens again as usual, on the main page")
  ok(w.click("Braking >"), "a page")
  run(3)
  ok(w.label("Brake strength"), "its rows")
  w.step(20, 0)
  eq(w.label("Brake strength"), nil, "a page leaves the screen too")
  run(30)
  open(w)
  run(3)
  ok(w.label("Manual gears") and not w.label("Brake strength"), "the main page first, after that")
end)

test("what the menu changed before a pause is kept through it", function()
  local w = H.sim()
  fake.enter(w.car)
  local function run(n) for _ = 1, n do fake.game_time = fake.game_time + 16 w.step(1, 1) end end
  run(60 * 3)
  open(w)
  fake.key("DOWN", true) run(1) fake.key("DOWN", false) run(1)  -- past the top switch
  fake.key("RETURN", true) run(1) fake.key("RETURN", false) run(2)
  ok(fake.noted("Manual gears OFF"), "turned off from the menu")
  ok(w.store():find('"enabled":false', 1, true), "kept as it is changed: " .. w.store())
  w.step(20, 0)  -- paused: the menu shuts
  eq(w.label("Manual gears"), nil, "shut")
  run(30)
  ok(w.store():find('"enabled":false', 1, true), "still kept after the pause: " .. w.store())
  eq(w.st.cap, 0, "and still off")
end)

-- ---- a row's description at the foot of its page -------------------------------------------------------------------

-- the description shown now (the one line in its own colour), and the label of the row the cursor is on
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
-- down the page from its top row, every row once: each row the cursor stands on has a description
local function walk(w, page, most)
  local seen, n = {}, 0
  for _ = 1, most do
    local label = hot()
    if label and not seen[label] then
      seen[label], n = true, n + 1
      local says = tip(w)
      ok(says and says ~= "", page .. ": no description for the row " .. tostring(label))
      ok(#says <= 50, page .. ": too long for the window (" .. #says .. "): " .. says)
    end
    down(w, 1)
  end
  return n, seen
end

test("every row of every page has a short description at the page's foot, for the row the cursor is on", function()
  local w = H.sim({config = H.with({drift_cam = true, clutch = true, cam_inside = true})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  local n, seen = walk(w, "main page", 20)
  ok(n >= 13, "the main page's rows were all stood on: " .. n)
  ok(seen["Gearing >"] and seen["Close (F12)"], "from the top to Close")
  for _, p in ipairs({{"Gearing >", 11}, {"Braking >", 4}, {"Drift camera settings >", 6},
    {"In-car view settings >", 5}}) do
    ok(w.click(p[1]), p[1])
    w.step(2, 1)
    n = walk(w, p[1], 16)
    ok(n >= p[2], p[1] .. ": its rows were all stood on: " .. n)
    ok(w.click("Back"), "back from " .. p[1])
    w.step(2, 1)
  end
end)

-- His word (Dec 23, 12:57 AM): "once you hit back out of a sub menu, make sure it stays on the same that you were as
-- before and it doesn't put you to the top".
test("Back leaves the cursor on the row that opened the page: every page, with Back, Circle and Escape", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_inside = true})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  local function esc() fake.key("ESCAPE", true) w.step(1, 1) fake.key("ESCAPE", false) w.step(3, 1) end
  for _, row in ipairs({"Gearing >", "Braking >", "Drift camera settings >", "In-car view settings >"}) do
    for _, how in ipairs({"Back", "Circle", "Escape"}) do
      ok(w.click(row), row .. " opened")
      w.step(2, 1)
      ok(not w.label("Manual gears"), "on its page")
      down(w, 2)  -- (the cursor moved on the page)
      if how == "Back" then ok(w.click("Back"), "Back") w.step(3, 1)
      elseif how == "Circle" then w.press("b") w.step(3, 1)
      else esc() end
      ok(w.label("Manual gears"), how .. " from " .. row .. ": the main page")
      eq(hot(), row, how .. " from " .. row .. ": the cursor on its row")
      eq(tip(w) ~= nil, true, "with its description")
    end
  end
  -- a page inside a page
  ok(w.click("In-car view settings >"), "the in-car view's page")
  w.step(2, 1)
  for _, row in ipairs({"Following >", "Head and position >"}) do
    ok(w.click(row), row .. " opened")
    w.step(2, 1)
    down(w, 3)
    w.press("b")
    w.step(3, 1)
    eq(hot(), row, "back from " .. row .. ": the cursor on its row")
  end
  ok(w.click("Back"), "back to the main page")
  w.step(3, 1)
  eq(hot(), "In-car view settings >", "and on the row that opened the in-car view's page")
  -- into a page again: its top row, as ever; and the menu opened anew: the main page's top row
  enter(w)
  eq(hot(), "View: Driver's seat", "a page opens with the cursor on its top row")
  open(w)
  w.step(3, 1)
  open(w)
  w.step(2, 1)
  eq(hot(), "Vice Shift (everything)", "the menu opened again: the top row")
end)

test("the description follows the cursor, and a row's own words pick it", function()
  local w = H.sim({config = H.with({drift_cam = true, clutch = true})})
  fake.enter(w.car)
  w.step(10, 1)
  open(w)
  eq(hot(), "Vice Shift (everything)", "the cursor starts on the top row")
  eq(tip(w), "The whole mod, on or off", "its description")
  down(w, 1)
  eq(tip(w), "You shift. Quick: R1 + L1", "the next row's, with its quick button")
  ok(w.click("Gearing >"), "the gears' page")
  w.step(2, 1)
  eq(hot(), "Gears", "on Gears")
  eq(tip(w), "How many gears every car gets", "Gears, not Gear spread or Gear length")
  local says
  for _ = 1, 12 do
    down(w, 1)
    if hot() == "Clutch on L1" then says = tip(w) end
  end
  eq(says, "Hold to free the engine, let go for a kick", "the clutch's own, not its kick's")
  onScreen("the gears' page with its foot")
end)
