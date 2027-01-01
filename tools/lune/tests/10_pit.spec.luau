--!nocheck
-- Tests du Gouffre, des outils et de la restauration (refonte 2026-12-19).
local H = ...

local PitRules = H.shared("PitRules")
local Pit = H.shared("Config/Pit")
local SeededRandom = H.shared("SeededRandom")
local ToolRules = H.shared("ToolRules")
local RestoreRules = H.shared("RestoreRules")

local classic = PitRules.getSite("Classic")

H.test("SeededRandom : même graine, même valeur ; dans [0, 1)", function()
	for i = 1, 200 do
		local a = SeededRandom.at(12345, i, -i, i * 3)
		local b = SeededRandom.at(12345, i, -i, i * 3)
		H.eq(a, b, "déterminisme")
		H.ok(a >= 0 and a < 1, "intervalle")
	end
	H.ok(SeededRandom.at(1, 0, 0, 0) ~= SeededRandom.at(2, 0, 0, 0), "deux graines différentes")
end)

H.test("SeededRandom : répartition à peu près uniforme", function()
	local buckets = { 0, 0, 0, 0 }
	local n = 20000
	for i = 1, n do
		local v = SeededRandom.at(99, i % 50, i // 50, 0)
		local b = math.floor(v * 4) + 1
		buckets[b] += 1
	end
	for _, count in buckets do
		H.near(count / n, 0.25, 0.02, "quart")
	end
end)

H.test("Config du Gouffre valide", function()
	local ok, why = PitRules.validate()
	H.ok(ok, why)
	H.eq(PitRules.depth, 36, "profondeur (22 -> 36 le 2026-12-21)")
	H.eq(PitRules.columnCount(), 253, "colonnes d'un disque de rayon 9 (6 -> 9 le 2026-12-21)")
end)

H.test("Sites : Classique et Égypte actifs, Aztèque selon son interrupteur", function()
	H.ok(PitRules.getSite("Classic") ~= nil, "Classique")
	H.ok(PitRules.getSite("Egypt") ~= nil, "Égypte")
	H.eq(PitRules.getSite("Aztec") ~= nil, H.shared("Config/Wings").aztecOpen, "Aztèque")
	H.ok(PitRules.getSite(42) == nil, "type refusé")
end)

H.test("inBounds refuse le flou et le hors-grille", function()
	H.ok(PitRules.inBounds(0, 1, 0), "centre surface")
	H.ok(not PitRules.inBounds(0, 0, 0), "au-dessus")
	H.ok(PitRules.inBounds(0, PitRules.depth, 0), "dernière rangée")
	H.ok(not PitRules.inBounds(0, PitRules.depth + 1, 0), "sous le fond")
	H.ok(PitRules.inBounds(Pit.Grid.radius, 1, 0), "bord du disque")
	H.ok(not PitRules.inBounds(Pit.Grid.radius, 1, 1), "hors du disque")
	H.ok(not PitRules.inBounds(0.5, 1, 0), "non entier")
	H.ok(not PitRules.inBounds("0", 1, 0), "texte")
	H.ok(not PitRules.inBounds(0 / 0, 1, 0), "NaN")
end)

H.test("blockAt : déterministe, couche correcte, part de blocs spéciaux plausible", function()
	local specials = 0
	local total = 0
	local r = Pit.Grid.radius
	for x = -r, r do
		for z = -r, r do
			for y = 1, PitRules.depth do
				if PitRules.inBounds(x, y, z) then
					local a = PitRules.blockAt(classic, 777, x, y, z)
					local b = PitRules.blockAt(classic, 777, x, y, z)
					H.eq(a.health, b.health, "même bloc")
					H.eq(a.layerIndex, PitRules.layerIndexAt(y), "couche")
					total += 1
					if a.special then
						specials += 1
					end
				end
			end
		end
	end
	H.eq(total, PitRules.columnCount() * PitRules.depth, "nombre de blocs")
	H.near(specials / total, 0.11, 0.025, "part de spéciaux (~11 %)")
end)

H.test("bloc fêlé : 1 PV ; bloc géant : 2 joueurs", function()
	local cracked, giant
	for x = -6, 6 do
		for z = -6, 6 do
			for y = 1, PitRules.depth do
				if PitRules.inBounds(x, y, z) then
					local block = PitRules.blockAt(classic, 31, x, y, z)
					if block.special and block.special.id == "cracked" then
						cracked = block
					elseif block.special and block.special.id == "giant" then
						giant = block
					end
				end
			end
		end
	end
	H.ok(cracked and giant, "les deux existent sur la graine 31")
	H.eq(cracked.health, 1, "fêlé")
	H.ok(PitRules.isBroken(cracked, 1, 1), "fêlé cassé en un coup")
	H.ok(not PitRules.isBroken(giant, giant.health * 10, 1), "géant seul : jamais")
	H.ok(PitRules.isBroken(giant, giant.health, 2), "géant à deux")
end)

H.test("isExposed : surface, voisin cassé, roche pleine", function()
	local broken = {}
	H.ok(PitRules.isExposed(broken, 0, 1, 0), "surface")
	H.ok(not PitRules.isExposed(broken, 0, 5, 0), "roche pleine")
	broken[PitRules.key(0, 4, 0)] = true
	H.ok(PitRules.isExposed(broken, 0, 5, 0), "sous un trou")
	H.ok(PitRules.isExposed(broken, 1, 4, 0), "à côté d'un trou")
	H.ok(not PitRules.isExposed(broken, 2, 4, 0), "deux cases plus loin")
end)

H.test("rollRarity : poids respectés, chance et boost", function()
	local random = SeededRandom.stream(5)
	local layer = Pit.Layers[1]
	local counts = {}
	local n = 20000
	for _ = 1, n do
		local r = PitRules.rollRarity(layer, 1, 0, random)
		counts[r] = (counts[r] or 0) + 1
	end
	H.near(counts.Common / n, 0.80, 0.02, "Commune")
	H.near((counts.Rare or 0) / n, 0.02, 0.006, "Rare")
	H.ok(counts.Epic == nil, "jamais d'Épique en surface")
	local lucky = 0
	for _ = 1, n do
		if PitRules.rollRarity(layer, 3, 0, random) == "Rare" then
			lucky += 1
		end
	end
	H.ok(lucky / n > 0.05, "la chance x3 augmente les Rares")
	H.eq(PitRules.rollRarity(Pit.Layers[6], 1, 9, random), "Secret", "boost plafonné à la rareté max")
end)

H.test("rollLoot : pièces à l'échelle, Gangue avec taille", function()
	local random = SeededRandom.stream(8)
	local block = PitRules.blockAt(classic, 1, 0, 1, 0)
	local gangues = 0
	for _ = 1, 5000 do
		local loot = PitRules.rollLoot(classic, block, 1, 1, random)
		H.ok(loot.coins >= 2, "pièces")
		if loot.gangue then
			gangues += 1
			H.ok(loot.gangue.size == PitRules.sizeOf(loot.gangue.rarity), "taille cohérente")
		end
	end
	if not block.special then
		H.near(gangues / 5000, 0.14, 0.02, "chance de Gangue de surface")
	end
	local egypt = PitRules.getSite("Egypt")
	local eblock = PitRules.blockAt(egypt, 1, 0, 1, 0)
	H.ok(eblock.health >= block.health * 40 or eblock.special, "Égypte plus dure")
end)

H.test("blastArea et jauge du Tombeau", function()
	H.eq(#PitRules.blastArea(0, 5, 0, 1), 26, "cube 3x3x3 sans le centre")
	H.eq(#PitRules.blastArea(0, 1, 0, 1), 17, "pas au-dessus de la surface")
	-- La dynamite n'entame pas le Noyau : juste au-dessus de lui, seules les 2 rangées du haut du cube sautent.
	local coreTop = PitRules.depth - Pit.Layers[#Pit.Layers].rows + 1
	H.eq(#PitRules.blastArea(0, coreTop - 1, 0, 1), 17, "le Noyau ne saute pas")
	H.ok(not PitRules.isTombOpen(0, 1), "fermé au début")
	H.ok(PitRules.isTombOpen(30, 1), "seul : ouvert à 30 blocs du Noyau")
end)

H.test("Outils : dégâts, prix, cadence", function()
	H.eq(ToolRules.damage(1, classic, 0), 1, "pioche 1")
	H.near(ToolRules.damage(5, classic, 2), 12 * 1.3, 1e-9, "bonus de Renommée")
	H.eq(ToolRules.nextPickaxePrice(1, classic, 0), 250, "prix niveau 2")
	H.eq(ToolRules.nextPickaxePrice(12, classic, 0), nil, "max")
	H.eq(ToolRules.nextPickaxePrice(1, classic, 1), 275, "+10 % après un Rebirth")
	H.eq(ToolRules.nextPickaxePrice(1, classic, 30), 375, "plafond +50 %")
	H.eq(ToolRules.nextPickaxePrice(1, PitRules.getSite("Egypt"), 0), 250 * 45, "prix Égypte")
	H.eq(ToolRules.capacity(1, true), 7, "Sac XL")
	H.ok(ToolRules.hitAllowed(1, nil, 10), "premier coup")
	H.ok(not ToolRules.hitAllowed(1, 10, 10.1), "trop vite")
	H.ok(ToolRules.hitAllowed(1, 10, 10.5), "assez lent")
end)

H.test("Restauration : durées, instantané, tables", function()
	H.eq(RestoreRules.duration("small", 1, false), 3, "petite")
	H.eq(RestoreRules.duration("huge", 1, true), 240, "énorme avec pass")
	H.eq(RestoreRules.duration("huge", 4, true), 120, "énorme, vitesse max et pass")
	H.eq(RestoreRules.duration("huge", 1, false, true), 3, "première Gangue")
	local job = { gangueId = "g", startedAt = 100, duration = 25 }
	H.eq(RestoreRules.remaining(job, 110), 15, "restant")
	H.ok(RestoreRules.isDone(job, 125), "fini")
	H.eq(RestoreRules.instantRobux(0), 0, "rien à vendre")
	H.eq(RestoreRules.instantRobux(20), 5, "palier 1")
	H.eq(RestoreRules.instantRobux(480), 49, "palier 4")
	H.eq(RestoreRules.instantRobux(5000), 99, "plafond")
	H.eq(RestoreRules.nextTablePrice(1, 1), 3000, "2e table")
	H.eq(RestoreRules.nextTablePrice(4, 1), nil, "max")
	H.eq(RestoreRules.freeTable({ [1] = job }, 2), 2, "table libre")
	H.eq(RestoreRules.freeTable({ [1] = job }, 1), nil, "aucune")
end)

H.test("Tombeau : phase du bandeau (ouvert, effondrement, fini)", function()
	local st = { tombOpen = true, collapsing = true, tombEndsAt = 1000, refillAt = 1012 }
	local p1, left1 = PitRules.tombPhase(st, 900)
	H.eq(p1, "open", "ouvert")
	H.eq(left1, 100, "temps restant ouvert")
	st.tombOpen = false
	local p2, left2 = PitRules.tombPhase(st, 1005)
	H.eq(p2, "collapse", "effondrement")
	H.eq(left2, 7, "temps restant effondrement")
	H.eq((PitRules.tombPhase(st, 1013)), nil, "rebouché : plus de bandeau")
	H.eq((PitRules.tombPhase({ tombOpen = false, tombEndsAt = 0 }, 5)), nil, "Gouffre normal")
	H.eq((PitRules.tombPhase(nil, 5)), nil, "pas encore d'état")
end)

H.test("Site du Gouffre : moyenne des Ailes des joueurs, égalité vers le bas", function()
	local PitRules = H.shared("PitRules")
	local aztec = H.shared("WingRules").get("Aztec")
	local wasOpen = aztec.enabled
	aztec.enabled = false -- la règle de la moyenne seule (l'Aztèque a son test plus bas)
	H.eq(PitRules.siteForPlayers({}).id, "Classic", "personne : Classique")
	H.eq(PitRules.siteForPlayers({ "Egypt", "Egypt" }).id, "Egypt", "tous Égypte")
	H.eq(PitRules.siteForPlayers({ "Classic", "Egypt" }).id, "Classic", "1 et 2 : égalité, vers le bas")
	H.eq(PitRules.siteForPlayers({ "Classic", "Egypt", "Egypt" }).id, "Egypt", "moyenne 1,67 : Égypte")
	H.eq(PitRules.siteForPlayers({ "Classic", "Classic", "Egypt" }).id, "Classic", "moyenne 1,33 : Classique")
	H.eq(PitRules.siteForPlayers({ "Aztec", "Aztec" }).id, "Classic", "Aile Aztèque coupée : elle ne compte pas")
	aztec.enabled = wasOpen
end)

H.test("Site facile (Aztèque) : un seul joueur avec l'Aile suffit, jamais sans lui", function()
	local PitRules = H.shared("PitRules")
	local Wings = H.shared("Config/Wings")
	local site, aztec
	for _, s in Pit.Sites do
		site = if s.id == "Aztec" then s else site
	end
	for _, w in Wings.List do
		aztec = if w.id == "Aztec" then w else aztec
	end
	H.eq(site.enabled, aztec.enabled, "un seul interrupteur")
	local enabled = site.enabled
	site.enabled, aztec.enabled = true, true -- comme à la sortie
	local one = PitRules.siteForPlayers({ "Classic", "Classic", "Classic", "Classic", "Aztec" }).id
	local none = PitRules.siteForPlayers({ "Classic", "Classic" }).id
	local all = PitRules.siteForPlayers({ "Egypt", "Egypt" }).id
	local mixed = PitRules.siteForPlayers({ "Classic", "Classic", "Classic", "Egypt" }).id
	site.enabled, aztec.enabled = enabled, enabled
	H.eq(one, "Aztec", "1 joueur sur 5")
	H.eq(none, "Classic", "personne n'a l'Aile")
	H.eq(all, "Egypt", "tous en Égypte : Égypte")
	H.eq(mixed, "Aztec", "un Égyptien chez les débutants : jamais les blocs x45")
end)

H.test("Tombeau : seuil selon les joueurs, annonce, ouverture forcée après 1 h, puits central", function()
	local PitRules = H.shared("PitRules")
	local near = function(a, b)
		return math.abs(a - b) < 1e-9
	end
	H.eq(PitRules.coreBlockCount(), 2 * PitRules.columnCount(), "Noyau : 2 rangées de 253 blocs")
	H.eq(PitRules.tombNeeded(1), 30, "seul : 30 blocs")
	H.eq(PitRules.tombNeeded(0), 30, "0 compte comme 1")
	H.eq(PitRules.tombNeeded(4), 120, "4 joueurs : 120 blocs")
	H.eq(PitRules.tombNeeded(11), 330, "11 joueurs : 330 blocs")
	H.ok(PitRules.tombNeeded(11) <= PitRules.coreBlockCount() * Pit.Tomb.maxCoreShare, "jamais plus que le plafond")
	H.ok(near(Pit.Tomb.soonFactor, 0.7), "annonce à 70 %")
	H.ok(not PitRules.tombForced(100, 100 + 3599), "59 min 59 : pas encore")
	H.ok(PitRules.tombForced(100, 100 + 3600), "1 h : forcé")
	local shaft = PitRules.shaftColumns(12345)
	H.eq(#shaft, 9, "puits 3 x 3")
	-- Jauge : 30 blocs du Noyau suffisent seul, pas à 8 joueurs (240) ; à 3 joueurs (90), 63 blocs = annonce « bientôt ».
	H.ok(PitRules.isTombOpen(30, 1), "seul : ouvert à 30")
	H.ok(not PitRules.isTombOpen(239, 8), "8 joueurs : pas à 239")
	H.ok(PitRules.isTombOpen(240, 8), "8 joueurs : ouvert à 240")
	H.ok(PitRules.isTombSoon(63, 3), "3 joueurs : bientôt à 63")
	H.ok(not PitRules.isTombSoon(62, 3), "3 joueurs : pas encore à 62")
end)

H.test("Noyau : dernière couche, minHits coups quelle que soit la pioche, jamais de bloc spécial", function()
	local core = Pit.Layers[#Pit.Layers]
	H.ok(core.core == true, "la dernière couche est le Noyau")
	H.eq(PitRules.depth, 36, "le Gouffre garde ses 36 rangées (coque de la place inchangée)")
	for _, site in Pit.Sites do
		for seed = 1, 20 do
			local block = PitRules.blockAt(site, seed, seed % 5 - 2, PitRules.depth, 0)
			H.eq(block.special, nil, "pas de bloc spécial dans le Noyau")
			for level = core.minPickaxe, 12 do
				local damage = ToolRules.hitDamage(level, site, 10, block.health, core.minHits)
				H.eq(
					math.ceil(block.health / damage),
					core.minHits,
					site.id .. " pioche " .. level .. " : minHits coups"
				)
			end
		end
	end
	H.ok(PitRules.isCoreRow(PitRules.depth), "rangée du fond")
	H.ok(not PitRules.isCoreRow(PitRules.depth - core.rows), "rangée au-dessus : cristal")
	H.ok(not PitRules.isCoreRow(0) and not PitRules.isCoreRow(PitRules.depth + 1), "hors du Gouffre")
end)

H.test("Tombeau : Fouille de l'Aile, compte à rebours de l'équipe", function()
	local DigRules = H.shared("DigRules")
	local ExpeditionRules = H.shared("ExpeditionRules")
	H.eq((DigRules.tombDigFor("Classic") :: any).id, "Classic", "Classique")
	H.eq((DigRules.tombDigFor("Egypt") :: any).id, "Egypt", "Égypte")
	H.eq((DigRules.tombDigFor("Prehistory") :: any).id, "Classic", "Aile sans Fouille : repli Classique")
	H.eq(ExpeditionRules.queueLeft(100, 100), 20, "20 s au départ")
	H.eq(ExpeditionRules.queueLeft(100, 112.5), 8, "arrondi au-dessus")
	H.eq(ExpeditionRules.queueLeft(100, 200), 0, "jamais négatif")
end)
