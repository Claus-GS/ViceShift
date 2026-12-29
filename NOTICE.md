# Third-party material

ViceShift's own code is MIT (`LICENSE`). The release zip holds that code and the menu's two fonts.
ViceShift is by Claus and MIT. The menu's pictures (`mod/banner*.png`, `mod/icon-*.png`) are its own too.

The menu's letters are two fonts, unchanged, each with its licence beside it in `mod/` and in the zip:

- **Yellowtail** (`Yellowtail-Regular.ttf`), Apache License 2.0: `Yellowtail-LICENSE.txt`.
- **Barlow Semi Condensed** (`BarlowSemiCondensed-Medium.ttf`, `-SemiBold.ttf`), SIL Open Font License 1.1:
  `Barlow-OFL.txt`.

The source repository also holds these, for the offline tests (`tools/`), from ViceHook's Lua template
(`tools/fake-game.lua` has a small change, so a mod of several files can be tested):

- `tools/fake-game.lua`, `tools/test.lua`, `tools/vh.lua` and `tools/vh.d.lua` come from
  [ViceHook](https://github.com/0x000NULL/vicehook) (Copyright (c) 2026 Ethan Aldrich, MIT).
- `tools/natives.lua` and the native names in `tools/vh.d.lua` list GTA VI natives with their argument types.
  ViceHook makes them from its `sdk/inc/natives.h`, which is adapted from the GTA VI NativeDB of ScriptHook VI,
  licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The licence grants nothing over GTA VI or
  other Rockstar Games / Take-Two material.

The in-car view moves the way **NeckFX** does, the head-movement script in x4fab's Custom Shaders Patch for Assetto
Corsa (the script's own author line: Dmitrii Alekseev). That script comes without a licence, so none of its text is
here: `plugin/neckfx.h` is our own code for the same movement, compared with the original outside the game.

What the plugin knows about the game's cameras and view (where the first-person and the third-person cameras are
finished in build 1.0.2.1, their fields, the view's component) was found by these projects, all MIT; the code that
uses it is our own:

- [fp-drivecam](https://github.com/reqlay/fp-drivecam)
- [FirstPersonRealism](https://github.com/watafoki/FirstPersonRealism)
- [ViceHook](https://github.com/0x000NULL/vicehook)
