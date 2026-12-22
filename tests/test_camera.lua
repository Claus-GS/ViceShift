-- The drift camera: made once and left alone (no per-frame camera changes, which grain DLSS), the swing through the
-- hidden prop, the fixed fallback, cutscenes, reloads.
local H = dofile("tests/support/sim.lua")
local CAM = H.with({drift_cam = true})                             -- the default: "blend"
local PROP = H.with({drift_cam = true, cam_method = '"prop"'})

local function camYaw(w)
  local at = w.st.placed()
  return math.deg(math.atan(w.car.pos.y - at.y, w.car.pos.x - at.x))  -- 90 = up +y
end

test("blend (the default): two cameras on the car that the game blends between for the swing, and a spare",
  function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  eq(#w.st.cams, 3, "two cameras and the spare (for the change of kind into a donut and out of it)")
  eq(w.st.propAttaches, 0, "no prop")
  eq(w.st.camOnProp, false, "on the car")
  ok(w.st.rendering == w.st.cams[1] or w.st.rendering == w.st.cams[2] or w.st.rendering == w.st.cams[3],
    "one of them shows")
  local at = w.st.placed()
  ok(at.y < w.car.pos.y - 3 and math.abs(at.x - w.car.pos.x) < 1, "behind the car")
  w.st.steady = true
  -- (the car's way turns 20 degrees with it: on a straight the aim moves a tenth of the slide, and under 8 degrees
  -- of that the camera holds still)
  w.st.travel = {x = math.cos(math.rad(110)), y = math.sin(math.rad(110))}
  w.st.fwd = {x = math.cos(math.rad(155)), y = math.sin(math.rad(155))}
  w.step(60 * 3, 1)
  ok((w.st.interps or 0) > 3, "the swing blends: " .. tostring(w.st.interps))
  local yaw = camYaw(w)
  ok(yaw > 111 and yaw < 132, "swung between the travel (110) and the nose (155), nearer the travel: " .. yaw)
  eq(#w.st.cams, 3, "no cameras made after the first")
  eq(w.st.touchedShowing, 0, "the camera that shows is never moved by the mod")
  fake.enter(nil)
  w.step(3)
  eq(w.st.rendering, nil, "off when out")
  ok(not w.st.alive[w.st.cams[1]] and not w.st.alive[w.st.cams[2]] and not w.st.alive[w.st.cams[3]],
    "the cameras gone")
end)

test("prop: the camera rides on a hidden prop that swings round the car", function()
  local w = H.sim({config = PROP})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  eq(#w.st.cams, 1, "one camera")
  eq(w.st.camOnProp, true, "the camera is on the prop")
  eq(w.st.rendering, w.st.cams[1], "it shows")
  ok(w.logged("drift camera on"), "logged")
  local at = w.st.placed()
  ok(at.y < w.car.pos.y - 3 and math.abs(at.x - w.car.pos.x) < 1, "behind the car")
  local attaches = w.st.propAttaches
  -- the nose turns 45 degrees left, but the car keeps going straight: a slide
  w.st.travel = {x = 0, y = 1}
  w.st.fwd = {x = -math.sqrt(0.5), y = math.sqrt(0.5)}
  w.step(60 * 2, 1)
  ok(w.st.propAttaches > attaches, "the prop moves for the swing")
  local yaw = camYaw(w)
  ok(yaw > 91 and yaw < 112, "swung between the travel (90) and the nose (135), nearer the travel: " .. yaw)
  eq(#w.st.cams, 1, "the camera itself never made again")
  fake.enter(nil)
  w.step(3)
  eq(w.st.rendering, nil, "off when out")
  ok(w.st.propDetached >= 1, "prop let go")
end)

test("the camera that shows is never touched frame to frame (that grains the picture), in each way", function()
  for _, config in ipairs({CAM, PROP, H.with({drift_cam = true, cam_method = '"fixed"'})}) do
    fake.reset()
    local w = H.sim({config = config})
    fake.enter(w.car)
    w.step(60 * 3, 1)
    w.st.steady = true
    w.st.travel = {x = 0, y = 1}
    w.st.fwd = {x = -0.5, y = math.sqrt(0.75)}
    for i = 1, 120 do fake.pad_state.rx = i > 60 and 0.6 or 0 w.step(1, 1) end
    fake.pad_state.rx = 0
    eq(w.st.touchedShowing, 0, "the showing camera untouched")
    ok(not w.st.camMoved, "never placed")
  end
end)

test("fixed: attached once straight behind the car, no prop, no swing", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_method = '"fixed"'})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  eq(w.st.camOnProp, false, "on the car")
  eq(w.st.propAttaches, 0, "no prop")
  ok(w.logged("fixed behind the car"), "logged")
  local attaches = w.st.camAttaches
  w.st.travel = {x = 0, y = 1}
  w.st.fwd = {x = -math.sqrt(0.5), y = math.sqrt(0.5)}
  w.step(60, 1)
  eq(w.st.camAttaches, attaches, "not attached again")
  ok(math.abs(camYaw(w) - 135) < 5, "straight behind the nose: " .. camYaw(w))
end)

test("when the prop can't be made, the camera rides on the car instead", function()
  local w = H.sim({config = PROP})
  fake.refuse[0xABC] = true
  fake.enter(w.car)
  w.step(60, 1)
  ok(w.logged("prop couldn't be made"), "logged")
  eq(#w.st.cams, 1, "a camera all the same")
  eq(w.st.camOnProp, false, "on the car")
  eq(w.st.rendering, w.st.cams[1], "showing")
end)

test("a field of view, distance or height changed in the menu is applied once", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_method = '"fixed"'})})
  fake.enter(w.car)
  w.step(60, 1)
  local fov, attaches = w.st.fovSets, w.st.camAttaches
  fake.files["store.json"] = '{"menu":{"drift_cam":true,"cam_fov":80,"cam_distance":7}}'
  fake.reload()
  w.step(30, 1)
  eq(w.st.fov, 80, "new field of view")
  ok(w.st.fovSets - fov <= 1, "set once")
  local placed = w.st.placed()
  ok(math.abs((w.car.pos.y - placed.y) - 7) < 0.5, "7 m behind")
  ok(w.st.camAttaches - attaches <= 1, "attached once")
end)

test("a cutscene's camera takes over: the drift camera stands aside, and comes back after", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  ok(w.logged("cutscenes and other cameras are left alone"), "the game says when its camera shows")
  local first = w.st.cams[1]
  w.cutscene(true)
  w.step(60, 1)
  eq(w.st.rendering, 99, "the cutscene keeps the screen")
  eq(w.st.renderOffs, 0, "the cutscene's camera wasn't turned off")
  ok(not w.st.alive[first], "the drift camera went")
  ok(w.logged("stands aside until the game's own camera is back"), "logged")
  w.step(60 * 3, 1)
  eq(w.starts(), 1, "not made again during the cutscene")
  w.cutscene(false)
  w.step(60, 1)
  eq(w.starts(), 2, "made again after it")
  ok(w.st.rendering and w.st.alive[w.st.rendering], "showing again")
end)

test("a camera already showing when the drift camera would start: it waits", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 3, 1)  -- learns the game says when its own camera shows
  fake.enter(nil)
  w.step(2)
  w.cutscene(true)
  fake.enter(w.car)
  w.step(60, 1)
  eq(w.st.rendering, 99, "left alone")
  eq(w.starts(), 1, "no new camera")
  w.cutscene(false)
  w.step(60, 1)
  eq(w.starts(), 2, "made once the game's camera is back")
end)

test("where the game can't say which camera shows, the drift camera keeps to itself", function()
  local w = H.sim({config = CAM})
  fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"] = function() return false end
  fake.natives["CAM::IS_CAM_RENDERING"] = function() return false end
  fake.enter(w.car)
  w.step(60 * 4, 1)  -- (it asks for a second and a half first, once)
  ok(w.logged("can't stand aside for cutscenes"), "said")
  eq(w.starts(), 1, "the camera works all the same")
  w.step(60 * 3, 1)
  eq(w.starts(), 1, "and isn't made again and again")
end)

test("a faded screen drops the camera, and it comes back after", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60, 1)
  fake.natives["CAM::IS_SCREEN_FADED_OUT"] = function() return true end
  w.step(30, 1)
  eq(w.st.rendering, nil, "off while faded")
  fake.natives["CAM::IS_SCREEN_FADED_OUT"] = function() return false end
  w.step(60, 1)
  ok(w.st.rendering ~= nil, "back")
end)

test("a reload whose clean-up was refused: the next start removes both blend cameras", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local a, b = w.st.cams[1], w.st.cams[2]
  local names, saved = {"CAM::RENDER_SCRIPT_CAMS", "CAM::DESTROY_CAM"}, {}
  for i, n in ipairs(names) do
    saved[i] = fake.natives[n]
    fake.natives[n] = function() error("called outside a script fiber: refused") end
  end
  fake.files["store.json"] = '{"menu":{"drift_cam":false}}'
  fake.reload()
  for i, n in ipairs(names) do fake.natives[n] = saved[i] end
  ok(w.st.alive[a] and w.st.alive[b], "left behind by the reload")
  w.step(3, 1)
  ok(not w.st.alive[a] and not w.st.alive[b], "both gone")
  eq(w.st.rendering, nil, "the game's camera is back")
end)

test("a reload whose clean-up was refused: the next start removes the old camera and prop", function()
  local w = H.sim({config = PROP})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local old = w.st.cams[1]
  local prop = fake.spawned[#fake.spawned]
  eq(fake.entity_tags[prop], "vice-shift drift camera", "the prop is tagged as ours")
  -- the game refuses natives while the mod unloads
  local names, saved = {"CAM::RENDER_SCRIPT_CAMS", "CAM::DESTROY_CAM", "ENTITY::DOES_ENTITY_EXIST"}, {}
  for i, n in ipairs(names) do
    saved[i] = fake.natives[n]
    fake.natives[n] = function() error("called outside a script fiber: refused") end
  end
  fake.files["store.json"] = '{"menu":{"drift_cam":false}}'
  fake.reload()  -- on_unload runs with natives refused
  for i, n in ipairs(names) do fake.natives[n] = saved[i] end
  ok(w.st.alive[old], "left behind by the reload")
  w.step(3, 1)
  ok(not w.st.alive[old], "the old camera is gone")
  eq(w.st.rendering, nil, "the game's camera is back")
  ok(w.st.propDetached >= 1, "the tagged prop went too")
end)

test("turning the drift camera off in the menu drops it at once", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60, 1)
  fake.files["store.json"] = '{"menu":{"drift_cam":false}}'
  fake.reload()
  w.step(2)
  eq(w.st.rendering, nil, "rendering stopped")
  ok(w.st.destroyed >= 1, "camera destroyed")
end)

test("boats and aircraft get no drift camera", function()
  local w = H.sim({config = CAM, name = "seashark"})
  fake.enter(w.car)
  w.step(60, 1)
  eq(#w.st.cams, 0, "none")
end)

test("the right stick looks around", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60, 1)
  fake.pad_state.rx = 0.7
  w.step(60, 1)
  local yaw = camYaw(w)
  ok(math.abs(yaw - 90) > 30, "turned: " .. yaw)
  fake.pad_state.rx = 0
end)

test("the right stick's resting noise doesn't move the camera", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60, 0)  -- parked, so only the stick could move it
  local interps = w.st.interps or 0
  for i = 1, 60 do fake.pad_state.rx = (i % 2 == 0) and 0.12 or -0.12 w.step(1, 0) end
  fake.pad_state.rx = 0
  eq(w.st.interps or 0, interps, "no blend from stick noise")
end)

test("cam_debug writes two minutes of the camera and the car to camdebug-<car>.csv", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_debug = true})})
  fake.enter(w.car)
  w.step(60 * 14, 1)
  ok(w.logged("camdebug-banshee.csv written"), "logged")
  local csv = fake.files["camdebug-banshee.csv"] or ""
  ok(csv:find("^ms,dt_ms,speed"), "header")
  local n = select(2, csv:gsub("\n", "")) - 1
  ok(n > 500, "rows: " .. n)
end)

test("cam_debug keeps the last two minutes driven; after the first two it writes only with the car standing", function()
  -- (Dec 21, 1:47 AM: what he asked about had been driven after the record of the first two minutes was full)
  local w = H.sim({config = H.with({drift_cam = true, cam_debug = true})})
  fake.enter(w.car)
  local function rows()
    local first, last, n
    for line in (fake.files["camdebug-banshee.csv"] or ""):gmatch("[^\n]+") do
      local ms = tonumber(line:match("^(%d+),"))
      if ms then first, last, n = first or ms, ms, (n or 0) + 1 end
    end
    return first, last, n
  end
  for _ = 1, 60 * 200 do w.st.speed = 20 w.step(1, 0) end  -- 200 seconds without a stop
  local _, last = rows()
  ok(last > 110000 and last < 125000, "at speed nothing is written past the first two minutes: " .. tostring(last))
  for _ = 1, 60 * 4 do w.st.speed = 0 w.step(1, 0) end
  local first, last2 = rows()
  ok(last2 > 185000, "standing, the file is written: up to " .. tostring(last2))
  ok(first > last2 - 125000 and first < last2 - 55000, "and holds the last minute or two, not the first: from " ..
    tostring(first))
  local writes = w.count("camdebug-banshee.csv written")
  ok(writes >= 12 and writes <= 15, "twelve writes in the first two minutes and one or two standing: " .. writes)
end)

test("a new camera that doesn't show for its first frames isn't taken for a cutscene", function()
  local w = H.sim({config = CAM})
  local madeAt, frame = {}, 0
  local real = fake.natives["CAM::IS_CAM_RENDERING"]
  fake.natives["CAM::IS_CAM_RENDERING"] = function(c)
    return real(c) and frame - (madeAt[c] or 0) > 20
  end
  local create = fake.natives["CAM::CREATE_CAMERA_WITH_PARAMS"]
  fake.natives["CAM::CREATE_CAMERA_WITH_PARAMS"] = function(...)
    local id = create(...)
    madeAt[id] = frame
    return id
  end
  fake.enter(w.car)
  for _ = 1, 60 * 3 do frame = frame + 1 w.step(1, 1) end
  -- the screen fades (a respawn, a loading screen) and comes back: the camera is made again
  fake.natives["CAM::IS_SCREEN_FADED_OUT"] = function() return true end
  for _ = 1, 30 do frame = frame + 1 w.step(1, 1) end
  fake.natives["CAM::IS_SCREEN_FADED_OUT"] = function() return false end
  for _ = 1, 60 * 4 do frame = frame + 1 w.step(1, 1) end
  ok(not w.logged("another camera took over"), "not taken for a cutscene")
  ok(w.st.rendering and w.st.alive[w.st.rendering], "the new camera shows")
  eq(w.starts(), 2, "made twice")
end)

test("a first look while the game is still loading doesn't decide that cutscenes can't be told apart", function()
  local w = H.sim({config = CAM})
  local loading = true
  local real = fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"]
  fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"] = function() return not loading and real() end
  fake.enter(w.car)
  w.step(60 * 3, 1)
  loading = false
  fake.enter(nil)
  w.step(3)
  fake.enter(w.car)
  w.step(60 * 3, 1)
  ok(w.logged("cutscenes and other cameras are left alone"), "learnt on the next camera")
end)

test("prop: placed in the world, level, a frame ahead, and its height smoothed over bumps", function()
  local w = H.sim({config = PROP})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  ok((w.st.offsetCalls or 0) > 100, "placed through the car's own axes each tick")
  -- a bump: the car jumps up 0.5 m for one frame and comes back
  local before = w.st.propOff.z
  w.car.pos.z = 0.5
  w.step(1, 1)
  local during = w.st.propOff.z
  w.car.pos.z = 0
  w.step(1, 1)
  ok(math.abs((during + 0.5) - before) < 0.45, string.format("the camera didn't jump with the car: %.2f -> %.2f",
    before, during + 0.5))
end)

test("blend: a steady swing chains blends back to back, each a small even step", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  -- the car turns steadily, sliding 20 degrees: its way and its nose turn left 0.3 degrees a frame (measured once the
  -- camera has left its dead point and made up the angle)
  local nose = 110
  w.st.blends = {}
  for i = 1, 400 do
    nose = nose + 0.3
    w.st.travel = {x = math.cos(math.rad(nose - 20)), y = math.sin(math.rad(nose - 20))}
    w.st.fwd = {x = math.cos(math.rad(nose)), y = math.sin(math.rad(nose))}
    w.step(1, 1)
    if i == 250 then w.st.blends = {} end
  end
  local b = w.st.blends
  ok(#b >= 6, "blends: " .. #b)
  for i = 2, #b do
    local gap = b[i].at - (b[i - 1].at + b[i - 1].dur)
    ok(gap <= 0, "the next blend starts before this one ends, so there's no pause: " .. gap .. " ms")
  end
  for i = 3, #b do
    local step1 = (b[i - 1].yaw - b[i - 2].yaw + 180) % 360 - 180
    local step2 = (b[i].yaw - b[i - 1].yaw + 180) % 360 - 180
    ok(math.abs(step2 - step1) < 3, string.format("even steps: %.2f then %.2f degrees", step1, step2))
  end
end)

test("blend: the swing never overshoots, even with the stiffest setting and long frames", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_lag = 12})})
  fake.enter(w.car)
  w.step(60 * 4, 1)  -- up to speed, where the whole swing applies
  fake.frame_ms = 100  -- a game running at 10 frames a second
  w.st.travel = {x = math.cos(math.rad(120)), y = math.sin(math.rad(120))}
  w.st.fwd = {x = math.cos(math.rad(165)), y = math.sin(math.rad(165))}
  local most = -1e9
  for _ = 1, 60 do
    w.step(1, 1)
    most = math.max(most, w.st.yawOf())
  end
  -- the target: the nose (165) less 45 degrees of slide times the swing of 0.9: looking along 124.5 degrees
  ok(most <= 124.5 + 1.5, "never swings past the target: " .. most)
  ok(math.abs(w.st.yawOf() - 124.5) < 3, "settles on the swing: " .. w.st.yawOf())
end)

test("blend: the view holds steady when the car's nose flicks; it doesn't turn with the body", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local before = w.st.yawOf()
  w.st.travel = {x = 0, y = 1}
  w.st.fwd = {x = -math.sin(math.rad(30)), y = math.cos(math.rad(30))}  -- the nose snaps 30 degrees left
  w.step(1, 1)
  -- (the test world blends at once; the game takes 200 ms, so this is where the camera heads, at most)
  local turned = math.abs(w.st.yawOf() - before)
  ok(turned < 5, string.format("the view didn't turn with the body: %.1f degrees, not 30", turned))
end)

test("blend: where the game reads the offset in the car's axes, the camera goes over to those", function()
  local w = H.sim({config = CAM, carAxesOnly = true})
  fake.enter(w.car)
  w.step(60, 1)
  w.st.fwd = {x = math.sqrt(0.5), y = math.sqrt(0.5)}  -- the car turns, so the two readings differ
  w.st.travel = w.st.fwd
  w.step(60 * 4, 1)
  ok(w.logged("the game reads the camera's offset in the car's axes"), "found out")
  ok(math.abs(w.st.yawOf() - 45) < 6, "behind the car all the same: " .. w.st.yawOf())
end)

-- Holds the car at SPEED (m/s) going north with its nose SLIDE degrees off to the left, and returns where the
-- camera looks from after 3 s (degrees, 90 = north).
local function heldSlide(w, speed, slide)
  local a = math.rad(90 + slide)
  w.st.travel = {x = 0, y = 1}
  w.st.fwd = {x = math.cos(a), y = math.sin(a)}
  for _ = 1, 60 * 3 do
    w.st.speed = speed
    w.step(1, 0)
  end
  return w.st.yawOf()
end

test("at a crawl the drift camera stays behind the nose, like the game's own; the swing grows with speed", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(30, 0)
  local slow = heldSlide(w, 3, 40)
  ok(math.abs(slow - 130) < 3, "at 3 m/s it looks along the nose (130): " .. slow)
  local mid = heldSlide(w, 8, 40)
  ok(mid < 130 - 3 and mid > 100, "at 8 m/s it swings part way: " .. mid)
  local fast = heldSlide(w, 20, 40)
  ok(math.abs(fast - (130 - 40 * 0.9)) < 3, "at 20 m/s the whole swing (94): " .. fast)
end)

test("a spin past sideways turns the camera's aim smoothly, without a jump", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_debug = true})})
  fake.enter(w.car)
  w.step(10, 0)
  heldSlide(w, 15, 60)
  for slide = 60, 175, 1 do  -- the nose comes round a degree a frame, the car keeps going
    local a = math.rad(90 + slide)
    w.st.fwd = {x = math.cos(a), y = math.sin(a)}
    w.st.speed = 15
    w.step(1, 0)
  end
  for _ = 1, 60 * 6 do w.st.speed = 15 w.step(1, 0) end
  local csv = fake.files["camdebug-banshee.csv"]
  ok(csv, "recorded")
  local prev, worst, n = nil, 0, 0
  for line in csv:gmatch("[^\n]+") do
    local cols = {}
    for c in line:gmatch("[^,]*") do cols[#cols + 1] = c end
    local t = tonumber(cols[16])  -- target_deg
    if t and tonumber(cols[1]) >= 500 then  -- (past the first moments, while the travel estimate settles)
      if prev then worst = math.max(worst, math.abs((t - prev + 180) % 360 - 180)) end
      prev, n = t, n + 1
    end
  end
  ok(n > 100, "ticks: " .. n)
  ok(worst < 4, string.format("the aim moves at most %.1f degrees in a tick", worst))
end)

test("R3 held looks behind from in front of the car, with a cut there and back, as the game's own camera does",
  function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local yaw = w.st.yawOf()
  ok(math.abs(yaw - 90) < 3, "behind the car going north: " .. yaw)
  fake.pad_state.rs = true
  w.step(2, 1)
  ok(math.abs(w.st.yawOf() + 90) < 3, "looking back from in front (yaw -90): " .. w.st.yawOf())
  eq(w.st.cuts, 1, "one cut, no blend through the car")
  w.step(30, 1)
  ok(math.abs(w.st.yawOf() + 90) < 3, "and stays while held")
  fake.pad_state.rs = false
  w.step(2, 1)
  ok(math.abs(w.st.yawOf() - 90) < 3, "behind again on release: " .. w.st.yawOf())
  eq(w.st.cuts, 2, "a cut back")
end)

test("with cam_ride_with_car, in a donut the camera turns with the car: no blends once it follows",
  function()
  local w = H.sim({config = H.with({drift_cam = true, cam_ride_with_car = true})})
  fake.enter(w.car)
  w.step(30, 0)
  local nose, blends = 90, 0
  for i = 1, 1100 do  -- a spin on the spot, 150 degrees a second: the car goes where it points
    nose = 90 + i * 2.5
    local a = math.rad(nose)
    w.st.fwd = {x = math.cos(a), y = math.sin(a)}
    w.st.travel = w.st.fwd
    w.st.speed = 3
    local before = w.st.interps or 0
    w.step(1, 0)
    if i > 900 then blends = blends + (w.st.interps or 0) - before end  -- (it has come once round long since)
  end
  ok(blends <= 1, "no blends once it follows: " .. blends)
  local lag = ((nose - w.st.yawOf()) + 180) % 360 - 180
  ok(lag >= 0 and lag < 60, "behind the nose, as a chase camera is: " .. lag)
end)

test("above a crawl the swing goes on whatever the car does: a drift never starts from a camera riding along",
  function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)  -- up to speed, driving straight
  local before = w.st.interps or 0
  w.st.travel = {x = 0, y = 1}
  w.st.fwd = {x = -math.sin(math.rad(3)), y = math.cos(math.rad(3))}  -- a slight slide: within the dead point
  w.step(30, 1)
  eq(w.st.interps or 0, before, "a slight slide moves no camera")
  w.st.travel = {x = -math.sin(math.rad(15)), y = math.cos(math.rad(15))}  -- a slide, the car's way turning with it
  w.st.fwd = {x = -math.sin(math.rad(40)), y = math.cos(math.rad(40))}
  w.step(30, 1)
  ok((w.st.interps or 0) > before, "the camera swings with a slide")
end)

test("driving backwards the camera stays behind the nose: no turning round by itself; R3 looks behind", function()
  -- (his word, Dec 21, 1:32 AM: "when you crash and like you reverse, it does some kind of twitch": the cut to the
  -- reversing view, then a camera carried by the rocking body)
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(30, 0)
  local function drive(speed, frames)  -- backwards with the brake (the reverse) held, as in the game
    for _ = 1, frames do w.st.speed = speed w.step(1, 0, speed < 0 and 1 or 0) end
  end
  drive(-4, 10)
  ok(math.abs(w.st.yawOf() - 90) < 3, "not at once: " .. w.st.yawOf())
  drive(-4, 50)
  ok(math.abs(w.st.yawOf() - 90) < 3, "reversing: still behind the nose: " .. w.st.yawOf())
  eq(w.st.cuts or 0, 0, "and no cut")
  fake.pad_state.rs = true
  w.step(2, 0)
  ok(math.abs(w.st.yawOf() + 90) < 3, "R3 looks behind, the way it goes: " .. w.st.yawOf())
  fake.pad_state.rs = false
  w.step(2, 0)
  drive(0, 60)
  drive(4, 30)
  ok(math.abs(w.st.yawOf() - 90) < 3, "driving forwards, behind the car: " .. w.st.yawOf())
end)

test("a fast spin through backwards doesn't turn the camera round", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  for i = 1, 40 do  -- the car spins round once in two thirds of a second at speed
    local a = math.rad(90 + i * 9)
    w.st.fwd = {x = math.cos(a), y = math.sin(a)}
    w.st.travel = {x = 0, y = 1}
    w.st.speed = 18
    w.step(1, 0)
  end
  eq(w.st.cuts or 0, 0, "no cut")
end)

test("knocked backwards by a hit, or rolling back without the reverse held, the camera doesn't turn round", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)  -- driving forwards
  for _ = 1, 90 do w.st.speed = -5 w.step(1, 0, 1) end  -- a hit sends it backwards, the brake held: not from a stop
  eq(w.st.cuts or 0, 0, "no turn round after a hit")
  fake.reset()
  local r = H.sim({config = CAM})
  fake.enter(r.car)
  r.step(30, 0)
  for _ = 1, 90 do r.st.speed = -3 r.step(1, 0, 0) end  -- rolls back down a slope, nothing held
  eq(r.st.cuts or 0, 0, "no turn round rolling back")
end)

test("at drift speed a transition never carries the car's flick into the view", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local heading = 90
  for _ = 1, 120 do  -- a steady drift round a long left-hander at speed: travel and nose turn together
    heading = heading + 0.5
    local t, n = math.rad(heading), math.rad(heading + 25)
    w.st.travel = {x = math.cos(t), y = math.sin(t)}
    w.st.fwd = {x = math.cos(n), y = math.sin(n)}
    w.st.speed = 15
    w.step(1, 1)
    -- (a camera turning with the car would carry the flick into the view for a moment before a blend took it out)
    ok(w.st.camRel[w.st.rendering] == false, "steady in the world through the drift, not turning with the car")
  end
  local before = w.st.yawOf()
  local n = math.rad(heading - 25)  -- the transition: the nose flicks over to the other side
  w.st.fwd = {x = math.cos(n), y = math.sin(n)}
  w.st.speed = 15
  w.step(1, 1)
  local turned = math.abs(((w.st.yawOf() - before) + 180) % 360 - 180)
  ok(turned < 10, string.format("the view didn't flick with the car: %.1f degrees of its 50", turned))
end)

test("into a slide the swing builds up softly: no sudden kick at its start, no jump in its turning speed", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_swing = 0.5})})  -- half the slide: a swing of 20 degrees
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function go(deg, frames)
    local n = math.rad(90 + deg)
    for _ = 1, frames do
      w.st.travel = {x = 0, y = 1}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.st.speed = 15
      w.step(1, 1)
    end
  end
  go(0, 90)  -- straight at 15 m/s: the camera rests behind
  local b = w.st.blends or {}
  local from, rest = #b, w.st.yawOf()
  go(40, 120)  -- the tail steps out 40 degrees at once
  b = w.st.blends
  local function turn(i) return (((b[i].yaw - (i > from + 1 and b[i - 1].yaw or rest)) + 180) % 360 - 180) end
  -- each blend's turning speed, deg/s: what it turns the view by, over its own length (they differ in length: short
  -- while the swing picks up speed)
  local rates = {}
  for i = from + 1, #b do rates[#rates + 1] = math.abs(turn(i)) / (b[i].dur / 1000) end
  local peak, kick = 0, 0
  for i, r in ipairs(rates) do
    peak = math.max(peak, r)
    kick = math.max(kick, math.abs(r - (rates[i - 1] or 0)))
  end
  ok(#rates >= 4 and peak > 15, string.format("it swings: %d blends, at most %.0f deg/s", #rates, peak))
  ok(rates[1] < peak * 0.6, string.format("it starts at %.0f deg/s, not at once at its fastest (%.0f)", rates[1], peak))
  ok(kick < peak * 0.6, string.format("its speed changes by at most %.0f deg/s from one blend to the next (of %.0f)",
    kick, peak))
end)

test("the camera holds still while the car swivels, up to a dead point; past it, it goes to the swing", function()
  -- (his words, Dec 20: 9:24 PM "get rid of the sway until it reaches a certain angle ... then it'll be known which
  -- direction the car is going", 9:34 PM "the camera is fixed and the car just swivels until a certain dead point and
  -- then it goes to whatever the current one is")
  local function view(deg, way)  -- where the view looks along once settled: sliding DEG at 15 m/s, its way turned WAY
    local w = H.sim({config = H.with({drift_cam = true})})
    fake.enter(w.car)
    w.step(60 * 2, 1)
    local n, t = math.rad(90 + way + deg), math.rad(90 + way)
    for _ = 1, 60 * 5 do
      w.st.travel = {x = math.cos(t), y = math.sin(t)}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.st.speed = 15
      w.step(1, 1)
    end
    return ((w.st.yawOf() - 90) + 180) % 360 - 180, w.st.interps or 0
  end
  for _, deg in ipairs({3, -5, 12, 40}) do  -- (on a straight the aim moves a tenth of a slide: 4 degrees of 40)
    local v = view(deg, 0)
    ok(math.abs(v) < 0.2, string.format("sliding %d degrees on a straight the camera hasn't moved: %.1f", deg, v))
  end
  local v = view(12, 5)
  ok(math.abs(v) < 0.2, string.format("nor with the car's way 5 degrees round, sliding 12: %.1f", v))
  -- (going straight again a little off, it goes back behind the car: "when you're driving straight and you're not
  -- drifting, it feels a little weird ... maybe not centering at low speeds or like the direction")
  v = view(0, 5)
  ok(math.abs(v - 5) < 0.3, string.format("the car's way 5 degrees round, straight on: behind the car again: %.1f", v))
  v = view(4, 3)
  ok(math.abs(v - 3.4) < 0.5, string.format("and with the nose 4 degrees out: behind the car's way: %.1f", v))
  -- (past the dead point there is no zone the swing is dead in, however little the car slides: "I still kind of
  -- feel that dead zone in the center")
  for _, deg in ipairs({3, -4, 20, -40}) do  -- cam_swing 0.9: a tenth of the slide off the travel
    v = view(deg, 30)
    ok(math.abs(v - (30 + deg * 0.1)) < 1, string.format("sliding %d: behind the travel as before: %.1f", deg, v))
  end
end)

test("after a turn the camera comes to rest again though its aim is never quite still, and holds", function()
  -- (his drives of Dec 20, 10 PM: it waited for the aim to turn by under two degrees a second, and came to rest on
  -- 6 % of the ticks: the old sway nearly all the time)
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local seed = 7
  local function go(way, nose, frames)  -- the car's way and its nose, the nose a little unsteady from tick to tick
    for _ = 1, frames do
      seed = (seed * 1103515245 + 12345) % 2147483648
      local n, t = math.rad(90 + nose + (seed / 2147483648 * 2 - 1) * 0.15), math.rad(90 + way)
      w.st.travel = {x = math.cos(t), y = math.sin(t)}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.st.speed = 15
      w.step(1, 1)
    end
  end
  go(40, 40, 60 * 3)  -- a turn of 40 degrees, then straight on
  local rest = w.st.yawOf()
  ok(math.abs(((rest - 130) + 180) % 360 - 180) < 2.5, "the camera has gone round with the turn: " .. rest)
  go(40, 45, 60)  -- the nose 5 degrees out: within the dead point
  go(40, 36, 60)  -- and 4 degrees the other way
  local moved = math.abs(((w.st.yawOf() - rest) + 180) % 360 - 180)
  ok(moved < 0.3, string.format("it holds still while the car swivels: moved %.2f degrees", moved))
end)

test("in the middle of a slide the camera doesn't come to rest: the dead point is back only once the car is straight",
  function()
  -- (his word, Dec 20, 10:26 PM: "once you're transitioning, it goes back to that less than 8 degrees. So then
  -- there is that dead point. So that is a little weird")
  local w = H.sim({config = H.with({drift_cam = true})})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function go(way, nose, frames)
    local n, t = math.rad(90 + nose), math.rad(90 + way)
    for _ = 1, frames do
      w.st.travel = {x = math.cos(t), y = math.sin(t)}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.st.speed = 15
      w.step(1, 1)
    end
  end
  go(40, 70, 60 * 4)  -- a slide of 30 degrees, held steady for four seconds: the aim stands still all the while
  local rest = w.st.yawOf()
  go(45, 75, 60 * 2)  -- the car's way comes round 5 degrees more, still sliding
  local moved = ((w.st.yawOf() - rest) + 180) % 360 - 180
  ok(moved > 4, string.format("the camera goes with it at once, by all 5 degrees: %.2f", moved))
  go(45, 45, 60 * 3)  -- the slide over, straight on
  rest = w.st.yawOf()
  go(49, 49, 30)  -- 4 degrees round: within the dead point again
  moved = math.abs(((w.st.yawOf() - rest) + 180) % 360 - 180)
  ok(moved < 0.3, string.format("straight again it is at rest, and holds: moved %.2f", moved))
  go(49, 49, 60 * 3)  -- and straight on that way: back behind the car
  moved = ((w.st.yawOf() - rest) + 180) % 360 - 180
  ok(math.abs(moved - 4) < 0.3, string.format("going straight on it goes back behind the car: moved %.2f", moved))
  go(49, 61, 30)  -- a new slide begins
  rest = w.st.yawOf()
  go(54, 66, 60 * 2)  -- and the car's way comes 5 degrees round: within the dead point
  moved = math.abs(((w.st.yawOf() - rest) + 180) % 360 - 180)
  ok(moved < 0.3, string.format("and a new slide is held for again: moved %.2f", moved))
end)

test("a small turn of the wheel moves no camera; straight again a little off, the camera goes back behind the car",
  function()
  -- (his words, Dec 21: 1:13 AM "maybe not centering at low speeds or like the direction": it stayed up to 8 degrees
  -- off for good; 1:33 AM, with nothing held outside a slide: "significantly" twitchier "since the last changes")
  for _, speed in ipairs({6, 15, 30}) do
    fake.reset()
    local w = H.sim({config = H.with({drift_cam = true})})
    fake.enter(w.car)
    w.step(60 * 2, 1)
    local function go(deg, frames)
      local a = math.rad(90 + deg)
      for _ = 1, frames do
        w.st.travel = {x = math.cos(a), y = math.sin(a)}
        w.st.fwd = {x = math.cos(a), y = math.sin(a)}
        w.st.speed = speed
        w.step(1, 1)
      end
    end
    go(0, 60)
    local before = w.st.interps or 0
    for i = 1, 120 do go(2.5 * math.sin(i / 10), 1) end  -- the wheel a little to and fro: 2.5 degrees each way
    eq(w.st.interps or 0, before, "at " .. speed .. " m/s a wobble moves no camera")
    go(0, 90)
    go(5, 20)  -- a slight bend: 5 degrees round, then straight on
    local off = math.abs(((95 - w.st.yawOf()) + 180) % 360 - 180)
    ok(off > 4, string.format("at %d m/s the camera holds at first: %.1f degrees off", speed, off))
    go(5, 60 * 2)
    off = math.abs(((95 - w.st.yawOf()) + 180) % 360 - 180)
    ok(off < 0.5, string.format("at %d m/s two seconds on it is behind the car again: %.1f degrees off", speed, off))
  end
end)

test("the right stick looks straight left or right with a cut there and back, as R3 looks behind", function()
  -- (his word, Dec 21, 1:08 AM: "the side views are like too slow and too choppy ... just make like a right or a left
  -- with no gradual transition? ... The same way that it's like a backwards where you just click and it's back")
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function off() return ((w.st.yawOf() - 90) + 180) % 360 - 180 end  -- the view, from behind the car
  ok(math.abs(off()) < 3, "behind the car: " .. off())
  local cuts = w.st.cuts or 0
  fake.pad_state.rx = 0.5
  w.step(10, 1)
  ok(math.abs(off()) < 3, "half way over: nothing yet: " .. off())
  fake.pad_state.rx = 1
  w.step(2, 1)
  local right = off()
  ok(math.abs(math.abs(right) - 90) < 3, "pushed over: straight to the side at once: " .. right)
  eq(w.st.cuts, cuts + 1, "with one cut, no blend round")
  fake.pad_state.rx = 0.45
  w.step(30, 1)
  ok(math.abs(off() - right) < 3, "and stays while held, a little back from the edge too: " .. off())
  fake.pad_state.rx = -1
  w.step(2, 1)
  ok(math.abs(off() + right) < 3, "flicked over: the other side at once: " .. off())
  eq(w.st.cuts, cuts + 2, "one more cut")
  fake.pad_state.rx = 0
  w.step(2, 1)
  ok(math.abs(off()) < 3, "let go: behind again at once: " .. off())
  eq(w.st.cuts, cuts + 3, "a cut back")
  w.step(60, 1)
  ok(math.abs(off()) < 3, "and it stays there: " .. off())
  fake.pad_state.rx = 1
  fake.pad_state.rs = true
  w.step(2, 1)
  ok(math.abs(off()) > 175, "R3 with it: looking behind wins: " .. off())
  fake.pad_state.rx, fake.pad_state.rs = 0, false
end)

test("the camera keeps the same height above the road on a low car", function()
  local function height(ride)
    local w = H.sim({config = CAM})
    fake.natives["ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"] = function() return ride end
    fake.enter(w.car)
    w.step(70, 0)  -- standing: the ride height is measured
    w.step(60 * 2, 1)
    w.st.speed = 10
    for i = 1, 90 do  -- a slide, so the camera blends to a new place with the ride height known
      local n = math.rad(90 + math.min(i, 30))
      w.st.travel = {x = 0, y = 1}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.step(1, 1)
    end
    return w.st.camOffs[w.st.active].z + ride, w
  end
  local low, w = height(0.29)
  local usual = height(0.45)
  ok(math.abs(low - usual) < 0.03, string.format("above the road: %.2f on the low car, %.2f on the usual", low, usual))
  ok(math.abs(usual - (1.6 + 0.45)) < 0.01, "cam_height from the middle of a usual car: " .. usual)
  ok(w.logged("sits 0.30 m up"), "the ride height is logged, to 5 cm")
end)

test("a car's ride height is remembered: next time its camera is in place from the first frame", function()
  local w = H.sim({config = CAM})
  fake.natives["ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"] = function() return 0.29 end
  fake.enter(w.car)
  w.step(70, 0)
  local function kept() return tonumber((fake.files["store.json"] or ""):match('"banshee":([%d.]+)')) end
  eq(kept(), 0.30, "kept for the model")
  fake.reload()
  fake.natives["ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"] = function() return 0.33 end  -- the odd few cm: no change
  w.step(3, 0)
  ok(math.abs(w.st.camOffs[w.st.active].z - (1.6 + 0.45 - 0.30)) < 0.001, "in place at once: " ..
    w.st.camOffs[w.st.active].z)
  w.step(80, 0)
  eq(kept(), 0.30, "the remembered height stays")
  ok(not w.logged("sits 0.35 m up"), "no new height")
end)

test("once the ride height is known, both cameras aim at the same point, so the blends don't bob", function()
  local w = H.sim({config = CAM})
  local aims = {}
  fake.natives["ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"] = function() return 0.29 end
  local was = fake.natives["CAM::POINT_CAM_AT_ENTITY"]
  fake.natives["CAM::POINT_CAM_AT_ENTITY"] = function(c, e, off, ...)
    aims[c] = off.z
    if was then return was(c, e, off, ...) end
  end
  fake.enter(w.car)
  w.step(70, 0)  -- standing: the ride height is measured, after the cameras were made
  w.st.speed = 15
  for i = 1, 60 * 4 do  -- slides left and right, the car's way turning with them: blends on both cameras
    local n, t = math.rad(90 + 60 * math.sin(i / 20)), math.rad(90 + 30 * math.sin(i / 20))
    w.st.travel = {x = math.cos(t), y = math.sin(t)}
    w.st.fwd = {x = math.cos(n), y = math.sin(n)}
    w.step(1, 1)
  end
  local zs = {}
  for _, z in pairs(aims) do zs[#zs + 1] = z end
  local same = 0  -- (the spare camera is aimed as it is next used)
  for _, z in ipairs(zs) do if math.abs(z - (0.7 + 0.45 - 0.30)) < 1e-6 then same = same + 1 end end
  eq(#zs, 3, "the cameras aimed")
  ok(same >= 2, string.format("the two in use have the same aim: %.3f, %.3f, %.3f", zs[1], zs[2], zs[3]))
end)

test("a swing starts at once, in small steps: short blends while the view turns slowly, long ones at speed", function()
  local w = H.sim({config = H.with({drift_cam = true, cam_swing = 0.5})})  -- half the slide: a swing of 20 degrees
  fake.enter(w.car)
  w.step(60 * 2, 1)
  local function go(deg, frames)
    local n = math.rad(90 + deg)
    for _ = 1, frames do
      w.st.travel = {x = 0, y = 1}
      w.st.fwd = {x = math.cos(n), y = math.sin(n)}
      w.st.speed = 15
      w.step(1, 1)
    end
  end
  go(0, 90)  -- straight at 15 m/s: the camera rests behind
  local from = #(w.st.blends or {})
  for i = 1, 30 do go(40 * i / 30, 1) end  -- the tail steps out over half a second
  go(40, 90)
  local b = w.st.blends
  ok(#b >= from + 5, "it swings: " .. (#b - from) .. " blends")
  ok(b[from + 1].dur <= 70, "the first blend is short, so the swing shows at once: " .. b[from + 1].dur .. " ms")
  local longest, grew = 0, true
  for i = from + 1, from + 4 do
    longest = math.max(longest, b[i].dur)
    grew = grew and (i == from + 1 or b[i].dur >= b[i - 1].dur)
  end
  ok(grew, "and they get longer as the view picks up speed")
  for i = from + 1, #b do longest = math.max(longest, b[i].dur) end
  ok(longest >= 150, "to near the full length at this swing's fastest: " .. longest .. " ms")
end)

test("after a reload the camera waits for the game's own camera, and still stands aside for cutscenes", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(60 * 3, 1)
  eq(w.count("cutscenes and other cameras are left alone"), 1, "learnt")
  -- the game needs a few frames after the old camera goes before it says its own camera shows
  local real, wait = fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"], 12
  fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"] = function()
    if wait > 0 then wait = wait - 1 return false end
    return real()
  end
  fake.reload()
  w.step(60 * 3, 1)
  ok(w.st.rendering and w.st.alive[w.st.rendering], "showing again")
  eq(w.count("cutscenes and other cameras are left alone"), 2, "learnt again after the reload")
  ok(not w.logged("can't stand aside for cutscenes"), "not taken for a game that can't say")
  w.cutscene(true)
  w.step(60 * 2, 1)
  eq(w.st.rendering, 99, "the cutscene keeps the screen")
  w.cutscene(false)
  w.step(60 * 2, 1)
  ok(w.st.rendering and w.st.alive[w.st.rendering], "back after the cutscene")
end)

test("a game that never says its own camera shows delays the drift camera once only", function()
  local w = H.sim({config = CAM})
  fake.natives["CAM::IS_GAMEPLAY_CAM_RENDERING"] = function() return false end
  fake.enter(w.car)
  w.step(60 * 3, 1)
  eq(w.starts(), 1, "made after the wait")
  fake.enter(nil)
  w.step(3)
  fake.enter(w.car)
  w.step(12, 1)
  eq(w.starts(), 2, "made at once the second time")
end)

test("a look is a flip of the view: no camera changes kind, and let go the view is back where it had got to", function()
  -- (his word, Dec 21, 1:51 AM: "there's no switches from the camera even when you look in reverse ... We need to
  -- flip views. We need to no switches at any point." A look used to go over to a camera rigid on the car and back.)
  local w = H.sim({config = H.with({drift_cam = true, cam_debug = true})})
  fake.enter(w.car)
  local function near(a, b) return math.abs(((a - b) + 180) % 360 - 180) end
  local carried = 0
  local function steps(n)
    for _ = 1, n do
      w.st.speed = 15
      w.step(1, 0)
      if w.st.camRel[w.st.active] ~= false then carried = carried + 1 end
    end
  end
  local swung = heldSlide(w, 15, 30)  -- a steady slide: the view is swung out, off the nose
  ok(near(swung, 120) > 10, "in a slide the view is off the nose: " .. swung)
  local interps = w.st.interps or 0
  fake.pad_state.rs = true
  steps(2)
  ok(near(w.st.yawOf(), swung + 180) < 3, "R3: the view the other way round at once: " .. w.st.yawOf())
  steps(40)
  ok(near(w.st.yawOf(), swung + 180) < 3, "and stays while held: " .. w.st.yawOf())
  fake.pad_state.rs = false
  steps(2)
  ok(near(w.st.yawOf(), swung) < 3, "let go: back where the view was, swung out as before: " .. w.st.yawOf())
  fake.pad_state.rx = 1
  steps(2)
  ok(near(w.st.yawOf(), swung - 90) < 3 or near(w.st.yawOf(), swung + 90) < 3, "a side look: " .. w.st.yawOf())
  steps(40)
  fake.pad_state.rx = 0
  steps(2)
  ok(near(w.st.yawOf(), swung) < 3, "and back: " .. w.st.yawOf())
  eq(w.st.cuts, 4, "four cuts: there and back, twice")
  eq(carried, 0, "no camera was carried rigid on the car at any moment")
  ok((w.st.interps or 0) - interps <= 2, "nor did the view blend about while held: " .. ((w.st.interps or 0) - interps))
  w.st.speed = 0
  w.step(60, 0)
  ok(not w.logged("cam change"), "and the log has no change of camera kind")
end)

test("a look in a slide that goes on turning follows the view, and the swing never stops for it", function()
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  local function near(a, b) return math.abs(((a - b) + 180) % 360 - 180) end
  heldSlide(w, 15, 10)
  fake.pad_state.rs = true
  w.step(2, 0)
  heldSlide(w, 15, 35)  -- the slide deepens while he looks back
  local held = w.st.yawOf()
  fake.pad_state.rs = false
  w.step(2, 0)
  ok(near(w.st.yawOf(), held + 180) < 3, "let go: just the other way round from the look, no catching up: " ..
    w.st.yawOf() .. " after " .. held)
  local settled = heldSlide(w, 15, 35)
  ok(near(settled, w.st.yawOf()) < 1 and near(settled, held + 180) < 3,
    "and it was where the swing belongs: " .. settled)
end)

-- ---- the camera's start (Dec 21: three small slips, none of them in ordinary driving)

test("a camera made while a look is held looks straight from that side at once, and from behind when let go",
  function()
  -- (the right stick over as the player gets in, or as the camera comes back after the weapon wheel: the look's
  -- angle was taken for lateness and made up, a side view 11 degrees off that crept back over a second)
  local w = H.sim({config = CAM})
  fake.pad_state = {rx = 1}
  fake.enter(w.car)
  local worst, seen = 0, 0
  for _ = 1, 70 do
    w.step(1, 0)
    if #w.st.cams > 0 then
      seen = seen + 1
      worst = math.max(worst, math.abs((w.st.yawOf() + 180) % 360 - 180))
    end
  end
  ok(seen > 60, "the camera is there: " .. seen)
  ok(worst < 0.5, "straight from the side all the while: at most " .. worst .. " degrees off")
  local blends = w.st.interps or 0
  w.step(30, 0)
  eq(w.st.interps or 0, blends, "and at rest there: no blends")
  fake.pad_state.rx = 0
  w.step(3, 0)
  ok(math.abs(w.st.yawOf() - 90) < 0.5, "let go: behind the car: " .. w.st.yawOf())
end)

test("as the camera comes back after the phone, a turn the car made meanwhile isn't taken for a turning speed",
  function()
  fake.files["dev.lua"] = H.PEEK
  local w = H.sim({config = CAM})
  fake.enter(w.car)
  w.step(120, 1)
  local offs = w.st.renderOffs
  fake.phone_open = true
  w.step(10, 1)
  ok(w.st.renderOffs > offs, "the phone open: the camera stands aside")
  w.st.fwd = {x = 1, y = 0}  -- (the car turned a quarter round with the phone open)
  w.step(10, 1)
  fake.phone_open = false
  w.step(2, 1)
  ok(w.st.rendering ~= nil, "the phone closed: the camera is back")
  fake.event("test:peek", "{}")
  w.step(1, 1)
  local _, rate = H.peeked()
  ok(rate and math.abs(rate) < 0.05, "the nose isn't taken to be turning: " .. tostring(rate) .. " rad/s")
end)
