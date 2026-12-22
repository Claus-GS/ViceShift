-- A closer stand-in for the game's cameras, for judging how smooth the drift camera is (tests/test_smooth.lua).
--
-- What it models, from recordings of GTA VI 1.0.2.1 under VODKA (docs/HOW-IT-WORKS.md, "What the recordings show"):
--   * the mod runs once a game frame, and frames take about 23 ms, a little unevenly;
--   * vh.ticks() only moves in steps of 15.6 ms (Windows' clock), so a frame looks 15, 16, 31 or 32 ms long to it;
--   * SET_CAM_ACTIVE_WITH_INTERP blends in a straight line (no easing) over its time on the game's own clock, from
--     the place of the camera it is told to blend from. Asked before the last blend has ended, the view jumps to
--     that blend's end first; asked after, the view has stood still meanwhile;
--   * a camera attached in the car's own axes is carried round with the body's pitch and roll too.
-- It keeps what the view does every frame: its direction to the car, its height above it and its distance.
local C = {}

local function wrapDeg(a) return (a + 180) % 360 - 180 end

-- H: tests/support/sim.lua. opts: the sim's, and frame (ms, 23.4), jitter (0.04: each frame up to 4 % off),
-- quantum (ms the mod's clock steps in, 15.625; 0: exact), skip (the chance a frame takes twice as long, 0.01),
-- wander (0: the frame time drifts up and down by this share every 4.4 s), noFrameTime (GET_FRAME_TIME gives 0),
-- frameTimeScale (1: GET_FRAME_TIME is this many times the truth), miss (0: the chance that the game draws a frame
-- without running the mod: its frame counter and timer go on, a blend goes on, and GET_FRAME_TIME on the next tick
-- is only the last frame's), noTimer (vh.game_time isn't there).
function C.world(H, opts)
  opts = opts or {}
  local w = H.sim(opts)
  local st, car, N = w.st, w.car, fake.natives
  local g = {w = w, st = st, car = car, T = 0, frames = 5000, ft = opts.frame or 23.4, jitter = opts.jitter or 0.04,
    quantum = opts.quantum or 15.625, skip = opts.skip or 0.01, lastFt = opts.frame or 23.4, seen = {}, interp = nil,
    seed = opts.seed or 12345, aim = {}}
  st.pitch, st.roll = 0, 0
  local function rnd()  -- the same numbers every run
    g.seed = (g.seed * 1103515245 + 12345) % 2147483648
    return g.seed / 2147483648
  end
  g.rnd = rnd
  N["MISC::GET_FRAME_TIME"] = function()
    return opts.noFrameTime and 0 or g.lastFt / 1000 * (opts.frameTimeScale or 1)
  end
  N["MISC::GET_FRAME_COUNT"] = function() return g.frames end
  N["MISC::GET_GAME_TIMER"] = function() return math.floor(g.T) end
  N["CAM::POINT_CAM_AT_ENTITY"] = function(c, _, off) g.aim[c] = off.z end
  -- where a camera is: its offset in the world's axes, or in the car's, pitch and roll included
  local function place(cam)
    local o = st.camOffs[cam]
    if not o then return nil end
    if st.camRel[cam] == false then return {x = car.pos.x + o.x, y = car.pos.y + o.y, z = car.pos.z + o.z} end
    local f, p, r = st.fwd, st.pitch, st.roll
    local x1, z1 = o.x * math.cos(r) + o.z * math.sin(r), -o.x * math.sin(r) + o.z * math.cos(r)
    local y2, z2 = o.y * math.cos(p) - z1 * math.sin(p), o.y * math.sin(p) + z1 * math.cos(p)
    return {x = car.pos.x + x1 * f.y + y2 * f.x, y = car.pos.y - x1 * f.x + y2 * f.y, z = car.pos.z + z2}
  end
  g.place = place
  -- a world point in the car's own axes, pitch and roll included (the other way round from place); opts.noLevel:
  -- the game doesn't give it
  N["ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS"] = function(_, at)
    if opts.noLevel then return nil end
    local f, p, r = st.fwd, st.pitch, st.roll
    local dx, dy, z2 = at.x - car.pos.x, at.y - car.pos.y, at.z - car.pos.z
    local x1, y2 = dx * f.y - dy * f.x, dx * f.x + dy * f.y
    local oy, z1 = y2 * math.cos(p) + z2 * math.sin(p), -y2 * math.sin(p) + z2 * math.cos(p)
    return {x = x1 * math.cos(r) - z1 * math.sin(r), y = oy, z = x1 * math.sin(r) + z1 * math.cos(r)}
  end
  local function shown()  -- where the view is this frame
    local i = g.interp
    if i then
      local t = (g.T - i.t0) / i.dur
      if t < 1 then
        local a, b = place(i.from), place(i.to)
        if a and b then
          return {x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t},
            (g.aim[i.from] or 0.7) + ((g.aim[i.to] or 0.7) - (g.aim[i.from] or 0.7)) * t
        end
      end
    end
    return st.active and place(st.active), st.active and g.aim[st.active] or 0.7
  end
  -- the frame each camera was last attached on (a blend's "fresh": its camera was attached on the blend's own frame;
  -- its "age": how many frames before)
  g.attachedOn = {}
  local attach = N["CAM::ATTACH_CAM_TO_ENTITY"]
  N["CAM::ATTACH_CAM_TO_ENTITY"] = function(c, ...)
    g.attachedOn[c] = g.frames
    -- st.touchedLeft: a camera moved within two frames of the view going over from it in a frame (the game may
    -- still have it in the picture)
    if g.left and g.left.cam == c and g.frames - g.left.frame <= 2 then st.touchedLeft = (st.touchedLeft or 0) + 1 end
    return attach(c, ...)
  end
  N["CAM::SET_CAM_ACTIVE_WITH_INTERP"] = function(to, from, dur)
    st.active, st.interps = to, (st.interps or 0) + 1
    if dur < 2.5 * g.ft and g.T > 3000 then g.left = {cam = from, frame = g.frames} end  -- (once it runs)
    g.interp = {to = to, from = from, t0 = g.T, dur = dur}
    st.blends = st.blends or {}
    st.blends[#st.blends + 1] = {at = g.T, dur = dur, frame = g.frames, missed = g.missedNow or 0,
      rel = st.camRel[to] ~= false, fresh = g.attachedOn[to] == g.frames,
      age = g.frames - (g.attachedOn[to] or g.frames)}
    if st.rendering and st.rendering ~= 99 then st.rendering = to end
  end
  N["CAM::SET_CAM_ACTIVE"] = function(c, on)
    if on then
      st.active, g.interp = c, nil
      if st.rendering and st.rendering ~= 99 then st.rendering, st.cuts = c, (st.cuts or 0) + 1 end
    end
  end
  N["CAM::IS_CAM_INTERPOLATING"] = function(c)
    local i = g.interp
    return i ~= nil and (c == i.to or c == i.from) and g.T < i.t0 + i.dur
  end
  N["CAM::GET_FINAL_RENDERED_CAM_COORD"] = function() return g.last or {x = 0, y = 0, z = 0} end
  N["CAM::GET_FINAL_RENDERED_CAM_ROT"] = function() return g.lastRot or {x = 0, y = 0, z = 0} end  -- (radians here)
  N["ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND"] = function() return st.ride or 0.45 end
  N["ENTITY::GET_ENTITY_ROTATION"] = function() return {x = st.pitch, y = st.roll, z = 0} end

  -- One game frame: DRIVE(g, seconds) moves the car (car.pos, st.fwd, st.speed, st.travel, st.pitch, st.roll), the
  -- mod runs, then the game draws.
  function g.frame(drive, throttle)
    local ft = g.ft * (1 + (rnd() * 2 - 1) * g.jitter) * (1 + (opts.wander or 0) * math.sin(g.T / 700))
    if rnd() < g.skip then ft = ft * 2 end
    -- g.hitch = {real = ms, game = ms}: the next frame takes REAL ms, of which the game's frame time and timer show
    -- only GAME (the game caps a long frame's time)
    if g.hitch then
      ft, g.lag, g.hitch = g.hitch.game, (g.lag or 0) + g.hitch.real - g.hitch.game, nil
    end
    -- g.slow = 0.1: slow motion. The frame takes as long as ever, the game's time (its frame time, its timer, its
    -- blends and the car) goes on by that share of it
    if g.slow then
      g.lag = (g.lag or 0) + ft * (1 - g.slow)
      ft = ft * g.slow
    end
    g.T, g.lastFt, g.frames = g.T + ft, ft, g.frames + 1
    if drive then drive(g, ft / 1000) end
    fake.game_time = not opts.noTimer and math.floor(g.T) or nil
    if (opts.miss or 0) > 0 and rnd() < opts.miss then
      g.missed, g.missedAll = (g.missed or 0) + 1, (g.missedAll or 0) + 1  -- drawn without the mod being run
    else
      local real = g.T + (g.lag or 0)
      local now = g.quantum > 0 and math.floor(math.floor(real / g.quantum) * g.quantum) or math.floor(real + 0.5)
      fake.frame_ms = math.max(0, now - fake.now)
      local pad = fake.pad_state or {}
      pad.rt, pad.lt = throttle or 0.6, 0
      fake.pad_state = pad
      g.missedNow, g.missed = g.missed or 0, 0
      fake.frame(1)
    end
    local at, aimZ = shown()
    if at and st.rendering and st.rendering ~= 99 then
      local dx, dy = car.pos.x - at.x, car.pos.y - at.y
      local d = math.sqrt(dx * dx + dy * dy)
      g.seen[#g.seen + 1] = {t = g.T, yaw = math.deg(math.atan(dy, dx)), h = at.z - car.pos.z, d = d,
        x = at.x - car.pos.x, y = at.y - car.pos.y,
        tilt = math.deg(math.atan(at.z - car.pos.z - aimZ, d)), frame = g.frames}
      g.last = at
      g.lastRot = {x = -math.atan(at.z - car.pos.z - aimZ, d), y = 0, z = math.atan(dy, dx)}
    end
  end

  -- How uneven the view's turning is over the frames FROM..TO (of g.seen): each frame's turn for the time it took
  -- against the middle of the seven round it, as a share of that; counted only where the view turns at least MIN
  -- degrees a frame.
  -- Returns the worst, the 95th percentile, how many frames counted, the mean turn a frame, and the rms.
  function g.uneven(from, to, min)
    local s, out, sum, sq = g.seen, {}, 0, 0
    from, to, min = math.max(from or 5, 5), math.min(to or #s - 4, #s - 4), min or 0.3
    local function turn(k) return wrapDeg(s[k].yaw - s[k - 1].yaw) / math.max(1, s[k].t - s[k - 1].t) * g.ft end
    for k = from, to do
      local near = {}
      for j = k - 3, k + 3 do near[#near + 1] = turn(j) end
      table.sort(near)
      local mid = near[4]
      if math.abs(mid) >= min then
        out[#out + 1] = math.abs(turn(k) - mid) / math.abs(mid)
        sum, sq = sum + math.abs(mid), sq + out[#out] ^ 2
      end
    end
    table.sort(out)
    if #out == 0 then return 0, 0, 0, 0, 0 end
    return out[#out], out[math.max(1, math.floor(#out * 0.95))], #out, sum / #out, math.sqrt(sq / #out)
  end

  -- How much the view's height above the car and its tilt shake over FROM..TO: the rms of each less its average
  -- over the nine frames round it (metres, degrees).
  function g.shake(from, to)
    local s = g.seen
    from, to = math.max(from or 5, 5), math.min(to or #s - 4, #s - 4)
    local zh, zt, n = 0, 0, 0
    for k = from, to do
      local mh, mt = 0, 0
      for j = k - 4, k + 4 do mh, mt = mh + s[j].h / 9, mt + s[j].tilt / 9 end
      zh, zt, n = zh + (s[k].h - mh) ^ 2, zt + (s[k].tilt - mt) ^ 2, n + 1
    end
    if n == 0 then return 0, 0 end
    return math.sqrt(zh / n), math.sqrt(zt / n)
  end
  -- How far the view's height above the car wanders over FROM..TO, slow leaning included: its standard deviation (m).
  function g.sway(from, to)
    local s = g.seen
    from, to = math.max(from or 5, 5), math.min(to or #s, #s)
    local m, v = 0, 0
    for k = from, to do m = m + s[k].h / (to - from + 1) end
    for k = from, to do v = v + (s[k].h - m) ^ 2 / (to - from + 1) end
    return math.sqrt(v)
  end
  return g
end

-- Drives: each returns a function(g, dt) for g.frame.

-- Round a circle of RADIUS at SPEED (m/s), the nose turned SLIDE degrees into the turn (a donut, a long drift).
function C.circle(radius, speed, slide)
  local a = 0
  return function(g, dt)
    local st, car = g.st, g.car
    a = a + speed / radius * dt
    local tx, ty = -math.sin(a), math.cos(a)  -- the travel direction, turning left
    car.pos.x, car.pos.y = radius * math.cos(a), radius * math.sin(a)
    local n = math.atan(ty, tx) + math.rad(slide or 0)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- Along a gently weaving road at SPEED, the tail swinging SLIDE degrees left then right every PERIOD seconds.
function C.weave(speed, slide, period)
  local t, heading = 0, math.pi / 2
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    heading = heading + math.rad(6) * math.cos(t * 2 * math.pi / (period * 2.3)) * dt
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    local n = heading + math.rad(slide) * math.sin(t * 2 * math.pi / period)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- Through S-bends at SPEED: the road swings BEND degrees left then right every PERIOD seconds, the car's nose
-- SLIDE degrees further into each bend.
function C.bends(speed, bend, period, slide)
  local t = 0
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local heading = math.pi / 2 + math.rad(bend) * math.sin(t * 2 * math.pi / period)
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    local n = heading + math.rad(slide or 0) * math.cos(t * 2 * math.pi / period)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- Eight seconds, then the same to the other side: a slow corner (two seconds; with CORNER it goes on turning), a
-- second straight (or still turning), a kick into a drift round an arc at speed, three seconds of it, a second for
-- the car to straighten and slow, a second straight.
function C.kick(corner)
  local t, heading = 0, math.pi / 2
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local u = t % 16
    local side = u < 8 and 1 or -1
    u = u % 8
    local function ramp(a, b)
      local x = math.max(0, math.min(1, (u - a) / (b - a)))
      return x * x * (3 - 2 * x)
    end
    local speed, turn, slide
    if u < 2 then
      speed, turn, slide = 5, 28 * ramp(0, 0.4) * (corner and 1 or (1 - ramp(1.6, 2))), 0
    elseif u < 3 then
      speed, turn, slide = 5, corner and 28 or 0, 0
    elseif u < 6 then
      local k = ramp(3, 3.7)
      speed, turn, slide = 5 + 9 * k, 22 * k, 30 * k
    elseif u < 7 then
      local k = 1 - ramp(6, 7)
      speed, turn, slide = 5 + 9 * k, 22 * k, 30 * k
    else
      speed, turn, slide = 5, 0, 0
    end
    heading = heading + side * math.rad(turn) * dt
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    local n = heading + side * math.rad(slide)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- A car park: a donut for six seconds (two rounds and a half, at 150 degrees a second: slower than HAND.SPIN it is
-- a slow circle, and no camera changes for it), out of it the other way into a slide (FLICK; or just straightening
-- up), straight again; nine seconds, then the same to the other side. The camera is carried with the car in each
-- donut once it has come once round, and steady in the world between.
function C.spins(flick)
  local t, heading = 0, math.pi / 2
  local function ss(x)
    x = math.max(0, math.min(1, x))
    return x * x * (3 - 2 * x)
  end
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local u = t % 9
    local side = math.floor(t / 9) % 2 == 0 and 1 or -1
    local speed, turn, slide
    if u < 6.2 then
      local k = ss(u / 0.6)
      speed, turn, slide = 5 + 2 * k, 150 * k, 40 * k
    elseif u < 7 then
      local k = ss((u - 6.2) / 0.8)
      if flick then
        speed, turn, slide = 7 + 4 * k, 150 - 175 * k, 40 - 70 * k
      else
        speed, turn, slide = 7 - k, 150 * (1 - k), 40 * (1 - k)
      end
    elseif u < 8 and flick then
      local k = 1 - ss(u - 7)
      speed, turn, slide = 6 + 5 * k, -25 * k, -30 * k
    else
      speed, turn, slide = 6, 0, 0
    end
    heading = heading + side * math.rad(turn) * dt
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    local n = heading + side * math.rad(slide)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- Corners with straights between, left then right: each turns at RATE degrees a second for LEN seconds at SPEED, the
-- car going where it points.
function C.corners(rate, len, speed)
  local t, heading = 0, math.pi / 2
  local function ss(x)
    x = math.max(0, math.min(1, x))
    return x * x * (3 - 2 * x)
  end
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local u = t % (len + 2.5)
    local side = math.floor(t / (len + 2.5)) % 2 == 0 and 1 or -1
    local turn = rate * ss(u / 0.4) * (1 - ss((u - len + 0.4) / 0.4)) * side
    heading = heading + math.rad(turn) * dt
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    st.fwd, st.travel = {x = tx, y = ty}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
  end
end

-- A hard turn-in at low speed, left then right, every five seconds: within RAMP seconds the car turns at RATE degrees
-- a second with its tail SLIDE degrees out, for a good second and a half (his recording of Dec 20, 7:54 PM: about
-- 5 m/s, the nose turning 90 to 125 degrees a second). g.u: seconds since the last one began.
function C.turnin(speed, rate, slide, ramp)
  local t, heading = 0, math.pi / 2
  local function ss(x)
    x = math.max(0, math.min(1, x))
    return x * x * (3 - 2 * x)
  end
  return function(g, dt)
    local st, car = g.st, g.car
    t = t + dt
    local u = t % 5
    local side = math.floor(t / 5) % 2 == 0 and 1 or -1
    local k = ss(u / ramp) * (1 - ss((u - 1.6) / 0.5))
    heading = heading + side * math.rad(rate * k) * dt
    local tx, ty = math.cos(heading), math.sin(heading)
    car.pos.x, car.pos.y = car.pos.x + tx * speed * dt, car.pos.y + ty * speed * dt
    local n = heading + side * math.rad(slide * k)
    st.fwd, st.travel = {x = math.cos(n), y = math.sin(n)}, {x = tx, y = ty}
    st.speed, st.lateral = speed, 0
    g.u = u
  end
end

-- The body's pitch and roll on top of a drive: a slow lean of LEAN degrees and a quick shake of SHAKE degrees (a
-- stiff, low car shakes more). The shake is drawn from its own numbers, so that two runs lean and shake alike
-- whatever else they do.
function C.body(drive, lean, shake)
  local t, seed = 0, 4711
  local function rnd()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
  end
  return function(g, dt)
    drive(g, dt)
    t = t + dt
    g.st.pitch = math.rad(lean) * math.sin(t * 2.1) + math.rad(shake) * (rnd() * 2 - 1)
    g.st.roll = math.rad(lean) * math.cos(t * 1.3) + math.rad(shake) * (rnd() * 2 - 1)
  end
end

-- A drive on a hillside: the ground rises GX for each metre east and GY for each metre north. The car's height
-- follows the ground, and so does the way its body stands on it (nose up facing uphill).
function C.hill(drive, gx, gy)
  return function(g, dt)
    drive(g, dt)
    local st, car = g.st, g.car
    car.pos.z = gx * car.pos.x + gy * car.pos.y
    local f = st.fwd
    st.pitch = math.atan(gx * f.x + gy * f.y)
    st.roll = -math.atan(gx * f.y - gy * f.x)
  end
end

return C
