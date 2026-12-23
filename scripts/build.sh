#!/usr/bin/env bash
# Builds Vice Shift from source and makes the release zip. Linux, WSL or MSYS2; CI runs the same script.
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
grep -q "^local VERSION = \"$VERSION\"" mod/main.lua || { echo "mod/main.lua's VERSION isn't $VERSION" >&2; exit 1; }
grep -q "#define MG_VERSION_MAJOR $MAJ$" plugin/version.h && grep -q "#define MG_VERSION_MINOR $MIN$" plugin/version.h &&
  grep -q "#define MG_VERSION_PATCH $PAT$" plugin/version.h || { echo "plugin/version.h isn't $VERSION" >&2; exit 1; }
grep -q "^## $VERSION" CHANGELOG.md || { echo "CHANGELOG.md has no '## $VERSION' section" >&2; exit 1; }
echo "== Vice Shift $VERSION"

# ---- lint and test
if [ "$LINT" = 1 ]; then
  echo "== luacheck"
  luacheck . --no-color --quiet
fi
echo "== Lua tests"
"$LUA" tools/test.lua | tail -n 1  # pipefail: a failed test stops the build
echo "== plugin hook test"
mkdir -p build
g++ -std=c++17 -O2 -Wall -Wextra -Wno-unused-function -I plugin/test plugin/test/hook_test.cpp -o build/hook_test
build/hook_test | tail -n 1

# ---- the plugin
echo "== ViceShift.asi"
"$WINDRES" -I plugin plugin/ViceShift.rc -O coff -o build/ViceShift.res.o
"$CXX" -std=c++17 -O2 -Wall -Wextra -Wpedantic -Werror -shared -static -static-libgcc -static-libstdc++ -s \
  -o build/ViceShift.asi plugin/ViceShift.cpp build/ViceShift.res.o \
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
  "name": "Vice Shift",
  "version": "$VERSION",
  "author": "Claus",
  "game_build": "1.0.2.1",
  "needs": { "vicehook": "0.24.0" }
}
JSON
cp build/ViceShift.asi "$STAGE/asi/"
cp mod/config.lua mod/manifest.ini mod/README.md LICENSE NOTICE.md "$STAGE/scripts/vice-shift/"
# main.lua and dev.lua (the menu's Developer page, part of the mod since 1.5.0) without the developer's own
# measuring: the blocks between "-- >>> dev" and "-- <<< dev" (the frame-rate meter, the slow frame's split, the
# camera's recorder: cam_debug) stay on the developer's PC. tests/test_release.lua drives the mod cut the same way.
MEASURING='>>> dev|<<< dev|HAND\.lap|LAP_MS|kindSay|DEV\.frame|dev\.frame|dev: perf|a slow frame'
RECORDER='camRecord|camdebug|HAND\.rec|cfg\.cam_debug|DEFAULTS\.cam_debug|GET_FINAL_RENDERED_CAM|write_file'
for f in main.lua dev.lua; do
  sed '/^ *-- >>> dev/,/^ *-- <<< dev/d' "mod/$f" > "$STAGE/scripts/vice-shift/$f"
  if grep -nE "$MEASURING|$RECORDER" "$STAGE/scripts/vice-shift/$f"; then
    echo "the developer's measuring is still in the release's $f" >&2; exit 1
  fi
  "$LUA" -e "assert(loadfile('$STAGE/scripts/vice-shift/$f'))" < /dev/null
done
# (and nothing a release ships tells anyone to switch the recorder on)
if grep -nE 'cam_debug|camdebug' "$STAGE/scripts/vice-shift/config.lua" "$STAGE/scripts/vice-shift/README.md"; then
  echo "the release's config.lua or README.md names the camera's recorder" >&2; exit 1
fi
grep -q 'HAND.devLoad()' "$STAGE/scripts/vice-shift/main.lua" || { echo "the release's main.lua doesn't load dev.lua" >&2; exit 1; }
find "$STAGE" -exec touch -h -d "@${SOURCE_DATE_EPOCH:-1797724800}" {} +
mkdir -p dist
ZIP="dist/ViceShift-$VERSION.zip"
rm -f "$ZIP" "$ZIP.sha256"
(cd "$STAGE" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | zip -X -q -@ "../../$ZIP")
# the checks install.bat makes on a package
bad=$(unzip -Z1 "$ZIP" | grep -Ev '^(vicemod\.json|asi/[^/]+\.(asi|dll)|scripts/vice-shift/.+)$' || true)
[ -z "$bad" ] || { echo "not allowed in a package: $bad" >&2; exit 1; }
unzip -Z1 "$ZIP" | grep -qx 'scripts/vice-shift/main.lua' || { echo "the package has no main.lua" >&2; exit 1; }
unzip -Z1 "$ZIP" | grep -qx 'scripts/vice-shift/dev.lua' || { echo "the package has no dev.lua" >&2; exit 1; }
(cd dist && sha256sum "ViceShift-$VERSION.zip" > "ViceShift-$VERSION.zip.sha256")
unzip -l "$ZIP"
cat "$ZIP.sha256"
