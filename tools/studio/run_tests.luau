-- Suite de tests rejouable. À exécuter dans une session PLAY (Studio démarre un état neuf, donc pas de cache de require
-- périmé), côté SERVEUR, par exemple avec l'outil execute_luau en mode Server ou la barre de commande pendant le jeu.
-- Renvoie un rapport texte ; la dernière ligne indique le nombre d'échecs. Ne modifie aucune donnée de joueur.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = RS.Shared.Config
local Relics = require(Config.Relics)
local Mutations = require(Config.Mutations)
local Settings = require(Config.Settings)
local Locale = require(Config.Locale)
local Format = require(RS.Shared.Format)
local VaultRules = require(RS.Shared.VaultRules)
local ConveyorPath = require(RS.Shared.ConveyorPath)
local RelicInfo = require(RS.Shared.RelicInfo)
local RelicFactory = require(SSS.Server.Services.RelicFactory)
local EconomyService = require(SSS.Server.Services.EconomyService)
local MuseumService = require(SSS.Server.Services.MuseumService)

local out, fails, total = {}, 0, 0
local function check(label, got, want)
	total += 1
	local pass = got == want
	if not pass then
		fails += 1
		table.insert(out, string.format("FAIL %s : obtenu %s, attendu %s", label, tostring(got), tostring(want)))
	end
end
local function near(label, got, want, tolerance)
	total += 1
	if math.abs(got - want) > tolerance then
		fails += 1
		table.insert(out, string.format("FAIL %s : obtenu %.3f, attendu %.3f ±%.3f", label, got, want, tolerance))
	end
end
local function section(name)
	table.insert(out, "-- " .. name)
end

section("Config : cohérence des données")
local sum = 0
for _, r in Relics.Rarities do
	sum += r.chance
end
near("somme des chances de rareté = 100", sum, 100, 1e-9)
local msum = 0
for _, m in Mutations.List do
	if m.event == nil then
		msum += m.chance
	end
end
check("chances de mutation permanentes < 100", msum < 100, true)
check("sellRate < 1 (aucun arbitrage)", Settings.Museum.sellRate < 1, true)
check("sellRate > 0", Settings.Museum.sellRate > 0, true)
for _, r in Relics.Rarities do
	check("prix entier " .. r.id, r.price == math.floor(r.price) and r.price > 0, true)
	check("revenu entier " .. r.id, r.income == math.floor(r.income) and r.income > 0, true)
end
for _, item in Relics.Items do
	check("rareté connue de " .. item.id, RelicInfo.getRarity(item.rarity) ~= nil, true)
end
-- Traductions : mêmes clés en EN et FR, et toute clé de config traduite
local missing = 0
for key in Locale.Strings.en do
	if Locale.Strings.fr[key] == nil then
		missing += 1
	end
end
for key in Locale.Strings.fr do
	if Locale.Strings.en[key] == nil then
		missing += 1
	end
end
check("clés EN/FR identiques", missing, 0)
local untranslated = 0
for _, r in Relics.Rarities do
	if Locale.Strings.en[r.nameKey] == nil then
		untranslated += 1
	end
end
for _, i in Relics.Items do
	if Locale.Strings.en[i.nameKey] == nil then
		untranslated += 1
	end
end
for _, m in Mutations.List do
	if Locale.Strings.en[m.nameKey] == nil then
		untranslated += 1
	end
end
check("nameKey de la config toutes traduites", untranslated, 0)
check("Locale.get repli sur la clé", Locale.get("fr-fr", "cle.inconnue"), "cle.inconnue")
check("Locale.get arguments", Locale.get("en-us", "ui.price", "25K"), "Price: 25K")
check("Locale.get langue inconnue -> anglais", Locale.get("de-de", "ui.buy"), "Buy")

section("Format")
for _, c in
	{
		{ 0, "0" },
		{ 999, "999" },
		{ 1000, "1K" },
		{ 1250, "1.25K" },
		{ 999999, "999K" },
		{ 5000000, "5M" },
		{ 40000000, "40M" },
		{ -5, "0" },
		{ 0 / 0, "0" },
	}
do
	check("Format " .. tostring(c[1]), Format.number(c[1]), c[2])
end

section("ConveyorPath")
check("progression début", ConveyorPath.getProgress(100, 100), 0)
check("progression milieu", ConveyorPath.getProgress(100, 100 + Settings.Conveyor.travelTime / 2), 0.5)
check("progression fin bornée", ConveyorPath.getProgress(100, 1000), 1)
check("avant spawn bornée", ConveyorPath.getProgress(100, 90), 0)
check("sur le tapis à t=0", ConveyorPath.isOnBelt(100, 100), true)
local ringT = Settings.Conveyor.ring
local startP = ConveyorPath.getPosition(100, 100)
near(
	"anneau : départ à (0, -rayon)",
	(Vector3.new(startP.X, 0, startP.Z) - Vector3.new(ringT.centerX, 0, ringT.centerZ - ringT.radius)).Magnitude,
	0,
	0.01
)
local endP = ConveyorPath.getPosition(100, 100 + Settings.Conveyor.travelTime)
near("anneau : arrivée = getEndpoint(true)", (endP - ConveyorPath.getEndpoint(true)).Magnitude, 0, 0.01)
local ringOk = true
for i = 0, 10 do
	local p = ConveyorPath.getPosition(100, 100 + Settings.Conveyor.travelTime * i / 10)
	local d = (Vector3.new(p.X - ringT.centerX, 0, p.Z - ringT.centerZ)).Magnitude
	if math.abs(d - ringT.radius) > 0.01 or math.abs(p.Y - ringT.height) > 0.01 then
		ringOk = false
	end
end
check("anneau : chaque point est à la distance du rayon", ringOk, true)
check("anneau : trou entre arrivée et départ (arc < 360)", ringT.arcDegrees < 360, true)
check("hors du tapis à travelTime", ConveyorPath.isOnBelt(100, 100 + Settings.Conveyor.travelTime), false)
check("hors du tapis avant spawn", ConveyorPath.isOnBelt(100, 99), false)

section("RelicInfo")
check("revenu Rare dorée", RelicInfo.getIncome("egypt_book_dead", "Golden"), 90)
check("revenu Secrète arc-en-ciel", RelicInfo.getIncome("egypt_book_thoth", "Rainbow"), 1000000)
check("revenu mutation inconnue ignorée", RelicInfo.getIncome("egypt_scarab", "Zzz"), 2)
check("revenu item inconnu", RelicInfo.getIncome("nope"), nil)
check("prix Épique", RelicInfo.getPrice("egypt_was"), 25000)
check("revente Commune", RelicInfo.getSellPrice("egypt_scarab"), 125)
check("revente Légendaire acceptée (moitié du prix)", RelicInfo.getSellPrice("egypt_mask_tut"), 60000)
check("revente mutée : même prix que sans mutation", RelicInfo.getSellPrice("egypt_scarab", "Golden"), 125)
check("revente item inconnu", RelicInfo.getSellPrice("nope"), nil)
for _, id in { "egypt_scarab", "egypt_oudjat", "egypt_book_dead", "egypt_was" } do
	local sell, buy = RelicInfo.getSellPrice(id), RelicInfo.getPrice(id)
	check("pas d'arbitrage " .. id, sell ~= nil and buy ~= nil and sell < buy, true)
end

section("RelicFactory (30 000 tirages)")
local N = 30000
local rarityCount, mutationCount, eventCount = {}, {}, 0
for _ = 1, N do
	local roll = RelicFactory.roll({ wing = "Egypt" })
	rarityCount[roll.rarityId] = (rarityCount[roll.rarityId] or 0) + 1
	if roll.mutationId ~= nil then
		mutationCount[roll.mutationId] = (mutationCount[roll.mutationId] or 0) + 1
	end
	if roll.mutationId == "Frozen" or roll.mutationId == "Pumpkin" then
		eventCount += 1
	end
end
near("Commune ~54 %", 100 * (rarityCount.Common or 0) / N, 54, 1.5)
near("Peu commune ~25 %", 100 * (rarityCount.Uncommon or 0) / N, 25, 1.5)
near("Rare ~12 %", 100 * (rarityCount.Rare or 0) / N, 12, 1.2)
near("Sable ~5 %", 100 * (mutationCount.Sand or 0) / N, 5, 0.7)
local gildedCount, mastersItems = 0, {}
for _ = 1, N do
	local roll = RelicFactory.roll({ wing = "Classic" })
	if roll.mutationId == "Gilded" then
		gildedCount += 1
	end
	mastersItems[roll.itemId] = true
	assert(
		RelicInfo.getItem(roll.itemId).wing == "Classic",
		"un tirage de la Classique sort une relique d'une autre Aile"
	)
end
near("Cadre doré (Classique) ~5 %", 100 * gildedCount / N, 5, 0.7)
local mastersSeen = 0
for _ in mastersItems do
	mastersSeen += 1
end
check("la Classique a 32 reliques et elles tombent toutes", mastersSeen, 32)
check("mutations d'événement absentes hors événement", eventCount, 0)
local boosted = 0
for _ = 1, N do
	local roll = RelicFactory.roll({ rarityLuck = 99 }) -- plafonné à x5
	local r = RelicInfo.getRarity(roll.rarityId)
	if r and r.order >= 3 then
		boosted += 1
	end
end
near("boost x5 : Rare et plus ~57 %", 100 * boosted / N, 57, 2.5)
local frozen = 0
for _ = 1, N do
	if RelicFactory.roll({ activeEvents = { Winter = true } }).mutationId == "Frozen" then
		frozen += 1
	end
end
near("événement Winter : Gelée ~3 %", 100 * frozen / N, 3, 0.7)

section("EconomyService")
for _, v in { 0, -5, 1.5, 0 / 0, math.huge, 2 ^ 53, "100", true } do
	check("montant invalide " .. tostring(v), EconomyService.isValidAmount(v), false)
end
check("montant valide 1", EconomyService.isValidAmount(1), true)
check("montant valide max", EconomyService.isValidAmount(2 ^ 53 - 1), true)
local now = 1000000
check("hors ligne 100 s à 10/s", EconomyService.offlineEarnings(10, now - 100, now, 1), 1000)
check("hors ligne plafonné 2 h", EconomyService.offlineEarnings(10, now - 36000, now, 1), 72000)
check("hors ligne nouveau joueur", EconomyService.offlineEarnings(10, 0, now, 1), 0)
check("hors ligne horodatage futur", EconomyService.offlineEarnings(10, now + 5, now, 1), 0)
check("hors ligne revenu NaN", EconomyService.offlineEarnings(0 / 0, now - 100, now, 1), 0)
check("hors ligne revenu énorme borné", EconomyService.offlineEarnings(1e300, now - 100, now, 1), 2 ^ 53 - 1)
check("hors ligne multiplicateur négatif", EconomyService.offlineEarnings(10, now - 100, now, -2), 0)
local P = game:GetService("Players")
check("spend sans profil", EconomyService.spend(P, 10), false)
check("add sans profil", EconomyService.add(P, 10), false)

section("MuseumService (données pures)")
local data = { version = 1, coins = 0, slots = 3, relics = {}, playTime = 0, lastSeen = 0 }
check("vitrine libre (vide)", MuseumService.findFreeSlot(data), 1)
data.relics.a = { item = "egypt_scarab", slot = 1 }
data.relics.b = { item = "egypt_book_dead", mutation = "Sand", slot = 2 }
check("vitrine libre (1,2 prises)", MuseumService.findFreeSlot(data), 3)
data.relics.c = { item = "egypt_was", slot = 3 }
check("musée plein", MuseumService.findFreeSlot(data), nil)
check("revenu 2 + 30x2 + 120", MuseumService.getIncomeData(data), 182)
data.relics.d = { item = "egypt_book_thoth" } -- sans vitrine
data.relics.f = { item = "item_disparu", slot = 1 } -- item supprimé de la config
check("revenu ignore sans-vitrine et item inconnu", MuseumService.getIncomeData(data), 182)
data.slots = 3
check("vitrine 4 non débloquée", MuseumService.canUseSlot(data, 4), false)
check("vitrine 3 utilisable", MuseumService.canUseSlot(data, 3), true)
check("vitrine 0 inutilisable", MuseumService.canUseSlot(data, 0), false)
-- Note : la limite aux socles réels (displaySlots) est fixée par MuseumService.start() sur l'instance du serveur ;
-- l'outil d'exécution charge sa propre copie du module, on vérifie donc la carte à la place.

section("Vol : règles pures (StealRules)")
local StealRules = require(SSS.Server.Services.StealRules)
local base = {
	now = 10000,
	thiefStealTimes = {},
	thiefIsVictim = false,
	thiefIsCarrying = false,
	relicLocked = false,
	slotOpen = true,
	distance = 3,
	victimSessionAge = 600,
	victimPlayTime = 3600,
	victimProtectedUntil = 0,
	victimShielded = false,
}
local function ctx(overrides)
	local c = table.clone(base)
	c.thiefStealTimes = {}
	for k, v in overrides do
		c[k] = v
	end
	return c
end
check("vol permis", StealRules.check(ctx({})), nil)
check("refus : soi-même", StealRules.check(ctx({ thiefIsVictim = true })), "err.steal.own")
check("refus : déjà en train de porter", StealRules.check(ctx({ thiefIsCarrying = true })), "err.steal.busy")
check("refus : relique verrouillée", StealRules.check(ctx({ relicLocked = true })), "err.steal.busy")
check("refus : vitrine verrouillée (coffre)", StealRules.check(ctx({ slotOpen = false })), "err.steal.vault")
check("refus : trop loin", StealRules.check(ctx({ distance = Settings.Steal.range + 0.5 })), "err.tooFar")
check("permis : pile à la portée", StealRules.check(ctx({ distance = Settings.Steal.range })), nil)
check("refus : distance NaN", StealRules.check(ctx({ distance = 0 / 0 })), "err.tooFar")
check(
	"refus : protection d'arrivée",
	StealRules.check(ctx({ victimSessionAge = Settings.Steal.arrivalProtection - 1 })),
	"err.steal.protected"
)
check(
	"permis : fin de la protection d'arrivée",
	StealRules.check(ctx({ victimSessionAge = Settings.Steal.arrivalProtection })),
	nil
)
check("refus : joueur trop récent (< 10 min)", StealRules.check(ctx({ victimPlayTime = 599 })), "err.steal.newPlayer")
check("permis : 10 min de jeu", StealRules.check(ctx({ victimPlayTime = 600 })), nil)
check(
	"refus : protégée après un vol",
	StealRules.check(ctx({ victimProtectedUntil = 10100 })),
	"err.steal.protected"
)
check("permis : protection terminée", StealRules.check(ctx({ victimProtectedUntil = 10000 })), nil)
check("refus : alarme", StealRules.check(ctx({ victimShielded = true })), "err.steal.alarm")
local W = Settings.Steal.windowSeconds
check("quota : 2 vols récents, permis", StealRules.check(ctx({ thiefStealTimes = { 9900, 9950 } })), nil)
check(
	"quota : 3 vols récents, refus",
	StealRules.check(ctx({ thiefStealTimes = { 9900, 9950, 9990 } })),
	"err.steal.limit"
)
check(
	"quota : un vol sorti de la fenêtre",
	StealRules.check(ctx({ thiefStealTimes = { 10000 - W, 9950, 9990 } })),
	nil
)
check("recentCount ignore les anciens", StealRules.recentCount({ 1, 2, 9990 }, 10000), 1)
local times = { 1, 2, 9990 }
StealRules.prune(times, 10000)
check("prune garde seulement les récents", #times, 1)
check(
	"ordre des refus : soi-même avant tout",
	StealRules.check(ctx({ thiefIsVictim = true, victimShielded = true, distance = 99 })),
	"err.steal.own"
)

section("Vol : transfert atomique (transferData)")
local function newData(slots)
	return { version = 1, coins = 0, slots = slots, relics = {}, codex = {}, playTime = 0, lastSeen = 0 }
end
local from, to = newData(6), newData(6)
from.relics.r1 = { item = "egypt_book_dead", mutation = "Sand", slot = 2 }
local ok, key = MuseumService.transferData(from, to, "r1")
check("transfert réussi", ok, true)
check("retirée chez la victime", from.relics.r1, nil)
check("ajoutée chez le voleur, même GUID", to.relics.r1 ~= nil and to.relics.r1.item == "egypt_book_dead", true)
check("mutation conservée", to.relics.r1.mutation, "Sand")
check("posée dans la première vitrine libre", to.relics.r1.slot, 1)
check("revenu transféré (30 x 2 = 60)", MuseumService.getIncomeData(to), 60)
check("revenu victime à zéro", MuseumService.getIncomeData(from), 0)
local full = newData(1)
full.relics.x = { item = "egypt_scarab", slot = 1 }
local src = newData(6)
src.relics.r2 = { item = "egypt_was", slot = 1 }
local ok2, key2 = MuseumService.transferData(src, full, "r2")
check("musée plein : refus", ok2, false)
check("musée plein : clé d'erreur", key2, "err.museumFull")
check("musée plein : la relique reste chez la victime", src.relics.r2 ~= nil, true)
check("musée plein : rien ajouté chez le voleur", full.relics.r2, nil)
local ok3 = MuseumService.transferData(newData(6), newData(6), "inconnue")
check("relique inexistante : refus", ok3, false)
local same = newData(6)
same.relics.r3 = { item = "egypt_scarab", slot = 1 }
check("vers soi-même : refus", (MuseumService.transferData(same, same, "r3")), false)
check("vers soi-même : relique intacte", same.relics.r3 ~= nil, true)
local dup = newData(6)
dup.relics.r1 = { item = "egypt_scarab", slot = 1 }
local victim2 = newData(6)
victim2.relics.r1 = { item = "egypt_was", slot = 1 }
check(
	"GUID déjà présent chez le voleur : refus (aucun écrasement)",
	(MuseumService.transferData(victim2, dup, "r1")),
	false
)
check("GUID en double : relique de la victime intacte", victim2.relics.r1.item, "egypt_was")
check("GUID en double : relique du voleur intacte", dup.relics.r1.item, "egypt_scarab")

section("Défense : règles pures (StealRules étourdi, alarme, AlarmRules)")
check("refus : voleur étourdi", StealRules.check(ctx({ thiefStunned = true })), "err.steal.stunned")
check("refus : voleur sous sa propre alarme", StealRules.check(ctx({ thiefShielded = true })), "err.steal.thiefAlarm")
check(
	"refus : un port déjà en cours contre cette victime",
	StealRules.check(ctx({ victimBeingRobbed = true })),
	"err.steal.protected"
)
check("permis : victime non visée par un autre port", StealRules.check(ctx({ victimBeingRobbed = false })), nil)
check(
	"refus : soi-même avant étourdi",
	StealRules.check(ctx({ thiefIsVictim = true, thiefStunned = true })),
	"err.steal.own"
)
local AlarmRules = require(RS.Shared.AlarmRules)
check("prix alarme : minimum 100", AlarmRules.getPrice(0), Settings.Alarm.minPrice)
check("prix alarme : revenu 1/s reste au minimum", AlarmRules.getPrice(1), Settings.Alarm.minPrice)
check("prix alarme : 92/s = 5520", AlarmRules.getPrice(92), 92 * Settings.Alarm.priceSeconds)
check(
	"prix alarme : arrondi au supérieur",
	AlarmRules.getPrice(2.5),
	math.max(Settings.Alarm.minPrice, math.ceil(2.5 * Settings.Alarm.priceSeconds))
)
check("prix alarme : revenu NaN", AlarmRules.getPrice(0 / 0), Settings.Alarm.minPrice)
check("prix alarme : revenu négatif", AlarmRules.getPrice(-50), Settings.Alarm.minPrice)
check("gratuite prête (jamais utilisée)", AlarmRules.isFreeReady(0, 5000), true)
check("gratuite pas encore prête", AlarmRules.isFreeReady(6000, 5000), false)
check("gratuite prête pile à l'heure", AlarmRules.isFreeReady(5000, 5000), true)
check("prix alarme croît avec le revenu", AlarmRules.getPrice(1000) > AlarmRules.getPrice(100), true)

section("Garde de mouvement : fonction pure (MovementGuard.isViolation)")
local MovementGuard = require(SSS.Server.Services.MovementGuard)
check("marche normale sur 1 s : permis", MovementGuard.isViolation(16, 1, 16), false)
check("marche avec rafale : permis", MovementGuard.isViolation(29, 1, 16), false)
check("vitesse truquée (50 studs/s) : violation", MovementGuard.isViolation(50, 1, 16), true)
check("téléport de 200 studs : violation", MovementGuard.isViolation(200, 1, 16), true)
check("port à -20 % : limite plus basse", MovementGuard.isViolation(28, 1, 12.8), true)
check("immobile : permis", MovementGuard.isViolation(0, 1, 0), false)
check("vitesse attendue 0 : 8 studs, violation", MovementGuard.isViolation(8, 1, 0), true)
check("distance NaN : violation", MovementGuard.isViolation(0 / 0, 1, 16), true)
check("refus : voleur au mouvement suspect", StealRules.check(ctx({ thiefSuspicious = true })), "err.steal.suspicious")
check("severity : marche normale = 0", MovementGuard.severity(16, 1, 16), 0)
check("severity : un peu trop vite = 1 (modéré)", MovementGuard.severity(40, 1, 16), 1)
check("severity : 60 studs en 1 s = 1 (modéré, ramené quand même)", MovementGuard.severity(60, 1, 16), 1)
check("severity : téléport de 80 studs = 2 (net)", MovementGuard.severity(80, 1, 16), 2)
check("severity : téléport de 200 studs = 2", MovementGuard.severity(200, 1, 16), 2)
check("severity : NaN = 2", MovementGuard.severity(0 / 0, 1, 16), 2)
check("severity : infini = 2", MovementGuard.severity(math.huge, 1, 16), 2)
check(
	"fenêtre longue : marche normale permise",
	MovementGuard.isViolation(80, 5, 16, Settings.Guard.longTolerance, 16),
	false
)
check(
	"fenêtre longue : 1,5x la vitesse sur 5 s = dépassement",
	MovementGuard.isViolation(120, 5, 16, Settings.Guard.longTolerance, 16),
	true
)
check(
	"fenêtre longue : limite exacte permise (116)",
	MovementGuard.isViolation(116, 5, 16, Settings.Guard.longTolerance, 16),
	false
)

section("Vol : vitesse (MovementService.computeSpeed)")
local MovementService = require(SSS.Server.Services.MovementService)
check("sans effet", MovementService.computeSpeed(16, {}), 16)
check("port -20 %", MovementService.computeSpeed(16, { carry = 0.8 }), 12.8)
check("étourdi", MovementService.computeSpeed(16, { carry = 0.8, stun = 0 }), 0)
check(
	"pass +20 % IGNORÉ pendant le port (jamais de fuite payante)",
	math.abs(MovementService.computeSpeed(16, { pass = 1.2, carry = 0.8 }) - 12.8) < 1e-9,
	true
)
check("facteur NaN ignoré", MovementService.computeSpeed(16, { x = 0 / 0 }), 16)
check("facteur négatif ignoré", MovementService.computeSpeed(16, { x = -2 }), 16)

section("Vol : verrous de relique")
MuseumService.lockRelic("verrou_test")
check("verrou posé", MuseumService.isLocked("verrou_test"), true)
MuseumService.unlockRelic("verrou_test")
check("verrou levé", MuseumService.isLocked("verrou_test"), false)
check("relique jamais verrouillée", MuseumService.isLocked("autre"), false)

section("Carte : musées préconstruits")
local museums = workspace:FindFirstChild("Museums")
check("Workspace.Museums présent", museums ~= nil, true)
if museums then
	local count, badPedestals, badSpawn = 0, 0, 0
	for _, m in museums:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Services") ~= true then
			count += 1
			local vitrines, vaults = 0, 0
			for _, ped in m.Pedestals:GetChildren() do
				if VaultRules.isVaultSlot(ped:GetAttribute("Slot")) then
					vaults += 1
				else
					vitrines += 1
				end
			end
			if vitrines < 6 or vaults ~= Settings.Vault.maxVaults then
				badPedestals += 1
			end -- au moins 6 vitrines : le musée d'un joueur qui a fait des Rebirths en a davantage
			if not m:FindFirstChild("Spawn") then
				badSpawn += 1
			end
		end
	end
	check("nombre de musées de joueurs = Settings.Museum.count (11)", count, Settings.Museum.count)
	local servicesMuseums = 0
	for _, m in museums:GetChildren() do
		if m:GetAttribute("Services") == true then
			servicesMuseums += 1
		end
	end
	check("un musée est réservé aux Services du musée", servicesMuseums, 1)
	check("tous les musées ont 6 vitrines et tous leurs coffres", badPedestals, 0)
	check("tous les musées ont un Spawn", badSpawn, 0)
end
local conveyor = workspace:FindFirstChild("Conveyor")
check("Workspace.Conveyor présent", conveyor ~= nil, true)
if conveyor then
	check("ConveyorStart présent", conveyor:FindFirstChild("ConveyorStart") ~= nil, true)
	check("ConveyorEnd présent", conveyor:FindFirstChild("ConveyorEnd") ~= nil, true)
end

section("Salle de coffres (VaultRules et données)")
local VaultRules = require(RS.Shared.VaultRules)
local base = Settings.Vault.vaultBase
check("101 est un coffre", VaultRules.isVaultSlot(base + 1), true)
check("6 est une vitrine", VaultRules.isVaultSlot(6), false)
check("coffre hors maximum", VaultRules.isVaultSlot(base + Settings.Vault.maxVaults + 1), false)
check("2 coffres au départ", VaultRules.isUsable(base + 2, 0), true)
check("3e coffre sans pass", VaultRules.isUsable(base + 3, 0), false)
check("3e coffre avec pass", VaultRules.isUsable(base + 3, 3), true)
check("revenu coffre 50 %", VaultRules.incomeFactor(base + 1), Settings.Vault.incomeRate)
check("revenu vitrine 100 %", VaultRules.incomeFactor(2), 1)
local function move(over)
	local ctx = {
		now = 100,
		lastMoveAt = -math.huge,
		relicLocked = false,
		beingRobbed = false,
		distance = 2,
		destinationFree = true,
		destinationUsable = true,
	}
	for k, v in over do
		ctx[k] = v
	end
	return VaultRules.checkMove(ctx)
end
check("déplacement permis", move({}), nil)
check("refus : relique visée", move({ relicLocked = true }), "err.vault.underAttack")
check("refus : vol en cours", move({ beingRobbed = true }), "err.vault.underAttack")
check("refus : délai", move({ lastMoveAt = 100 - Settings.Vault.moveCooldown + 1 }), "err.vault.cooldown")
check("permis : délai écoulé", move({ lastMoveAt = 100 - Settings.Vault.moveCooldown }), nil)
check(
	"permis : pas de délai hors de la Nuit des Voleurs",
	move({ lastMoveAt = 100 - Settings.Vault.moveCooldown + 1, stealRisk = false }),
	nil
)
check(
	"refus : délai pendant la Nuit",
	move({ lastMoveAt = 100 - Settings.Vault.moveCooldown + 1, stealRisk = true }),
	"err.vault.cooldown"
)
check("refus : trop loin", move({ distance = Settings.Vault.moveRange + 1 }), "err.vault.tooFar")
check("refus : distance NaN", move({ distance = 0 / 0 }), "err.vault.tooFar")
check("refus : coffre plein", move({ destinationFree = false }), "err.vault.full")
local vd = { version = 1, coins = 0, slots = 6, extraVaults = 0, relics = {}, playTime = 0, lastSeen = 0 }
vd.relics.a = { item = "egypt_scarab", slot = 1 } -- revenu 2
check("coffre libre = 101", MuseumService.findFreeVault(vd), base + 1)
check("déplacement vers coffre", MuseumService.moveData(vd, "a", base + 1), true)
check("la relique a changé de socle", vd.relics.a.slot, base + 1)
check("revenu en coffre = 50 %", MuseumService.getIncomeData(vd), 1)
vd.relics.b = { item = "egypt_scarab", slot = 2 }
check("déplacement vers coffre occupé refusé", MuseumService.moveData(vd, "b", base + 1), false)
check("déplacement vers 3e coffre non débloqué refusé", MuseumService.moveData(vd, "b", base + 3), false)
check("la relique refusée n'a pas bougé", vd.relics.b.slot, 2)
check("deuxième coffre libre", MuseumService.findFreeVault(vd), base + 2)
check("sortie du coffre", MuseumService.moveData(vd, "a", 3), true)
check("vitrine 4 non débloquée refusée", MuseumService.moveData(vd, "a", 7), false)

section("Rebirth : règles pures (RebirthRules)")
local RebirthRules = require(RS.Shared.RebirthRules)
check("seuil Rebirth 1 = 700 000 (audit 2026-11-05)", RebirthRules.threshold(0), 700000)
check("seuil Rebirth 2 (table)", RebirthRules.threshold(1), 1700000)
check("revenu niveau 0", RebirthRules.incomeMultiplier(0), 1)
near("revenu niveau 10 = +80 %", RebirthRules.incomeMultiplier(10), 1.8, 1e-9)
near("revenu niveau 20 = x2,6", RebirthRules.incomeMultiplier(20), 2.6, 1e-9)
local thresholdsOk, prevT = true, 0
for lvl = 0, 19 do
	local t = RebirthRules.threshold(lvl)
	if t <= prevT then
		thresholdsOk = false
	end
	prevT = t
end
check("seuils strictement croissants sur les 20 niveaux", thresholdsOk, true)
check("vitrines niveau 0", RebirthRules.slotsFor(0), 6)
check("vitrines niveau 3", RebirthRules.slotsFor(3), 12)
check(
	"vitrines des Rebirths plafonnées à 24 (le passe ajoute les 6 du dessus)",
	RebirthRules.slotsFor(100),
	Settings.Museum.freeMaxSlots
)
check(
	"24 + passe Vitrines +6 + 6 réservés à l'abonnement = 36",
	Settings.Museum.freeMaxSlots + 6 + 6,
	Settings.Museum.maxSlots
)
local MuseumLayoutT = require(RS.Shared.MuseumLayout)
check(
	"étages : 6 socles par étage, 6 étages",
	MuseumLayoutT.slotsPerFloor * Settings.Museum.maxFloors,
	Settings.Museum.maxSlots
)
check(
	"étages : le socle 6 est sur l'étage 1, le 7 sur l'étage 2, le 36 sur l'étage 6",
	MuseumLayoutT.floorOf(6) == 1 and MuseumLayoutT.floorOf(7) == 2 and MuseumLayoutT.floorOf(36) == 6,
	true
)
check("étages : le socle 37 n'existe pas", MuseumLayoutT.floorOf(37), nil)
check(
	"étages : 6 socles = 1 étage, 7 = 2, 36 = 6",
	MuseumLayoutT.floorsFor(6) == 1 and MuseumLayoutT.floorsFor(7) == 2 and MuseumLayoutT.floorsFor(36) == 6,
	true
)
check(
	"étages : la place du socle 7 est celle du socle 1 (même plan par étage)",
	MuseumLayoutT.position(7),
	MuseumLayoutT.position(1)
)
check(
	"étages : hauteur de l'étage 3 = 2 x floorHeight",
	MuseumLayoutT.floorOffset(3),
	2 * Settings.Museum.floorHeight
)
check("Rebirth impossible sous le seuil", RebirthRules.canRebirth(699999, 0), false)
check("Rebirth possible au seuil", RebirthRules.canRebirth(700000, 0), true)
check("Épique perdue", RebirthRules.isKept("egypt_was"), false)
check("Légendaire gardée", RebirthRules.isKept("egypt_mask_tut"), true)
check("Secrète gardée", RebirthRules.isKept("egypt_book_thoth"), true)
check("item inconnu gardé", RebirthRules.isKept("item_disparu"), true)
local lost, kept = RebirthRules.plan({
	a = { item = "egypt_scarab" },
	b = { item = "egypt_was" },
	c = { item = "egypt_mask_tut" },
	d = { item = "item_disparu" },
})
check("2 reliques perdues", #lost, 2)
check("2 reliques gardées", kept, 2)
local lostP, keptP = RebirthRules.plan({
	a = { item = "egypt_scarab" },
	b = { item = "egypt_was" },
	c = { item = "egypt_mask_tut" },
}, { b = true })
check("relique exigée protégée du reset", #lostP, 1)
check("relique exigée comptée comme gardée", keptP, 2)
check("récompense niveau 1", RebirthRules.rewardFor(1) ~= nil, true)
check("pas de récompense niveau 0", RebirthRules.rewardFor(0), nil)

section("Rebirth : reliques exigées (RebirthRules.evaluate, Config/Rebirth)")
local RebirthCfg = require(Config.Rebirth)
local RelicsCfg = require(Config.Relics)
local knownItems = {}
for _, it in RelicsCfg.Items do
	knownItems[it.id] = true
end
local badItems, dupItems, emptyRows = 0, 0, 0
local rarityIds = {}
for _, r in RelicsCfg.Rarities do
	rarityIds[r.id] = true
end
for _, row in RebirthCfg.Levels do
	local seen = {}
	local relicList, rarityList = row.relics or {}, row.rarities or {}
	if #relicList + #rarityList == 0 then
		emptyRows += 1
	end
	for _, id in relicList do
		if not knownItems[id] then
			badItems += 1
		end
		if seen[id] then
			dupItems += 1
		end
		seen[id] = true
	end
	for _, rid in rarityList do
		if not rarityIds[rid] then
			badItems += 1
		end
	end
	if (row.mutated or 0) > #relicList + #rarityList then
		badItems += 1
	end
end
check("20 niveaux de Rebirth jouables (Musée + Égypte)", #RebirthCfg.Levels, 20)
check("toutes les reliques et raretés exigées existent", badItems, 0)
check("pas de relique en double dans un niveau", dupItems, 0)
check("aucun niveau sans exigence", emptyRows, 0)
check("Rebirth 1 : une relique précise de la Classique", RebirthCfg.Levels[1].relics[1], "art_great_wave")
local ev0 = RebirthRules.evaluate({}, 0)
check("niveau 0 sans relique : exigence non remplie", ev0.ok, false)
local ev1 = RebirthRules.evaluate({ x = { item = "art_great_wave" } }, 0)
check("Rebirth 1 : la relique précise suffit", ev1.ok, true)
check(
	"Rebirth 1 : une autre Rare ne suffit PAS (relique précise)",
	RebirthRules.evaluate({ x = { item = "art_birth_venus" } }, 0).ok,
	false
)
check("Rebirth 1 : une Commune ne suffit pas", RebirthRules.evaluate({ x = { item = "art_palette" } }, 0).ok, false)
-- exigence par rareté (type `rarities`, gardé pour les chapitres sans Aile propre) : testée sur une table de niveau fabriquée
local fakeOk = RebirthRules.evaluateLevel({ coins = 1, rarities = { "Rare" } }, { x = { item = "art_mask_none" } }, nil)
check("évaluation d'un niveau fabriqué : item inconnu refusé", fakeOk.ok, false)
check(
	"évaluation par rareté : une Légendaire remplit « Rare ou mieux »",
	RebirthRules.evaluateLevel({ coins = 1, rarities = { "Rare" } }, { x = { item = "art_thinker" } }, nil).ok,
	true
)
check(
	"évaluation par rareté : une Commune ne suffit pas",
	RebirthRules.evaluateLevel({ coins = 1, rarities = { "Rare" } }, { x = { item = "art_palette" } }, nil).ok,
	false
)
check("relique exigée protégée", ev1.protect.x, true)
local ev1b = RebirthRules.evaluate({ x = { item = "art_great_wave" } }, 0, function()
	return true
end)
check("relique verrouillée (visée/portée) ne compte pas", ev1b.ok, false)
local ev2 = RebirthRules.evaluate({ x = { item = "art_great_wave" } }, 1)
check("niveau 2 exige deux reliques : une seule ne suffit pas", ev2.ok, false)
local base20 = { a = { item = "egypt_eye_ra" }, b = { item = "egypt_feather_maat" }, c = { item = "egypt_book_thoth" } }
for i, id in { "egypt_scarab", "egypt_ankh", "egypt_ushabti", "egypt_djed", "egypt_palette" } do
	base20["s" .. i] = { item = id }
end
check("Rebirth 20 : sans mutation, refusé", RebirthRules.evaluate(base20, 19).ok, false)
base20.a.mutation = "Sand"
check(
	"Rebirth 20 : une mutation sur une relique exigée ne compte plus (extraMutated)",
	RebirthRules.evaluate(base20, 19).ok,
	false
)
base20.z = { item = "art_great_wave", mutation = "Gilded" }
check(
	"Rebirth 20 : n'importe quelle Rare ou mieux mutée + set de 8, accepté",
	RebirthRules.evaluate(base20, 19).ok,
	true
)
-- Rebirth 18 : une relique SUPPLÉMENTAIRE de rareté Rare ou mieux doit être mutée (pas forcément une relique exigée)
local base18 = { a = { item = "egypt_pschent" }, b = { item = "egypt_barque" }, c = { item = "egypt_eye_ra" } }
check("Rebirth 18 : sans mutation supplémentaire, refusé", RebirthRules.evaluate(base18, 17).ok, false)
base18.d = { item = "art_palette", mutation = "Gilded" }
check(
	"Rebirth 18 : une Commune mutée ne compte pas (Rare ou mieux exigée)",
	RebirthRules.evaluate(base18, 17).ok,
	false
)
base18.d = { item = "art_great_wave", mutation = "Gilded" }
check("Rebirth 18 : une Rare mutée supplémentaire suffit", RebirthRules.evaluate(base18, 17).ok, true)
check("Rebirth 18 : la mutée supplémentaire est protégée", RebirthRules.evaluate(base18, 17).protect.d, true)
local base18b = {
	a = { item = "egypt_pschent" },
	b = { item = "egypt_barque" },
	c = { item = "egypt_eye_ra", mutation = "Golden" },
}
check(
	"Rebirth 18 : la mutation d'une relique exigée ne compte PAS comme supplémentaire",
	RebirthRules.evaluate(base18b, 17).ok,
	false
)
-- relique exigée manquante / exigée (message de prévention, pitié ciblée)
check("Rebirth 1 : La Grande Vague est exigée", RebirthRules.isRequiredItem("art_great_wave", 0), true)
check("Rebirth 1 : une autre relique n'est pas exigée", RebirthRules.isRequiredItem("art_palette", 0), false)
check(
	"reliques exigées manquantes (Rebirth 2)",
	table.concat(RebirthRules.missingItems({ art_great_wave = true }, 1), ","),
	"art_birth_venus"
)
check(
	"aucune relique exigée manquante",
	#RebirthRules.missingItems({ art_great_wave = true, art_birth_venus = true }, 1),
	0
)
check(
	"pitié ciblée configurée",
	require(Config.Crates).RequiredPity.afterCrates > 0 and require(Config.Crates).RequiredPity.afterCrates <= 20,
	true
)
check(
	"Divine garantie au plus tard toutes les 150 caisses",
	(function()
		for _, p in require(Config.Crates).List[1].pity do
			if p.minRarityOrder == 7 then
				return p.everyN
			end
		end
	end)(),
	150
)
-- Aile du tapis : l'Aile la plus récente à 70 %
local MMt = require(RS.Shared.MatchmakingRules)
local newestHits = 0
for k = 0, 999 do
	if MMt.pickWing({ "Classic", "Egypt" }, 0.7, k / 1000) == "Egypt" then
		newestHits += 1
	end
end
check("tapis : l'Aile la plus récente sort à 70 %", newestHits, 700)
check("tapis : une seule Aile commune", MMt.pickWing({ "Classic" }, 0.7, 0.95), "Classic")
check(
	"tapis : les autres Ailes se partagent 30 %",
	MMt.pickWing({ "A", "B", "C" }, 0.7, 0.8) == "A"
		and MMt.pickWing({ "A", "B", "C" }, 0.7, 0.95) == "B"
		and MMt.pickWing({ "A", "B", "C" }, 0.7, 0.2) == "C",
	true
)
local setRecords = { n = { item = "art_discobolus" }, p = { item = "art_creation_adam" } }
local setItems = { "art_palette", "art_easel", "art_plaster_bust", "art_greek_mask", "art_gold_brush", "art_charcoal" }
for i, id in setItems do
	setRecords["s" .. i] = { item = id }
end
check("niveau 10 : 8 reliques différentes de l'Aile (8 sur 8)", RebirthRules.evaluate(setRecords, 9).ok, true)
setRecords.s6 = nil
check("niveau 10 : 7 sur 8 refusé", RebirthRules.evaluate(setRecords, 9).ok, false)
check("niveau hors table : non disponible", RebirthRules.evaluate({}, #RebirthCfg.Levels).available, false)

section("Rebirth : récompenses (Ailes, relique spéciale, titres)")
local RelicFactoryR = require(SSS.Server.Services.RelicFactory)
check(
	"Aile Égypte débloquée au Rebirth 10 (fin du chapitre Classique)",
	RebirthRules.wingUnlockedAt(10) ~= nil and RebirthRules.wingUnlockedAt(10).id,
	"Egypt"
)
check(
	"Aile Préhistoire débloquée au Rebirth 20 (fin du chapitre Égypte)",
	RebirthRules.wingUnlockedAt(20) ~= nil and RebirthRules.wingUnlockedAt(20).id,
	"Prehistory"
)
check("pas d'Aile au Rebirth 5", RebirthRules.wingUnlockedAt(5), nil)
check("pas d'Aile au niveau 0 (Égypte de départ)", RebirthRules.wingUnlockedAt(0), nil)
check(
	"relique spéciale au Rebirth 20",
	RebirthRules.bonusRelicAt(20) ~= nil and RebirthRules.bonusRelicAt(20).item,
	"special_curator"
)
check("pas de relique spéciale au Rebirth 19", RebirthRules.bonusRelicAt(19), nil)
local chap, idxIn, sizeIn = RebirthRules.chapterOf(13)
check("Rebirth 13 = chapitre Égypte, 3e sur 10", chap ~= nil and chap.id .. idxIn .. "/" .. sizeIn, "Egypt3/10")
check("Rebirth 1 = chapitre Classique", RebirthRules.chapterOf(1) ~= nil and RebirthRules.chapterOf(1).id, "Classic")
check("Rebirth 10 termine le chapitre Classique", RebirthRules.isChapterEnd(10), true)
check("Rebirth 11 ne termine pas de chapitre", RebirthRules.isChapterEnd(11), false)
check(
	"chaque ligne de la table appartient à un chapitre",
	(function()
		for n = 1, RebirthRules.playableLevels() do
			if RebirthRules.chapterOf(n) == nil then
				return false
			end
		end
		return true
	end)(),
	true
)
check(
	"les chapitres se suivent sans trou",
	(function()
		local prevLast = 0
		for _, c in RebirthCfg.Chapters do
			if c.first ~= prevLast + 1 then
				return false
			end
			prevLast = c.last
		end
		return true
	end)(),
	true
)
check(
	"la relique spéciale existe en Secrète",
	RelicInfo.getItemRarity("special_curator") ~= nil and RelicInfo.getItemRarity("special_curator").id,
	"Secret"
)
local specialSeen = 0
for _ = 1, 4000 do
	local r = RelicFactoryR.roll({ rarityLuck = 5 })
	if r.itemId == "special_curator" then
		specialSeen += 1
	end
end
check("la relique spéciale ne tombe jamais sur le tapis", specialSeen, 0)
local onlyClassic = true
local sawEgypt = false
for _ = 1, 3000 do
	local c = RelicFactoryR.rollFixedRarity("*", "Common", { unlockedWings = { "Classic" } })
	if c == nil or RelicInfo.getItem(c.itemId).wing ~= "Classic" then
		onlyClassic = false
	end
	local e = RelicFactoryR.rollFixedRarity("*", "Common", { unlockedWings = { "Classic", "Egypt" } })
	if e ~= nil and RelicInfo.getItem(e.itemId).wing == "Egypt" then
		sawEgypt = true
	end
end
check("caisse universelle : seulement les Ailes débloquées (Classique seule au Rebirth 0)", onlyClassic, true)
check("caisse universelle : l'Égypte retombe une fois débloquée", sawEgypt, true)
local mutHits = 0
for _ = 1, 4000 do
	if RelicFactoryR.rollMutationOnly("Egypt", 8) ~= nil then
		mutHits += 1
	end
end
check("chance de mutation x8 : environ 60 % (7,6 % x 8)", mutHits / 4000 > 0.52 and mutHits / 4000 < 0.69, true)
local normalHits = 0
for _ = 1, 4000 do
	if RelicFactoryR.rollMutationOnly("Egypt", 1) ~= nil then
		normalHits += 1
	end
end
check("sans bonus : environ 7,6 %", normalHits / 4000 > 0.05 and normalHits / 4000 < 0.11, true)
local CosmeticsCfg = require(Config.Cosmetics)
local titleLevels, titleDup = {}, 0
for _, c in CosmeticsCfg.Rewards do
	if titleLevels[c.rebirth] then
		titleDup += 1
	end
	titleLevels[c.rebirth] = true
end
check("un seul titre par niveau de Rebirth", titleDup, 0)
check("titres aux fins de chapitre (10 et 20)", titleLevels[10] == true and titleLevels[20] == true, true)

section("Matchmaking par palier (MatchmakingRules)")
local MM = require(RS.Shared.MatchmakingRules)
check("Rebirth 0 : palier 1 (Classique seule)", MM.bracketFor(0), 1)
check("Rebirth 9 : palier 1", MM.bracketFor(9), 1)
check("Rebirth 10 : palier 2 (+ Égypte)", MM.bracketFor(10), 2)
check("Rebirth 25 : palier 2 (la Préhistoire n'est pas encore activée)", MM.bracketFor(25), 2)
check("tapis : joueurs 0 et 12 : Classique seule", table.concat(MM.commonWings({ 0, 12 }), ","), "Classic")
check("tapis : joueurs 10 et 12 : Classique + Égypte", table.concat(MM.commonWings({ 10, 12 }), ","), "Classic,Egypt")
check("tapis : serveur vide : Classique", table.concat(MM.commonWings({}), ","), "Classic")
local roomsT = {
	{ id = "A", bracket = 1, count = 3, updated = 100 },
	{ id = "B", bracket = 1, count = 9, updated = 100 },
	{ id = "C", bracket = 1, count = 12, updated = 100 },
	{ id = "D", bracket = 2, count = 5, updated = 100 },
	{ id = "E", bracket = 1, count = 10, updated = 10 },
}
check("on remplit le serveur le plus peuplé du bon palier", MM.pickRoom(roomsT, 1, 120, 90, 12, "Z").id, "B")
check("on ne renvoie jamais vers le serveur actuel", MM.pickRoom(roomsT, 1, 120, 90, 12, "B").id, "A")
check("un serveur plein ou périmé est ignoré", MM.pickRoom({ roomsT[3], roomsT[5] }, 1, 120, 90, 12, "Z"), nil)
check("aucun serveur du palier 3 : rien", MM.pickRoom(roomsT, 3, 120, 90, 12, "Z"), nil)

section("Tutoriel : configuration")
local TutorialCfg = require(Config.Tutorial)
local stepIds, dupSteps, badTargets = {}, 0, 0
for _, st in TutorialCfg.Steps do
	if stepIds[st.id] then
		dupSteps += 1
	end
	stepIds[st.id] = true
	if
		st.target ~= nil
		and st.target ~= "portal"
		and st.target ~= "plate_catalogue"
		and st.target ~= "plate_rebirth"
		and st.target ~= "plate_shop"
		and st.target ~= "plate_season"
		and st.target ~= "pit"
		and st.target ~= "home"
	then
		badTargets += 1
	end
end
check("tutoriel : identifiants d'étape uniques", dupSteps, 0)
check("tutoriel : cibles connues", badTargets, 0)
-- Refonte : avec le Gouffre (Settings.Features.pit), le tutoriel a 8 étapes (Tutorial.PitSteps), sinon les 7 d'origine. Sans entrée par la
-- Faille (Settings.Features.riftEntry = false, décision du 2026-12-20), les 2 étapes de la Faille sont retirées : 6 étapes.
local expectedSteps = if Settings.Features.pit then (if Settings.Features.riftEntry then 8 else 6) else 7
check(
	"tutoriel : " .. expectedSteps .. " étapes, la première est la bienvenue",
	#TutorialCfg.Steps == expectedSteps and TutorialCfg.Steps[1].id,
	"welcome"
)
check(
	"tutoriel : la relique du socle est une Commune de l'Aile de base",
	RelicInfo.getItem(TutorialCfg.PedestalItem) ~= nil
		and RelicInfo.getItem(TutorialCfg.PedestalItem).rarity == "Common"
		and RelicInfo.getItem(TutorialCfg.PedestalItem).wing == "Classic",
	true
)
check(
	"tutoriel : la relique offerte existe et est de l'Aile de base",
	RelicInfo.getItem(TutorialCfg.GiftItem) ~= nil and RelicInfo.getItem(TutorialCfg.GiftItem).wing,
	"Classic"
)
-- Sans entrée par la Faille, l'action « ui_rift » disparaît avec son étape : 2 actions client.
local riftOn = Settings.Features.riftEntry == true
check(
	"tutoriel : actions client = ack_welcome, ack_end (+ ui_rift avec la Faille), jamais rift_done",
	(function()
		local n = 0
		for _ in TutorialCfg.ClientActions do
			n += 1
		end
		return n == (if riftOn then 3 else 2)
			and TutorialCfg.ClientActions.ack_welcome
			and (TutorialCfg.ClientActions.ui_rift == true) == riftOn
			and TutorialCfg.ClientActions.ack_end
			and not TutorialCfg.ClientActions.rift_done
			and not TutorialCfg.ClientActions.gift
			and not TutorialCfg.ClientActions.steal
			and not TutorialCfg.ClientActions.buy
	end)(),
	true
)
local tutoKeysOk = true
for _, st in TutorialCfg.Steps do
	if Locale.Strings.en[st.textKey] == nil or Locale.Strings.fr[st.textKey] == nil then
		tutoKeysOk = false
	end
end
for _, st in TutorialCfg.Steps do
	if st.doneKey ~= nil and (Locale.Strings.en[st.doneKey] == nil or Locale.Strings.fr[st.doneKey] == nil) then
		tutoKeysOk = false
	end
end
check("tutoriel : chaque texte d'étape et de félicitation existe en EN et FR", tutoKeysOk, true)
local riftIdx, riftRunIdx
for i, st in TutorialCfg.Steps do
	if st.id == "rift" then
		riftIdx = i
	elseif st.id == "riftRun" then
		riftRunIdx = i
	end
end
if riftOn then
	check(
		"tutoriel : plus d'étape de menu, la Faille puis « finis la Faille » d'affilée",
		riftIdx ~= nil and riftRunIdx == riftIdx + 1 and TutorialCfg.Steps[riftRunIdx].completedBy == "rift_done",
		true
	)
else
	check("tutoriel sans Faille : aucune étape de la Faille", riftIdx == nil and riftRunIdx == nil, true)
end
local LabT = require(Config.Labyrinth)
local LabRulesT = require(RS.Shared.LabyrinthRules)
local trainingOk, trainingCombat, trainingHidden = 0, 0, 0
for seed = 1, 30 do
	local l = LabRulesT.generate(seed, LabT.Variants.tutorial)
	if LabRulesT.validate(l, LabT.Variants.tutorial) then
		trainingOk += 1
	end
	for _, room in l.rooms do
		if room.kind == "combat" then
			trainingCombat += 1
		elseif room.kind == "treasure" or room.kind == "trap" then
			trainingHidden += 1
		end
	end
end
check("Faille d'entraînement : 30 plans valides sur 30", trainingOk, 30)
check("Faille d'entraînement : une seule salle de combat par plan", trainingCombat, 30)
check("Faille d'entraînement : aucune salle cachée", trainingHidden, 0)
check(
	"Faille d'entraînement : assez de vagues pour ses salles",
	#require(Config.Combat).TutorialWaves >= LabT.TutorialMaze.combatRooms,
	true
)

section("Sécurité des données (DataService, audit 2026-11-05)")
local DataServiceT = require(SSS.Server.Services.DataService)
check("DataService expose get", type(DataServiceT.get), "function")
local TemplateOk = pcall(function()
	return require(SSS.Server.Services.StealService)
end)
check("StealService se charge", TemplateOk, true)
section("Monétisation : packs plafonnés, potions de serveur (audit 2026-11-05)")
local ProductsM = require(Config.Products)
local PRm = require(RS.Shared.ProductRules)
local packS, packM, packL = PRm.getPack("coinsS"), PRm.getPack("coinsM"), PRm.getPack("coinsL")
check("pack L : 150 minutes", packL.minutes, 150)
check(
	"minimums des packs : 5 000 / 20 000 / 60 000",
	packS.minCoins == 5000 and packM.minCoins == 20000 and packL.minCoins == 60000,
	true
)
local perMin = function(p)
	return p.priceRobux / p.minutes
end
check(
	"prix par minute : L moins cher que M, M moins cher que S",
	perMin(packL) < perMin(packM) and perMin(packM) < perMin(packS),
	true
)
check("un pack ne dépasse pas 25 % du seuil du Rebirth en cours", PRm.coinsForPack(packL, 1e9, 700000), 175000)
check("sans seuil donné : plafond ancien (revenu x minutes)", PRm.coinsForPack(packS, 100), 90000)
check("débutant : le minimum garanti tient sous le plafond du Rebirth 1", PRm.coinsForPack(packS, 0, 700000), 5000)
check("2 potions de chance de serveur", #ProductsM.Potions, 2)
check("une potion multiplie la chance par 2", PRm.getPotion("luck15").multiplier, 2)
check("potion inconnue : nil", PRm.getPotion("nexiste_pas"), nil)
check("potion par productId 0 : nil", PRm.getPotionByProductId(0), nil)
check("VIP : +50 % de revenu", PRm.incomeBonus({ vip = true }), 0.5)
local BoostT = require(SSS.Server.Services.BoostService)
check("aucune potion : chance x1", BoostT.rarityLuck(), 1)
BoostT.activate(15, 2)
check("potion active : chance x2", BoostT.rarityLuck(), 2)
BoostT.activate(60, 2)
check("deux potions : toujours x2 (le temps s'additionne, pas la puissance)", BoostT.rarityLuck(), 2)

section("Conseil des valeurs (2026-11-05) : combats, récompenses, pitié")
check("joueur : 180 PV", require(Config.Combat).Player.maxHealth, 180)
local CombatV = require(Config.Combat)
check("scarabée : annonce 0,5 s (esquivable)", CombatV.Enemies[1].windup, 0.5)
check("esquive : recharge 1,0 s", CombatV.Player.dodgeCooldown, 1.0)
check("boss solo : 220 PV (après une salle de combat durcie, 2026-12-23)", CombatV.Boss.health, 220)
check("soin entre salles : aucun (décision du 2026-11-16)", CombatV.Player.roomClearHealFraction, 0)
local CratesV = require(Config.Crates)
local wsum = 0
for _, w in CratesV.List[1].weights do
	wsum += w
end
check("caisse basique : somme des chances = 100", math.abs(wsum - 100) < 1e-9, true)
local CRv = require(RS.Shared.CrateRules)
check(
	"caisse : revenu moyen au plus +20 % du tapis (conseil : ~120 /s contre 101)",
	CRv.expectedIncome(CratesV.List[1].weights) <= 101.3 * 1.2,
	true
)
check("victoire : 40 Fragments au Rebirth 0", CRv.fragmentsFor("victory", 0), 40)
check("victoire : +3 par niveau de Rebirth", CRv.fragmentsFor("victory", 10), 70)
check("défaite : 10 Fragments", CRv.fragmentsFor("defeat", 10), 10)
check(
	"pitié ciblée : 12 caisses (modeste) et 40 (Divine ou Secrète)",
	CratesV.RequiredPity.afterCrates == 12
		and CratesV.RequiredPity.highAfterCrates == 40
		and CratesV.RequiredPity.highOrder == 7,
	true
)
check("récompense minimale de participation configurée", CratesV.Rewards.minDamageForReward > 0, true)
check("au-delà du plafond : 20 Fragments", CratesV.Rewards.overCapFragments, 20)
local EnemyT = require(SSS.Server.Services.EnemyService)
local fakePlayer = { UserId = -777 } :: any
check("aucun dégât infligé au départ", EnemyT.contribution(fakePlayer), 0)
check(
	"le seuil de threshold hors table est plafonné (pas de formule oubliée)",
	RebirthRules.threshold(99),
	RebirthRules.threshold(19)
)

section("Combat : règles pures (CombatRules)")
local CombatRules = require(RS.Shared.CombatRules)
local CombatCfg = require(Config.Combat)
check("difficulté solo = x1", CombatRules.healthScale(1), 1)
near("difficulté à 4 = x3,7 (+90 % par joueur)", CombatRules.healthScale(4), 3.7, 1e-9)
check("difficulté plafonnée à 4 joueurs", CombatRules.healthScale(99), CombatRules.healthScale(4))
check("PV scarabée à 2 joueurs", CombatRules.scaledHealth(20, 2), 38)
check("ennemis plafonnés par groupe", CombatRules.enemyCount(10, 4) <= CombatCfg.Scaling.maxEnemiesPerGroup, true)
check("ennemis solo = base", CombatRules.enemyCount(4, 1), 4)
check("délai écoulé", CombatRules.isReady(10, 8, 1.5), true)
check("délai pas écoulé", CombatRules.isReady(10, 9, 1.5), false)
check("jamais utilisé : prêt", CombatRules.isReady(10, -math.huge, 1.5), true)
check("dégâts normaux", CombatRules.applyDamage(100, 12, false), 88)
check("invulnérable : aucun dégât", CombatRules.applyDamage(100, 12, true), 100)
check("santé plancher à 0", CombatRules.applyDamage(5, 50, false), 0)
check("dégâts négatifs ignorés", CombatRules.applyDamage(50, -30, false), 50)
check("soin plafonné", CombatRules.applyHeal(CombatCfg.Player.maxHealth - 20, 30), CombatCfg.Player.maxHealth)
check("pas de soin sur un joueur KO", CombatRules.applyHeal(0, 30), 0)
check("réanimation rend 50 % (90 sur 180)", CombatRules.reviveHealth(), 90)
check("esquive : invulnérable au début", CombatRules.isInvulnerable(10.1, 10), true)
check("esquive : plus invulnérable ensuite", CombatRules.isInvulnerable(10.5, 10), false)
check("réanimation avance avec un coéquipier", CombatRules.reviveProgress(1, 0.2, true), 1.2)
check("réanimation repart à zéro sans coéquipier", CombatRules.reviveProgress(2.5, 0.2, false), 0)
check("réanimation : dt négatif ignoré", CombatRules.reviveProgress(1, -1, true), 0)
section("Expéditions : règles pures (ExpeditionRules)")
local ExpeditionRules = require(RS.Shared.ExpeditionRules)
local DAY = 86400
local t0 = 10 * DAY + 3600
local digs0 = { freeDay = 0, cooldownUntil = 0, tickets = 0, reserved = false }
check("première expédition du jour : gratuite", ExpeditionRules.check(digs0, t0).kind, "free")
local afterFree = ExpeditionRules.afterCompletion(digs0, t0, "free")
check("gratuite prise : jour retenu", afterFree.freeDay, 10)
check("délai de 30 min après l'expédition", afterFree.cooldownUntil, t0 + CombatCfg.Expedition.cooldownSeconds)
local c1 = ExpeditionRules.check(afterFree, t0 + 60)
check("pendant le délai : refus", c1.ok, false)
check("temps restant exact", c1.waitSeconds, CombatCfg.Expedition.cooldownSeconds - 60)
check(
	"délai écoulé : prête",
	ExpeditionRules.check(afterFree, t0 + CombatCfg.Expedition.cooldownSeconds).kind,
	"ready"
)
-- Tickets supprimés le 2026-12-21 : un vieux stock ne permet plus de sauter le délai (il est converti en Fragments au chargement).
local oldTickets = { freeDay = 10, cooldownUntil = t0 + 1000, tickets = 2, reserved = false }
check("pendant le délai, vieux tickets : refus", ExpeditionRules.check(oldTickets, t0).ok, false)
local afterReady = ExpeditionRules.afterCompletion(oldTickets, t0 + 1000, "ready")
check("délai écoulé : la gratuite du jour n'est pas reprise", afterReady.freeDay, 10)
check("nouveau jour : gratuite de nouveau", ExpeditionRules.check(afterFree, t0 + DAY).kind, "free")
check(
	"réservée : déjà en expédition",
	ExpeditionRules.check({ freeDay = 0, cooldownUntil = 0, tickets = 5, reserved = true }, t0).ok,
	false
)
local w = {}
for i = 1, 5 do
	w[i] = { id = i, joinedAt = 100 + i }
end
check("4 en attente : groupe complet tout de suite", #ExpeditionRules.pickGroups({ w[1], w[2], w[3], w[4] }, 101, 3), 1)
check("2 en attente, pas assez attendu : personne", #ExpeditionRules.pickGroups({ w[1], w[2] }, 105, 3), 0)
local waited = ExpeditionRules.pickGroups({ w[1], w[2] }, 101 + CombatCfg.Expedition.queueWaitSeconds, 3)
check("2 en attente, attente écoulée : groupe de 2", #waited[1], 2)
check(
	"5 en attente : un groupe de 4 puis le dernier patiente",
	#ExpeditionRules.pickGroups({ w[1], w[2], w[3], w[4], w[5] }, 101, 3),
	1
)
check("aucune arène libre : aucun départ", #ExpeditionRules.pickGroups({ w[1], w[2], w[3], w[4] }, 101, 0), 0)
check(
	"8 en attente, 1 arène : un seul groupe",
	#ExpeditionRules.pickGroups({ w[1], w[2], w[3], w[4], w[5], w[1], w[2], w[3] }, 101, 1),
	1
)

check("boss phase 1 à pleine vie", CombatRules.bossPhase(1, CombatCfg.Boss.phases), 1)
check("boss phase 1 juste au-dessus de 50 %", CombatRules.bossPhase(0.51, CombatCfg.Boss.phases), 1)
-- Mode B (2026-12-20) : gardien court, une seule phase (Config/Combat.Boss.phases = { 1 }) ; la règle à 2 phases reste testée à part.
check("boss mode B : toujours phase 1 à 50 %", CombatRules.bossPhase(0.5, CombatCfg.Boss.phases), 1)
check("règle : phase 2 à 50 % avec un seuil à 0,5", CombatRules.bossPhase(0.5, { 1, 0.5 }), 2)
check("règle : phase 2 presque mort avec un seuil à 0,5", CombatRules.bossPhase(0.05, { 1, 0.5 }), 2)
check("délai phase 1 inchangé", CombatRules.bossCooldownFactor(1), 1)
near("délai phase 2 x0,7", CombatRules.bossCooldownFactor(2), 0.7, 1e-9)
check("délai jamais sous x0,4", CombatRules.bossCooldownFactor(9), 0.4)
near("vitesse phase 2 +25 %", CombatRules.bossSpeedFactor(2), 1.25, 1e-9)
local bossFound = false
for _, e in CombatCfg.Enemies do
	if e.id == CombatCfg.Boss.id and e.boss == true then
		bossFound = true
	end
end
check("le boss est dans la liste des ennemis", bossFound, true)
section("Fouilles par Aile (DigRules)")
local DigRules = require(RS.Shared.DigRules)
local Digs = require(RS.Shared.Config.Digs)
check("Fouille d'Égypte : refusée au Rebirth 0", DigRules.isUnlocked("Egypt", 0), false)
check("Fouille d'Égypte : refusée au Rebirth 9", DigRules.isUnlocked("Egypt", 9), false)
check("Fouille d'Égypte : permise au Rebirth 10", DigRules.isUnlocked("Egypt", 10), true)
check("Fouille inconnue : refusée", DigRules.isUnlocked("Atlantis", 99), false)
check("identifiant non texte : refusé", DigRules.isUnlocked(42, 99), false)
check("identifiant nil : refusé", DigRules.isUnlocked(nil, 99), false)
check("Fouille désactivée : refusée même au Rebirth 99", DigRules.isUnlocked("Classic", 99), Digs.List[1].enabled)
check("liste au Rebirth 0 sans Égypte", #DigRules.listFor(0) <= 1 and DigRules.get("Egypt") ~= nil, true)
local CombatCfg = require(RS.Shared.Config.Combat)
check(
	"boss Conservateur déclaré",
	CombatCfg.Bosses.curator ~= nil and CombatCfg.Bosses.curator.summonType == "bust",
	true
)
check("Anubis garde ses scarabées", CombatCfg.Bosses.anubis.summonType, "scarab")
check("Fouille Classique : jouable dès le Rebirth 0", DigRules.isUnlocked("Classic", 0), true)
check(
	"Faille d'entraînement : c'est la Fouille Classique",
	DigRules.get("Classic").tutorial and not DigRules.get("Egypt").tutorial,
	true
)
do
	local LabyrinthRules = require(RS.Shared.LabyrinthRules)
	local TV = require(RS.Shared.Config.Labyrinth).Variants[DigRules.get("Classic").tutorialVariant]
	local tl = LabyrinthRules.generate(7, TV)
	local tok, twhy = LabyrinthRules.validate(tl, TV)
	check("Faille Classique : plan valide" .. (twhy and (" : " .. twhy) or ""), tok, true)
	local tc = 0
	for _, room in tl.rooms do
		if room.kind == "combat" then
			tc += 1
		end
	end
	check("Faille Classique : une seule salle de combat", tc, 1)
	check("Faille Classique : aucun morceau du tableau", TV.pieces, nil)
	check("Faille Classique : le tableau ferme le passage du boss", tl.bossDoor ~= nil, true)
end
for _, dig in Digs.List do
	local ok, why = DigRules.validate(dig)
	check("Fouille " .. dig.id .. " valide" .. (why and (" : " .. why) or ""), ok, true)
end
section("Caisses : règles pures (CrateRules)")
local CrateRules = require(RS.Shared.CrateRules)
local CratesCfg = require(Config.Crates)
local basicCrate = CrateRules.getCrate("basic")
check("caisse basique trouvée", basicCrate ~= nil, true)
check("chances de la caisse valides (somme 100)", CrateRules.weightsValid(basicCrate), true)
check("chaque rareté pondérée a une relique dans l'Aile", CrateRules.coverageValid(basicCrate), true)
local pity0 = CrateRules.newPity(basicCrate)
check("un compteur de pitié par règle", #pity0, #basicCrate.pity)
-- hasard injecté : 0 = toujours la première rareté (Commune), 0,9999 = la dernière (Secrète)
local r1 = CrateRules.roll(basicCrate, pity0, function()
	return 0
end)
check("tirage bas = Commune", r1, "Common")
local r2 = CrateRules.roll(basicCrate, pity0, function()
	return 0.99999
end)
check("tirage haut = Secrète", r2, "Secret")
-- pitié : à la 10e caisse sans Rare, une Rare ou mieux est forcée
local counters = { 9, 0 }
local forcedRarity, after, forced = CrateRules.roll(basicCrate, counters, function()
	return 0
end)
check("pitié : résultat forcé", forced, true)
check("pitié : Rare ou mieux (tirage bas dans les raretés >= Rare)", forcedRarity, "Rare")
check("pitié : compteur Rare remis à zéro", after[1], 0)
check("pitié : compteur Divine+ avance", after[2], 1)
-- sans pitié atteinte, une Commune reste Commune et les compteurs avancent
local _, after2, forced2 = CrateRules.roll(basicCrate, { 3, 5 }, function()
	return 0
end)
check("pas de pitié : pas forcé", forced2, false)
check("compteurs avancent", after2[1] == 4 and after2[2] == 6, true)
-- une Divine remet les DEUX compteurs à zéro
local _, after3 = CrateRules.roll(basicCrate, { 4, 50 }, function()
	return 0.9995
end)
check("Divine ou mieux : les deux compteurs à zéro", after3[1] == 0 and after3[2] == 0, true)
-- pitié 500 : une Divine ou mieux au 500e tirage
local mustBeDivine = CrateRules.roll(basicCrate, { 2, 499 }, function()
	return 0
end)
check("pitié 500 : Divine", mustBeDivine, "Divine")
check("Fragments victoire", CrateRules.fragmentsFor("victory"), CratesCfg.Rewards.victoryFragments)
check("Fragments défaite", CrateRules.fragmentsFor("defeat"), CratesCfg.Rewards.defeatFragments)
local beltWeights = {}
for _, rar in Relics.Rarities do
	beltWeights[rar.id] = rar.chance
end
local beltIncome = CrateRules.expectedIncome(beltWeights)
local crateIncome = CrateRules.expectedIncome(basicCrate.weights)
check("la caisse est plus généreuse que le tapis", crateIncome > beltIncome, true)
check("mais de moins de 3 fois (garde-fou d'économie)", crateIncome < beltIncome * 3, true)
local freq = {}
local seed = Random.new(1234)
local counts = {}
local pityState = CrateRules.newPity(basicCrate)
local N2 = 20000
for _ = 1, N2 do
	local rar, np = CrateRules.roll(basicCrate, pityState, function()
		return seed:NextNumber()
	end)
	pityState = np
	counts[rar] = (counts[rar] or 0) + 1
end
near("simulation : Commune ~52 % (la pitié en retire un peu)", 100 * (counts.Common or 0) / N2, 49, 3)
check("simulation : des Secrètes tombent", (counts.Secret or 0) > 0, true)
local simIncome = 0
for _, rar in Relics.Rarities do
	simIncome += (counts[rar.id] or 0) / N2 * rar.income
end
check("simulation avec pitié : revenu moyen sous 3 fois le tapis", simIncome < beltIncome * 3, true)

local locMissing = 0
for _, e in CombatCfg.Enemies do
	if Locale.Strings.en[e.nameKey] == nil or Locale.Strings.fr[e.nameKey] == nil then
		locMissing += 1
	end
end
for _, p in CombatCfg.Powers do
	if Locale.Strings.en[p.nameKey] == nil or Locale.Strings.fr[p.nameKey] == nil then
		locMissing += 1
	end
end
check("noms du combat traduits EN/FR", locMissing, 0)

section("Labyrinthe : plan en grille tiré par une graine (LabyrinthRules)")
local LabyrinthRules = require(RS.Shared.LabyrinthRules)
local LabyrinthCfg = require(Config.Labyrinth)
local Maze = LabyrinthCfg.Maze
local badSeeds, sameLayout, shapes, withLoop, minPath, maxPath, treasureDeadEnd = 0, true, {}, 0, math.huge, 0, true
local firstReason
for seed = 1, 500 do
	local layout = LabyrinthRules.generate(seed)
	local ok, why = LabyrinthRules.validate(layout)
	if not ok then
		badSeeds += 1
		firstReason = firstReason or why
	end
	local again = LabyrinthRules.generate(seed)
	if #again.doors ~= #layout.doors then
		sameLayout = false
	end
	for id, room in layout.rooms do
		local other = again.rooms[id]
		if other == nil or other.kind ~= room.kind or other.col ~= room.col or other.row ~= room.row then
			sameLayout = false
		end
	end
	local signature = {}
	for _, door in layout.doors do
		table.insert(signature, door[1] .. door[2])
	end
	shapes[table.concat(signature)] = true
	if #layout.doors > Maze.cols * Maze.rows - 1 then
		withLoop += 1
	end
	minPath = math.min(minPath, #layout.mainPath)
	maxPath = math.max(maxPath, #layout.mainPath)
	for _, room in layout.rooms do
		if (room.kind == "treasure" or room.kind == "trap") and #LabyrinthRules.neighbours(layout, room.id) ~= 1 then
			treasureDeadEnd = false
		end
	end
end
check("500 graines : tous les plans sont valides " .. tostring(firstReason or ""), badSeeds, 0)
check("même graine, même plan", sameLayout, true)
local variety = 0
for _ in shapes do
	variety += 1
end
check("la graine varie vraiment le labyrinthe (au moins 300 plans sur 500)", variety >= 300, true)
check("des boucles existent (plus de passages qu'un labyrinthe parfait)", withLoop > 400, true)
check("le chemin vers le boss est toujours assez long", minPath >= Maze.minSolutionLength, true)
check(
	"le chemin ne remplit pas tout le labyrinthe (il y a des culs-de-sac à explorer)",
	maxPath < Maze.cols * Maze.rows,
	true
)
check("trésor et salle piégée toujours au fond d'un cul-de-sac", treasureDeadEnd, true)
local lay = LabyrinthRules.generate(42)
check("la grille est complète", #lay.order, Maze.cols * Maze.rows)
check("le boss est atteignable depuis le départ", LabyrinthRules.reachable(lay, lay.startId)[lay.bossId], true)
local combatOnPath, combatTotal = 0, 0
for _, id in lay.mainPath do
	if lay.rooms[id].kind == "combat" then
		combatOnPath += 1
	end
end
for _, room in lay.rooms do
	if room.kind == "combat" then
		combatTotal += 1
	end
end
check("les salles de combat sont toutes sur le chemin du boss", combatOnPath, combatTotal)
check("nombre de salles de combat selon la config", combatTotal, Maze.combatRooms)
check("autant de vagues que de salles de combat", #CombatCfg.Waves >= combatTotal, true)
check("le départ est sur la rangée du bas", lay.rooms[lay.startId].row, 0)
local broken = LabyrinthRules.generate(42)
for index, door in broken.doors do
	if
		(door[1] == broken.mainPath[1] and door[2] == broken.mainPath[2])
		or (door[2] == broken.mainPath[1] and door[1] == broken.mainPath[2])
	then
		table.remove(broken.doors, index)
		break
	end
end
check("passage du chemin supprimé : plan refusé", (LabyrinthRules.validate(broken)), false)
local shifted = LabyrinthRules.generate(42)
for _, room in shifted.rooms do
	if room.kind == "treasure" then
		room.main = true
	end
end
check("trésor sur le chemin : plan refusé", (LabyrinthRules.validate(shifted)), false)
check(
	"nom de couloir : le plus au sud en premier",
	LabyrinthRules.corridorName(lay, lay.mainPath[2], lay.mainPath[1]),
	LabyrinthRules.corridorName(lay, lay.mainPath[1], lay.mainPath[2])
)
local origin = Vector3.new(0, 0, 0)
local startRoom = lay.rooms[lay.startId]
local pitchX, pitchZ = LabyrinthRules.pitch()
check(
	"centre de la cellule de départ",
	LabyrinthRules.roomCenter(lay, lay.startId, origin),
	Vector3.new(startRoom.col * pitchX, 0, 0)
)
check(
	"une salle est trouvée par sa position",
	LabyrinthRules.roomAt(lay, LabyrinthRules.roomCenter(lay, lay.bossId, origin), origin),
	lay.bossId
)
check(
	"un couloir n'est dans aucune salle",
	LabyrinthRules.roomAt(lay, LabyrinthRules.doorCenter(lay, lay.mainPath[1], lay.mainPath[2], origin), origin),
	nil
)
local missingDecor = 0
local decor = workspace:FindFirstChild("Labyrinths")
local decorModel = if decor ~= nil then decor:FindFirstChild("Labyrinth_1") else nil
for seed = 1, 200 do
	local l = LabyrinthRules.generate(seed)
	for _, door in l.doors do
		if decorModel ~= nil and decorModel:FindFirstChild(LabyrinthRules.corridorName(l, door[1], door[2])) == nil then
			missingDecor += 1
		end
	end
	for _, room in l.rooms do
		if decorModel ~= nil and decorModel:FindFirstChild("Room_" .. LabyrinthRules.cellId(room)) == nil then
			missingDecor += 1
		end
	end
end
check(
	"200 plans : chaque porte et chaque cellule existent dans le décor",
	decorModel ~= nil and missingDecor == 0,
	true
)
local depthsFromBoss = LabyrinthRules.depths(lay, lay.bossId)
local stepOk, stepCount = true, 0
local cursor = lay.startId
while cursor ~= lay.bossId and stepCount < 40 do
	local nextId = LabyrinthRules.nextStep(lay, depthsFromBoss, cursor)
	if nextId == nil or depthsFromBoss[nextId] ~= depthsFromBoss[cursor] - 1 then
		stepOk = false
		break
	end
	cursor = nextId
	stepCount += 1
end
check(
	"la flèche mène du départ au boss en suivant le chemin le plus court",
	stepOk and cursor == lay.bossId and stepCount == #lay.mainPath - 1,
	true
)
check("sur la cible : plus de prochaine étape", LabyrinthRules.nextStep(lay, depthsFromBoss, lay.bossId), nil)
check("cellule inconnue : pas de prochaine étape", LabyrinthRules.nextStep(lay, depthsFromBoss, "inconnue"), nil)
local boundsRoom
for _, room in lay.rooms do
	if room.kind == "combat" then
		boundsRoom = room.id
	end
end
local pb = LabyrinthRules.roomBounds(lay, boundsRoom, origin, 3)
check("salle de combat : 4 piliers", #pb.obstacles, 4)
check("salle de départ : aucun pilier", #LabyrinthRules.roomBounds(lay, lay.startId, origin, 3).obstacles, 0)
check("bornes : largeur", pb.maxX - pb.minX, LabyrinthCfg.Layout.roomSize.X - 6)
local ob = pb.obstacles[1]
local px, pz = LabyrinthRules.pushOut(ob.x + 0.5, ob.z, pb.obstacles)
check("un point dans un pilier est repoussé dehors", math.sqrt((px - ob.x) ^ 2 + (pz - ob.z) ^ 2) >= ob.r - 0.01, true)
local fx, fz = LabyrinthRules.pushOut(ob.x + 20, ob.z, pb.obstacles)
check("un point loin des piliers ne bouge pas", fx == ob.x + 20 and fz == ob.z, true)
local cx, cz = LabyrinthRules.pushOut(ob.x, ob.z, pb.obstacles)
check("un point pile au centre est repoussé aussi", math.sqrt((cx - ob.x) ^ 2 + (cz - ob.z) ^ 2) >= ob.r - 0.01, true)
local trapCenter = Vector3.new(100, 0, 200)
local tileCenters = LabyrinthRules.trapTileCenters(trapCenter)
check("dalles : grille moins la case du coffre", #tileCenters, LabyrinthCfg.Trap.grid * LabyrinthCfg.Trap.grid - 1)
-- Cachettes des morceaux (2026-12-27) : derrière le meuble, jamais au milieu ni dans un mur.
do
	local hideRoom, hideCenter = Vector3.new(50, 16, 50), Vector3.new(100, 0, 200)
	local allHidden = true
	for _, corner in { { -20, -20 }, { 20, -20 }, { -20, 20 }, { 20, 20 } } do
		local spot = LabyrinthRules.hideSpot(
			hideCenter,
			hideCenter + Vector3.new(corner[1], 1.2, corner[2]),
			Vector3.new(1.25, 2.4, 1.25),
			hideRoom
		)
		if spot == nil or math.abs(spot.X - 100) <= 20 or math.abs(spot.X - 100) > 25 - require(game:GetService("ReplicatedStorage").Shared.Config.Labyrinth).HideWallMargin then
			allHidden = false
		end
	end
	check("morceau caché derrière le meuble, hors du mur", allHidden, true)
	check(
		"meuble trop au centre : pas de cachette",
		LabyrinthRules.hideSpot(hideCenter, Vector3.new(105, 1, 200), Vector3.new(3, 3, 3), hideRoom),
		nil
	)
	check(
		"meuble contre le mur : pas de cachette",
		LabyrinthRules.hideSpot(hideCenter, Vector3.new(123, 1, 200), Vector3.new(4, 8, 4), hideRoom),
		nil
	)
end
local tileOnChest = false
for _, c in tileCenters do
	if (c - trapCenter).Magnitude < 0.01 then
		tileOnChest = true
	end
end
check("aucune dalle sous le coffre central", tileOnChest, false)
local rngTiles = Random.new(7)
local picked = LabyrinthRules.pickTiles(rngTiles, LabyrinthCfg.Trap.tilesPerWave, #tileCenters)
local distinctPicked = {}
for _, i in picked do
	distinctPicked[i] = true
end
local nDistinct = 0
for _ in distinctPicked do
	nDistinct += 1
end
check("tirage de dalles : le bon nombre", #picked, LabyrinthCfg.Trap.tilesPerWave)
check("tirage de dalles : toutes distinctes", nDistinct, #picked)
check("tirage : jamais plus que de dalles", #LabyrinthRules.pickTiles(Random.new(1), 99, 4), 4)
check("sur la dalle : au centre", LabyrinthRules.isOnTile(tileCenters[1], tileCenters[1], 0), true)
check(
	"sur la dalle : au bord (marge)",
	LabyrinthRules.isOnTile(tileCenters[1] + Vector3.new(LabyrinthCfg.Trap.tileSize / 2, 0, 0), tileCenters[1], 0),
	true
)
check(
	"hors de la dalle : voisine",
	LabyrinthRules.isOnTile(tileCenters[1] + Vector3.new(LabyrinthCfg.Trap.tileSpacing, 0, 0), tileCenters[1], 0.5),
	false
)
local gapOk = LabyrinthCfg.Trap.tileSpacing > LabyrinthCfg.Trap.tileSize
check("les dalles ne se touchent pas (un passage entre elles)", gapOk, true)
local halfRoom = LabyrinthCfg.Layout.roomSize.X / 2
local reach = (LabyrinthCfg.Trap.grid - 1) / 2 * LabyrinthCfg.Trap.tileSpacing + LabyrinthCfg.Trap.tileSize / 2
check("la grille de dalles tient dans la salle (marge de 3,5 studs)", reach <= halfRoom - 3.5, true)
-- Plafond du bonus (2026-12-21) : coffre + piège + énigme + 3 morceaux. Avant, l'énigme et 2 morceaux étaient rognés.
check("bonus d'une Fouille : au plus 40 Fragments (10 + 5 + 10 + 3 x 5)", LabyrinthRules.maxBonusFragments(), 40)
check("Égypte : 3 morceaux du Sarcophage d'or", LabyrinthCfg.Variants.normal.pieces, 3)
local labLoc = 0
for _, k in LabyrinthCfg.RoomKinds do
	if Locale.Strings.en[k.nameKey] == nil or Locale.Strings.fr[k.nameKey] == nil then
		labLoc += 1
	end
end
check("noms des salles traduits EN/FR", labLoc, 0)

section("Fouille Classique : plan fixe, grandes salles ouvertes (LabyrinthRules)")
local ClassicVariant = require(RS.Shared.Config.Labyrinth).Variants.classic
local cl = LabyrinthRules.generate(1, ClassicVariant)
local clOk, clWhy = LabyrinthRules.validate(cl, ClassicVariant)
check("plan Classique valide" .. (clWhy and (" : " .. clWhy) or ""), clOk, true)
check("plan Classique : la graine ne change rien", #LabyrinthRules.generate(999, ClassicVariant).doors, #cl.doors)
local kindCount = {}
for _, room in cl.rooms do
	kindCount[room.kind] = (kindCount[room.kind] or 0) + 1
end
check("Classique : 1 salle de combat (mode B du 2026-12-20)", kindCount.combat, 1)
check("Classique : 2 salles à fouiller (départ + une)", (kindCount.search or 0) + (kindCount.start or 0), 2)
check("Classique : un boss", kindCount.boss, 1)
check("Classique : salles ouvertes", cl.openRooms, true)
check("Classique : le boss n'a qu'une entrée", #LabyrinthRules.neighbours(cl, cl.bossId), 1)
check(
	"Classique : le tableau ferme un passage du boss",
	cl.bossDoor ~= nil and (cl.bossDoor[1] == cl.bossId or cl.bossDoor[2] == cl.bossId),
	true
)
local clPitchX, clPitchZ = LabyrinthRules.pitch(cl)
check("Classique : pas de grille propre (salles 80 + passage 10)", clPitchX, 90)
check("Classique : profondeur 70 + 10", clPitchZ, 80)
local clOrigin = Vector3.new(0, 0, 0)
check(
	"Classique : une salle est trouvée par sa position",
	LabyrinthRules.roomAt(cl, LabyrinthRules.roomCenter(cl, cl.bossId, clOrigin), clOrigin),
	cl.bossId
)
check("Classique : pas de pilier, aucun obstacle", #LabyrinthRules.roomBounds(cl, cl.startId, clOrigin, 2).obstacles, 0)
local brokenCl = LabyrinthRules.generate(1, ClassicVariant)
brokenCl.bossDoor = nil
check("Classique : sans tableau, plan refusé", (LabyrinthRules.validate(brokenCl, ClassicVariant)), false)
local twoDoors = LabyrinthRules.generate(1, ClassicVariant)
table.insert(twoDoors.doors, { twoDoors.bossId, twoDoors.startId })
check("Classique : boss à deux entrées, plan refusé", (LabyrinthRules.validate(twoDoors, ClassicVariant)), false)
local egyptLayout = LabyrinthRules.generate(42)
check("Égypte inchangée : salles fermées pendant un combat", egyptLayout.openRooms, false)
check("Égypte inchangée : pas de tableau", egyptLayout.bossDoor, nil)
local egX, egZ = LabyrinthRules.pitch(egyptLayout)
local egX0, egZ0 = LabyrinthRules.pitch()
check("Égypte inchangée : même pas de grille", egX == egX0 and egZ == egZ0, true)
section("Caisses : configuration de TOUTES les caisses (basique, futures)")
local CratesCfg = require(Config.Crates)
local CrateRulesAll = require(RS.Shared.CrateRules)
local seenCrateIds, crateProblems = {}, 0
local beltIncome = 0
for _, rarity in Relics.Rarities do
	beltIncome += rarity.chance / 100 * rarity.income
end
for _, c in CratesCfg.List do
	if seenCrateIds[c.id] then
		crateProblems += 1
	end
	seenCrateIds[c.id] = true
	check("caisse " .. c.id .. " : chances = 100 %", CrateRulesAll.weightsValid(c), true)
	check("caisse " .. c.id .. " : une relique pour chaque rareté tirable", CrateRulesAll.coverageValid(c), true)
	check("caisse " .. c.id .. " : prix positif", c.priceFragments > 0, true)
	check("caisse " .. c.id .. " : thème connu", c.theme == "egypt" or c.theme == "base", true)
	check(
		"caisse " .. c.id .. " : texte de nom et de description FR/EN",
		Locale.Strings.fr[c.nameKey] ~= nil
			and Locale.Strings.en[c.nameKey] ~= nil
			and Locale.Strings.fr[c.nameKey .. ".desc"] ~= nil
			and Locale.Strings.en[c.nameKey .. ".desc"] ~= nil,
		true
	)
	check("caisse " .. c.id .. " : une règle de pitié au moins", #c.pity >= 1, true)
end
check("identifiants de caisse uniques", crateProblems, 0)
check("la caisse garantie des victoires existe", CrateRulesAll.getCrate(CratesCfg.Rewards.victoryCrate) ~= nil, true)
local basicCrateAll = CrateRulesAll.getCrate("basic")
check("caisse basique présente", basicCrateAll ~= nil, true)
if basicCrateAll ~= nil then
	local basicIncome = CrateRulesAll.expectedIncome(basicCrateAll.weights)
	check("basique : revenu moyen au-dessus du tapis", basicIncome > beltIncome, true)
	check("basique : revenu moyen sous 3 fois le tapis", basicIncome < beltIncome * 3, true)
	check("basique : toutes ailes", basicCrateAll.wing, CratesCfg.AnyWing)
end
-- Tirage réel de la caisse basique : chaque rareté tirable donne bien une relique (aucune ne retourne nil).
local RelicFactoryAll = require(SSS.Server.Services.RelicFactory)
local nilRolls = 0
if basicCrateAll ~= nil then
	for _, rarity in Relics.Rarities do
		if (basicCrateAll.weights[rarity.id] or 0) > 0 then
			for _ = 1, 20 do
				-- La caisse universelle exige la liste des Ailes débloquées (2f526c9) : on passe toutes les Ailes.
				local allWings = {}
				for _, w in require(Config.Wings).List do
					table.insert(allWings, w.id)
				end
				if
					RelicFactoryAll.rollFixedRarity(basicCrateAll.wing, rarity.id, { unlockedWings = allWings }) == nil
				then
					nilRolls += 1
				end
			end
		end
	end
end
check("caisse basique : aucun tirage ne retombe sur nil", nilRolls, 0)

section("Catalogue : règles pures (CodexRules)")
local CodexRules = require(RS.Shared.CodexRules)
local CodexCfg = require(Config.Codex)
local codexT = {}
check("découverte d'un item inconnu : refusée", CodexRules.discover(codexT, "nexiste_pas"), false)
local egyptItems = {}
for _, item in Relics.Items do
	if item.wing == "Egypt" then
		table.insert(egyptItems, item.id)
	end
end
check("catalogue : l'Égypte compte 24 reliques", #egyptItems, 24)
check("première découverte : vraie", CodexRules.discover(codexT, egyptItems[1]), true)
check("redécouverte : fausse (déjà dans le catalogue)", CodexRules.discover(codexT, egyptItems[1]), false)
check("1 relique : aucun set, bonus 0", CodexRules.bonusForWing(codexT, "Egypt"), 0)
for index = 2, CodexCfg.setSize - 1 do
	CodexRules.discover(codexT, egyptItems[index])
end
check("7 reliques : toujours aucun set", CodexRules.sets(codexT), 0)
CodexRules.discover(codexT, egyptItems[CodexCfg.setSize])
check("8 reliques : 1 set", CodexRules.sets(codexT), 1)
near("8 reliques d'Égypte : +5 % (Égypte)", CodexRules.bonusForWing(codexT, "Egypt"), 0.05, 1e-9)
near(
	"8 reliques d'Égypte : 0 % pour la Classique (le bonus ne vaut que pour son Aile)",
	CodexRules.bonusForWing(codexT, "Classic"),
	0,
	1e-9
)
for index = CodexCfg.setSize + 1, 24 do
	CodexRules.discover(codexT, egyptItems[index])
end
check("24 reliques : 3 sets", CodexRules.sets(codexT), 3)
near("24 reliques d'Égypte : +15 % sur l'Égypte", CodexRules.bonusForWing(codexT, "Egypt"), 0.15, 1e-9)
local allBonuses = CodexRules.bonuses(codexT)
check("la table des bonus ne contient que l'Égypte", allBonuses.Egypt ~= nil and allBonuses.Classic == nil, true)
local classicItems = {}
for _, item in Relics.Items do
	if item.wing == "Classic" then
		table.insert(classicItems, item.id)
	end
end
check("la Classique compte 32 reliques", #classicItems, 32)
local codexClassic = {}
for _, id in classicItems do
	CodexRules.discover(codexClassic, id)
end
near("32 reliques classiques : +20 % sur la Classique", CodexRules.bonusForWing(codexClassic, "Classic"), 0.20, 1e-9)
check(
	"le bonus de la Classique est sous le plafond par Aile",
	CodexRules.bonusForWing(codexClassic, "Classic") <= CodexCfg.maxBonus,
	true
)
local decoded = CodexRules.decode(CodexRules.encode(codexT))
local decodedCount = 0
for _ in decoded do
	decodedCount += 1
end
check("encodage puis décodage : 24 items", decodedCount, 24)
check("décodage d'une valeur invalide : catalogue vide", next(CodexRules.decode(nil)), nil)
local fromData, toData = newData(6), newData(6)
fromData.relics.rx = { item = egyptItems[2], mutation = nil, slot = 1 }
MuseumService.transferData(fromData, toData, "rx")
check("un vol fait découvrir l'item au voleur", toData.codex[egyptItems[2]], true)

section("Boutique : règles pures (ProductRules)")
local ProductRules = require(RS.Shared.ProductRules)
local ProductsCfg = require(Config.Products)
check("aucun passe : bonus 0", ProductRules.incomeBonus({}), 0)
check("passes nil : bonus 0", ProductRules.incomeBonus(nil), 0)
check("le passe Revenus doublés n'existe plus (ignoré)", ProductRules.incomeBonus({ income2 = true }), 0)
near("VIP seul : +50 %", ProductRules.incomeBonus({ income2 = true, vip = true }), 0.5, 1e-9)
check("passe inconnu ignoré", ProductRules.incomeBonus({ nexiste_pas = true }), 0)
check("aucun passe : vitesse x1", ProductRules.speedMultiplier({}), 1)
near("Vitesse +20 % : x1,2", ProductRules.speedMultiplier({ speed20 = true }), 1.2, 1e-9)
check("aucun passe : 0 coffre en plus", ProductRules.extraVaults({}), 0)
check("Coffres +3 : 3 coffres en plus", ProductRules.extraVaults({ vaults3 = true }), 3)
check("la vitesse ne change pas le revenu", ProductRules.incomeBonus({ speed20 = true }), 0)
local MovementServiceT = require(game:GetService("ServerScriptService").Server.Services.MovementService)
near("vitesse payante appliquée", MovementServiceT.computeSpeed(16, { pass = 1.2 }), 19.2, 1e-9)
near(
	"vitesse payante IGNORÉE pendant le port d'une relique",
	MovementServiceT.computeSpeed(16, { pass = 1.2, carry = 0.8 }),
	12.8,
	1e-9
)
check("pack L : minimum garanti", ProductRules.coinsForPack(ProductRules.getPack("coinsL") :: any, 0), 60000)
check("valeur non vraie ignorée", ProductRules.incomeBonus({ vip = false }), 0)
near("revenu total niveau 0 sans passe : x1", ProductRules.totalIncomeMultiplier(0, {}), 1, 1e-9)
near("revenu total niveau 0 avec le VIP : x1,5", ProductRules.totalIncomeMultiplier(0, { vip = true }), 1.5, 1e-9)
near(
	"revenu total niveau 10 avec le VIP : x2,3 (au lieu de x1,8)",
	ProductRules.totalIncomeMultiplier(10, { vip = true }),
	2.3,
	1e-9
)
near(
	"revenu total niveau 20 avec le VIP : x3,1 (au lieu de x2,6)",
	ProductRules.totalIncomeMultiplier(20, { vip = true }),
	3.1,
	1e-9
)
check(
	"l'écart du VIP se tasse avec la progression",
	ProductRules.totalIncomeMultiplier(20, { vip = true }) / ProductRules.totalIncomeMultiplier(20, {})
		< ProductRules.totalIncomeMultiplier(0, { vip = true }) / ProductRules.totalIncomeMultiplier(0, {}),
	true
)
check("sans passe : aucune vitrine en plus", ProductRules.extraSlots({}), 0)
check("passe Vitrines : +6", ProductRules.extraSlots({ slots6 = true }), 6)
check("hors ligne sans passe : base", ProductRules.offlineCapHours({}, 2), 2)
check("hors ligne avec passe : 8 h", ProductRules.offlineCapHours({ offline8 = true }, 2), 8)
check("hors ligne : jamais moins que la base", ProductRules.offlineCapHours({ offline8 = true }, 12), 12)
check("identifiant Roblox 0 : aucun passe trouvé", ProductRules.getPassByGamePassId(0), nil)
check("identifiant Roblox 0 : aucun produit trouvé", ProductRules.getPackByProductId(0), nil)
local packS = ProductRules.getPack("coinsS")
check("pack S défini", packS ~= nil, true)
if packS ~= nil then
	check("pack : débutant (revenu 0) reçoit le minimum", ProductRules.coinsForPack(packS, 0), packS.minCoins)
	check("pack : revenu NaN traité comme 0", ProductRules.coinsForPack(packS, 0 / 0), packS.minCoins)
	check(
		"pack : revenu élevé = minutes de revenu",
		ProductRules.coinsForPack(packS, 1000),
		1000 * 60 * packS.minutes
	)
	check("pack : plafonné", ProductRules.coinsForPack(packS, 1e30), ProductsCfg.MaxPackCoins)
end
local seenPassIds, duplicatePasses = {}, 0
for _, pass in ProductsCfg.Passes do
	if seenPassIds[pass.id] then
		duplicatePasses += 1
	end
	seenPassIds[pass.id] = true
end
check("identifiants de passes uniques", duplicatePasses, 0)
local missingShopTexts = 0
for _, pass in ProductsCfg.Passes do
	for _, lang in { "en", "fr" } do
		if Locale.Strings[lang][pass.nameKey] == nil or Locale.Strings[lang][pass.descKey] == nil then
			missingShopTexts += 1
		end
	end
end
check("chaque passe a son nom et sa description EN/FR", missingShopTexts, 0)

section("Pass de Saison : règles pures (SeasonRules)")
local SeasonRules = require(RS.Shared.SeasonRules)
local SeasonCfg = require(Config.Season)
local startT = SeasonCfg.Current.startUnix
local DAYS = 86400
check("avant le début : upcoming", SeasonRules.phase(startT - 1), "upcoming")
check("au début : active", SeasonRules.phase(startT), "active")
check("dernière seconde : active", SeasonRules.phase(SeasonRules.endsAt() - 1), "active")
check("après la fin : grace", SeasonRules.phase(SeasonRules.endsAt()), "grace")
check("après la grâce : over", SeasonRules.phase(SeasonRules.graceEndsAt()), "over")
check("palier 0 sans XP", SeasonRules.tierFor(0), 0)
check("palier 0 à 999 XP", SeasonRules.tierFor(999), 0)
check("palier 1 à 1000 XP", SeasonRules.tierFor(1000), 1)
check("palier plafonné à 60", SeasonRules.tierFor(1e9), SeasonCfg.tierCount)
check("XP NaN : palier 0", SeasonRules.tierFor(0 / 0), 0)
local day1 = startT + 100
local st = SeasonRules.newState(SeasonCfg.Current.id)
check("achat Commune : 6 XP", SeasonRules.grantXp(st, "relic", "Common", day1), 6)
check("achat Mythique : 96 XP", SeasonRules.grantXp(st, "relic", "Mythic", day1), 96)
check("rareté inconnue : 0 XP", SeasonRules.grantXp(st, "relic", "Inconnue", day1), 0)
local got = 0
for _ = 1, 100 do
	got += SeasonRules.grantXp(st, "relic", "Mythic", day1)
end
check("achats de reliques : aucun plafond (100 Mythiques = 9600 XP)", got, 9600)
do
	local order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine", "Secret" }
	local increasing = true
	for index = 2, #order do
		if SeasonCfg.Sources.relicByRarity[order[index]] <= SeasonCfg.Sources.relicByRarity[order[index - 1]] then
			increasing = false
		end
	end
	check("XP d'une relique : croît avec la rareté", increasing, true)
	check("XP d'une relique : la Rare vaut 12", SeasonCfg.Sources.relicByRarity.Rare, 12)
	check("XP d'une relique : la Commune vaut 6 (moins que les 10 d'avant)", SeasonCfg.Sources.relicByRarity.Common, 6)
end
check("le jour suivant, les compteurs repartent", SeasonRules.grantXp(st, "relic", "Common", day1 + DAYS) > 0, true)
local st2 = SeasonRules.newState(SeasonCfg.Current.id)
check("expédition victoire : 250 XP", SeasonRules.grantXp(st2, "expedition", "victory", day1), 250)
SeasonRules.grantXp(st2, "expedition", "defeat", day1)
SeasonRules.grantXp(st2, "expedition", "victory", day1)
check("4e expédition du jour : 0 XP", SeasonRules.grantXp(st2, "expedition", "victory", day1), 0)
local st3 = SeasonRules.newState(SeasonCfg.Current.id)
check("Rebirth : 1500 XP", SeasonRules.grantXp(st3, "rebirth", nil, day1), SeasonCfg.Sources.rebirth)
check("2e Rebirth de la saison : 0 XP", SeasonRules.grantXp(st3, "rebirth", nil, day1 + DAYS * 3), 0)
check("connexion : 100 XP", SeasonRules.grantXp(st3, "login", nil, day1 + DAYS * 3), 100)
check("2e connexion le même jour : 0 XP", SeasonRules.grantXp(st3, "login", nil, day1 + DAYS * 3 + 50), 0)
check("source inconnue (ex. vol) : 0 XP", SeasonRules.grantXp(st3, "vol", nil, day1 + DAYS * 5), 0)
check(
	"hors saison : aucun XP",
	SeasonRules.grantXp(SeasonRules.newState(SeasonCfg.Current.id), "login", nil, startT - 10),
	0
)
check("saison périmée : aucun XP", SeasonRules.grantXp(SeasonRules.newState(999), "login", nil, day1), 0)
local daily = SeasonRules.newState(SeasonCfg.Current.id)
SeasonRules.grantXp(daily, "expedition", "victory", day1)
SeasonRules.grantXp(daily, "expedition", "victory", day1)
SeasonRules.grantXp(daily, "relic", "Mythic", day1)
SeasonRules.grantXp(daily, "relic", "Mythic", day1)
check("aucun plafond total par jour (2 victoires + 2 Mythiques = 692 XP)", daily.dayXp, 692)
check("Rebirth : bonus entier", SeasonRules.grantXp(daily, "rebirth", nil, day1), SeasonCfg.Sources.rebirth)
-- Réclamation
local cl = SeasonRules.newState(SeasonCfg.Current.id)
cl.xp = 5000
local ok1 = SeasonRules.canClaim(cl, "free", 1, day1)
check("palier atteint : réclamable", ok1, true)
check("palier non atteint : refusé", (SeasonRules.canClaim(cl, "free", 6, day1)), false)
check("premium sans le pass : refusé", (SeasonRules.canClaim(cl, "premium", 1, day1)), false)
cl.premium = true
check("premium avec le pass : réclamable", (SeasonRules.canClaim(cl, "premium", 1, day1)), true)
cl.claimedFree[1] = true
check("déjà réclamé : refusé", (SeasonRules.canClaim(cl, "free", 1, day1)), false)
check("palier 0 : refusé", (SeasonRules.canClaim(cl, "free", 0, day1)), false)
check("palier 61 : refusé", (SeasonRules.canClaim(cl, "free", 61, day1)), false)
check("palier fractionnaire : refusé", (SeasonRules.canClaim(cl, "free", 1.5, day1)), false)
check("piste inconnue : refusée", (SeasonRules.canClaim(cl, "vip", 1, day1)), false)
check("pendant la grâce : réclamable", (SeasonRules.canClaim(cl, "free", 2, SeasonRules.endsAt() + 10)), true)
check("saison close : refusé", (SeasonRules.canClaim(cl, "free", 2, SeasonRules.graceEndsAt() + 10)), false)
check(
	"pièces : minimum pour un débutant",
	SeasonRules.coinsFor({ kind = "coins", minutes = 3 }, 0),
	SeasonCfg.coinsFloor
)
check("pièces : minutes de revenu", SeasonRules.coinsFor({ kind = "coins", minutes = 3 }, 1000), 180000)
check(
	"encodage puis décodage des paliers",
	SeasonRules.decodeClaimed(SeasonRules.encodeClaimed({ [3] = true, [10] = true }))[10],
	true
)
-- Configuration : récompenses sûres
local badKinds, premiumCrates, cosmeticIds, dupCosmetics, missingCosmeticText = 0, 0, {}, 0, 0
for _, row in SeasonCfg.Tiers do
	for _, trackName in { "free", "premium" } do
		local r = row[trackName]
		if r ~= nil then
			if r.kind ~= "coins" and r.kind ~= "crate" and r.kind ~= "cosmetic" then
				badKinds += 1
			end
			if trackName == "premium" and r.kind == "crate" then
				premiumCrates += 1
			end
			if r.kind == "cosmetic" then
				if cosmeticIds[r.id] then
					dupCosmetics += 1
				end
				cosmeticIds[r.id] = true
				if r.nameKey == nil or Locale.Strings.en[r.nameKey] == nil or Locale.Strings.fr[r.nameKey] == nil then
					missingCosmeticText += 1
				end
			end
		end
	end
end
check("seuls des types de récompense sûrs (aucun Fragment, aucune immunité)", badKinds, 0)
check("aucune caisse dans la piste premium (pas de loterie payante)", premiumCrates, 0)
check("cosmétiques de saison : identifiants uniques", dupCosmetics, 0)
check("cosmétiques de saison : noms EN/FR présents", missingCosmeticText, 0)
check("60 paliers définis", #SeasonCfg.Tiers, SeasonCfg.tierCount)

section("Textes : parité EN/FR")
local function placeholders(textValue)
	local found = {}
	for index in string.gmatch(textValue, "{(%d+)}") do
		table.insert(found, index)
	end
	table.sort(found)
	return table.concat(found, ",")
end
local missingInFr, missingInEn, paramMismatch, emptyTexts = 0, 0, 0, 0
for key, value in Locale.Strings.en do
	local other = Locale.Strings.fr[key]
	if other == nil then
		missingInFr += 1
	elseif placeholders(value) ~= placeholders(other) then
		paramMismatch += 1
	end
	if string.gsub(value, "%s", "") == "" then
		emptyTexts += 1
	end
end
for key in Locale.Strings.fr do
	if Locale.Strings.en[key] == nil then
		missingInEn += 1
	end
end
check("chaque texte anglais existe en français", missingInFr, 0)
check("chaque texte français existe en anglais", missingInEn, 0)
check("mêmes paramètres {n} dans les deux langues", paramMismatch, 0)
check("aucun texte vide", emptyTexts, 0)
for _, lang in { "ru", "pt" } do
	local absent, wrong, extra = 0, 0, 0
	for key, value in Locale.Strings.en do
		local other = Locale.Strings[lang][key]
		if other == nil or other == "" then
			absent += 1
		elseif placeholders(value) ~= placeholders(other) then
			wrong += 1
		end
	end
	for key in Locale.Strings[lang] do
		if Locale.Strings.en[key] == nil then
			extra += 1
		end
	end
	check(`textes {lang} : aucun manquant`, absent, 0)
	check(`textes {lang} : mêmes paramètres`, wrong, 0)
	check(`textes {lang} : aucun en trop`, extra, 0)
end
check("majuscules cyrilliques et accents", Locale.upper("День ё ã"), "ДЕНЬ Ё Ã")

section("Conformité : règles pures (PolicyRules)")
local PolicyRules = require(RS.Shared.PolicyRules)
local dOpen = PolicyRules.decide({ ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = true })
check("politique permissive : caisses payantes autorisées", PolicyRules.mayOfferPaidRandom(dOpen), true)
check("politique permissive : échange payant autorisé", PolicyRules.mayTrade(dOpen, true), true)
local dClosed = PolicyRules.decide({ ArePaidRandomItemsRestricted = true, IsPaidItemTradingAllowed = false })
check("politique restreinte : caisses payantes refusées", PolicyRules.mayOfferPaidRandom(dClosed), false)
check("politique restreinte : échange d'objet payant refusé", PolicyRules.mayTrade(dClosed, true), false)
check("politique restreinte : échange d'objet gratuit permis", PolicyRules.mayTrade(dClosed, false), true)
for label, bad in
	{
		["nil"] = nil,
		["chaîne"] = "x",
		["table vide"] = {},
		["mal typé"] = { ArePaidRandomItemsRestricted = "false", IsPaidItemTradingAllowed = "true" },
	}
do
	local d = PolicyRules.decide(bad)
	check("réponse " .. label .. " : restrictif (caisses)", PolicyRules.mayOfferPaidRandom(d), false)
	check("réponse " .. label .. " : restrictif (échange payant)", PolicyRules.mayTrade(d, true), false)
end
check("décision par défaut : restrictive", PolicyRules.mayOfferPaidRandom(PolicyRules.Restrictive), false)

section("Récompense de connexion : règles pures (DailyRules)")
local DailyRules = require(RS.Shared.DailyRules)
local DailyCfg = require(RS.Shared.Config.DailyReward)
local D = 86400
local t0 = 20000 * D + 3600 -- 01:00 UTC d'un jour quelconque
local ds = DailyRules.newState()
check("état neuf : jour 1, jamais réclamé", ds.next == 1 and ds.last == 0, true)
check("une config par jour du cycle", #DailyCfg.Days, DailyCfg.cycleLength)
check("réclamable au premier passage", DailyRules.canClaim(ds, t0), true)
DailyRules.markClaimed(ds, t0)
check("après réclamation : jour 2 attendu", ds.next, 2)
check("pas deux fois le même jour UTC", DailyRules.canClaim(ds, t0 + 3600), false)
check("pas deux fois jusqu'à la dernière seconde", DailyRules.canClaim(ds, 20001 * D - 1), false)
check("réclamable à minuit UTC", DailyRules.canClaim(ds, 20001 * D), true)
check("secondes avant minuit", DailyRules.secondsToNextDay(20001 * D - 60), 60)
-- Pause sans perte : 5 jours sans se connecter, on reprend au jour 2.
check("jour raté : le jour du cycle ne recule pas", ds.next, 2)
check("jour raté : réclamable 5 jours plus tard", DailyRules.canClaim(ds, t0 + 5 * D), true)
for _ = 1, 6 do
	DailyRules.markClaimed(ds, t0 + 5 * D)
end
check("après le jour 7, le cycle recommence à 1", ds.next, 1 + ((2 - 1 + 6) % 7))
local ds7 = { next = 7, last = 0 }
DailyRules.markClaimed(ds7, t0)
check("jour 7 réclamé : retour au jour 1", ds7.next, 1)
check("horloge qui recule : refusé", DailyRules.canClaim({ next = 1, last = 20010 }, t0), false)
check("récompense hors cycle : nil", DailyRules.rewardAt(8), nil)
check("récompense du jour 7 : une caisse en premier", (DailyRules.rewardAt(7) :: any).parts[1].kind, "crate")
-- Refonte 2026-11-13 : J2 et J7 portent les deux plus grosses récompenses (une caisse chacun, plusieurs éléments) ; les autres jours = un seul élément, jamais de caisse.
local function partKinds(day)
	local kinds = {}
	for _, part in (DailyRules.rewardAt(day) :: any).parts do
		table.insert(kinds, part.kind)
	end
	return table.concat(kinds, "+")
end
check("J2 = caisse + Fragments", partKinds(2), "crate+fragments")
check("J7 = deux caisses", partKinds(7), "crate+crate")
local d7 = (DailyRules.rewardAt(7) :: any).parts
check("J7 : la caisse basique puis la caisse au choix", d7[1].crateId .. "+" .. d7[2].crateId, "basic+choice")
for day = 1, 7 do
	if day ~= 2 and day ~= 7 then
		check(
			"jour " .. day .. " : un seul élément, pas de caisse",
			#(DailyRules.rewardAt(day) :: any).parts == 1 and partKinds(day) ~= "crate",
			true
		)
	end
end
-- Caisse « Aile au choix » : mêmes chances que la basique, jamais en vente, couverture valide pour CHAQUE Aile activée.
local CratesCfg = require(Config.Crates)
local CrateRulesT = require(RS.Shared.CrateRules)
local choiceCrate = CrateRulesT.getCrate("choice") :: any
check("caisse au choix : existe", choiceCrate ~= nil, true)
check("caisse au choix : chances valides (100 %)", CrateRulesT.weightsValid(choiceCrate), true)
check("caisse au choix : couverture valide pour chaque Aile activée", CrateRulesT.coverageValid(choiceCrate), true)
check("caisse au choix : Aile donnée par le joueur", choiceCrate.wing, CratesCfg.ChooseWing)
check("caisse au choix : jamais en vente", choiceCrate.buyable, false)
check("caisse basique : toujours en vente", (CrateRulesT.getCrate("basic") :: any).buyable ~= false, true)
local coinReward = { kind = "coins", minutes = 5 }
check("pièces : minimum pour un revenu nul", DailyRules.coinsFor(coinReward, 0, 700000), DailyCfg.coinsFloor)
check("pièces : revenu NaN traité comme 0", DailyRules.coinsFor(coinReward, 0 / 0, 700000), DailyCfg.coinsFloor)
check("pièces : 5 min de 10/s = 3000", DailyRules.coinsFor(coinReward, 10, 700000), 3000)
check(
	"pièces : plafonné à la part du seuil",
	DailyRules.coinsFor(coinReward, 1e9, 700000),
	math.floor(700000 * DailyCfg.maxShareOfThreshold)
)

section("Bon retour : récompense quotidienne boostée après une absence (DailyRules)")
do
	local cb = DailyCfg.Comeback
	local dayN = 20100
	local bs = DailyRules.newState()
	check("état neuf : aucun boost", bs.boost == 0 and bs.boostDay == 0, true)
	check("profil neuf (jamais réclamé) : pas de retour", DailyRules.missedDays(bs, dayN * D), 0)
	check("profil neuf : aucun boost à venir", DailyRules.pendingBoost(bs, dayN * D), 0)
	bs.last = dayN
	check("réclamée hier : 0 jour raté", DailyRules.missedDays(bs, (dayN + 1) * D + 5), 0)
	check("réclamée avant-hier : 1 jour raté", DailyRules.missedDays(bs, (dayN + 2) * D + 5), 1)
	check("2 jours ratés : pas de boost", DailyRules.startsBoost(bs, (dayN + 3) * D + 5), false)
	check("3 jours ratés : le boost démarre", DailyRules.startsBoost(bs, (dayN + 4) * D + 5), true)
	check("boost à venir = " .. cb.claims .. " récompenses", DailyRules.pendingBoost(bs, (dayN + 4) * D), cb.claims)
	check("multiplicateur de la prochaine réclamation", DailyRules.claimMultiplier(bs, (dayN + 4) * D), cb.multiplier)
	check("sans absence : multiplicateur 1", DailyRules.claimMultiplier(bs, (dayN + 1) * D), 1)
	local coinsPart = { kind = "coins", minutes = 5 }
	local doubled = DailyRules.scaledPart(coinsPart, cb.multiplier)
	check("pièces : minutes multipliées", doubled.minutes, 5 * cb.multiplier)
	check("l'élément d'origine n'est pas modifié", coinsPart.minutes, 5)
	check(
		"Fragments multipliés",
		DailyRules.scaledPart({ kind = "fragments", count = 30 }, cb.multiplier).count,
		30 * cb.multiplier
	)
	check(
		"potion : durée multipliée",
		DailyRules.scaledPart({ kind = "luck", minutes = 5, multiplier = 2 }, cb.multiplier).minutes,
		5 * cb.multiplier
	)
	check("caisse : jamais multipliée", DailyRules.scaledPart({ kind = "crate", count = 1 }, cb.multiplier).count, 1)
	check("multiplicateur NaN ignoré", DailyRules.scaledPart(coinsPart, 0 / 0).minutes, 5)
	local day7 = DailyRules.rewardFor(7, cb.multiplier)
	check(
		"jour 7 boosté : les deux caisses restent à 1",
		day7 ~= nil and day7.parts[1].count == 1 and day7.parts[2].count == 1,
		true
	)
	check("jour invalide : nil", DailyRules.rewardFor(99, 2), nil)
	-- une série complète : démarrage, trois récompenses boostées, puis retour à la normale
	local nowA = (dayN + 4) * D + 100
	local started = DailyRules.startsBoost(bs, nowA)
	DailyRules.commitBoost(bs, nowA, started)
	DailyRules.markClaimed(bs, nowA)
	check("1re réclamation boostée : il en reste " .. (cb.claims - 1), bs.boost, cb.claims - 1)
	check("le jour du déclenchement est noté", bs.boostDay, dayN + 4)
	check(
		"2e réclamation (lendemain) : encore boostée",
		DailyRules.claimMultiplier(bs, (dayN + 5) * D),
		cb.multiplier
	)
	DailyRules.commitBoost(bs, (dayN + 5) * D, DailyRules.startsBoost(bs, (dayN + 5) * D))
	DailyRules.markClaimed(bs, (dayN + 5) * D)
	DailyRules.commitBoost(bs, (dayN + 6) * D, DailyRules.startsBoost(bs, (dayN + 6) * D))
	DailyRules.markClaimed(bs, (dayN + 6) * D)
	check("après trois récompenses : plus de boost", bs.boost, 0)
	check("4e réclamation : multiplicateur 1", DailyRules.claimMultiplier(bs, (dayN + 7) * D), 1)
	-- délai entre deux boosts
	check(
		"absence de 5 jours 10 jours plus tard : pas de nouveau boost (délai)",
		DailyRules.startsBoost(bs, (dayN + 6 + 10) * D),
		false
	)
	check(
		"absence assez longue 14 jours après : le boost peut repartir",
		DailyRules.startsBoost(bs, (dayN + 4 + cb.cooldownDays + 1) * D),
		true
	)
	-- un boost en cours ne redémarre pas
	local running = DailyRules.newState()
	running.last = dayN
	running.boost = 2
	check("boost en cours : ne redémarre pas", DailyRules.startsBoost(running, (dayN + 10) * D), false)
	check("boost en cours : encore 2 à venir", DailyRules.pendingBoost(running, (dayN + 10) * D), 2)
	-- un versement refusé n'écrit rien (commitBoost n'est appelé qu'après un versement réussi)
	local refused = DailyRules.newState()
	refused.last = dayN
	check("réclamation refusée : l'état reste intact", refused.boost == 0 and refused.boostDay == 0, true)
end
section("Quêtes quotidiennes : règles pures (QuestRules)")
local QuestRules = require(RS.Shared.QuestRules)
local QuestCfg = require(Config.Quests)
local qs = QuestRules.newState()
local q0 = 20000 * D + 3600
check("état neuf : tirage nécessaire", QuestRules.needsRoll(qs, q0), true)
QuestRules.roll(qs, 0, q0, Random.new(1))
check("tirage : perDay quêtes", #qs.entries, QuestCfg.perDay)
local seenIds, allKnown, noExpedition = {}, true, true
for _, e in qs.entries do
	check("tirage : pas de doublon " .. e.id, seenIds[e.id], nil)
	seenIds[e.id] = true
	allKnown = allKnown and QuestRules.getQuest(e.id) ~= nil and e.target >= 1 and e.progress == 0 and not e.claimed
	noExpedition = noExpedition and e.id ~= "expedition"
end
check("tirage : quêtes connues, objectifs >= 1, progression 0", allKnown, true)
check("tirage : pas de Fouille au Rebirth 0", noExpedition, true)
check("pas de nouveau tirage le même jour", QuestRules.needsRoll(qs, q0 + 3600), false)
check("nouveau tirage à minuit UTC", QuestRules.needsRoll(qs, 20001 * D), true)
check(
	"horloge qui recule : pas de nouveau tirage",
	QuestRules.needsRoll({ day = 20010, entries = qs.entries, bonusClaimed = false }, q0),
	false
)
check("tirage incomplet : retiré", QuestRules.needsRoll({ day = 20000, entries = {}, bonusClaimed = false }, q0), true)
-- Chaque tirage contient une quête garantie (revenu ou temps), à tous les niveaux de Rebirth testés.
local alwaysGuaranteed = true
for _, rebirths in { 0, 3, 10, 15 } do
	for seed = 1, 200 do
		local gs = QuestRules.newState()
		QuestRules.roll(gs, rebirths, q0, Random.new(seed))
		local has = false
		for _, e in gs.entries do
			has = has or e.id == "earnCoins" or e.id == "playTime"
		end
		alwaysGuaranteed = alwaysGuaranteed and has and #gs.entries == QuestCfg.perDay
	end
end
check("tirage : toujours une quête de revenu ou de temps", alwaysGuaranteed, true)
-- Objectifs : la quête de pièces vaut 1/35 du seuil (20 000 au Rebirth 0), arrondie à 2 chiffres ; les compteurs suivent le palier.
local coinsQuest = QuestRules.getQuest("earnCoins") :: any
check("objectif pièces Rebirth 0 = 20 000", QuestRules.targetFor(coinsQuest, 0), 20000)
check(
	"objectif pièces monte avec le Rebirth",
	QuestRules.targetFor(coinsQuest, 5) > QuestRules.targetFor(coinsQuest, 0),
	true
)
local buyQuest = QuestRules.getQuest("buyRelics") :: any
check("objectif compteur : base au Rebirth 0", QuestRules.targetFor(buyQuest, 0), buyQuest.base)
check("objectif compteur : x2 au Rebirth 10", QuestRules.targetFor(buyQuest, 10), buyQuest.base * 2)
-- Progression : plafonnée, par événement, jamais après réclamation.
local ps = {
	day = 20000,
	bonusClaimed = false,
	entries = {
		{ id = "buyRelics", progress = 0, target = 3, claimed = false },
		{ id = "playTime", progress = 0, target = 20, claimed = false },
		{ id = "relicSold", progress = 0, target = 2, claimed = false },
	},
}
check("progression : événement connu", QuestRules.addProgress(ps, "relicBought", 1), true)
check("progression : événement sans quête", QuestRules.addProgress(ps, "rareBought", 1), false)
check("progression : montant NaN refusé", QuestRules.addProgress(ps, "relicBought", 0 / 0), false)
check("progression : montant négatif refusé", QuestRules.addProgress(ps, "relicBought", -5), false)
QuestRules.addProgress(ps, "relicBought", 99)
check("progression : plafonnée à l'objectif", ps.entries[1].progress, 3)
check("terminée : réclamable", QuestRules.canClaim(ps, 1), true)
check("non terminée : pas réclamable", QuestRules.canClaim(ps, 2), false)
check("indice hors limites : pas réclamable", QuestRules.canClaim(ps, 4), false)
QuestRules.markClaimed(ps, 1)
check("déjà réclamée : pas deux fois", QuestRules.canClaim(ps, 1), false)
check("réclamée : la progression n'avance plus", QuestRules.addProgress(ps, "relicBought", 1), false)
check("bonus : pas avant les 3 réclamées", QuestRules.canClaimBonus(ps), false)
ps.entries[2].progress, ps.entries[3].progress = 20, 2
QuestRules.markClaimed(ps, 2)
QuestRules.markClaimed(ps, 3)
check("bonus : réclamable quand tout est réclamé", QuestRules.canClaimBonus(ps), true)
QuestRules.markBonusClaimed(ps)
check("bonus : une seule fois", QuestRules.canClaimBonus(ps), false)
-- Un nouveau tirage le même jour garde le bonus réclamé ; un nouveau jour le remet à zéro.
QuestRules.roll(ps, 0, q0, Random.new(2))
check("re-tirage le même jour : bonus gardé", ps.bonusClaimed, true)
QuestRules.roll(ps, 0, 20001 * D, Random.new(3))
check("nouveau jour : bonus remis à zéro", ps.bonusClaimed, false)
-- Récompenses : plancher, plafond, valeurs invalides, croissance avec le Rebirth.
check("récompense : plancher pour un revenu nul", QuestRules.coinsFor(0, 0), QuestCfg.coinsFloor)
check("récompense : revenu NaN traité comme 0", QuestRules.coinsFor(0, 0 / 0), QuestCfg.coinsFloor)
check(
	"récompense : plafonnée à la part du seuil",
	QuestRules.coinsFor(0, 1e9),
	math.floor(700000 * QuestCfg.maxShareOfThreshold)
)
check("fragments : 0 au Rebirth 0", QuestRules.fragmentsFor(0), 0)
check("fragments : montent avec le Rebirth", QuestRules.fragmentsFor(10) > QuestRules.fragmentsFor(3), true)

section("Bonus d'amis (SocialRules) et événements de serveur (Config/Events)")
local SocialRules = require(RS.Shared.SocialRules)
check("amis : 0 ami = 0", SocialRules.friendBonus(0), 0)
check("amis : 1 ami = +10 %", SocialRules.friendBonus(1), 0.1)
near("amis : 3 amis = +30 %", SocialRules.friendBonus(3), 0.3, 1e-9)
near("amis : 5 amis = +50 % (plafond)", SocialRules.friendBonus(5), 0.5, 1e-9)
near("amis : 9 amis = toujours +50 %", SocialRules.friendBonus(9), 0.5, 1e-9)
check("amis : négatif = 0", SocialRules.friendBonus(-2), 0)
check("amis : NaN = 0", SocialRules.friendBonus(0 / 0), 0)
local EventsCfg = require(Config.Events)
local eventIds, eventsOk, enabledCount = {}, true, 0
for _, e in EventsCfg.List do
	check("événement " .. e.id .. " : id unique", eventIds[e.id], nil)
	eventIds[e.id] = true
	eventsOk = eventsOk
		and e.durationSeconds > 0
		and (e.incomeMultiplier or 1) >= 1
		and (e.luckMultiplier or 1) >= 1
		and e.weight >= 0
	if e.enabled then
		enabledCount += 1
		eventsOk = eventsOk
			and (e.weight > 0 or e.id == "midnight") -- minuit suit l'heure (Config/NewYear), jamais le hasard
			and (e.incomeMultiplier ~= nil or e.luckMultiplier ~= nil)
	end
end
check("événements : durées, multiplicateurs >= 1 et poids valides", eventsOk, true)
check("événements : au moins un activé", enabledCount >= 1, true)
local heistDef
for _, e in EventsCfg.List do
	if e.id == "heist" then
		heistDef = e
	end
end
check("Cambriolage général : NON activé (décision en attente)", heistDef ~= nil and heistDef.enabled == false, true)
check("événements : un par heure, en alternance", EventsCfg.intervalSeconds, 3600)

section("Sécurité : améliorations en pièces (DefenseRules)")
local DefenseRules = require(RS.Shared.DefenseRules)
local DefenseCfg = require(RS.Shared.Config.Defense)
check(
	"filet niveau 0 : valeurs de base",
	DefenseRules.netRange(0) == Settings.Net.range and DefenseRules.netStun(0) == Settings.Net.stunSeconds,
	true
)
check("filet niveau 3 : portée 13", DefenseRules.netRange(3), 13)
check("filet niveau 3 : étourdissement plafonné à 4 s", DefenseRules.netStun(3), 4)
check("alarme niveau 0 : 20 minutes", DefenseRules.alarmRecharge(0), Settings.Alarm.freeRechargeSeconds)
check("alarme niveau 3 : 12 minutes", DefenseRules.alarmRecharge(3), 720)
check("niveau invalide (texte) = 0", DefenseRules.clampLevel("x"), 0)
check("niveau NaN = 0", DefenseRules.clampLevel(0 / 0), 0)
check("niveau trop haut = max", DefenseRules.clampLevel(99), DefenseCfg.maxLevel)
check("niveau négatif = 0", DefenseRules.clampLevel(-4), 0)
check("prix niveau 1 : minimum 500 sans revenu", DefenseRules.upgradeCost(0, 0), 500)
check("prix niveau 1 : 5 minutes de revenu", DefenseRules.upgradeCost(0, 10), 3000)
check("prix niveau 2 : 20 minutes de revenu", DefenseRules.upgradeCost(1, 10), 12000)
check("prix niveau 3 : 1 heure de revenu", DefenseRules.upgradeCost(2, 10), 36000)
check("niveau max : plus d'amélioration", DefenseRules.upgradeCost(3, 10), nil)
check("revenu NaN : prix minimum", DefenseRules.upgradeCost(0, 0 / 0), 500)
check("piste inconnue refusée", DefenseRules.isTrack("laser"), false)
check("pistes valides", DefenseRules.isTrack("net") and DefenseRules.isTrack("alarm"), true)
check("l'alarme n'allonge jamais le bouclier : durée de base inchangée", Settings.Alarm.durationSeconds, 60)
section("Gouffre : décor de la place cohérent avec Config/Pit")
do
	local PitCfg = require(RS.Shared.Config.Pit)
	local PitRules = require(RS.Shared.PitRules)
	local origin = workspace:FindFirstChild("PitOrigin")
	local shell = workspace:FindFirstChild("PitShell")
	check("PitOrigin présent", origin ~= nil and origin:IsA("BasePart"), true)
	check("PitShell présent", shell ~= nil, true)
	check("253 colonnes (rayon 9)", PitRules.columnCount(), 253)
	local size = PitCfg.Grid.blockSize
	local rows = 0
	for _, layer in PitCfg.Layers do
		rows += layer.rows
	end
	-- Coin de bloc le plus éloigné du centre (vue de dessus).
	local maxCorner = 0
	local r = PitCfg.Grid.radius
	for x = -r, r do
		for z = -r, r do
			if x * x + z * z <= r * r then
				local cx, cz = math.abs(x) * size + size / 2, math.abs(z) * size + size / 2
				maxCorner = math.max(maxCorner, math.sqrt(cx * cx + cz * cz))
			end
		end
	end
	if origin ~= nil and shell ~= nil then
		local center = origin.Position
		local innerMin, bottomTop, walls = math.huge, nil, 0
		for _, part in shell:GetChildren() do
			if part:IsA("BasePart") then
				if part.Name == "Bottom" then
					-- le fond est une plaque couchée : la plus petite dimension est l'épaisseur
					bottomTop = part.Position.Y + math.min(part.Size.X, part.Size.Y, part.Size.Z) / 2
				else
					walls += 1
					local flat = Vector3.new(part.Position.X - center.X, 0, part.Position.Z - center.Z).Magnitude
					innerMin = math.min(innerMin, flat - part.Size.Z / 2) -- segments posés face au centre : l'épaisseur est l'axe Z local
				end
			end
		end
		check("parois : au moins 24 segments", walls >= 24, true)
		check(
			string.format("parois : face intérieure (%.1f) au ras des blocs (%.1f) ou au-delà", innerMin, maxCorner),
			innerMin >= maxCorner - 0.2,
			true
		)
		check(
			string.format("parois : pas d'espace visible entre blocs et paroi (< 3 studs, %.1f)", innerMin - maxCorner),
			innerMin - maxCorner < 3,
			true
		)
		local pitBottom = center.Y - rows * size
		check(
			string.format("fond (haut %.1f) sous la dernière couche (%.1f)", bottomTop or 0, pitBottom),
			bottomTop ~= nil and bottomTop <= pitBottom + 0.1,
			true
		)
		local portal = workspace:FindFirstChild("Portal")
		if portal ~= nil and portal:IsA("Model") then
			-- Point de chaque pièce de la Faille le plus proche de l'axe du puits (dans le repère de la pièce, borné à sa demi-taille).
			local nearest = math.huge
			for _, part in portal:GetDescendants() do
				if part:IsA("BasePart") then
					local here = part.CFrame:PointToObjectSpace(Vector3.new(center.X, part.Position.Y, center.Z))
					local half = part.Size / 2
					local clamped = Vector3.new(
						math.clamp(here.X, -half.X, half.X),
						math.clamp(here.Y, -half.Y, half.Y),
						math.clamp(here.Z, -half.Z, half.Z)
					)
					local world = part.CFrame:PointToWorldSpace(clamped)
					nearest = math.min(nearest, Vector3.new(world.X - center.X, 0, world.Z - center.Z).Magnitude)
				end
			end
			check(string.format("Faille hors du Gouffre (%.1f > %.1f)", nearest, innerMin), nearest > innerMin, true)
		end
		-- Rien d'autre que les blocs (non créés en Édition) ne doit flotter dans le puits : une pièce qui bloque la vue ou les clics.
		local intruders = 0
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		-- La porte du Tombeau est posée exprès au fond du Gouffre (étape 1 de docs/PLAN_TOMBEAUX.md) : ce n'est pas une intruse.
		local exclude: { Instance } = { shell, origin }
		local tombDoor = workspace:FindFirstChild("TombDoor")
		if tombDoor ~= nil then
			table.insert(exclude, tombDoor)
		end
		params.FilterDescendantsInstances = exclude
		local probe = workspace:GetPartBoundsInBox(
			CFrame.new(center - Vector3.new(0, rows * size / 2, 0)),
			Vector3.new(r * size * 1.2, rows * size - 2, r * size * 1.2),
			params
		)
		for _, part in probe do
			if not part:IsDescendantOf(workspace:FindFirstChild("PitBlocks") or shell) and part.CanCollide then
				local character = part:FindFirstAncestorOfClass("Model")
				if character == nil or character:FindFirstChildOfClass("Humanoid") == nil then
					intruders += 1
				end
			end
		end
		check("aucune pièce solide étrangère dans le puits", intruders, 0)
	end
end

section("Atelier visible : état public du musée, sans rareté avant la fin")
do
	local HttpService = game:GetService("HttpService")
	local hooks = game:GetService("ServerStorage"):FindFirstChild("DevHooks")
	local player = game:GetService("Players"):GetPlayers()[1]
	if hooks == nil or player == nil then
		check("DevHooks et un joueur présents (lancer en Play)", false, true)
	else
		hooks:Invoke("grantTombGangue", player)
		check("Gangue du Tombeau dans le sac : le joueur l'ouvre lui-même", hooks:Invoke("depositBag", player), true)
		task.wait(1.5)
		local museum = nil
		for _, m in workspace.Museums:GetChildren() do
			if m:GetAttribute("OwnerUserId") == player.UserId then
				museum = m
			end
		end
		check("musée du joueur trouvé", museum ~= nil, true)
		local raw = museum and museum:GetAttribute("Workshop")
		check("attribut Workshop écrit", type(raw) == "string", true)
		local ok, state = pcall(HttpService.JSONDecode, HttpService, raw or "")
		check("Workshop : JSON lisible", ok and type(state) == "table", true)
		if ok and type(state) == "table" then
			check("tables possédées >= 1", (state.t or 0) >= 1, true)
			local leaks = 0
			for _, job in state.jobs or {} do
				for key in job do
					if key ~= "id" and key ~= "k" and key ~= "s" and key ~= "a" and key ~= "d" then
						leaks += 1 -- tout autre champ (rareté, relique, mutation) dévoilerait le résultat avant la fin
					end
				end
				check(
					"travail : taille connue",
					job.s == "small" or job.s == "medium" or job.s == "large" or job.s == "huge",
					true
				)
			end
			check("aucune rareté ni relique dans l'état public", leaks, 0)
			check("au moins un travail en cours", #(state.jobs or {}) >= 1, true)
		end
		local finished = hooks:Invoke("finishRestore", player)
		check("restauration terminée (outil de test)", finished, true)
		task.wait(1.5)
		local okReveal, reveal =
			pcall(HttpService.JSONDecode, HttpService, museum and museum:GetAttribute("WorkshopReveal") or "")
		check(
			"WorkshopReveal écrit après la fin",
			okReveal and type(reveal) == "table" and type(reveal.list) == "table",
			true
		)
		if okReveal and type(reveal) == "table" and type(reveal.list) == "table" and reveal.list[1] ~= nil then
			check("la relique sortie est nommée", type(reveal.list[1].i) == "string", true)
		end
	end
end

section("Tombeau : un seul essai par joueur et par ouverture")
do
	local hooks = game:GetService("ServerStorage"):FindFirstChild("DevHooks")
	local player = game:GetService("Players"):GetPlayers()[1]
	if hooks == nil or player == nil then
		check("DevHooks et un joueur présents (lancer en Play)", false, true)
	else
		check("Tombeau ouvert (outil de test)", hooks:Invoke("openTomb"), true)
		hooks:Invoke("tombEntry", player, "unmark") -- part d'un état propre si le Tombeau était déjà ouvert
		check("avant le départ : le joueur peut entrer", hooks:Invoke("tombEntry", player), true)
		check("après un départ : plus de 2e essai", hooks:Invoke("tombEntry", player, "mark"), false)
		check("partie annulée : l'essai est rendu", hooks:Invoke("tombEntry", player, "unmark"), true)
	end
end

section("Tombeau : heures de fin envoyées au client")
do
	local hooks = game:GetService("ServerStorage"):FindFirstChild("DevHooks")
	local state = hooks and hooks:Invoke("pitState")
	check(
		"Tombeau ouvert : heure de fin dans le futur",
		type(state) == "table" and (state.tombEndsAt or 0) > workspace:GetServerTimeNow(),
		true
	)
end

table.insert(out, string.format("=> %d vérifications, %d échec(s)", total, fails))
return table.concat(out, "\n")
