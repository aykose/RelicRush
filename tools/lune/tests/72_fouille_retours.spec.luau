--!nocheck
-- Retours du propriétaire sur les Fouilles (2026-12-27) : nombres des messages (les cachettes sont testées dans Studio, elles demandent Vector3).
local H = ...

local Locale = H.shared("Config/Locale")

H.test("messages de Fouille : aucun {0} ne reste à l'écran", function()
	for _, lang in { "fr-fr", "en-us" } do
		for key, args in
			{
				["run.piece"] = { 1, 3 },
				["run.piece.Egypt"] = { 1, 3 },
				["run.treasure"] = { 10 },
				["run.puzzle.solved"] = { 10 },
				["dig.prompt.chest"] = { 10 },
			}
		do
			local text = Locale.get(lang, key, table.unpack(args))
			H.ok(text ~= key and string.find(text, "[{}]") == nil, lang .. " " .. key)
			H.ok(string.find(text, tostring(args[1]), 1, true) ~= nil, "le nombre est dans " .. key)
		end
	end
end)
