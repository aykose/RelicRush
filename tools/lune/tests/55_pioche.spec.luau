--!nocheck
-- Décision du 2026-12-21 : avec une grosse pioche, on descendait le Gouffre en 5 s. Coups minimum par couche, bonus de Renommée plafonné,
-- délai minimum avant le Tombeau, fond plus profond, porte du Tombeau tirée par la graine.
local H = ...

local Pit = H.shared("Config/Pit")
local Tools = H.shared("Config/Tools")
local PitRules = H.shared("PitRules")
local ToolRules = H.shared("ToolRules")

local classic = PitRules.getSite("Classic")
local egypt = PitRules.getSite("Egypt")

-- Coups pour casser un bloc (même calcul que PitService : on additionne hitDamage jusqu'aux PV).
local function hitsFor(level, site, renown, block)
	local damage = ToolRules.hitDamage(level, site, renown, block.health, block.layer.minHits)
	return math.ceil(block.health / damage)
end

H.test("Meilleure pioche : jamais moins de minHits coups par couche", function()
	for _, site in { classic, egypt } do
		for y = 1, PitRules.depth do
			local block = PitRules.blockAt(site, 42, 0, y, 0)
			if block.special == nil or block.special.healthFactor > 0 then
				local hits = hitsFor(#Tools.Pickaxes, site, 99, block)
				H.ok(hits >= block.layer.minHits, site.id .. " rangée " .. y)
				H.ok(hits <= block.layer.minHits, site.id .. " rangée " .. y .. " : pas plus que minHits avec la meilleure pioche")
			end
		end
	end
end)

H.test("Plafond : minHits coups suffisent quand la pioche est assez forte (arrondi au-dessus)", function()
	for health = 1, 2000, 7 do
		for minHits = 1, 4 do
			local damage = ToolRules.hitDamage(#Tools.Pickaxes, classic, 0, health, minHits)
			if ToolRules.damage(#Tools.Pickaxes, classic, 0) * minHits >= health then
				H.ok(damage * minHits >= health, "PV " .. health .. " en " .. minHits .. " coups")
			end
			-- Vrai dès que PV > (minHits - 1)² : toujours le cas des couches à plusieurs coups (pierre 28 PV et plus).
			if health > (minHits - 1) ^ 2 then
				H.ok((minHits - 1) * damage < health, "jamais en moins de minHits coups, PV " .. health)
			end
		end
	end
end)

H.test("Bloc fêlé (PV 1) : toujours un seul coup", function()
	H.eq(ToolRules.hitDamage(1, classic, 0, 1, 4), 1, "un coup")
end)

H.test("Petite pioche : le plafond ne change rien", function()
	H.eq(ToolRules.hitDamage(1, classic, 0, 650, 4), ToolRules.damage(1, classic, 0), "pioche 1 sur le cristal")
end)

H.test("Bonus de Renommée plafonné", function()
	H.near(ToolRules.renownBonus(2), 0.3, 1e-9, "2 Renommées : +30 %")
	H.near(ToolRules.renownBonus(10), Tools.Rules.renownPowerMax, 1e-9, "10 Renommées : plafond")
	H.eq(ToolRules.renownBonus(-3), 0, "jamais négatif")
end)

H.test("Descente d'une colonne avec la meilleure pioche : plus de 10 s", function()
	local level = #Tools.Pickaxes
	local hits = 0
	for y = 1, PitRules.depth do
		hits += hitsFor(level, classic, 99, PitRules.blockAt(classic, 7, 0, y, 0))
	end
	local seconds = hits / ToolRules.pickaxe(level).speed
	H.ok(seconds > 10, ("%.1f s"):format(seconds))
end)

H.test("Tombeau : délai minimum avant l'ouverture par le fond", function()
	H.ok(not PitRules.tombAllowed(100, 100 + Pit.Tomb.minWaitSeconds - 1), "trop tôt")
	H.ok(PitRules.tombAllowed(100, 100 + Pit.Tomb.minWaitSeconds), "à l'heure")
	H.ok(Pit.Tomb.minWaitSeconds < Pit.Tomb.maxWaitSeconds, "minimum < ouverture forcée")
end)

H.test("Porte du Tombeau : tirée par la graine, puits toujours dans le Gouffre", function()
	local seen = {}
	local distinct = 0
	for seed = 1, 300 do
		local x, z = PitRules.doorColumn(seed)
		local x2, z2 = PitRules.doorColumn(seed)
		H.ok(x == x2 and z == z2, "même graine, même porte")
		local key = x .. "," .. z
		if not seen[key] then
			seen[key] = true
			distinct += 1
		end
		local shaft = PitRules.shaftColumns(seed)
		H.eq(#shaft, (2 * Pit.Tomb.shaftRadius + 1) ^ 2, "puits complet " .. seed)
		for _, column in shaft do
			H.ok(PitRules.inBounds(column[1], 1, column[2]), "colonne du puits dans le Gouffre")
		end
	end
	H.ok(distinct >= 15, "la porte change vraiment de place (" .. distinct .. " places)")
end)

H.test("Panneau de la porte : colonnes au fond, colonnes à atteindre, délai restant", function()
	local last = PitRules.depth - Pit.Layers[#Pit.Layers].rows + 1
	local broken = {}
	for i = 0, 2 do
		for y = 1, last do
			broken[PitRules.key(i, y, 0)] = true
		end
	end
	broken[PitRules.key(4, 3, 0)] = true -- colonne commencée : ne compte pas
	local status = PitRules.tombDoorStatus(broken, 1, 1000, 400)
	H.eq(status.reached, 3, "3 colonnes au fond")
	H.eq(status.needed, 14, "seul : 14 colonnes")
	H.eq(status.waitSeconds, 600, "10 min avant la fin du délai")
	H.eq(PitRules.tombDoorStatus(broken, 8, 1000, 2000).waitSeconds, 0, "délai écoulé")
	H.eq(PitRules.tombDoorStatus({}, 8, 0, 0).needed, 40, "8 joueurs : 40 colonnes")
	-- Cohérent avec la règle d'ouverture : needed colonnes au fond suffisent, une de moins non.
	local function columns(n)
		local deepest = {}
		for i = 1, n do
			deepest["c" .. i] = last
		end
		return deepest
	end
	for _, players in { 1, 4, 8, 11 } do
		local needed = PitRules.tombDoorStatus({}, players, 0, 0).needed
		H.ok(PitRules.isTombOpen(columns(needed), players), players .. " joueurs : ouvert à " .. needed)
		H.ok(not PitRules.isTombOpen(columns(needed - 1), players), players .. " joueurs : pas à " .. needed - 1)
	end
end)
