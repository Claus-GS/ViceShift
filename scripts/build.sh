#!/usr/bin/env bash
# Builds ViceShift from source and makes the release zip. Linux, WSL or MSYS2.
#
#   scripts/build.sh            lint, test, build ViceShift.asi, make dist/ViceShift-<version>.zip
#   scripts/build.sh --no-lint  without luacheck
#
# Needs: lua5.4 (or lua 5.4 as `lua`), a MinGW-w64 cross compiler (x86_64-w64-mingw32-g++ and -windres), a native
# g++ for the hook test, zip, and luacheck unless --no-lint.
set -euo pipefail
cd "$(dirname "$0")/.."

LINT=1
for a in "$@"; do
  case "$a" in
    --no-lint) LINT=0 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

LUA=$(command -v lua5.4 || command -v lua || true)
[ -n "$LUA" ] || { echo "no lua 5.4 found" >&2; exit 1; }
"$LUA" -v 2>&1 | grep -q "Lua 5.4" || { echo "$LUA isn't Lua 5.4" >&2; exit 1; }
CXX=${CXX:-x86_64-w64-mingw32-g++}
WINDRES=${WINDRES:-x86_64-w64-mingw32-windres}

# ---- one version everywhere
VERSION=$(sed -n 's/^version *= *\([0-9.]*\).*/\1/p' mod/manifest.ini)
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "mod/manifest.ini: no version" >&2; exit 1; }
IFS=. read -r MAJ MIN PAT <<< "$VERSION"
grep -q "VERSION = \"$VERSION\"" mod/settings.lua || { echo "mod/settings.lua's VERSION isn't $VERSION" >&2; exit 1; }
grep -q "#define MG_VERSION_MAJOR $MAJ$" plugin/version.h && grep -q "#define MG_VERSION_MINOR $MIN$" plugin/version.h &&
  grep -q "#define MG_VERSION_PATCH $PAT$" plugin/version.h || { echo "plugin/version.h isn't $VERSION" >&2; exit 1; }
grep -q "^## $VERSION" CHANGELOG.md || { echo "CHANGELOG.md has no '## $VERSION' section" >&2; exit 1; }
echo "== ViceShift $VERSION"

# ---- lint and test
if [ "$LINT" = 1 ]; then
  echo "== luacheck"
  luacheck . --no-color --quiet
fi
echo "== Lua tests"
mkdir -p build
# (each file by itself, as many at once as there are cores; a failed test stops the build)
ls tests/test_*.lua | xargs -P "$(nproc)" -I{} sh -c 'out=$(mktemp); "$1" tools/test.lua "$2" > "$out" 2>&1 && s=0 || s=1
  [ $s = 0 ] && tail -n 1 "$out" || { echo "$2"; grep -A4 "^FAIL" "$out" || cat "$out"; }; rm -f "$out"; exit $s' _ "$LUA" {} > build/lua-tests.txt ||
  { cat build/lua-tests.txt; exit 1; }
awk '{n += $2} END {print "PASS: " n " passed, 0 failed"}' build/lua-tests.txt
echo "== plugin hook test"
mkdir -p build
g++ -std=c++17 -O2 -Wall -Wextra -Wno-unused-function -I plugin/test plugin/test/hook_test.cpp -o build/hook_test
build/hook_test | tail -n 1
# (the glide runs on the finished frame, which ViceUnleashed's air camera has its hand on: the same file is in here,
# and its camera for aircraft is never asked for)
echo "== the finished frame's tests"
AIR=(-DVF_PLUGIN='"ViceShift.asi"' -DVF_EVENTS='"vsgears:air_"' -DVF_WHAT='"the finished frame"')
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror plugin/flight/test/rule_test.cpp -o build/rule_test
build/rule_test | tail -n 1
echo "== the in-car view's head, by itself"
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -I plugin plugin/test/neck_test.cpp -o build/neck_test
build/neck_test | tail -n 1
echo "== the rider's view on a bike, by itself"
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -I plugin plugin/test/rider_test.cpp -o build/rider_test
build/rider_test | tail -n 1
echo "== the glide between views' test"
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -I plugin plugin/test/glide_test.cpp -o build/glide_test
build/glide_test | tail -n 1
echo "== the player's own look and his aim, by themselves"
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -I plugin plugin/test/orbit_test.cpp -o build/orbit_test
build/orbit_test | tail -n 1
echo "== the camera and the world, by itself"
g++ -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -I plugin plugin/test/room_test.cpp -o build/room_test
build/room_test | tail -n 1
g++ -std=c++17 -O2 -Wall -Wextra -Wno-unused-function -I plugin/flight/test -I plugin \
  plugin/flight/test/hook_test.cpp -o build/flight_test
build/flight_test | tail -n 1

# ---- the plugin
echo "== ViceShift.asi"
"$WINDRES" -I plugin plugin/ViceShift.rc -O coff -o build/ViceShift.res.o
"$CXX" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -shared -static -static-libgcc -static-libstdc++ -s \
  "${AIR[@]}" -I plugin -o build/ViceShift.asi plugin/ViceShift.cpp plugin/flight/ViceFlight.cpp build/ViceShift.res.o \
  -Wl,--no-insert-timestamp,--exclude-all-symbols
imports=$(x86_64-w64-mingw32-objdump -p build/ViceShift.asi | sed -n 's/^\tDLL Name: //p' | sort | tr '\n' ' ')
[ "$imports" = "KERNEL32.dll msvcrt.dll " ] || { echo "unexpected imports: $imports" >&2; exit 1; }

# ---- the zip: a ViceHook mod package (docs/PACKAGE.md in ViceHook): `install.bat -Mod <zip>` installs it, and
# by hand asi/ViceShift.asi and scripts/vice-shift/ go into the mods folder (the one with ViceHook.dll).
echo "== zip"
STAGE=build/stage
rm -rf "$STAGE" && mkdir -p "$STAGE/asi" "$STAGE/scripts/vice-shift"
cat > "$STAGE/vicemod.json" <<JSON
{
  "id": "vice-shift",
  "name": "ViceShift",
  "version": "$VERSION",
  "author": "Claus",
  "game_build": "1.0.2.1",
  "needs": { "vicehook": "0.24.0" }
}
JSON
cp build/ViceShift.asi "$STAGE/asi/"
cp mod/config.lua mod/manifest.ini mod/README.md LICENSE NOTICE.md "$STAGE/scripts/vice-shift/"
for f in main core settings keys buttons letters panel gears beside menu; do
  cp "mod/$f.lua" "$STAGE/scripts/vice-shift/"
  "$LUA" -e "assert(loadfile('$STAGE/scripts/vice-shift/$f.lua'))" < /dev/null
done
# the menu's pictures and letters, with the letters' licences
cp mod/*.png mod/*.ttf mod/Barlow-OFL.txt mod/Yellowtail-LICENSE.txt "$STAGE/scripts/vice-shift/"
# every part of the mod is in it
for f in mod/*; do
  [ -f "$STAGE/scripts/vice-shift/${f#mod/}" ] || { echo "$f isn't in the package" >&2; exit 1; }
done
find "$STAGE" -exec touch -h -d "@${SOURCE_DATE_EPOCH:-1797724800}" {} +
mkdir -p dist
ZIP="dist/ViceShift-$VERSION.zip"
rm -f "$ZIP" "$ZIP.sha256"
(cd "$STAGE" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | zip -X -q -@ "../../$ZIP")
# the checks install.bat makes on a package
bad=$(unzip -Z1 "$ZIP" | grep -Ev '^(vicemod\.json|asi/[^/]+\.(asi|dll)|scripts/vice-shift/.+)$' || true)
[ -z "$bad" ] || { echo "not allowed in a package: $bad" >&2; exit 1; }
unzip -Z1 "$ZIP" | grep -x 'scripts/vice-shift/main.lua' > /dev/null || { echo "the package has no main.lua" >&2; exit 1; }
(cd dist && sha256sum "ViceShift-$VERSION.zip" > "ViceShift-$VERSION.zip.sha256")
unzip -l "$ZIP"
cat "$ZIP.sha256"
