--!nocheck
-- Ménage du 2026-12-21 (docs/PLAN_TOMBEAUX.md, étape 2) : plus de tickets de fouille ni de pass « Fouilles Plus ».
local H = ...

local ExpeditionRules = H.shared("ExpeditionRules")
local Combat = H.shared("Config/Combat")
local DailyReward = H.shared("Config/DailyReward")
local Products = H.shared("Config/Products")
local Quests = H.shared("Config/Quests")
local Season = H.shared("Config/Season")
local Pit = H.shared("Config/Pit")

H.test("Faille : un vieux stock de tickets ne saute plus le délai", function()
	local now = 86400 * 100 + 3600
	local digs = { freeDay = 100, cooldownUntil = now + 600, tickets = 5, reserved = false }
	local check = ExpeditionRules.check(digs, now)
	H.ok(not check.ok, "refus pendant le délai")
	H.eq(check.waitSeconds, 600, "attente exacte")
	local after = ExpeditionRules.afterCompletion(digs, now, "ready", now)
	H.eq(after.cooldownUntil, now + Combat.Expedition.cooldownSeconds, "délai normal, sans facteur de pass")
end)

H.test("Conversion des tickets : un taux positif", function()
	H.ok(Combat.Expedition.legacyTicketFragments > 0, "taux > 0")
end)

H.test("Récompenses : plus aucun ticket nulle part", function()
	for day, reward in DailyReward.Days do
		for _, part in reward.parts do
			H.ok(part.kind ~= "tickets", "jour " .. day)
		end
	end
	for tier, row in Season.Tiers do
		H.ok(row.free == nil or row.free.kind ~= "tickets", "Saison gratuite " .. tier)
		H.ok(row.premium == nil or row.premium.kind ~= "tickets", "Saison premium " .. tier)
		H.ok(row.premium == nil or row.premium.kind ~= "crate", "pas de caisse premium " .. tier)
	end
	H.eq(Quests.allDoneTickets, nil, "plus de ticket de quête")
	H.ok(Quests.allDoneFragments > 0, "bonus de quête en Fragments")
end)

H.test("Boutique : ni Fouilles Plus, ni tickets", function()
	for _, pass in Products.Passes do
		H.ok(pass.id ~= "digsPlus", "pass " .. pass.id)
	end
	for _, item in Products.Items do
		H.ok(item.kind ~= "tickets", "objet " .. item.id)
	end
	for _, pack in Products.CoinPacks do
		H.eq(pack.tickets, nil, "pack " .. pack.id)
	end
end)

H.test("Quêtes : la Fouille est remplacée par une quête du Gouffre", function()
	local deep = nil
	for _, quest in Quests.Pool do
		H.ok(quest.event ~= "expedition", "pas de quête " .. quest.id)
		if quest.id == "deepBlocks" then
			deep = quest
		end
	end
	H.ok(deep ~= nil, "quête deepBlocks présente")
	H.eq(deep.feature, "pit", "seulement avec le Gouffre")
	H.ok(Quests.deepLayerMin >= 2 and Quests.deepLayerMin <= #Pit.Layers, "couche profonde valide")
end)
