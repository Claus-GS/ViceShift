-- The menu: opening and closing it, the camera row, sliders, presets and the reset.
local H = dofile("tests/support/world.lua")

local function drive(opts)
  local w = H.sim(opts)
  fake.pad_state = {lx = 0, ly = 0, rx = 0, ry = 0}
  w.step(3, 0)
  fake.enter(w.car)
  w.step(60, 0.6)
  return w
end

test("F12 opens and closes it, and nothing of it is drawn after", function()
  local w = drive()
  eq(#fake.draws, 0, "drawn while driving")
  fake.press("F12")
  w.step(5, 0.6)
  ok(#fake.draws > 0 and w.has("Camera"), "open")
  ok(w.st.hide ~= 0, "its buttons are kept from the game")
  fake.press("F12")
  w.step(20, 0.6)
  eq(#fake.draws, 0, "closed")
end)

test("R1 + D-pad right held half a second opens it, a short press doesn't", function()
  local w = drive()
  fake.pad_state.rb = true
  w.step(5, 0.6)
  fake.pad_state.right = true
  w.step(15, 0.6)
  eq(#fake.draws, 0, "after a quarter of a second")
  w.step(25, 0.6)
  ok(#fake.draws > 0, "open")
end)

test("every page opens, and opening them changes no setting", function()
  local w = drive()
  for _, way in ipairs({{"Drift camera settings >", "Swing speed"}, {"In-car view settings >", "Following >"},
                        {"In-car view settings >", "Following >", "Track distance"},
                        {"In-car view settings >", "Head and position >", "Seat height"}}) do
    fake.press("F12")
    w.step(5, 0.6)
    for i = 1, #way - 1 do ok(w.click(way[i]), way[i]) end
    ok(w.has(way[#way]), way[#way] .. " is there")
    fake.press("F12")
    w.step(20, 0.6)
  end
  ok(not fake.noted("stopped after an error"), "no error")
  ok(not w.store():find('"menu"', 1, true), "nothing stored")
end)

test("the hold on D-pad up changes no camera while the menu is open", function()
  local w = drive()
  fake.press("F12")
  w.step(5, 0.6)
  ok(((H.word("state") or ""):find('"up":0', 1, true)), "the plugin isn't asked for it")
end)

test("Reset everything asks twice, then config.lua's values are back", function()
  local w = drive()
  fake.event("vicedriftcam:next", "{}")
  w.step(5, 0.6)
  ok(w.store():find('"camera":"inside"', 1, true), "changed")
  fake.press("F12")
  w.step(5, 0.6)
  ok(w.click("Reset everything"), "the button")
  ok(w.store():find('"camera":"inside"', 1, true), "asked once: nothing yet")
  ok(w.click("Sure? Reset everything"), "the second")
  w.step(60, 0.6)
  ok(w.camOn(), "the chase camera again")
end)

test("the pause button shuts the menu before the game's screen comes", function()
  local w = drive()
  fake.press("F12")
  w.step(5, 0.6)
  fake.pad_state.start = true
  w.step(2, 0.6)
  eq(#fake.draws, 0, "drawn")
end)
