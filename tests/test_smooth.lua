-- How smooth the drift camera is, in a closer stand-in for the game's cameras (tests/support/camsim.lua): frames of
-- the game's real, slightly uneven length, a clock that steps as Windows' does, and the game's way of starting one
-- blend from the end of the last. Each drive runs about twenty seconds; the first three don't count.
local H = dofile("tests/support/sim.lua")
local C = dofile("tests/support/camsim.lua")

-- Drives DRIVE for FRAMES frames. Returns the world and how uneven the view's turning was (the rms and the 95th
-- percentile of each frame's turn against the frames round it, as shares) and the shake of its height (m).
-- (RIDE, the default: cam_ride_with_car = true, the camera carried with the car in a donut or a spin, with a change
-- of kind into it and out of it, and steady in the world everywhere else. WORLD: steady in the world always)
local WORLD = H.with({drift_cam = true, cam_ride_with_car = false})
local RIDE = H.with({drift_cam = true, cam_ride_with_car = true})
local function drive(opts, how, frames, warm)
  fake.reset()
  opts.config = opts.config or H.with({drift_cam = true})
  local g = C.world(H, opts)
  fake.enter(g.car)
  g.st.steady = true
  for _ = 1, frames or 900 do g.frame(how) end
  local _, p95, n, _, rms = g.uneven(warm or 130)
  local shake = g.shake(warm or 130)
  return g, rms, p95, n, shake
end

test("as it comes, the camera changes its kind only for a donut or a spin: slow circles, kicks, S-bends and a " ..
  "weave all stay on the camera that is steady in the world", function()
  -- (his word, Dec 22, 1:12 AM: "Make sure there's the least amount of switches possible, like zero. Apart from
  -- like the look back one"; and at 3:35 AM, of the donuts that twitched on the steady camera: "I just need the one
  -- that would stop the [twitching]. And would make donuts better. The least amount of camera switches possible.")
  local drives = {
    {"a slow circle", C.circle(2.5, 3.4, 5)}, {"a clutch kick", C.kick()},
    {"a kick in a corner", C.kick(true)}, {"slow S-bends", C.bends(6, 60, 3, 10)}, {"a weave", C.weave(7, 25, 3)},
  }
  for _, miss in ipairs({0, 0.25}) do
    for _, d in ipairs(drives) do
      local g = drive({miss = miss}, d[2], 1300)
      local what = d[1] .. (miss > 0 and ", a quarter of the frames missed" or "")
      eq(#g.st.cams, 3, what .. ": cameras made (two and the spare)")
      local carried = 0
      for _, b in ipairs(g.st.blends) do if b.rel then carried = carried + 1 end end
      eq(carried, 0, what .. ": blends to a camera carried with the car")
      eq(g.st.touchedShowing, 0, what .. ": the camera that shows is never moved")
      for _, l in ipairs(fake.logs) do
        ok(not l:find("stopped after an error", 1, true), what .. ": " .. l)
      end
    end
  end
end)

test("a spin faster than the swing can follow never flips the view to the car's other side", function()
  -- (found Dec 22 on his brief to check the angles' wrapping in donuts: past 400 degrees a second the swing fell
  -- half a turn behind the nose and came round the other way, the camera passing through the car)
  for _, dir in ipairs({1, -1}) do
    for _, rate in ipairs({300, 460, 600}) do
      fake.reset()
      local g = C.world(H, {config = H.with({drift_cam = true}), frame = 22, jitter = 0.08})
      fake.enter(g.car)
      g.st.steady = true
      local t, n = 0, 1
      local function spin(gg, dt)
        t = t + dt
        local w = dir * math.rad(rate) * math.min(1, t / 3) * (1 + 0.15 * math.sin(t * 3.7))
        n = n + w * dt
        local tr = n - dir * math.rad(60) * math.min(1, t / 3)
        gg.car.pos.x, gg.car.pos.y = gg.car.pos.x + math.cos(tr) * 4 * dt, gg.car.pos.y + math.sin(tr) * 4 * dt
        gg.st.fwd, gg.st.travel = {x = math.cos(n), y = math.sin(n)}, {x = math.cos(tr), y = math.sin(tr)}
        gg.st.speed, gg.st.lateral = 4, 0
      end
      for _ = 1, 900 do g.frame(spin) end
      local what = (dir > 0 and "left, " or "right, ") .. rate .. " degrees a second"
      local worst, near, back = 0, math.huge, 0
      for j = 200, #g.seen do
        local a, b = g.seen[j - 1], g.seen[j]
        if a and b then
          local turn = ((b.yaw - a.yaw + 180) % 360 - 180) * dir
          worst, near = math.max(worst, math.abs(turn)), math.min(near, b.d)
          if turn < -1 then back = back + 1 end
        end
      end
      ok(worst < 45, what .. ": the most the view turns in a frame is " .. worst .. " degrees")
      eq(back, 0, what .. ": frames the view turns back against the spin")
      ok(near > 4.5, what .. ": the camera stays " .. near .. " m from the car")
    end
  end
end)

test("a donut's view turns evenly: a blend hands over to the next on the frame it ends", function()
  for _, ft in ipairs({16.7, 23.4, 33.3}) do
    local g, rms, p95, n = drive({frame = ft}, C.circle(8, 9, 30))
    ok(n > 500, "the view turns all the way: " .. n)
    ok(rms < 0.09 and p95 < 0.16, string.format("frames of %.1f ms: rms %.3f, p95 %.3f", ft, rms, p95))
    eq(#g.st.cams, 3, "two cameras and the spare")
  end
end)

test("the same through slow turns, tight donuts, a spin on the spot and S-bends", function()
  local drives = {slow = C.circle(15, 5, 0), tight = C.circle(2.5, 7, 40), spin = C.circle(2, 6, 60),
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
  g = drive({skip = 0, jitter = 0, config = WORLD}, C.circle(2, 6, 60))  -- (carried with the car it hardly blends)
  b = g.st.blends
  ok(b[#b].dur < slow * 0.6, "a spin's blends are shorter: " .. b[#b].dur .. " against " .. slow)
end)

test("at drift speeds the car's body never moves the view: the camera is steady in the world's axes", function()
  local g, _, _, _, soft = drive({}, C.body(C.circle(8, 9, 30), 2.0, 0.15))
  ok(g.st.camRel[g.st.active] == false, "in the world's axes")
  ok(soft < 0.002 and g.sway(130) < 0.002, string.format("height: shake %.4f m, sway %.4f m", soft, g.sway(130)))
end)

test("a donut is carried with the car, and a leaning body is levelled out of the view", function()
  local how = function() return C.circle(2.5, 7, 40) end
  -- (measured once the car has come once round and the camera is carried with it: 1100 frames in)
  -- (noLevel: the game doesn't give the offset)
  local plain = drive({config = RIDE, noLevel = true}, C.body(how(), 2.0, 0), 1700)
  local g = drive({config = RIDE}, C.body(how(), 2.0, 0), 1700)
  ok(g.st.camRel[g.st.active] == true, "riding with the car")
  ok(plain.sway(1100) > 0.1, "unlevelled, two degrees of lean move the view: " .. plain.sway(1100))
  ok(g.sway(1100) < plain.sway(1100) / 5, string.format("levelled, at least five times less: %.4f against %.4f m",
    g.sway(1100), plain.sway(1100)))
  eq(g.st.touchedShowing, 0, "and the camera that shows is never touched for it")
end)

test("a slow circle stays steady in the world however long it goes on: nothing of a leaning body reaches the view",
  function()
  local g = drive({}, C.body(C.circle(15, 5, 0), 2.0, 0), 1700)
  ok(g.st.camRel[g.st.active] == false, "in the world's axes after two rounds")
  ok(g.sway(1100) < 0.002, "the lean doesn't move the view: " .. g.sway(1100))
end)

test("what a body shakes quicker than ten times a second still reaches a camera carried with the car", function()
  -- (the showing camera can't be moved each frame: that grains the picture. The levelling mustn't make it worse)
  local _, _, _, _, plain = drive({config = RIDE, noLevel = true}, C.body(C.circle(2.5, 7, 40), 0.8, 0.5))
  local _, _, _, _, level = drive({config = RIDE}, C.body(C.circle(2.5, 7, 40), 0.8, 0.5))
  ok(level > 0.01 and level < plain * 1.35, string.format("height shake %.4f m against %.4f m", level, plain))
end)

test("cam_ride_with_car = false (config only) keeps the camera in the world's axes: no body, slow or fast", function()
  local g, _, _, _, shake = drive({config = WORLD}, C.body(C.circle(2.5, 7, 40), 0.8, 0.5))
  ok(g.st.camRel[g.st.active] == false, "in the world's axes in a donut too")
  ok(shake < 0.002, "nothing of the body reaches the view: " .. shake)
end)

-- how many handovers came more than three quarters of a frame after the last blend's end, the frames the mod wasn't
-- run on just before them not counted (those can't be helped), and how many handovers there were
local function late(g)
  local b, n, all = g.st.blends, 0, 0
  for i = 20, #b do
    local by = (b[i].at - (b[i - 1].at + b[i - 1].dur)) / g.ft - b[i].missed
    if by < 3 then  -- (longer: the camera rested)
      all = all + 1
      if by > 0.75 then n = n + 1 end
    end
  end
  return n, all
end

test("frames the mod isn't run on are counted: the clock keeps time and blends aren't handed over late", function()
  for _, miss in ipairs({0.05, 0.3}) do
    for _, noTimer in ipairs({false, true}) do
      local what = string.format("%d %% of frames missed%s", miss * 100, noTimer and ", no game timer" or "")
      local g, rms = drive({miss = miss, noTimer = noTimer, config = WORLD}, C.circle(8, 9, 30), 1200)
      ok(g.missedAll > 1200 * miss * 0.6, what .. ": frames were missed: " .. g.missedAll)
      ok(not g.w.logged("doesn't keep time here"), what .. ": the game's frame time is kept to")
      local n, all = late(g)
      ok(all > 100 and n <= all * 0.04, string.format("%s: %d of %d handovers late", what, n, all))
      if miss < 0.1 then ok(rms < 0.13, what .. ": the view turns evenly: " .. rms) end
    end
  end
end)

test("a donut carried with the car turns evenly however many frames the mod misses", function()
  local _, world = drive({miss = 0.3, config = WORLD}, C.circle(2.5, 7, 40), 1200, 350)  -- (once round and carried)
  local g, rms, p95 = drive({config = RIDE, miss = 0.3}, C.circle(2.5, 7, 40), 1200, 350)
  ok(g.st.camRel[g.st.active] == true, "riding with the car")
  ok(rms < 0.03 and p95 < 0.05, string.format("rms %.3f, p95 %.3f", rms, p95))
  ok(world > rms * 5, string.format("in the world's axes it can't be: rms %.3f", world))
end)

test("without the game's frame time the blends go by the game's timer, and are still even", function()
  local g, rms, p95 = drive({noFrameTime = true}, C.circle(8, 9, 30))
  ok(g.w.logged("the game's frame time doesn't keep time here: the camera goes by the game's timer"), "logged")
  ok(not g.w.logged("the game's timer doesn't keep time here"), "the timer is kept to")
  ok(rms < 0.12 and p95 < 0.2, string.format("rms %.3f, p95 %.3f", rms, p95))
end)

test("a frame time that runs slow or fast from the start is found out in 480 frames, and the timer is used", function()
  -- (two stretches of 240 in a row: one alone doesn't drop the exact clock)
  local g, rms, p95 = drive({frameTimeScale = 0.7}, C.circle(8, 9, 30), 1200, 560)
  ok(g.w.logged("the game's frame time doesn't keep time here: the camera goes by the game's timer"), "logged")
  ok(rms < 0.12 and p95 < 0.2, string.format("rms %.3f, p95 %.3f", rms, p95))
end)

test("the frame clock keeps the game's time through long frames", function()
  local g = drive({skip = 0.05}, C.circle(8, 9, 30), 600)
  ok(not g.w.logged("doesn't keep time here"), "the game's frame time is kept to")
end)

test("a hitch doesn't cost the exact clock: a tick of over a tenth of a second isn't judged by", function()
  -- (his recording of Dec 20, 9:03 PM: the camera went by ViceHook's clock, in steps of 16 and 31 ms, for the first
  -- eleven seconds of a drive, though the game's frame time kept time to half a percent: "twitchy everywhere". The
  -- game shows only a capped frame time and timer step for a long frame, and the check took that for a clock that
  -- runs slow)
  fake.reset()
  local g = C.world(H, {config = H.with({drift_cam = true})})
  fake.enter(g.car)
  g.st.steady = true
  local how = C.circle(8, 9, 30)
  for i = 1, 1200 do
    if i % 200 == 100 then g.hitch = {real = 2000, game = 66} end
    g.frame(how)
  end
  ok(not g.w.logged("doesn't keep time here"), "the game's frame time is kept to")
end)

test("in slow motion the camera keeps to the game's time: its blends aren't cut short, the view turns as evenly",
  function()
  -- (his log of Dec 21, 1:16 AM, at a crash: "the game's frame time doesn't keep time here: the camera goes by
  -- ViceHook's clock"; his word: "when you crash and the screen goes like slow mo ... if it's not too choppy". A
  -- frame time of under 2 ms was thrown away, the clock ran ten times too fast for the game's blends, and each was
  -- cut off a tenth of the way through: the view's turning stepped by 170 to 320 degrees a second from frame to frame)
  for _, c in ipairs({{0.1, 0, 24}, {0.3, 0.1, 24}, {0.1, 0.25, 24}, {0.2, 0, 33}}) do
    fake.reset()
    local g = C.world(H, {seed = 7919, frame = c[3], miss = c[2],
      config = H.with({drift_cam = true, cam_debug = true})})
    fake.enter(g.car)
    g.st.steady = true
    local how = C.bends(15, 30, 3, 25)
    local last, ssq, n, ssq0, n0 = nil, 0, 0, 0, 0
    for i = 1, 1300 do
      g.slow = (i > 600 and i <= 900) and c[1] or nil
      g.frame(how)
      local s, p = g.seen[#g.seen], g.seen[#g.seen - 1]
      if s and p and i > 300 and s.t > p.t then
        local rate = ((s.yaw - p.yaw + 180) % 360 - 180) / (s.t - p.t) * 1000  -- in the game's time
        if last then
          local d = rate - last
          if i > 600 and i <= 900 then ssq, n = ssq + d * d, n + 1 else ssq0, n0 = ssq0 + d * d, n0 + 1 end
        end
        last = rate
      end
    end
    local slow, usual = math.sqrt(ssq / n), math.sqrt(ssq0 / n0)
    local what = string.format("at %.0f %% speed, %.0f %% of frames missed, frames of %d ms", c[1] * 100, c[2] * 100,
      c[3])
    ok(slow < usual * 1.5 + 2, string.format("%s: steps of %.1f deg/s in slow motion for %.1f otherwise", what, slow,
      usual))
    ok(not g.w.logged("doesn't keep time here"), what .. ": the game's frame time is kept to")
    ok(g.w.logged("slow motion: the game's time at"), what .. ": seen, and said with cam_debug")
    ok(g.w.logged("slow motion over"), what .. ": and its end")
  end
end)

test("ordinary driving is never taken for slow motion: missed frames, a high frame rate, hitches", function()
  for _, c in ipairs({{24, 0.33}, {7, 0.1}, {3.3, 0}, {40, 0.2}}) do
    fake.reset()
    local g = C.world(H, {seed = 4242, frame = c[1], miss = c[2],
      config = H.with({drift_cam = true, cam_debug = true})})
    fake.enter(g.car)
    g.st.steady = true
    local how = C.spins(true)
    for i = 1, 1500 do
      if i % 300 == 150 then g.hitch = {real = 180, game = 66} end
      if i % 300 == 250 then g.hitch = {real = 2000, game = 66} end
      g.frame(how)
    end
    ok(not g.w.logged("slow motion"), string.format("frames of %.1f ms, %.0f %% missed", c[1], c[2] * 100))
  end
end)

test("once the game's frame time has kept time it is trusted for good: a bad stretch later doesn't drop it", function()
  -- (his recording of Dec 20, 9:23 PM: after the menu the camera went by ViceHook's clock for 240 ticks of driving in
  -- which the frame time was right to half a percent)
  fake.reset()
  local opts = {config = H.with({drift_cam = true})}
  local g = C.world(H, opts)
  fake.enter(g.car)
  g.st.steady = true
  local how = C.circle(8, 9, 30)
  for i = 1, 1300 do
    opts.frameTimeScale = (i > 500 and i <= 800) and 0.7 or 1  -- (300 frames in which it reads 30 % short)
    g.frame(how)
  end
  ok(not g.w.logged("doesn't keep time here"), "the game's frame time is kept to")
end)

test("a bad stretch before the frame time has ever kept time: one alone doesn't drop it", function()
  fake.reset()
  local opts = {config = H.with({drift_cam = true})}
  local g = C.world(H, opts)
  fake.enter(g.car)
  g.st.steady = true
  local how = C.circle(8, 9, 30)
  local function run(frames, scale)
    opts.frameTimeScale = scale
    for _ = 1, frames do g.frame(how) end
  end
  run(200, 0.7)
  run(400, 1)
  ok(not g.w.logged("doesn't keep time here"), "one bad stretch: kept to")
end)

test("cam_third (config only): a third camera stands where the view is, so no handover jumps", function()
  local third = H.with({drift_cam = true, cam_third = true, cam_ride_with_car = true})
  local g, rms, p95 = drive({config = third, jitter = 0.1, wander = 0.15},
    C.circle(2.5, 7, 40))
  eq(#g.st.cams, 4, "three cameras, and the spare one for the changes of kind")
  ok(rms < 0.05 and p95 < 0.04, string.format("rms %.3f, p95 %.3f", rms, p95))
  eq(g.st.touchedShowing, 0, "the camera that shows is never moved by the mod")
end)

test("slow S-bends change no camera at all, and are even", function()
  -- (the camera used to be carried with the car in each bend and steady in the world between: every change slows
  -- the view for a frame and lets it catch up, by two thirds of the nose's turning speed, seen as a twitch as a
  -- slide began, Dec 20, 7 PM. It is carried with the car only in spins, donuts and slow circles now)
  for name, how in pairs({crawl = C.bends(4, 40, 4, 10), slow = C.bends(7, 30, 3, 15)}) do
    local g, rms, p95, n = drive({miss = 0.05}, how)
    ok(n > 400, name .. ": the view turns: " .. n)
    ok(rms < 0.15 and p95 < 0.12, string.format("%s: rms %.3f, p95 %.3f", name, rms, p95))
    local changes = 0
    for i = 2, #g.st.blends do
      if g.st.blends[i].rel ~= g.st.blends[i - 1].rel then changes = changes + 1 end
    end
    eq(changes, 0, name .. ": changes of camera kind")
  end
end)

-- How far the camera's height is from where it belongs over the road (a hillside rising GX east and GY north):
-- the worst and the mean over the frames from FROM on.
local function offRoad(g, gx, gy, from)
  local worst, sum, n = 0, 0, 0
  for k = from, #g.seen do
    local v = g.seen[k]
    local e = math.abs(v.h - (1.6 + gx * v.x + gy * v.y))
    worst, sum, n = math.max(worst, e), sum + e, n + 1
  end
  return worst, sum / math.max(n, 1)
end

test("on a hill the camera keeps its height over the road: climbing, descending and across the slope", function()
  local gy = math.tan(math.rad(8))
  for name, hill in pairs({climbing = {0, gy}, descending = {0, -gy}, across = {gy, 0}}) do
    local g = drive({}, C.hill(C.weave(15, 0, 4), hill[1], hill[2]))
    ok(g.st.camRel[g.st.active] == false, name .. ": in the world's axes at speed")
    local worst, mean = offRoad(g, hill[1], hill[2], 200)
    ok(worst < 0.12 and mean < 0.05, string.format("%s: within %.3f m of its place over the road (mean %.3f)",
      name, worst, mean))
    local level = drive({config = H.with({drift_cam = true, cam_follow_road = false})},
      C.hill(C.weave(15, 0, 4), hill[1], hill[2]))
    local _, flat = offRoad(level, hill[1], hill[2], 200)
    if name ~= "across" then ok(flat > 0.6, name .. ": level in the world it is far off: " .. flat) end
  end
end)

test("turning slowly and in a donut on a slope the camera's height stays with the road, without swinging", function()
  local gx, gy = math.tan(math.rad(5)), math.tan(math.rad(4))
  for name, how in pairs({donut = function() return C.circle(2.5, 7, 40) end,
                          slow = function() return C.circle(15, 5, 0) end}) do
    local g = drive({config = RIDE}, C.hill(how(), gx, gy), 1300)
    -- (the donut carried with the car, the slow circle steady in the world)
    eq(g.st.camRel[g.st.active], name == "donut", name .. ": riding with the car")
    local worst, mean = offRoad(g, gx, gy, 500)
    ok(worst < 0.15 and mean < 0.05, string.format("%s: within %.3f m of its place over the road (mean %.3f)",
      name, worst, mean))
    eq(g.st.touchedShowing, 0, name .. ": and the camera that shows is never touched for it")
  end
end)

test("a drift on a hillside keeps its height over the road too, and its turning is as even as on the flat", function()
  local gx, gy = math.tan(math.rad(6)), math.tan(math.rad(-3))
  local flat, frms = drive({}, C.circle(25, 14, 30))
  local g, rms = drive({}, C.hill(C.circle(25, 14, 30), gx, gy))
  ok(flat and g.st.camRel[g.st.active] == false, "in the world's axes")
  local worst, mean = offRoad(g, gx, gy, 300)
  ok(worst < 0.15 and mean < 0.06, string.format("within %.3f m of its place over the road (mean %.3f)", worst, mean))
  ok(rms < frms * 1.2 + 0.01, string.format("turning as even: %.4f against %.4f on the flat", rms, frms))
end)

-- The biggest change of the view's turning speed from one frame to the next (degrees a second), from frame FROM on.
local function worstStep(g, from)
  local s, worst, last = g.seen, 0, nil
  for k = from, #s do
    local rate = ((s[k].yaw - s[k - 1].yaw + 180) % 360 - 180) / math.max(1, s[k].t - s[k - 1].t) * 1000
    if last then worst = math.max(worst, math.abs(rate - last)) end
    last = rate
  end
  return worst
end

test("a change between riding with the car and steady in the world leaves no step in the view", function()
  -- (the view used to go straight to the aim in the other kind of camera: a jump of a degree or two, in one frame.
  -- Into a donut and out of it again, straightening up: a change of three frames bows by a quarter of what the nose
  -- turns meanwhile, at 150 degrees a second here. The bounds were 130 and 180 with donuts of 95 degrees a second,
  -- which are slow circles now and change no camera: the step goes with the nose's turning speed)
  for name, o in pairs({even = {0.05, 205}, missed = {0.3, 285}}) do
    local g = drive({config = RIDE, miss = o[1]}, C.spins(), 1500)
    local changes = 0
    for i = 2, #g.st.blends do
      if g.st.blends[i].rel ~= g.st.blends[i - 1].rel then changes = changes + 1 end
    end
    ok(changes >= 6, name .. ": it changes over: " .. changes)
    local worst = worstStep(g, 130)
    ok(worst < o[2], string.format("%s: the view's turning never steps by more than %d deg/s in a frame: %.1f",
      name, o[2], worst))
  end
end)

test("at such a change no camera shows in full sooner than three frames after it was put there", function()
  -- (the game takes a camera shown in full within a frame of being attached for a camera cut: the picture went
  -- grainy for a moment at every change. The view goes over in a frame to a spare camera that has stood two frames,
  -- or, where the nose hardly turns, in an ordinary blend of three frames or more)
  for name, o in pairs({flick = {C.spins(true), 0.05}, slow = {C.spins(true), 0.3}, even = {C.spins(), 0}}) do
    local g = drive({config = RIDE, miss = o[2]}, o[1], 1500)
    local b, over, fresh, short = g.st.blends, 0, 0, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel then
        over = over + 1
        -- (attached a tick before and shown in a frame, a little grain was still seen)
        if b[i].age + b[i].dur / 23.4 < 2.9 then fresh = fresh + 1 end
      end
      if b[i].fresh and b[i].dur < 2.5 * 23.4 and b[i].at > 3000 then short = short + 1 end  -- (once it runs)
    end
    ok(over >= 6, name .. ": it changes over: " .. over)
    eq(fresh, 0, name .. ": changes that showed a camera in full within three frames of attaching it")
    eq(short, 0, name .. ": blends under three frames to a camera attached that same frame")
    eq(#g.st.cams, 3, name .. ": the two cameras and the spare")
    eq(g.st.touchedLeft or 0, 0, name .. ": the camera the view has just left is let be for two frames")
    eq(g.st.touchedShowing, 0, name .. ": the camera that shows is never moved by the mod")
    fake.enter(nil)
    for _ = 1, 3 do g.frame() end
    local left = 0
    for _, c in ipairs(g.st.cams) do if g.st.alive[c] then left = left + 1 end end
    eq(left, 0, name .. ": cameras left once out of the car (the spare goes with the others)")
  end
end)

test("a slide that starts on a straight finds the camera steady in the world: nothing changes as the swing begins",
function()
  -- (it rode with the car until the slide began: the nose dragged the view round by 7 degrees and the change
  -- snapped it back, at every start of a drift. Now it is steady in the world once the car goes straight, a change
  -- where the nose hardly turns is an ordinary blend, and each change starts at the view's own turning speed)
  for _, miss in ipairs({0, 0.1, 0.25}) do
    local g = drive({config = RIDE, miss = miss}, C.kick(), 1400)
    local b, toWorld, toCar, quick, during = g.st.blends, 0, 0, 0, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel and b[i].at > 3000 then
        if b[i].rel then toCar = toCar + 1 else toWorld = toWorld + 1 end
        if not b[i].rel and b[i].dur < 2.5 * 23.4 then quick = quick + 1 end
        local u = (b[i].at / 1000) % 8
        if u > 3.05 and u < 6.5 then during = during + 1 end
      end
    end
    eq(toWorld + toCar, 0, string.format("misses %.2f: an ordinary corner changes no camera", miss))
    eq(quick + during, 0, "no change of camera as the slide begins, nor through the drift")
    local worst = worstStep(g, 130)
    ok(worst < 60, string.format("misses %.2f: the view's turning never steps by more than 60 deg/s in a frame: %.1f",
      miss, worst))
    eq(g.st.touchedShowing, 0, "the camera that shows is never moved by the mod")
  end
end)

test("a slide that starts in a slow corner changes no camera at all: nothing to see as the swing begins", function()
  -- (his word, Dec 20, 7 PM: "in that first initial transition, there's still a little bit of twitchiness". His clip
  -- showed the view standing for a frame and catching up over the next two as slides began: the three frames of
  -- the change from the camera carried with the car. In a corner the camera is steady in the world now)
  for _, miss in ipairs({0.1, 0.25}) do
    local g = drive({config = RIDE, miss = miss}, C.kick(true), 1400)
    local b, over = g.st.blends, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel and b[i].at > 3000 then over = over + 1 end
    end
    eq(over, 0, "changes of camera kind")
    local worst = worstStep(g, 130)
    ok(worst < 45, string.format("misses %.2f: the view's turning never steps by more than 45 deg/s in a frame: %.1f",
      miss, worst))
  end
end)

test("a quick turn of under half a round changes no camera: a spin, a slide's start at low speed", function()
  -- (his words, Dec 20, 10:14 PM: "How many times is it switching cameras?" and "the least amount of possible for
  -- smoothness". His log: 24 changes in twelve minutes, and a step of 65 degrees a second in the view right after
  -- one of them, 0.6 s into a slide that began at 7 m/s. A second and a half of turning at 70 and at 100 degrees a
  -- second here)
  for name, how in pairs({slide = C.turnin(7, 70, 25, 0.4), turn = C.turnin(5, 100, 15, 0.3)}) do
    local g = drive({config = RIDE, miss = 0.1, frame = 22.9}, how, 1300)
    local b, changes = g.st.blends, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel and b[i].at > 3000 then changes = changes + 1 end
    end
    eq(changes, 0, name .. ": changes of camera kind")
  end
end)

test("the camera is carried with the car in a donut, once it has come once round", function()
  local g = drive({config = RIDE, miss = 0.15}, C.circle(2.5, 7, 40), 400)
  local b, at = g.st.blends, nil
  for i = 2, #b do
    if b[i].rel and not b[i - 1].rel then at = at or b[i].at end
  end
  ok(at and at > 2000 and at < 4000, "carried with the car from " .. tostring(at) .. " ms (a round takes 2.2 s)")
  ok(g.st.camRel[g.st.active] ~= false, "and still")
end)

-- His donut of Dec 22, 3:08 AM (recorded): the car 60 to 84 degrees sideways at 2.5 to 6 m/s, the nose coming up from
-- 110 to 210 degrees a second in three seconds, over after a round and a half. Steady in the world it had a camera
-- hand-over every third frame, each with a short frame: "the donuts are twitching still".
test("a spin is carried with the car at once: tail out past 50 degrees under 8 m/s, the nose turning into it",
  function()
  local t, n = 0, math.pi / 2
  local function spin(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local u = math.max(0, math.min(1, (t - 2) / 3))  -- two seconds straight, then the spin comes up over three
    local w, v, sl = math.rad(210) * u, 6 - 3 * u, math.rad(75) * math.min(1, u * 3)
    n = n + w * dt
    local tr = n - sl
    car.pos.x, car.pos.y = car.pos.x + math.cos(tr) * v * dt, car.pos.y + math.sin(tr) * v * dt
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = math.cos(tr), y = math.sin(tr)}
    st.speed, st.lateral = v, 0
  end
  local g = drive({config = RIDE, miss = 0}, spin, 500)
  local b, at, changes = g.st.blends, nil, 0
  for i = 2, #b do
    if b[i].rel ~= b[i - 1].rel then changes = changes + 1 end
    if b[i].rel and not b[i - 1].rel then at = at or b[i].at end
  end
  local t0 = g.seen[1].t
  ok(at and at - t0 > 2300 and at - t0 < 3600, "carried with the car from " .. tostring(at and at - t0) ..
    " ms (the spin starts at 2000, and is 50 degrees sideways and turning by 2400)")
  eq(changes, 1, "one change of kind, and it stays on the car while the spin speeds up")
  ok(g.st.camRel[g.st.active] ~= false, "and still")
end)

-- His words, Dec 22, 4:00 AM, of the camera carried in donuts: "the [donut] camera is perfect, but the transition
-- into it seems like it's a little twitchy", "I just think we just added too many switches. Is there a way to
-- smooth these switches out?" A change of kind bows by two thirds of the nose's turning speed, whatever is done: so
-- it is made where the nose turns slowly, and seldom. The drives below are told by what the nose, the speed, the
-- slide, the throttle, the stick and the handbrake do, eased over a quarter of a second as a car would.
-- MOVE(t) gives: the nose's turning (deg/s, left is over zero), the speed (m/s), how far the tail is out (deg), the
-- throttle, the stick (1: into a turn to the left) and whether the handbrake is held. Returns the world, the changes
-- of kind ({at = ms, on = carried?, nose = deg/s, worst = the worst step within 0.3 s of it}) and the worst step of
-- all, from the fourth second on.
local function moved(move, seconds, keys)
  fake.reset()
  local g = C.world(H, {config = RIDE, frame = 22, jitter = 0.08, skip = 0.005})
  fake.enter(g.car)
  g.st.steady = true
  if keys then  -- (no stick: the game's steering control answers for the keys)
    fake.natives["PAD::GET_CONTROL_NORMAL"] = function(_, h)
      return h == H.joaat("INPUT_VEH_MOVE_LR") and g.keyLx or 0
    end
  end
  local t, n, rate, v, slide, thr, lx = 0, math.pi / 2, 0, 0, 0, 0, 0
  local noses = {}
  local function how(gg, dt)
    local st, car = gg.st, gg.car
    t = t + dt
    local r, vv, sl, hb
    r, vv, sl, thr, lx, hb = move(t)
    local a = math.min(1, dt / 0.25)
    rate, v, slide = rate + (math.rad(r) - rate) * a, v + (vv - v) * a, slide + (math.rad(sl) - slide) * a
    n = n + rate * dt
    local tr = n - slide
    car.pos.x, car.pos.y = car.pos.x + math.cos(tr) * v * dt, car.pos.y + math.sin(tr) * v * dt
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = math.cos(tr), y = math.sin(tr)}
    st.speed, st.lateral, st.handbrake = math.abs(v), 0, hb == true
    noses[#gg.seen + 1] = math.deg(rate)
  end
  for _ = 1, math.floor(seconds * 1000 / 22) do
    local pad = fake.pad_state or {}
    pad.lx = keys and 0 or -lx  -- (the pad's stick: left is under zero)
    g.keyLx = -lx
    fake.pad_state = pad
    g.frame(how, thr)
  end
  local s, b = g.seen, g.st.blends
  local steps, worstAll = {}, 0
  local last
  for k = 2, #s do
    local rt = ((s[k].yaw - s[k - 1].yaw + 180) % 360 - 180) / math.max(1, s[k].t - s[k - 1].t) * 1000
    if last then steps[k] = math.abs(rt - last) end
    last = rt
    if s[k].t - s[1].t > 3000 then worstAll = math.max(worstAll, steps[k] or 0) end
  end
  local changes = {}
  for i = 1, #b do  -- (the camera starts steady in the world, and at a standstill it blends nowhere)
    if (b[i].rel == true) ~= (i > 1 and b[i - 1].rel == true) then
      local c = {at = b[i].at - s[1].t, on = b[i].rel == true, nose = 0, worst = 0}
      for k = 2, #s do
        if s[k].t <= b[i].at then c.nose = math.abs(noses[k] or 0) end
        if math.abs(s[k].t - b[i].at) < 300 then c.worst = math.max(c.worst, steps[k] or 0) end
      end
      changes[#changes + 1] = c
    end
  end
  return g, changes, worstAll
end

test("a donut started from a standstill has the camera on the car before the nose turns: nothing to see", function()
  -- (both of his recorded donuts of Dec 22, 3:08 AM, began so: the stick on lock, the throttle down, the car
  -- standing. The change used to come 0.4 s into the spin, the nose at 60 degrees a second and more)
  for _, keys in ipairs({false, true}) do
    local what = keys and "steered with the keys: " or "on the pad: "
    local g, changes, worst = moved(function(t)
      if t < 4 then return 0, 0, 0, 0, 0 end      -- standing
      if t < 4.5 then return 0, 0, 0, 1, 1 end    -- the stick over and the throttle down
      if t < 12 then return 170, 4, 65, 1, 1 end  -- the donut
      return 0, 0, 0, 0, 0                        -- and a stop
    end, 15, keys)
    eq(#changes, 2, what .. "changes of kind: onto the car and off it")
    ok(changes[1].on and changes[1].at < 4700 and changes[1].nose < 30, string.format(
      "%sonto the car at %.0f ms, the nose turning %.0f deg/s", what, changes[1].at, changes[1].nose))
    ok(not changes[2].on and changes[2].nose < 30, string.format(
      "%soff it with the car standing, the nose turning %.0f deg/s", what, changes[2].nose))
    ok(changes[1].worst < 40 and changes[2].worst < 40, string.format(
      "%sno step in the view at either: %.0f and %.0f deg/s", what, changes[1].worst, changes[2].worst))
    ok(worst < 70, string.format("%sthe whole donut, start to stop, never steps by more than 70 deg/s: %.0f",
      what, worst))
    ok(g.st.camRel[g.st.active] == false, what .. "steady in the world again at the end")
  end
end)

test("pulling away on full lock with no donut: the camera is back steady in the world, and nothing shows", function()
  local _, changes, worst = moved(function(t)
    if t < 4 then return 0, 0, 0, 0, 0 end
    if t < 4.5 then return 0, 0, 0, 1, 1 end
    if t < 8 then return 60, 6, 8, 1, 1 end  -- a circle with grip
    return 0, 9, 0, 0.8, 0                   -- and straight on
  end, 12)
  eq(#changes, 2, "changes of kind")
  ok(changes[1].nose < 30 and changes[2].nose < 30, string.format("both with the nose turning slowly: %.0f and %.0f",
    changes[1].nose, changes[2].nose))
  ok(worst < 40, string.format("the view never steps by more than 40 deg/s: %.0f", worst))
end)

test("a donut that changes direction stays on the car: no off and on again in a figure eight", function()
  -- (the camera used to leave the car whenever the view ran ahead of the nose, "the round is over": off and on
  -- again, at over 100 degrees a second, as a donut went from left to right)
  local g, changes = moved(function(t)
    if t < 4 then return 0, 0, 0, 0, 0 end
    if t < 4.5 then return 0, 0, 0, 1, 1 end
    if t < 9 then return 180, 4, 60, 1, 1 end
    if t < 10.2 then local u = (t - 9) / 1.2 return 180 - 360 * u, 4, 60 - 120 * u, 1, 1 - 2 * u end
    return -180, 4, -60, 1, -1
  end, 15)
  eq(#changes, 1, "changes of kind: onto the car at the start, and no more")
  ok(g.st.camRel[g.st.active] ~= false, "still on the car in the second donut")
end)

test("a half turn on the handbrake changes no camera", function()
  -- (it is as far sideways as a spin, and over in a second: the camera went onto the car at 130 degrees a second
  -- and off again, a step of 100 degrees a second in the view, twice a turn)
  local _, changes, worst = moved(function(t)
    local p = t % 4
    if p > 1 and p < 2.2 then return 150, 5, 75, 0.6, 0.6, true end
    return 0, 6, 0, 0.6, 0
  end, 13)
  eq(#changes, 0, "changes of kind")
  ok(worst < 75, string.format("and the view turns as evenly as in any turn: %.0f", worst))
  -- (nor off the throttle, the handbrake let go half way)
  _, changes = moved(function(t)
    local p = t % 4
    if p > 1 and p < 2.2 then return 150, 5, 75, 0.2, 1, p < 1.5 end
    return 0, 6, 0, 0.6, 0
  end, 13)
  eq(#changes, 0, "off the throttle: changes of kind")
end)

test("a donut begun on the roll is caught early: the stick on lock into the turn, the throttle down, the tail " ..
  "coming out", function()
  local function roll(stick)
    return function(t)
      if t < 5 then return 0, 5, 0, 0.5, 0 end
      if t < 12 then
        local u = math.min(1, t - 5)
        return 170 * u, 5 - u, 65 * u, 1, stick
      end
      return 0, 0, 0, 0, 0
    end
  end
  local _, changes = moved(roll(1), 15)
  ok(changes[1] and changes[1].on, "onto the car")
  ok(changes[1].nose < 80, string.format("while the nose still turns under 80 deg/s: %.0f", changes[1].nose))
  ok(changes[1].worst < 70, string.format("a step of under 70 deg/s: %.0f", changes[1].worst))
  -- (the stick held against the turn is a driver catching a slide: that waits until the car is well sideways)
  local _, against = moved(roll(-1), 15)
  ok(against[1] and against[1].on and against[1].nose > changes[1].nose + 30, string.format(
    "the stick against the turn: only once it is a spin, at %.0f deg/s", against[1] and against[1].nose or 0))
end)

test("a spin's change waits for the lull where the nose is slowing down", function()
  -- (his donut of 3:08 AM: a slow turn, a near stop, then the spin. With no launch seen the change came in the
  -- slow turn, the nose at 60 degrees a second; now in the lull, at under 30)
  local _, changes = moved(function(t)
    if t < 4 then return 0, 4, 0, 0.6, 0 end
    if t < 5.5 then return 90, 4, 20, 0.6, 0 end                    -- a turn, the tail a little out (no stick seen)
    if t < 6.5 then return 90 - 80 * (t - 5.5), 3, 60, 0.6, 0 end   -- sideways now, the nose slowing down
    if t < 6.9 then return 10, 2, 60, 0.6, 0 end                    -- the lull
    if t < 12 then return 170, 4, 65, 0.6, 0 end                    -- the spin
    return 0, 0, 0, 0, 0
  end, 15)
  ok(changes[1] and changes[1].on, "onto the car")
  ok(changes[1].nose <= 45, string.format("with the nose turning slowly: %.0f deg/s", changes[1].nose))
  ok(changes[1].worst < 60, string.format("a step of under 60 deg/s: %.0f", changes[1].worst))
end)

test("a tight turn at a crawl, the car's middle going sideways as it pivots, is no spin: no camera changes", function()
  -- (the way the car goes is off the nose towards the inside of the turn there, not tail out: his slow circle of
  -- Dec 21, 78 degrees a second at 7 km/h, read 58 degrees)
  local g = drive({config = RIDE, miss = 0}, C.circle(1.4, 1.9, -58), 700)
  for i = 2, #g.st.blends do
    ok(g.st.blends[i].rel == g.st.blends[i - 1].rel, "no change of camera kind")
  end
  ok(g.st.camRel[g.st.active] == false, "steady in the world")
end)

-- His word (Dec 21, 11:52 PM), of slow tight turns: "not good. Under like 10. And then once you get over 10, it gets
-- better and smooth". His recording had the change to the carried camera after one slow round (78 degrees a second,
-- 7 km/h): the view turned 0.9 degrees on that frame instead of 1.8, then 2.8.
test("a slow circle changes no camera, however tight and however long: only a donut's spin does", function()
  -- (with the change after a round the worst steps were 69, 42 and 77 degrees a second; no frames missed, as in his
  -- recordings of that night)
  -- (tight: 90 degrees a second. From 100 on the whole it is a donut: HAND.ROUND / HAND.FADE)
  for name, o in pairs({his = {C.circle(1.4, 1.9, -58), 60}, wide = {C.circle(10, 5.5, 0), 20},
                        tight = {C.circle(3.8, 6, 20), 70}}) do
    local g = drive({config = RIDE, miss = 0}, o[1], 1300)  -- (thirty seconds: four rounds and more)
    local changes = 0
    for i = 2, #g.st.blends do
      if g.st.blends[i].rel ~= g.st.blends[i - 1].rel then changes = changes + 1 end
    end
    eq(changes, 0, name .. ": changes of camera kind")
    ok(g.st.camRel[g.st.active] == false, name .. ": steady in the world")
    local worst = worstStep(g, 130)
    ok(worst < o[2], string.format("%s: the view's turning never steps by more than %d deg/s in a frame: %.1f",
      name, o[2], worst))
  end
end)

test("ordinary corners and U-turns change no camera", function()
  for name, how in pairs({corner = C.corners(38, 2.7, 6), uturn = C.corners(45, 4.4, 5)}) do
    local g = drive({config = RIDE, miss = 0.1}, how)
    local changes = 0
    for i = 2, #g.st.blends do
      if g.st.blends[i].rel ~= g.st.blends[i - 1].rel then changes = changes + 1 end
    end
    eq(changes, 0, name .. ": changes of camera kind")
    local worst = worstStep(g, 130)
    ok(worst < 65, string.format("%s: the view's turning never steps by more than 65 deg/s in a frame: %.1f",
      name, worst))
  end
end)

test("where the game won't say how the car stands, the camera still changes over: a short blend to the aim", function()
  local g = drive({config = RIDE, noLevel = true}, C.spins(true), 1500)
  local changes = 0
  for i = 2, #g.st.blends do
    if g.st.blends[i].rel ~= g.st.blends[i - 1].rel then changes = changes + 1 end
  end
  ok(changes >= 6, "it changes over: " .. changes)
  eq(g.st.touchedShowing, 0, "the camera that shows is never moved by the mod")
end)

test("a change of camera kind is never shorter than three frames: the game draws a shorter one as a camera cut",
function()
  -- (his clip of Dec 20, 2:30 PM: at each change made in one frame the picture was razor sharp for a frame, without
  -- motion blur, and held for two or three frames)
  local drives = {crawl = C.bends(4, 40, 4, 10), slow = C.bends(7, 30, 3, 15), kick = C.kick(true),
    donut = C.circle(2.5, 7, 40), spins = C.spins(true), gentle = C.spins()}
  for name, how in pairs(drives) do
    local g = drive({config = RIDE, miss = 0.1}, how, 1200)
    local b, short = g.st.blends, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel and b[i].at > 3000 and b[i].dur < 2.5 * 23.4 then short = short + 1 end
    end
    eq(short, 0, name .. ": changes of kind shorter than three frames")
    eq(g.st.touchedShowing, 0, name .. ": the camera that shows is never moved by the mod")
  end
end)

test("where the frame rate jumps, a change of camera kind is still spread over frames in between", function()
  -- (48 and 32 frames a second by turns, in and out of donuts: by the usual frame's length twice as many changes
  -- had one frame in between where three frames were meant; those left fall on the very frame the rate drops)
  local once, twice = 0, 0
  for seed = 1, 3 do
    fake.reset()
    local g = C.world(H, {miss = 0.1, seed = seed * 7919, config = RIDE})
    fake.enter(g.car)
    g.st.steady = true
    local how, open, nb = C.spins(true), nil, 0
    for i = 1, 1400 do
      g.ft = math.floor(g.T / 1200) % 2 == 0 and 21 or 31
      g.frame(how)
      local b = g.st.blends or {}
      if #b ~= nb then
        if open then
          if open.mixed < 2 then once = once + 1 else twice = twice + 1 end
          open = nil
        end
        local x, p = b[#b], b[#b - 1]
        if p and x.rel ~= p.rel and i > 150 then open = {b = x, mixed = 0} end
      elseif open then
        local w = (g.T - open.b.at) / open.b.dur
        if w > 0.02 and w < 0.98 then open.mixed = open.mixed + 1 end
      end
      nb = #b
    end
  end
  ok(twice >= 15, "the camera changes kind: " .. twice)
  ok(once <= 2, once .. " changes of kind had fewer than two frames in between")
end)

test("weaving at low speed the camera stays steady in the world: it doesn't change kind with every swing", function()
  -- (the rule asked for the camera carried with the car and for the world's axes by turns, 0.4 s each: eight changes
  -- in 3.6 s in his log, each a cut in the picture. Now the nose must come half round while the rule asks for it)
  for name, how in pairs({quick = C.bends(5, 8, 0.85, 12), slower = C.bends(6, 12, 1.0, 15)}) do
    local g = drive({config = RIDE, miss = 0.05}, how)
    local b, changes = g.st.blends, 0
    for i = 2, #b do
      if b[i].rel ~= b[i - 1].rel and b[i].at > 3000 then changes = changes + 1 end
    end
    eq(changes, 0, name .. ": changes of kind")
  end
end)

test("after a frame the view stood still on, it doesn't hurry: what it lost is made up little by little", function()
  -- (his recording of Dec 21, 1:42 AM, backing up with the nose turning a steady 63 degrees a second: the view stood
  -- for a frame, then ran at 93 to 99 for a whole blend. In a slow circle steady in the world's axes, with a tenth
  -- and a quarter of the frames missed, 3.6 % and 8.8 % of the frames ran over 1.15 times the turn before.)
  for _, c in ipairs({{0.1, 2.5}, {0.25, 4}}) do
    local fast, n, off = 0, 0, 0
    for seed = 1, 4 do
      fake.reset()
      local g = C.world(H, {miss = c[1], seed = seed * 7919,
        config = H.with({drift_cam = true, cam_ride_with_car = false})})
      fake.enter(g.car)
      g.st.steady = true
      local how = C.circle(4.77, 5, 0)  -- 60 degrees a second
      for i = 1, 1500 do
        g.frame(how)
        local s, p = g.seen[#g.seen], g.seen[#g.seen - 1]
        if s and p and i > 300 then
          local rate = ((s.yaw - p.yaw + 180) % 360 - 180) / (s.t - p.t) * 1000
          n = n + 1
          if rate > 60 * 1.15 then fast = fast + 1 end
        end
      end
      -- and the view is never left far off: behind the nose by the swing's own lag (24 degrees at this turn), and
      -- by no more than a few degrees on top
      local s = g.seen[#g.seen]
      local nose = math.deg(math.atan(g.st.fwd.y, g.st.fwd.x))
      off = math.max(off, math.abs(((nose - s.yaw) + 180) % 360 - 180))
    end
    ok(fast / n * 100 < c[2], string.format("with %.0f %% of the frames missed: %.1f %% of the frames over " ..
      "1.15 times the turn (under %.1f)", c[1] * 100, fast / n * 100, c[2]))
    ok(off > 15 and off < 34, "the view stays with the swing: " .. off .. " degrees behind the nose")
  end
end)

test("a camera that goes off in the middle of a change of kind leaves nothing of the change for the next camera",
  function()
  -- (what the change had still to ease in was kept, and added to the next camera's aim if that came within 0.4 s)
  fake.reset()
  fake.files["dev.lua"] = H.PEEK
  local g = C.world(H, {config = RIDE, miss = 0.15})
  fake.enter(g.car)
  g.st.steady = true
  local how = C.circle(2.5, 7, 40)
  local function easing()
    fake.event("test:peek", "{}")
    g.frame(how)
    return (H.peeked())
  end
  local found = false
  for _ = 1, 900 do
    if easing() then found = true break end
  end
  ok(found, "a change of kind under way (a donut, once round)")
  fake.phone_open = true
  g.frame(how)
  g.frame(how)
  eq(easing(), false, "the camera off (the phone): nothing left to ease in")
  fake.phone_open = false
end)
