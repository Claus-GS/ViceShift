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
