# Changelog

## 1.3.0 (2026-12-20)

The first public release.

- **The menu fits on the screen.** With the drift camera's sliders showing, the old single page ran past the bottom of
  a 16:9 screen. It now has two pages, *Driving* and *Camera, panel*, with the on/off switch and the status on both.
- **Opening the menu never changes a setting.** The sliders snap to their steps and ranges, so opening the menu used
  to rewrite a `config.lua` value that sat between two steps or outside the slider. Now only a value you move is kept,
  and the sliders cover each setting's whole range.
- **The pause menu gets Circle and Square back.** GTA VI has no native that says the game is paused, but its clock
  (`vh.game_time`) stops then: while it does, the buttons go back to the game and the cap comes off.
- **The drift camera stands aside for cutscenes.** When another camera takes the screen (a cutscene, the phone's
  camera), the drift camera goes and comes back once the game's own camera is back. It doesn't start while another
  camera is showing. Where the game can't say which camera is showing, the camera behaves as in 1.2.
- **The drift camera is only ever the smooth kind.** The camera ways that moved the camera every frame ("attach",
  "free", "still_fov"), which made the picture grainy under DLSS, are gone. `cam_method` is `"prop"` (the default,
  swings with the slide) or `"fixed"` (straight behind). Field of view, distance and height changes from the menu
  apply once, not every frame.
- **Reloads clean up after themselves.** A camera or prop that a reload couldn't remove is removed at the next start.
  The camera's prop is tagged as this mod's (`vh.entity_owner`), so cleanup tools leave it alone.
- **Keyboard throttle counts.** The bog, the rev needle and engine braking read the game's own accelerate control when
  the pad's trigger isn't pressed, so they work when you drive with the keyboard.
- **Key clashes are named.** The menu key, the keyboard shift keys and the pad buttons are claimed with
  `vh.input_claim`, so ViceHook.log names any other mod using the same key.
- **Settings are checked.** Wrong pad button names, the same button for up and down, choices that don't exist, NaN and
  out-of-range values are named in ViceHook.log and fall back safely. `pad_up` / `pad_down` can be `""` for no pad
  shifting.
- **ManualGears.asi 1.3.0** (plugin protocol 2):
  - It sees when ViceHook hooks `SDL_GetGamepadButton` again (SDL3.dll loaded again, or the hook moved) and hooks
    the new one, instead of silently stopping.
  - It resets the car's speed cap and unhooks in ViceHook's unload handler, on the script thread, before a plugin
    reload.
  - It reuses one relay page instead of making a new one per attempt, keeps its shared state in atomics, and exports
    nothing.
  - It reports its version; the Lua mod names a plugin older than itself in ViceHook.log.
  - It has a Windows version resource.
- The release is a ViceHook mod package: `install.bat -Mod ManualGears-1.3.0.zip` installs it into every mods folder,
  and `install.bat -RemoveMod manual-gears` takes it out.
- `perf_log` is off by default. `probe_controls` (a development tool) is gone; an old `config.lua` with it still
  loads.
- 60 offline tests for the Lua mod and a machine-code test of the plugin's hook; lint; CI.

## 1.2.0 (2026-12-19)

- **ManualGears.asi**, a native plugin beside the Lua mod:
  - A real rev limiter through the car's own physics speed cap (ViceHook's `VH_HANDLING_SPEED_CAP`). On the limiter
    the car gains no speed, and nothing sets its speed directly.
  - Circle and Square are kept from the game while manual is on, so they don't work the headlights or the door.
- **Low-gear torque** for drifting: a short gear pulls harder than the game's automatic would.
- **The drift camera**: a chase camera that swings with the slide, on a hidden prop the mod moves round the car.
- Quads get the bike gears. Turning manual on at speed picks the gear that fits.

## 1.1.0 (2026-12-19)

- The limiter no longer sets the car's speed every frame, which broke slides; it cuts the throttle instead.
- The panel is drawn from layers, and the mod takes about 0.3 ms a frame.
- F12 opens an in-game menu.

## 1.0.0 (2026-12-19)

- A sequential gearbox simulated on top of GTA VI's automatic: Circle up, Square down, a gear panel with a rev bar.
