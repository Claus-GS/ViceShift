-- luacheck config: `luacheck .` from this folder
std = "lua54"
max_line_length = 120
exclude_files = {"dist/*", "build/*"}
files["mod/main.lua"] = {read_globals = {"vh"}}
files["tests/**/*.lua"] = {globals = {"fake"}, read_globals = {"test", "eq", "ok", "fails"}}
