--!nocheck
-- Tests de la sauvegarde du Gouffre : nettoyage, cycle de vie d'une Gangue, rien n'est jamais perdu.
local H = ...

local PitData = H.shared("PitData")

local function gangue(rarity)
	return { item = "art_easel", rarity = rarity or "Common", size = "small", state = "bag", foundAt = 1, order = 0 }
end

H.test("sanitize : valeur absente ou abîmée -> état neuf valide", function()
	local s = PitData.sanitize(nil)
	H.eq(s.pickaxe, 1, "pioche")
	H.eq(s.tables, 1, "tables")
	local bad = PitData.sanitize({ pickaxe = 99, backpack = -3, tables = "x", speed = 0 / 0, gangues = "nope" })
	H.eq(bad.pickaxe, 12, "pioche plafonnée")
	H.eq(bad.backpack, 1, "sac plancher")
	H.eq(bad.tables, 1, "tables par défaut")
	H.eq(bad.speed, 1, "NaN refusé")
end)

H.test("sanitize : garde les Gangues lisibles, répare les restaurations cassées", function()
	local s = PitData.sanitize({
		tables = 2,
		gangues = {
			a = {
				item = "x",
				rarity = "Rare",
				size = "medium",
				state = "restoring",
				table = 1,
				startedAt = 10,
				duration = 25,
				order = 1,
			},
			b = {
				item = "y",
				rarity = "Rare",
				size = "medium",
				state = "restoring",
				table = 1,
				startedAt = 12,
				duration = 25,
				order = 2,
			},
			c = { item = "z", rarity = "Epic", state = "restoring", table = 9, startedAt = 1, duration = 5, order = 3 },
			d = { item = "w", rarity = "Common", state = "bizarre", order = 4 },
			e = { rarity = "Common" }, -- illisible : pas d'item
		},
	})
	H.eq(s.gangues.a.state, "restoring", "a garde sa table")
	H.eq(s.gangues.b.state, "queued", "b doublon -> file")
	H.eq(s.gangues.c.state, "queued", "table inexistante -> file")
	H.eq(s.gangues.d.state, "queued", "état inconnu -> file")
	H.ok(s.gangues.e == nil, "illisible ignorée")
	H.eq(s.nextOrder, 5, "ordre suivant")
end)

H.test("cycle : sac -> dépôt -> restauration -> prête -> relique", function()
	local s = PitData.newState()
	H.ok(PitData.addToBag(s, "g1", gangue("Rare"), 2), "1")
	H.ok(PitData.addToBag(s, "g2", gangue(), 2), "2")
	H.ok(not PitData.addToBag(s, "g3", gangue(), 2), "sac plein")
	H.ok(not PitData.addToBag(s, "g1", gangue(), 9), "identifiant déjà pris")
	H.eq(PitData.deposit(s), 2, "dépôt")
	local firstFlags = {}
	local started = PitData.startJobs(s, 100, function(g, first)
		table.insert(firstFlags, first)
		return if first then 3 else 25
	end)
	H.eq(#started, 1, "une seule table")
	H.eq(started[1], "g1", "la plus ancienne d'abord")
	H.ok(firstFlags[1] == true, "première Gangue = rapide")
	H.eq(#PitData.finishJobs(s, 102), 0, "pas encore")
	local done = PitData.finishJobs(s, 103)
	H.eq(done[1], "g1", "finie")
	local again = PitData.startJobs(s, 103, function(_, first)
		H.ok(not first, "la deuxième n'est plus rapide")
		return 25
	end)
	H.eq(again[1], "g2", "table libérée")
	local g = PitData.consume(s, "g1")
	H.eq(g.rarity, "Rare", "relique")
	H.eq(s.restored, 1, "compteur")
	H.ok(PitData.consume(s, "g2") == nil, "pas prête : jamais consommée")
	H.ok(PitData.finishNow(s, "g2"), "instantané")
	H.ok(PitData.consume(s, "g2") ~= nil, "consommée après l'instantané")
	H.eq(PitData.total(s), 0, "vide")
end)

H.test("publicView ne révèle jamais la rareté", function()
	local s = PitData.newState()
	PitData.addToBag(s, "g", gangue("Secret"), 5)
	local view = PitData.publicView(s)
	H.eq(#view, 1, "une ligne")
	H.ok(view[1].rarity == nil and view[1].item == nil and view[1].mutation == nil, "rien de secret")
	H.eq(view[1].size, "small", "taille")
end)

H.test("addGift : Gangue offerte dans le sac, même plein", function()
	local s = PitData.newState()
	PitData.addToBag(s, "b", gangue(), 1)
	H.ok(PitData.addGift(s, "t", gangue("Legendary")), "ajoutée")
	H.eq(s.gangues.t.state, "bag", "dans le sac")
	H.eq(s.gangues.b.state, "bag", "le sac n'a pas bougé")
	H.ok(not PitData.addToBag(s, "u", gangue(), 1), "sac plein : creuser attend")
	H.ok(not PitData.addGift(s, "t", gangue()), "identifiant déjà pris")
	H.eq(PitData.deposit(s), 2, "tout part à l'Atelier quand le joueur le décide")
end)

H.test("Contenu du sac par taille : seulement l'état demandé, tailles inconnues ignorées", function()
	local list = {
		{ id = "a", size = "small", state = "bag" },
		{ id = "b", size = "small", state = "bag" },
		{ id = "c", size = "large", state = "bag" },
		{ id = "d", size = "huge", state = "queued" },
		{ id = "e", size = "giant??", state = "bag" },
	}
	local counts = PitData.sizeCounts(list, "bag")
	H.eq(counts.small, 2, "2 petites")
	H.eq(counts.medium, 0, "0 moyenne (la case existe quand même)")
	H.eq(counts.large, 1, "1 grande")
	H.eq(counts.huge, 0, "l'énorme est à l'Atelier, pas dans le sac")
	H.eq(counts["giant??"], nil, "taille inconnue ignorée")
	H.eq(#PitData.Sizes, 4, "4 tailles")
	local Pit = H.shared("Config/Pit")
	for rarity, size in Pit.GangueSizeByRarity do
		H.ok(table.find(PitData.Sizes, size) ~= nil, rarity .. " a une taille affichable")
	end
end)
