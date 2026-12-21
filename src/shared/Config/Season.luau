--!strict

-- Pass de Saison : DONNÉES seulement. Décision (conseil, 2026-11-02) : XP de saison PUR gagné en jouant (jamais lié au niveau de Rebirth), 60 paliers de 1 000 XP, piste gratuite + piste
-- premium (le premium est rétroactif : il débloque aussi les paliers déjà atteints). Récompenses réservées aux objets DÉTERMINISTES (pièces en minutes de revenu,
-- cosmétiques, une caisse basique GRATUITE par palier clé) : jamais d'immunité au vol, jamais de Fragments, aucune caisse dans la piste premium (pas de loterie payante), aucun revenu permanent.
-- Anti-triche : tout l'XP est calculé côté serveur, avec des plafonds par jour et par source ; le vol et le simple temps passé ne donnent JAMAIS d'XP.
-- Une saison dure 8 semaines ; après la fin, les récompenses atteintes restent réclamables pendant `claimGraceDays` jours, puis la saison est close. Saison suivante = une nouvelle ligne.

export type Reward = {
	kind: string, -- "coins" (minutes de revenu), "crate" (caisse basique), "cosmetic"
	minutes: number?, -- coins : valeur en minutes du revenu actuel
	count: number?, -- crate : quantité
	id: string?, -- cosmetic : identifiant sauvegardé dans data.cosmetics
	nameKey: string?, -- cosmetic : nom affiché
}

export type SeasonDef = {
	id: number,
	nameKey: string,
	startUnix: number, -- 00:00 UTC du premier jour
	durationDays: number,
	claimGraceDays: number,
	premiumGamePassId: number, -- game pass Roblox du premium de CETTE saison (0 = pas encore créé : « Bientôt »)
	premiumPriceRobux: number,
}

local Season = {}

Season.Current = {
	id = 1,
	nameKey = "season.1.name",
	startUnix = 1793577600, -- 2026-11-02 00:00 UTC (provisoire : à régler au lancement réel de la saison 1)
	durationDays = 56,
	claimGraceDays = 7,
	premiumGamePassId = 2089874508,
	premiumPriceRobux = 399,
} :: SeasonDef

Season.tierCount = 60
Season.xpPerTier = 1000 -- 60 000 XP au total ; avec ~1 500 XP par jour actif, la piste se termine en ~6 semaines

-- Sources d'XP (valeurs de départ, à équilibrer en bêta fermée).
Season.Sources = {
	-- XP d'un achat de relique (2026-11-15, décisions de l'utilisateur) : plus de plafond PROPRE aux achats de reliques ni de plafond d'XP par jour ; chaque relique rapporte moins qu'avant et
	-- l'XP CROÎT AVEC LA RARETÉ (Commune 6, Peu commune 8, Rare 12, puis le double à chaque rareté : 24, 48, 96, 192, 384). Simulation du 2026-11-15 : joueur normal (5 jours sur 7) environ
	-- palier 29 sur 60 à la fin de la saison, très actif qui achète peu (30 reliques par jour) fini vers le jour 56. Les limites propres à une source restent (connexion, expéditions).
	relicByRarity = {
		Common = 6,
		Uncommon = 8,
		Rare = 12,
		Epic = 24,
		Legendary = 48,
		Mythic = 96,
		Divine = 192,
		Secret = 384,
	},
	expeditionVictory = 250,
	expeditionDefeat = 100,
	expeditionDailyCount = 3, -- expéditions payées en XP par jour
	rebirth = 1500, -- UNE fois par saison (un Rebirth ne doit pas écraser le reste de la progression)
	login = 100, -- une fois par jour
}

-- Valeur d'un palier de pièces : `minutes` de revenu actuel, avec ce minimum pour les débutants.
Season.coinsFloor = 500

local function reward(kind: string, fields: { [string]: any }): Reward
	fields.kind = kind
	return fields :: any
end

-- Piste gratuite et premium : construites palier par palier (une ligne par palier, jamais deux récompenses de même piste sur un palier).
Season.Tiers = {} :: { { free: Reward?, premium: Reward? } }
for tier = 1, Season.tierCount do
	local free: Reward? = reward("coins", { minutes = 3 })
	local premium: Reward? = nil
	-- Piste gratuite : pièces, caisses basiques gratuites et deux titres. Les paliers 5, 15, 25... donnaient un ticket de fouille : tickets
	-- supprimés le 2026-12-21, remplacés par plus de pièces (ni Fragments ni caisse en plus : règle de la Saison ci-dessus).
	if tier % 10 == 5 then
		free = reward("coins", { minutes = 10 })
	end
	if tier == 20 or tier == 40 or tier == 60 then
		free = reward("crate", { count = 1 })
	end
	if tier == 10 then
		free = reward("cosmetic", { id = "season1_title_recruit", nameKey = "cosmetic.season1.recruit" })
	end
	if tier == 30 then
		free = reward("cosmetic", { id = "season1_title_regular", nameKey = "cosmetic.season1.regular" })
	end
	-- Piste premium : cosmétiques exclusifs et des pièces (les anciens paliers à tickets donnent plus de pièces depuis le 2026-12-21).
	if tier % 3 == 0 then
		premium = reward("coins", { minutes = 8 }) -- audit 2026-11-05 : 5 min était trop maigre pour 399 R$ (les caisses restent interdites dans la piste premium : pas de loterie payante)
	end
	if tier == 10 or tier == 25 or tier == 40 then
		premium = reward("coins", { minutes = 15 })
	end
	if tier == 55 then
		premium = reward("coins", { minutes = 20 })
	end
	if tier == 1 then
		premium = reward("cosmetic", { id = "season1_title_patron", nameKey = "cosmetic.season1.patron" })
	end
	if tier == 20 then
		premium = reward("cosmetic", { id = "season1_frame_gold", nameKey = "cosmetic.season1.frame" })
	end
	if tier == 40 then
		premium = reward("cosmetic", { id = "season1_aura_dawn", nameKey = "cosmetic.season1.aura" })
	end
	if tier == 60 then
		premium = reward("cosmetic", { id = "season1_title_grand", nameKey = "cosmetic.season1.grand" })
	end
	Season.Tiers[tier] = { free = free, premium = premium }
end

return Season
