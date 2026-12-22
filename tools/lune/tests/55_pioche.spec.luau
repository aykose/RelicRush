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
				H.ok(
					hits <= block.layer.minHits,
					site.id .. " rangée " .. y .. " : pas plus que minHits avec la meilleure pioche"
				)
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

H.test("Panneau de la porte : blocs du Noyau cassés, blocs à casser, délai restant", function()
	local status = PitRules.tombDoorStatus(3, 1, 1000, 400)
	H.eq(status.reached, 3, "affiché : 3")
	H.eq(status.needed, 30, "seul : 30 blocs")
	H.eq(status.waitSeconds, 600, "10 min avant la fin du délai")
	H.eq(PitRules.tombDoorStatus(3, 8, 1000, 2000).waitSeconds, 0, "délai écoulé")
	H.eq(PitRules.tombDoorStatus(0, 8, 0, 0).needed, 240, "8 joueurs : 240 blocs")
	H.eq(PitRules.tombDoorStatus(-2.5, 1, 0, 0).reached, 0, "jamais négatif")
	-- Cohérent avec la règle d'ouverture : needed blocs suffisent, un de moins non.
	for _, players in { 1, 4, 8, 11 } do
		local needed = PitRules.tombDoorStatus(0, players, 0, 0).needed
		H.ok(PitRules.isTombOpen(needed, players), players .. " joueurs : ouvert à " .. needed)
		H.ok(not PitRules.isTombOpen(needed - 1, players), players .. " joueurs : pas à " .. needed - 1)
	end
end)

H.test("Éboulis : remplissage par le bas, jamais au-dessus d'un puits, blocs ordinaires", function()
	local rows = PitRules.rubbleRows()
	H.eq(rows, Pit.Layers[1].rows + Pit.Layers[2].rows, "2 couches du haut")
	local broken = {}
	-- Colonne A (0,0) creusée sur 3 rangées : seule la case du fond de ce trou peut se remplir.
	for y = 1, 3 do
		broken[PitRules.key(0, y, 0)] = true
	end
	-- Colonne B (2,0) creusée jusqu'à rows + 2 : un puits plus profond, rien ne se remplit au-dessus.
	for y = 1, rows + 2 do
		broken[PitRules.key(2, y, 0)] = true
	end
	-- Colonne C (4,0) : un bloc cassé sous les couches d'éboulis, hors limite.
	broken[PitRules.key(4, rows + 1, 0)] = true
	local found = {}
	for _, cell in PitRules.rubbleCandidates(broken) do
		found[PitRules.key(cell[1], cell[2], cell[3])] = true
	end
	H.ok(found[PitRules.key(0, 3, 0)], "fond du trou peu profond")
	H.ok(not found[PitRules.key(0, 2, 0)] and not found[PitRules.key(0, 1, 0)], "pas au-dessus d'une case vide")
	for y = 1, rows + 2 do
		H.ok(not found[PitRules.key(2, y, 0)], "puits profond intact (rangée " .. y .. ")")
	end
	H.ok(not found[PitRules.key(4, rows + 1, 0)], "rien sous les couches d'éboulis")
	-- Remplir monte par le bas : après la case 3, la case 2 devient candidate.
	broken[PitRules.key(0, 3, 0)] = nil
	local again = {}
	for _, cell in PitRules.rubbleCandidates(broken) do
		again[PitRules.key(cell[1], cell[2], cell[3])] = true
	end
	H.ok(again[PitRules.key(0, 2, 0)], "puis la case au-dessus")
	-- Nombre par passage.
	H.eq(PitRules.rubbleCount(0, 1), 0, "serveur vide : rien")
	H.eq(PitRules.rubbleCount(1, 1), 1, "seul : 1")
	H.eq(PitRules.rubbleCount(11, 1), 4, "11 joueurs : 4")
	H.eq(PitRules.rubbleCount(11, Pit.Rubble.minEmptyShare - 0.01), 0, "couches du haut encore assez pleines : rien")
	-- Part de cases vides : seules les rangées d'éboulis comptent.
	-- Colonne A : rangées 1 et 2 ; colonne B : les `rows` rangées d'éboulis (les 2 du dessous ne comptent pas) ; colonne C : hors limite.
	H.near(PitRules.rubbleEmptyShare(broken), (2 + rows) / (PitRules.columnCount() * rows), 1e-9, "part de cases vides")
	-- Blocs ordinaires : aucune case d'éboulis n'est spéciale, même là où la graine en mettait une.
	local site = PitRules.getSite("Classic") :: any
	local specialSeen = false
	for x = -9, 9 do
		for z = -9, 9 do
			for y = 1, rows do
				if PitRules.inBounds(x, y, z) and PitRules.blockAt(site, 777, x, y, z).special ~= nil then
					specialSeen = true
					H.eq(PitRules.blockAt(site, 777, x, y, z, true).special, nil, "éboulis ordinaire")
				end
			end
		end
	end
	H.ok(specialSeen, "la graine a bien des spéciaux dans ces couches (sinon le test ne prouve rien)")
end)

H.test(
	"Doigt dans le Gouffre : glisser = caméra (jamais de coup), immobile = creuser, appui bref = un coup",
	function()
		local D, T = 14, 0.15
		H.eq(ToolRules.touchDig(30, 0.05, false, D, T), "drag", "glisse vite : caméra")
		H.eq(ToolRules.touchDig(30, 2, false, D, T), "drag", "glisse après un long appui : caméra aussi")
		H.eq(ToolRules.touchDig(30, 0.05, true, D, T), "drag", "lever après un glissement : pas de coup")
		H.eq(ToolRules.touchDig(3, 0.05, false, D, T), "wait", "doigt posé à l'instant : on attend")
		H.eq(ToolRules.touchDig(3, 0.2, false, D, T), "hold", "doigt immobile : creuse en continu")
		H.eq(ToolRules.touchDig(3, 0.08, true, D, T), "tap", "appui bref immobile : un coup")
		H.eq(ToolRules.touchDig(3, 0.5, true, D, T), "wait", "lever après avoir creusé : pas de coup en plus")
		H.eq(ToolRules.touchDig(14, 0.2, false, D, T), "hold", "pile au seuil : encore immobile")
	end
)

H.test("Tombeau : la porte fait 3 x 3 blocs, comme le puits", function()
	local frame, seal = PitRules.doorSize()
	H.eq(frame, 3 * Pit.Grid.blockSize, "cadre de 3 blocs")
	H.eq(frame * frame, #PitRules.shaftColumns(1) * Pit.Grid.blockSize ^ 2, "couvre exactement le puits")
	H.ok(seal > 0 and seal < frame, "sceau dans le cadre")
end)
