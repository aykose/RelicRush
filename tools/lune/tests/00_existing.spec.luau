--!nocheck
-- Vérifie que le harness charge les modules purs déjà existants.
local H = ...

H.test("Format abrège les nombres", function()
	local Format = H.shared("Format")
	H.ok(type(Format) == "table", "Format est une table")
end)

H.test("ExpeditionRules : gratuite du jour", function()
	local ExpeditionRules = H.shared("ExpeditionRules")
	local check = ExpeditionRules.check({ freeDay = 0, cooldownUntil = 0, tickets = 0, reserved = false }, 86400 * 100)
	H.eq(check.kind, "free", "kind")
end)

H.test("DigRules charge les Fouilles existantes", function()
	local DigRules = H.shared("DigRules")
	H.ok(DigRules.get("nope") == nil, "id inconnu refusé")
end)
