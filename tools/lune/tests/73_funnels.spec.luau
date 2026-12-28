--!nocheck
-- Entonnoirs : une étape n'est jamais inventée ni reprise en arrière.
local H = ...
local FunnelRules = H.shared("FunnelRules")
local Funnels = H.shared("Config/Funnels")

local function progress(reached, changes)
	local p = { restored = 0, upgraded = false, coins = 0, firstThreshold = 700000, rebirths = 0 }
	for key, value in changes do
		p[key] = value
	end
	return FunnelRules.progression(reached, p)
end

H.test("Entonnoirs : progression sans trou", function()
	H.eq(progress(0, {}), 1)
	H.eq(progress(1, { restored = 1 }), 2)
	H.eq(progress(2, { restored = 12 }), 3) -- pas d'amélioration : on ne saute pas l'étape 4
	H.eq(progress(3, { restored = 12, upgraded = true }), 5)
	H.eq(progress(5, { restored = 12, upgraded = true, coins = 700000 }), 7)
	H.eq(progress(7, { coins = 0 }), 7) -- pièces dépensées : pas de retour en arrière
	H.eq(progress(2, { rebirths = 1 }), 8)
	H.eq(progress(0, { rebirths = 20 }), #Funnels.Steps.Progression)
end)

H.test("Entonnoirs : quêtes du jour", function()
	local function quests(a, b, bonus)
		return FunnelRules.quests({ entries = { a, b }, bonusClaimed = bonus })
	end
	local todo = { progress = 1, target = 3, claimed = false }
	local done = { progress = 3, target = 3, claimed = false }
	local claimed = { progress = 3, target = 3, claimed = true }
	H.eq(quests(todo, todo, false), 1)
	H.eq(quests(done, todo, false), 2)
	H.eq(quests(claimed, done, false), 3)
	H.eq(quests(claimed, claimed, true), 4)
end)

H.test("Entonnoirs : limite Roblox (10 avec l'accueil) et fenêtres de vente connues", function()
	local count = 1
	for _ in Funnels.Steps do
		count += 1
	end
	H.eq(count <= 10, true)
	for name in Funnels.SellingWindows do
		H.eq(Funnels.Windows[name], true)
	end
end)
