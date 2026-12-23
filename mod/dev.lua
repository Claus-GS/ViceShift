-- Vice Shift's Developer page: the drift camera's inner numbers, to try live while you drive.
-- This file sits beside main.lua (mods\scripts\vice-shift\dev.lua), and the menu has a "Developer >" row above
-- Close that opens the page. Every slider changes the drift camera at once. Your values are kept (vh.store "dev")
-- until "Back to built-in". Nothing here is needed to play: take the file out and the row is gone, the mod as built.
-- Found numbers that feel better? Tell us: they may become the built-in ones.
-- main.lua runs this file with HAND (the mod's tuning table), S (its state), cfg (the settings) and vh, and takes
-- back the table at the end: page (the rows), keep and back (for the pad's closing combo).

local D = math.rad
local ROWS = {  -- {HAND key, label, min, max, step, shown in degrees}
  {"BLEND_MS", "Blend length (ms)", 60, 400, 10},
  {"BLEND_ARC", "Blend most turn (deg)", 4, 40, 1, true},
  {"BLEND_FULL", "Full length from (deg/s)", 5, 90, 5, true},
  {"EASE_AIM", "Aim ease (1/s)", 1, 20, 0.5},
  {"NOSE_LAG", "Nose lag (s)", 0, 0.3, 0.01},
  {"DEAD", "Dead point (deg)", 0, 20, 0.5, true},
  {"DEAD_IN", "Dead point catch-up (s)", 0.1, 2, 0.05},
  {"DEAD_STILL", "Settle before rest (s)", 0.1, 2, 0.05},
  {"OFF_S", "No-hurry make-up (s)", 0.1, 2, 0.05},
  {"OFF_MAX", "No-hurry most (deg)", 0, 30, 1, true},
  {"CUT_REST", "Frames after a look's cut", 1, 6, 1},
  {"LOOK_RATE", "Stick look speed (deg/s)", 50, 600, 10, true},
}

-- What each row is for, in a few words: shown at the page's foot for the row the cursor is on (HAND.tip).
local TIPS = {
  {"Blend length", "How long one camera move takes"},
  {"Blend most turn", "The most the view turns in one move"},
  {"Full length from", "Full-length moves once the view turns this fast"},
  {"Aim ease", "How quickly the aim settles. Lower is softer"},
  {"Nose lag", "Makes up for the turn reading running late"},
  {"Dead point catch-up", "How long the view takes to catch up again"},
  {"Dead point", "The view rests until its aim is this far off"},
  {"Settle before rest", "How long the car must be calm before it rests"},
  {"No-hurry make-up", "How slowly a small lateness is made up"},
  {"No-hurry most", "A bigger lateness than this is made up at once"},
  {"Frames after a look's cut", "Frames a camera rests after a look's cut"},
  {"Stick look speed", "How fast the right stick turns the view"},
  {"Look back when reversing", "The view turns behind as you back up"},
  {"Classic chase cam", "The older two-camera chase cam, as it was"},
  {"Game's own gearbox", "The car's real gears. Can cost frame rate"},
  {"Back to built-in", "Every value on this page back as built"},
  {"Main menu", "Back to the main page"},
  {"Close", "Closes the menu"},
}

local built = {}
for _, r in ipairs(ROWS) do built[r[1]] = HAND[r[1]] end

local function shown(r) return r[6] and math.deg(HAND[r[1]]) or HAND[r[1]] end
local function set(r, v)
  if r[6] then v = D(v) end
  if math.type(built[r[1]]) == "integer" and r[5] % 1 == 0 then v = math.floor(v + 0.5) end
  HAND[r[1]] = v
end

-- the player's values, kept from the last time
local kept = vh.store.get("dev", {})
if type(kept) == "table" then
  for _, r in ipairs(ROWS) do
    local v = kept[r[1]]
    if type(v) == "number" and v >= r[3] and v <= r[4] then set(r, v) end
  end
end
-- The view behind when reversing (HAND.AUTO_BACK). Off in the build: after a crash, backing out could twitch the
-- view. A switch here to try it again: it is kept like the sliders.
if type(kept) == "table" and kept.AUTO_BACK == true then HAND.AUTO_BACK = true end
-- The classic chase cam: the two blended script cameras, the camera as it was before the plugin placed the game's
-- own on every frame drawn (HAND.one). His word (Dec 23, 2:44 AM): "put the old camera in the developers ... find a
-- name to call for the old camera ... and make the frame by frame the main camera". Off in the build: the main
-- camera is the one worked out frame by frame. Ticked here, the classic one is used: to compare the two, or if the
-- main one misbehaves. Kept like the sliders. (Under a name of its own: the switches of the two builds before,
-- kept as ONE_OFF and FRAME_OFF, aren't carried over, so the main camera is the main one after an update.)
if type(kept) == "table" and kept.CLASSIC == true and HAND.ONE then HAND.ONE.off = true end
local function save()
  local t = {}
  for _, r in ipairs(ROWS) do
    if HAND[r[1]] ~= built[r[1]] then t[r[1]] = shown(r) end
  end
  if HAND.AUTO_BACK == true then t.AUTO_BACK = true end
  if HAND.ONE and HAND.ONE.off == true then t.CLASSIC = true end
  vh.store.set("dev", t)
end

local DEV = {}
-- What the sliders hold now, and putting that back. The menu's pad combo (R1 + D-pad right) closes the menu with an
-- arrow that also moves the slider under the cursor a step up: main.lua notes the values as the arrow goes down and
-- puts them back as the menu closes (found Dec 22: a slider went up a step with every such closing).
function DEV.keep()
  local t = {}
  for _, r in ipairs(ROWS) do t[r[1]] = HAND[r[1]] end
  return t
end
function DEV.back(t)
  local moved = false
  for _, r in ipairs(ROWS) do
    local v = t[r[1]]
    if v ~= nil and HAND[r[1]] ~= v then
      vh.log(string.format("Vice Shift dev: %s put back to %s (moved by the menu's combo)", r[1], tostring(r[6] and
        math.deg(v) or v)))
      HAND[r[1]], moved = v, true
    end
  end
  if moved then save() end
end
-- >>> dev (the developer's own measuring: cut from the release, like main.lua's blocks between these marks)
-- A measuring tool, to be taken out again once the question is answered (his word, Dec 22, 1:44 AM: "the game's
-- own gearbox definitely affects performance ... that has to be looked into"; 1:55 AM: "Is it gonna be removed
-- after?" Yes). Every ten seconds of driving, a line in ViceHook.log: the game's frame rate, its longest frame, how
-- many frames ran long (over one and a half of the usual), how many frames the mod was run on, the mod's own time a
-- frame, and which gearbox was in use. Read-only: it sums the frame clock's numbers and changes nothing.
local function fresh()
  return {ms = 0, frames = 0, ticks = 0, long = 0, speed = 0, native = 0, ft = {}, view = {},
          word = {ms = 0, n = 0}, after = {ms = 0, n = 0}, rest = {ms = 0, n = 0}}
end
local P = fresh()
-- The plugin's own time (his report, Dec 23, 2:49 AM: "with the frame by frame chase cam, I lose about 20 FPS"; his
-- log: 35 frames a second against 49 on the two cameras, the mod's own time the same). Asked for once a second, and
-- ViceShift.asi says once a second what its work took ("viceshift:spent", microseconds: the one camera's frame, its
-- script's tick, its guarded reads of the game's memory through ViceHook, its quick questions to Windows about a
-- page, and how often the game set a field of view). Summed here for the ten seconds' line, which also says which
-- camera showed.
local function plugin() return {cam = 0, camN = 0, camMost = 0, tick = 0, tickN = 0, tickMost = 0, guard = 0,
                                guardN = 0, guardMost = 0, quick = 0, quickN = 0, quickMost = 0, lensN = 0} end
local Q, askedAt = plugin(), 0
vh.on("viceshift:spent", function(_, v)
  if type(v) ~= "table" then return end
  for _, k in ipairs({"cam", "tick", "guard", "quick"}) do
    local n = tonumber(v[k .. "N"]) or 0
    Q[k], Q[k .. "N"] = Q[k] + (tonumber(v[k]) or 0) * n, Q[k .. "N"] + n
    Q[k .. "Most"] = math.max(Q[k .. "Most"], tonumber(v[k .. "Most"]) or 0)
  end
  Q.lensN = Q.lensN + (tonumber(v.lensN) or 0)
end)
local wordAt, wordTick  -- the plugin's last word about the game's gearbox, and whether this tick is the one after it
function DEV.frame()
  local ms = (S.camDt or 0) * 1000
  if ms <= 0 or S.paused then return end
  local clock = vh.ticks()
  if clock - askedAt >= 1000 then
    askedAt = clock
    vh.emit("viceshift:meter", {on = 1})
  end
  P.ms, P.frames, P.ticks = P.ms + ms, P.frames + (S.tickFrames or 1), P.ticks + 1
  local view = S.one and "frame by frame" or ((S.cam or S.ring) and "two cameras") or
    (HAND.IN.ok and HAND.IN.first and "in-car") or "the game's own"
  P.view[view] = (P.view[view] or 0) + 1
  local ft = S.frameTime
  if ft then
    P.ft[#P.ft + 1] = ft
    if ft > S.frameMs * 1.5 then P.long = P.long + 1 end
    -- The plugin looks the gearbox up and says what it found ten times a second. Are the frames it does that in the
    -- longer ones? The frame time read on the tick its word is first seen, on the tick after, and on all the others.
    local at = HAND.NATIVE.at
    local b = P.rest
    if at and at ~= wordAt then
      wordAt, wordTick, b = at, true, P.word
    elseif wordTick then
      wordTick, b = false, P.after
    end
    b.ms, b.n = b.ms + ft, b.n + 1
  end
  P.speed = P.speed + (S.speed or 0)
  if HAND.NATIVE.live then P.native = P.native + 1 end
  if P.ms < 10000 then return end
  local avg, most = 0, 0
  if vh.perf then avg, most = vh.perf() end
  local which = P.native == P.ticks and "the game's own gearbox" or
                (P.native == 0 and "the mod's gears" or "both gearboxes in turn")
  table.sort(P.ft)
  local function q(p) return P.ft[math.max(1, math.ceil(#P.ft * p))] or 0 end
  local function mean(b) return b.n > 0 and b.ms / b.n or 0 end
  vh.log(string.format("Vice Shift dev: perf, %s: %.1f fps (frames of %.1f ms; half under %.1f, 95 %% under %.1f, " ..
    "99 %% under %.1f, the longest %.1f, %d long), the mod ran on %d of %d frames and took %.2f ms a frame, " ..
    "%.2f at most; %.0f km/h on average, gear %d; frames with the gearbox's word %.1f ms, the next %.1f ms, " ..
    "the rest %.1f ms (%d words)", which, P.frames / P.ms * 1000, P.ms / P.frames, q(0.5), q(0.95), q(0.99), q(1),
    P.long, P.ticks, P.frames, avg or 0, most or 0, P.speed / P.ticks * 3.6, S.gear or 0, mean(P.word),
    mean(P.after), mean(P.rest), P.word.n))
  -- where the mod's own time went (HAND.lap in main.lua sums each part): the shares, the largest first
  local L = HAND.LAPS
  if L and L.sum then
    local names, all = {}, 0
    for k, v in pairs(L.sum) do names[#names + 1] = k all = all + v end
    if all > 0 then
      table.sort(names, function(a, b) return L.sum[a] > L.sum[b] end)
      for i, k in ipairs(names) do names[i] = string.format("%s %.0f %%", k, L.sum[k] / all * 100) end
      vh.log(string.format("Vice Shift dev: perf, the mod's time by part (%.0f ms clocked in %d frames): %s",
        all * 1000, P.ticks, table.concat(names, ", ")))
    end
    L.sum = {}
  end
  local views = {}
  for k, n in pairs(P.view) do views[#views + 1] = string.format("%s %.0f %%", k, n / P.ticks * 100) end
  table.sort(views)
  local function per(k) return Q[k .. "N"] > 0 and Q[k] / Q[k .. "N"] or 0 end
  vh.log(string.format("Vice Shift dev: perf, the plugin, camera %s: its camera work %.2f us a call (%.0f at most, " ..
    "%d calls), its script %.2f us a tick (%.0f at most, %d ticks), %d quick page checks of %.2f us (%.1f at most), " ..
    "%d guarded reads of %.0f us (%.0f at most), the game set a field of view %d times", table.concat(views, ", "),
    per("cam"), Q.camMost, Q.camN, per("tick"), Q.tickMost, Q.tickN, Q.quickN, per("quick"), Q.quickMost, Q.guardN,
    per("guard"), Q.guardMost, Q.lensN))
  Q = plugin()
  P = fresh()
end
-- <<< dev

function DEV.page()
  vh.ui.label("DEVELOPER: the drift camera's numbers", 0xFFD45AFF)
  for _, r in ipairs(ROWS) do
    local was = shown(r)
    local got = vh.ui.slider(r[2], was + 0.0, r[3], r[4], r[5])
    if math.abs(got - was) > r[5] * 0.01 then
      set(r, got)
      save()
      vh.log(string.format("Vice Shift dev: %s %s -> %s", r[1], tostring(was), tostring(shown(r))))
    end
  end
  local back = vh.ui.checkbox("Look back when reversing", HAND.AUTO_BACK == true)
  if back ~= (HAND.AUTO_BACK == true) then
    HAND.AUTO_BACK = back
    if not back then S.autoBack, S.backSince = false, nil end
    save()
    vh.log("Vice Shift dev: the view behind when reversing is " .. (back and "on" or "off"))
  end
  if HAND.ONE then
    local classic = vh.ui.checkbox("Classic chase cam", HAND.ONE.off == true)
    if classic ~= (HAND.ONE.off == true) then
      HAND.ONE.off = classic or nil
      if not classic then HAND.ONE.bad = nil end  -- (the main camera is tried again)
      save()
      vh.log("Vice Shift dev: the chase cam is " .. (classic and "the classic one, two blended cameras" or
        "the main one, worked out frame by frame by the plugin"))
    end
  end
  if HAND.nativeGearsRow then HAND.nativeGearsRow() end
  vh.ui.separator()
  local ms = S.frameMs or 0
  vh.ui.label(string.format("Frame %.1f ms (%.0f fps), %d km/h", ms, ms > 0 and 1000 / ms or 0,
    math.floor((S.speed or 0) * 3.6 + 0.5)), 0xE8BFD4FF)
  -- which chase cam is in use, and why it is the classic one when that wasn't asked for (the plugin in the game's
  -- memory is the one from before an install until the game is started again)
  local O, info = HAND.ONE or {}, S.pluginInfo
  local why = not O.off and cfg.cam_one ~= false and ((info == nil and "the main one needs ViceShift.asi") or
    (info.rule ~= true and "restart the game for the main one") or
    (O.bad and "the main one stopped, the log says why")) or nil
  if S.one or (HAND.oneOk and HAND.oneOk()) then
    vh.ui.label("Camera: frame by frame (the main one)", 0xE8BFD4FF)
  elseif why then
    vh.ui.label("Camera: classic (" .. why .. ")", 0xFFB000FF)
  else
    vh.ui.label(string.format("Camera: classic, %s, last change: %s", S.carFrame and "with the car" or
      "steady in the world", tostring(S.kindWhy or "none")), 0xE8BFD4FF)
  end
  vh.ui.separator()
  -- the game's own gearbox (its switch is on the menu's main page now): what the plugin says of it
  local N = HAND.NATIVE or {}
  if cfg.native_gears then
    vh.ui.label(N.ok and string.format("Game's gearbox: %d gears, the game is in %s", N.count or 0, tostring(N.gear)) or
      "Game's gearbox: not in use yet (ViceHook.log says why)", N.ok and 0x7DF5B0FF or 0xFFB000FF)
  end
  if vh.ui.button("Back to built-in") then
    for _, r in ipairs(ROWS) do HAND[r[1]] = built[r[1]] end
    HAND.AUTO_BACK, S.autoBack, S.backSince = false, false, nil
    if HAND.ONE then HAND.ONE.off, HAND.ONE.bad = nil, nil end
    vh.store.set("dev", {})
    vh.log("Vice Shift dev: back to the built-in values")
  end
  if vh.ui.button("Main menu") then
    if HAND.menuBack then HAND.menuBack() else S.devPage, S.menuTop = false, true end
  end
  if vh.ui.button("Close") then S.closeMenu = true end
  if HAND.tip then HAND.tip(TIPS) end
end
return DEV
