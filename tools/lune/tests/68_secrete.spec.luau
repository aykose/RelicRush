--!nocheck
-- Aile Secrète : reliques uniques (jamais vendues, volées, échangées ni perdues), Aile finie, variantes, sauvegarde, textes.
local H = ...

local SecretWing = H.shared("Config/SecretWing")
local SecretRules = H.shared("SecretRules")
local Relics = H.shared("Config/Relics")
local RelicInfo = H.shared("RelicInfo")
local RebirthRules = H.shared("RebirthRules")
local TradeRules = H.shared("TradeRules")
local CodexRules = H.shared("CodexRules")
local WingRules = H.shared("WingRules")
local Locale = H.shared("Config/Locale")

local function fullCodex(wing)
	local codex = {}
	for _, item in Relics.Items do
		if item.wing == wing and item.obtainable ~= false then
			codex[item.id] = true
		end
	end
	return codex
end

H.test("Aile Secrète : configuration", function()
	H.eq(WingRules.get(SecretWing.id), nil, "ni Gouffre, ni caisse, ni serveur pour elle")
	local sources = {}
	for _, reward in SecretWing.Rewards do
		sources[reward.item] = true
	end
	for _, find in SecretWing.Finds do
		H.eq(sources[find.item], nil, "une seule façon de l'obtenir")
		sources[find.item] = true
	end
	local uniques = 0
	for _, item in Relics.Items do
		if item.unique and not item.event then -- reliques d'event : 74_nouvel_an
			uniques += 1
			H.ok(sources[item.id], item.id .. " s'obtient quelque part")
			H.eq(item.wing, SecretWing.id, "Aile")
			H.eq(item.obtainable, false, "jamais au hasard")
			H.eq(RelicInfo.getIncome(item.id), 1, "rapporte très peu")
		end
		if item.wing == SecretWing.id and not item.event then
			local hint = SecretWing.Hints[item.id]
			H.ok(hint ~= nil or item.base ~= nil, "indice de " .. item.id)
			for _, key in { hint or "secret.hint.variant", item.nameKey } do
				H.ok(Locale.get("fr-fr", key) ~= key and Locale.get("en-us", key) ~= key, "texte " .. key)
			end
		end
	end
	H.eq(uniques, 6, "six reliques au départ")
end)

H.test("Aile Secrète : une relique unique ne se perd pas", function()
	H.eq(RelicInfo.getSellPrice("secret_key"), nil, "ne se vend pas")
	H.ok(RebirthRules.isKept("secret_key", 5), "gardée au Rebirth")
	local owner = { coins = 0, playTime = 1e9, relics = { a = { unique = true } } }
	H.eq(
		TradeRules.validateOffer({ relics = { "a" }, coins = 0 }, owner, true),
		"err.trade.unique",
		"ne s'échange pas"
	)
end)

H.test("Aile Secrète : Aile finie à 100 %", function()
	local state = SecretRules.newState()
	local codex = fullCodex("Classic")
	H.eq(SecretRules.pendingRewards(codex, state)[1], "secret_crown", "Classique finie")
	H.eq(#SecretRules.pendingRewards(codex, state), 1, "pas l'Égypte")
	state.taken.secret_crown = true
	H.eq(#SecretRules.pendingRewards(codex, state), 0, "une seule fois")
	codex.art_palette = nil
	H.eq(#SecretRules.pendingRewards(codex, SecretRules.newState()), 0, "il en manque une")
end)

H.test("Aile Secrète : variantes, une par rareté et par Aile", function()
	local seen = {}
	for _, item in Relics.Items do
		if item.base ~= nil then
			local base = RelicInfo.getItem(item.base)
			H.ok(base ~= nil and base.obtainable ~= false, item.id .. " a une vraie base")
			H.eq(item.rarity, base.rarity, "même rareté")
			H.eq(item.wing, SecretWing.id, "Aile Secrète, pas celle de la base")
			H.eq(item.obtainable, false, "jamais tirée seule")
			H.eq(RelicInfo.getIncome(item.id), RelicInfo.getIncome(base.id), "même revenu que la base")
			H.ok(RebirthRules.isKept(item.id, 5), "gardée au Rebirth")
			local key = base.wing .. base.rarity
			H.eq(seen[key], nil, "une seule par rareté : " .. key)
			seen[key] = true
		end
	end
	for _, wing in { "Classic", "Egypt" } do
		for _, rarity in Relics.Rarities do
			H.ok(seen[wing .. rarity.id], "variante " .. wing .. " " .. rarity.id)
		end
	end
end)

H.test("Aile Secrète : tirage d'une variante", function()
	local codex = { art_gold_brush = true, art_palette = true }
	H.eq(SecretRules.rollVariant(codex, "art_gold_brush", 0), "variant_brush", "1 sur 2000")
	H.eq(SecretRules.rollVariant(codex, "art_gold_brush", 0.00049), "variant_brush", "juste dedans")
	H.eq(SecretRules.rollVariant(codex, "art_gold_brush", 0.0005), "art_gold_brush", "juste dehors")
	H.eq(SecretRules.rollVariant({}, "art_gold_brush", 0), "art_gold_brush", "base pas encore débloquée")
	H.eq(SecretRules.rollVariant(codex, "art_palette", 0), "art_palette", "pas de variante")
end)

H.test("Aile Secrète : une relique exigée par le Rebirth n'est pas remplacée", function()
	local base, level = nil, nil
	for candidate = 0, 60 do
		for _, item in Relics.Items do
			if base == nil and item.base ~= nil and RebirthRules.isRequiredItem(item.base, candidate) then
				base, level = item.base, candidate
			end
		end
	end
	H.ok(base ~= nil, "au moins une base est exigée à un niveau")
	local data = { codex = { [base] = true }, rebirths = level, relics = {}, loot = { reserve = {} } }
	H.eq(SecretRules.rollFor(data, base, 0), base, "exigée et manquante : la vraie relique")
	data.loot.reserve = { { item = base } }
	H.eq(SecretRules.rollFor(data, base, 0), RelicInfo.variantOf(base), "déjà en Réserve : la variante peut sortir")
	data.loot.reserve = {}
	data.relics = { a = { item = base } }
	H.eq(SecretRules.rollFor(data, base, 0), RelicInfo.variantOf(base), "déjà au musée : la variante peut sortir")
end)

H.test("Aile Secrète : sauvegarde et bonus", function()
	local clean = SecretRules.sanitize({ taken = { secret_key = true, inconnue = true, secret_owl = "oui" } })
	H.eq(CodexRules.encode(clean.taken), "secret_key", "seulement les vraies")
	local codex = {}
	for _, item in Relics.Items do
		if item.wing == SecretWing.id then
			codex[item.id] = true
		end
	end
	H.eq(CodexRules.bonusForWing(codex, SecretWing.id), 0, "pas de bonus de revenu")
	H.eq(CodexRules.bonuses(codex)[SecretWing.id], nil, "pas de bonus de revenu (liste)")
end)
