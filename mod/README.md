# Manual Gears 1.3.0

A sequential manual gearbox and a drift camera for GTA VI story mode. Needs ViceHook 0.24.0 or newer and
`ManualGears.asi` in the mods folder beside `ViceHook.dll`. https://github.com/Claus-GS/manual-gears

| Pad | Keyboard | |
|---|---|---|
| Circle (Xbox B) | Page Up | Shift up |
| Square (Xbox X) | Page Down | Shift down |
| | F12 | Menu: on/off and every setting |
| Right stick | | Look around (drift camera) |

- Each gear has a real rev limiter: on it the car gains no more speed, its physics otherwise untouched.
- A downshift that would over-rev is refused (the gear flashes red). Too high a gear bogs. Each shift has a short gap.
- Short gears pull harder than the game's automatic, for holding revs in a drift.
- While manual is on, Circle and Square are kept from the game, so they don't work the headlights or the door.
- The drift camera (menu, second page) swings with the slide. It steps aside for cutscenes.
- The engine sound still follows the game's own automatic gearbox.

The menu's changes are kept, also through updates. `config.lua` has the starting values and what the menu doesn't:
gears per model, models to leave automatic, other buttons and keys. Save it while the game runs and the mod reloads.

If something's off, `ViceHook.log` in the mods folder has a line from `Manual Gears` or `ManualGears.asi` saying why.

MIT licence (LICENSE). A fan-made mod, not affiliated with Rockstar Games or Take-Two Interactive.
