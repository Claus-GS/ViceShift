# How ViceShift works

One Lua mod with a small native plugin, `ViceShift.asi`. The Lua side works out what you are on and what each part does with it.
The plugin does what a script can't: it keeps the mod's buttons from the game, sets the gear's speed cap in the car's own physics, and places the cameras on every frame the game draws.
`mod/main.lua` says at its top which file does what.

## Beside the other Vice mods

`mod/beside.lua` is the same file in ViceShift, ViceRally, ViceManual and ViceWheelie. Its top says who does what. The mods
tell each other over ViceHook's events:

| Event | Says |
|---|---|
| `vicemods:gears` | which mod runs the gears (`by`), whether it places the car's camera (`cams`), its clutch, and why the engine is off |
| `vicemods:drag` | how far ViceDrag's launch is, and its camera's settings |
| `vicerally:state` | the stage ViceRally is running, once a second |
| `vicemods:placed` | ViceRally has just put the car somewhere else |
| `menu_opened`, `menu_closed` | whose menu is open (`by`) |

The pad: all plugins but ViceShift's filter the buttons by changing the relay behind the game's `SDL_GetGamepadButton`, not its
first bytes, so any number of them can be loaded at once.

## From one view to the next

A change of view is a cut in the game: the picture is somewhere else in the next frame. With **Smooth switching** on, the
plugin glides over it (`plugin/glidefx.h`). It is the last to look at the finished frame, after every camera of the mod's, and
it knows no camera: it sees only that the picture jumped where a script said a change was coming, takes up the jump and lets
it run out over about half a second. So the same few lines do the drift camera, the in-car views, the bow and
the way out of a car, and a jump nobody announced (a cutscene, a respawn) stays a cut. What it adds is kept in the new
view's own axes, so it rides along with the car while it runs out. How fast the picture went and turned as the change came is
carried on and runs out with it, so nothing stops or starts from one frame to the next. And a camera that is only turned fast
is no change: the drift camera says on every frame that it is still the same one. What the new camera does on its first two
frames, a hop or a turn on the spot, still belongs to the change.

The way into first person goes the other way round, because the game hides the head there: the picture first moves in to
the head while the game still shows third person, the game is asked to switch only when it is nearly there, and the rest runs
out at the speed it came in with. If the game doesn't switch, the picture goes back out.

Nothing is looked at while no vehicle is driven, and a frame costs a fraction of a microsecond when it is.

The finished frame is read and written in `plugin/flight/ViceFlight.cpp`, the same file as in ViceUnleashed. There it has a
camera for aircraft as well, which ViceShift never asks for.

Only the mod that has the cameras glides and looks for walls. The follow camera's hooks are in the game's code while a camera
of ViceShift's is asked for, and for two seconds more.
