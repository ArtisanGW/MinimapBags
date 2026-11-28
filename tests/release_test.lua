-- The release: what the zip holds and what the game reads. From the repo root:
-- luajit tests/release_test.lua (run.sh runs it).
local function readFile(path) local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text end
local toc = readFile("MinimapBags.toc"):gsub("\r", "")
assert(toc:match("## Version: @project%-version@"), "the version comes from the tag")
assert(not toc:find("OptionalDeps", 1, true) and not toc:find("Dependencies", 1, true), "no other addon")
assert(toc:find("#@do-not-package@\nCode/Debug.lua\n#@end-do-not-package@", 1, true), "Debug.lua not in the release toc")
for line in toc:gmatch("[^\n]+") do
    if line:match("%.lua$") then assert(io.open(line), line .. " is in the repo") end
end
local packaging = readFile(".pkgmeta")
for _, ignored in ipairs({ "tests", "Data", "Code/Debug.lua" }) do
    assert(packaging:find("\n  - " .. ignored .. "\n", 1, true), ignored .. " left out of the zip")
end
assert(packaging:find("manual%-changelog:"), "the hand-written changelog")
assert(readFile("CHANGELOG.md"):find("\n## %d+%.%d+%.%d+\n"), "a Major.Minor.Patch section")
print("release_test: ok")
