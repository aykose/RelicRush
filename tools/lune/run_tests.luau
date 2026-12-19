--!nocheck
-- Lance tous les tests hors Studio : `lune run tools/lune/run_tests` depuis la racine du dépôt.
-- Chaque fichier tools/lune/tests/*.spec.luau reçoit le harness et déclare ses tests.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Harness = require("./harness")

local dir = "tools/lune/tests"
local files = fs.readDir(dir)
table.sort(files)
for _, name in files do
	if string.match(name, "%.spec%.luau$") then
		local path = dir .. "/" .. name
		local chunk = luau.load(fs.readFile(path), { debugName = path })
		local ok, err = pcall(chunk, Harness)
		if not ok then
			Harness.test(name .. " (chargement)", function()
				error(err)
			end)
		end
	end
end

local passed, failed, failures = Harness.summary()
for _, line in failures do
	print("ECHEC  " .. line)
end
print(("%d tests OK, %d en échec"):format(passed, failed))
process.exit(if failed == 0 then 0 else 1)
