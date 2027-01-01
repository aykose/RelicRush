--!nocheck
-- Aile Aztèque : 24 reliques (5/4/4/3/3/2/2/1), chacune avec son modèle et son nom dans les 4 langues.
local H = ...

local Relics = H.shared("Config/Relics")
local RelicModels = H.shared("Config/RelicModels")
local Locale = H.shared("Config/Locale")

H.test("Aztèque : 24 reliques, bonnes raretés, modèle et nom partout", function()
	local counts, total = {}, 0
	for _, item in Relics.Items do
		if item.wing == "Aztec" then
			total += 1
			counts[item.rarity] = (counts[item.rarity] or 0) + 1
			H.ok(RelicModels.get(item.id) ~= nil, "modèle de " .. item.id)
			for _, lang in { "en", "fr", "ru", "pt" } do
				H.ok(Locale.Strings[lang][item.nameKey] ~= nil, item.id .. " en " .. lang)
			end
		end
	end
	H.eq(total, 24, "24 reliques")
	local wanted = { Common = 5, Uncommon = 4, Rare = 4, Epic = 3, Legendary = 3, Mythic = 2, Divine = 2, Secret = 1 }
	for rarity, count in wanted do
		H.eq(counts[rarity], count, rarity)
	end
end)

H.test("Aztèque ouverte : Rebirth 1, mêmes serveurs, avant l'Égypte, reliques exigées trouvables", function()
	local Wings = H.shared("Config/Wings")
	local WingRules = H.shared("WingRules")
	local MatchmakingRules = H.shared("MatchmakingRules")
	local RebirthRules = H.shared("RebirthRules")
	local Rebirth = H.shared("Config/Rebirth")
	local aztec = WingRules.get("Aztec")
	local before = aztec.enabled
	aztec.enabled = true
	local best = { WingRules.best(0), WingRules.best(1), WingRules.best(9), WingRules.best(10) }
	local brackets = {}
	for level = 0, 10 do
		table.insert(brackets, MatchmakingRules.bracketFor(level))
	end
	-- Rebirth 5 (Classique) depuis l'Aztèque : changer d'Aile ; Rebirth 3 (Aztèque) depuis l'Aztèque : rien à changer.
	local toClassic = RebirthRules.wingToChoose(RebirthRules.evaluate({}, 4), "Aztec", 4)
	local stay = RebirthRules.wingToChoose(RebirthRules.evaluate({}, 4), "Classic", 4)
	local need = { relics = Rebirth.AztecRelics[3], coins = 1 }
	local toAztec = RebirthRules.wingToChoose(RebirthRules.evaluateLevel(need, {}), "Classic", 2)
	local done = RebirthRules.wingToChoose(
		RebirthRules.evaluateLevel(need, { a = { item = "aztec_eagle_helmet" } }),
		"Classic",
		2
	)
	-- Rebirth 10 : les deux reliques trouvées, il manque le set Classique.
	local set = RebirthRules.wingToChoose(
		RebirthRules.evaluate({ a = { item = "art_discobolus" }, b = { item = "art_creation_adam" } }, 9),
		"Aztec",
		9
	)
	aztec.enabled = before
	H.eq(table.concat(best, ","), "Classic,Aztec,Aztec,Egypt", "meilleure Aile")
	H.eq(table.concat(brackets, ","), "1,1,1,1,1,1,1,1,1,1,2", "paliers inchangés")
	H.eq(toClassic, "Classic", "vers la Classique")
	H.eq(stay, nil, "déjà dans la bonne Aile")
	H.eq(toAztec, "Aztec", "vers l'Aztèque")
	H.eq(done, nil, "relique déjà trouvée")
	H.eq(set, "Classic", "set Classique")
	H.eq(
		RebirthRules.wingToChoose(RebirthRules.evaluateLevel(need, {}), "Classic", 0),
		nil,
		"Aile pas débloquée : aucun message"
	)
	for level, relics in Rebirth.AztecRelics do
		for _, id in relics do
			local found = false
			for _, item in Relics.Items do
				found = found or (item.id == id and item.obtainable ~= false)
			end
			H.ok(found, `Rebirth {level} : {id} existe`)
		end
	end
	for index, wing in Wings.List do
		H.eq(wing.order, index, "ordre de " .. wing.id)
	end
end)

H.test("Rebirth 10, Aztèque ouverte : une Secrète de n'importe quelle Aile", function()
	local RebirthRules = H.shared("RebirthRules")
	H.eq(
		H.shared("Config/Rebirth").Levels[10].rarities ~= nil,
		H.shared("Config/Wings").aztecOpen,
		"demandée seulement Aile ouverte"
	)
	local function secret(item: string): boolean
		return RebirthRules.evaluateLevel({ coins = 1, rarities = { "Secret" } }, { a = { item = item } }).ok
	end
	H.ok(secret("art_mona_lisa"), "Secrète classique")
	H.ok(secret("aztec_fifth_sun"), "Secrète aztèque")
	H.ok(not secret("aztec_quetzalcoatl"), "une Divine ne suffit pas")
	local missing = RebirthRules.evaluateLevel({ coins = 1, rarities = { "Secret" } }, {})
	H.eq(RebirthRules.wingToChoose(missing, "Aztec", 9), nil, "toute Aile convient : pas de message")
end)

H.test("Fouille aztèque : complète, textes dans les 4 langues, ouverte avec l'Aile", function()
	local DigRules = H.shared("DigRules")
	local open = H.shared("Config/Wings").aztecOpen
	local dig = DigRules.get("Aztec")
	H.eq(dig.enabled, open, "suit l'interrupteur de l'Aile")
	H.eq(DigRules.tombDigFor("Aztec").id, if open then "Aztec" else "Classic", "Tombeau")
	H.eq(H.shared("RelicInfo").getItem("special_calendar") ~= nil, open, "relique cachée tant que l'Aile est secrète")
	if open then
		H.ok(DigRules.validate(dig))
	end
	local keys = { dig.nameKey, dig.tombNameKey, "relic.special_calendar", "secret.hint.calendar" }
	for _, key in { "pieceKey", "placedKey", "reservedKey", "endKey", "endReserveKey" } do
		table.insert(keys, dig.reward[key])
	end
	local models = H.shared("Config/EnemyModels")
	for _, enemy in H.shared("Config/Combat").Enemies do
		if enemy.id == dig.bossId or string.sub(enemy.id, 1, 6) == "jaguar" then
			table.insert(keys, enemy.nameKey)
			H.ok(models[enemy.id] ~= nil, "modèle de " .. enemy.id)
		end
	end
	H.eq(#keys, 13, "4 noms, 5 messages, 4 ennemis")
	for _, key in keys do
		for _, lang in { "en", "fr", "ru", "pt" } do
			H.ok(Locale.Strings[lang][key] ~= nil, key .. " en " .. lang)
		end
	end
end)

H.test("Aile Aztèque : chaque texte propre à l'Égypte a son jumeau aztèque", function()
	local checked = 0
	for _, lang in { "en", "fr", "ru", "pt" } do
		for key in Locale.Strings[lang] do
			if string.find(key, "%.Egypt") ~= nil then
				local twin = string.gsub(key, "%.Egypt", ".Aztec")
				H.ok(Locale.Strings[lang][twin] ~= nil, twin .. " en " .. lang)
				checked += 1
			end
		end
	end
	H.ok(checked >= 40, "les textes d'Égypte sont bien trouvés")
end)
