-- luacheck config: `luacheck .` from the repository's root
std = "lua54"
max_line_length = 120
exclude_files = {"tools/*", "dist/*", "build/*", "vice-drift-cam/*"}
files["mod/main.lua"] = {read_globals = {"vh"}}
-- (dev.lua is run by main.lua with these in its environment: HAND.devLoad)
files["mod/dev.lua"] = {globals = {"HAND", "S"}, read_globals = {"vh", "cfg", "MENU"}}
files["mod/config.lua"] = {std = "lua54"}
files["tests/**/*.lua"] = {globals = {"fake"}, read_globals = {"test", "eq", "ok", "fails"}}
