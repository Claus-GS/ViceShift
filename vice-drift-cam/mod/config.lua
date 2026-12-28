-- Vice Drift Cam: starting values. The in-game menu (F12, or R1 + D-pad right held) changes the cameras' settings too,
-- and what you change there is kept on top of this file. Save this file while the game runs and the mod reloads.
-- Leave a line out to get its default.
return {
  camera = "chase",          -- the camera to start with: "game", "chase" or "inside"

  -- Changing it
  dpad_up = true,            -- D-pad up held for about half a second while driving: the next camera. A tap is still
                             -- the game's (the phone), as you let go. false: D-pad up is all the game's
  key_next = "F11",          -- a key for the same, "" for none
  key_menu = "F12",          -- the menu, "" for none
  pad_menu = "rb+right",     -- the menu on the pad: held together for half a second. Buttons with + between them (a, b,
                             -- x, y, lb, rb, ls, rs, up, down, left, right), or "" for none

  -- The drift chase camera
  cam_swing = 0.9,           -- 0 = always behind the nose, 1 = always behind where the car is going
  cam_lag = 5.0,             -- how quickly it swings round (1 lazy to 12 tight)
  cam_distance = 5.5,        -- metres behind (2.5 to 12)
  cam_height = 1.6,          -- metres up (0.5 to 4), kept the same above the road on low and high cars
  cam_fov = 62.0,            -- field of view (40 to 100)
  cam_follow_road = true,    -- on a hill the camera keeps its height over the road (false: level in the world)
  cam_reverse = true,        -- backing up from a stop with the brake held, the view swings round to where the car
                             -- goes. false: it stays behind the nose; R3 looks back

  -- The in-car view: the game's own first person while you drive a car, with your head leaning and looking into the
  -- slide as Assetto Corsa's NeckFX does. The options are NeckFX's, and so are their values here
  neck_slide = true,         -- slide following: the head turns to where the car slides
  neck_slide_amount = 0.5,   -- how far (0.1 to 1)
  neck_track = true,         -- track following: it turns into the bend you are on
  neck_track_amount = 0.7,   -- how far (0.3 to 1)
  neck_track_distance = 20,  -- how many metres ahead it looks (10 to 40)
  neck_steering = 0.7,       -- steering following: with the front wheels (0 to 2), when track following is off
  neck_lean = 1,             -- how far the head is pushed sideways in a corner (0 to 2; 1 is NeckFX's own)
  neck_tilt = 1,             -- how much the view tilts with that lean (0 to 2)
  neck_push = 1,             -- how far the head goes forward and back under braking and power (0 to 2)
  neck_bumps = 1,            -- how much the head bobs over bumps (0 to 2)
  neck_seat_height = 0,      -- the head higher (+) or lower (-) than the game's seat view, metres (-0.15 to 0.15)
  neck_seat_forward = 0,     -- the head forward (+) or back (-), metres (-0.2 to 0.3)
  neck_slide_speed = 1,      -- how fast the view follows a slide (0.25 to 4; 1 is NeckFX's own pace)
  neck_slide_from = 1,       -- how much slide before the view turns (0 to 2; 1 is NeckFX's own, 0 is at once)
  neck_track_speed = 1,      -- how fast it turns into a bend (0.25 to 4)
  neck_steer_speed = 1,      -- how fast it follows the front wheels (0.25 to 4)
  neck_view = 1,             -- where the camera sits: 1 the driver's seat, 2 over the hood, 3 ahead of the bumper
  neck_hood_height = 0,      -- the hood camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_hood_forward = 0,     -- and forward (+) or back (-), metres (-1 to 1)
  neck_bumper_height = 0,    -- the bumper camera higher (+) or lower (-), metres (-0.5 to 0.5)
  neck_bumper_forward = 0,   -- and forward (+) or back (-), metres (-1 to 1)

  perf_log = false,          -- the frame rate and the mod's own time in ViceHook.log, every 10 s of driving
}
