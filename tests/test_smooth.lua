-- How smooth the drift camera is, in a closer stand-in for the game's cameras (tests/support/camsim.lua): frames of
-- the game's real, slightly uneven length, a clock that steps as Windows' does, and the game's way of starting one
-- blend from the end of the last. Each drive runs about twenty seconds; the first three don't count.
local H = dofile("tests/support/sim.lua")
local C = dofile("tests/support/camsim.lua")

-- Drives DRIVE for FRAMES frames. Returns the world and how uneven the view's turning was (the rms and the 95th
-- percentile of each frame's turn against the frames round it, as shares) and the shake of its height (m).
local function drive(opts, how, frames, warm)
  fake.reset()
  opts.config = opts.config or H.with({drift_cam = true})
  local g = C.world(H, opts)
  fake.enter(g.car)
  for _ = 1, frames or 900 do g.frame(how) end
  local _, p95, n, _, rms = g.uneven(warm or 130)
  local shake = g.shake(warm or 130)
  return g, rms, p95, n, shake
end

test("a donut's view turns evenly: a blend hands over to the next on the frame it ends", function()
  for _, ft in ipairs({16.7, 23.4, 33.3}) do
    local g, rms, p95, n = drive({frame = ft}, C.circle(8, 9, 30))
    ok(n > 500, "the view turns all the way: " .. n)
    ok(rms < 0.09 and p95 < 0.16, string.format("frames of %.1f ms: rms %.3f, p95 %.3f", ft, rms, p95))
    eq(#g.st.cams, 2, "two cameras")
  end
end)

test("the same through slow turns, tight donuts, a spin on the spot and S-bends", function()
  local drives = {slow = C.circle(15, 5, 0), tight = C.circle(4, 7, 40), spin = C.circle(2, 6, 60),
    bends = C.bends(20, 40, 4, 25)}
  for name, how in pairs(drives) do
    local _, rms, p95, n = drive({}, how)
    ok(n > 400, name .. ": the view turns: " .. n)
    ok(rms < 0.09 and p95 < 0.16, string.format("%s: rms %.3f, p95 %.3f", name, rms, p95))
  end
end)

test("each blend lasts a whole number of frames, and fewer while the view turns fast", function()
  local g = drive({skip = 0, jitter = 0}, C.circle(8, 9, 30))
  local b = g.st.blends
  for i = #b - 20, #b do
    local frames = b[i].dur / 23.4
    ok(math.abs(frames - math.floor(frames + 0.5)) < 0.06, "a whole number of frames: " .. frames)
    ok(math.abs((b[i].frame - b[i - 1].frame) - b[i - 1].dur / 23.4) < 0.6, "the next starts as the last ends")
  end
  local slow = b[#b].dur
  g = drive({skip = 0, jitter = 0}, C.circle(2, 6, 60))
  b = g.st.blends
  ok(b[#b].dur < slow * 0.6, "a spin's blends are shorter: " .. b[#b].dur .. " against " .. slow)
end)

test("the car's body never moves the view: a soft car and a stiff low one give the same steady height", function()
  local _, _, _, _, soft = drive({}, C.body(C.circle(8, 9, 30), 2.0, 0.15))
  local _, _, _, _, stiff = drive({ride = 0.30}, C.body(C.circle(4, 7, 40), 0.8, 0.5))
  ok(soft < 0.002 and stiff < 0.002, string.format("height shake: soft %.4f m, stiff %.4f m", soft, stiff))
end)

test("cam_ride_with_car (config only) carries the camera with the car when slow, body and all", function()
  local _, _, _, _, shake = drive({config = H.with({drift_cam = true, cam_ride_with_car = true})},
    C.body(C.circle(4, 7, 40), 0.8, 0.5))
  ok(shake > 0.01, "the body's shake reaches the view: " .. shake)
end)

test("without the game's frame time the blends go by the game's timer, and are still even", function()
  local g, rms, p95 = drive({noFrameTime = true}, C.circle(8, 9, 30))
  ok(g.w.logged("the game's frame time doesn't keep time here: the camera goes by the game's timer"), "logged")
  ok(not g.w.logged("the game's timer doesn't keep time here"), "the timer is kept to")
  ok(rms < 0.12 and p95 < 0.2, string.format("rms %.3f, p95 %.3f", rms, p95))
end)

test("a frame time that runs slow or fast is found out within 240 frames, and the timer is used instead", function()
  local g, rms, p95 = drive({frameTimeScale = 0.7}, C.circle(8, 9, 30), 900, 300)
  ok(g.w.logged("the game's frame time doesn't keep time here: the camera goes by the game's timer"), "logged")
  ok(rms < 0.12 and p95 < 0.2, string.format("rms %.3f, p95 %.3f", rms, p95))
end)

test("the frame clock keeps the game's time through long frames", function()
  local g = drive({skip = 0.05}, C.circle(8, 9, 30), 600)
  ok(not g.w.logged("doesn't keep time here"), "the game's frame time is kept to")
end)

test("cam_third (config only): a third camera stands where the view is, so no handover jumps", function()
  local g, rms, p95 = drive({config = H.with({drift_cam = true, cam_third = true}), jitter = 0.1, wander = 0.15},
    C.circle(4, 7, 40))
  eq(#g.st.cams, 3, "three cameras")
  ok(rms < 0.03 and p95 < 0.04, string.format("rms %.3f, p95 %.3f", rms, p95))
  eq(g.st.touchedShowing, 0, "the camera that shows is never moved by the mod")
end)
