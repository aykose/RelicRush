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
for _, r in Relics.Rarities do sum += r.chance end
near("somme des chances de rareté = 100", sum, 100, 1e-9)
local msum = 0
for _, m in Mutations.List do if m.event == nil then msum += m.chance end end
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
for key in Locale.Strings.en do if Locale.Strings.fr[key] == nil then missing += 1 end end
for key in Locale.Strings.fr do if Locale.Strings.en[key] == nil then missing += 1 end end
check("clés EN/FR identiques", missing, 0)
local untranslated = 0
for _, r in Relics.Rarities do if Locale.Strings.en[r.nameKey] == nil then untranslated += 1 end end
for _, i in Relics.Items do if Locale.Strings.en[i.nameKey] == nil then untranslated += 1 end end
for _, m in Mutations.List do if Locale.Strings.en[m.nameKey] == nil then untranslated += 1 end end
check("nameKey de la config toutes traduites", untranslated, 0)
check("Locale.get repli sur la clé", Locale.get("fr-fr", "cle.inconnue"), "cle.inconnue")
check("Locale.get arguments", Locale.get("en-us", "ui.price", "25K"), "Price: 25K")
check("Locale.get langue inconnue -> anglais", Locale.get("de-de", "ui.buy"), "Buy")

section("Format")
for _, c in { { 0, "0" }, { 999, "999" }, { 1000, "1K" }, { 1250, "1.25K" }, { 999999, "999K" }, { 5000000, "5M" }, { 40000000, "40M" }, { -5, "0" }, { 0 / 0, "0" } } do
	check("Format " .. tostring(c[1]), Format.number(c[1]), c[2])
end

section("ConveyorPath")
check("progression début", ConveyorPath.getProgress(100, 100), 0)
check("progression milieu", ConveyorPath.getProgress(100, 100 + Settings.Conveyor.travelTime / 2), 0.5)
check("progression fin bornée", ConveyorPath.getProgress(100, 1000), 1)
check("avant spawn bornée", ConveyorPath.getProgress(100, 90), 0)
check("sur le tapis à t=0", ConveyorPath.isOnBelt(100, 100), true)
check("hors du tapis à travelTime", ConveyorPath.isOnBelt(100, 100 + Settings.Conveyor.travelTime), false)
check("hors du tapis avant spawn", ConveyorPath.isOnBelt(100, 99), false)

section("RelicInfo")
check("revenu Rare dorée", RelicInfo.getIncome("w1_rare", "Golden"), 60)
check("revenu Secrète arc-en-ciel", RelicInfo.getIncome("w1_secret", "Rainbow"), 1000000)
check("revenu mutation inconnue ignorée", RelicInfo.getIncome("w1_common", "Zzz"), 2)
check("revenu item inconnu", RelicInfo.getIncome("nope"), nil)
check("prix Épique", RelicInfo.getPrice("w1_epic"), 25000)
check("revente Commune", RelicInfo.getSellPrice("w1_common"), 125)
check("revente Légendaire refusée", RelicInfo.getSellPrice("w1_legendary"), nil)
check("revente mutée refusée", RelicInfo.getSellPrice("w1_common", "Golden"), nil)
check("revente item inconnu", RelicInfo.getSellPrice("nope"), nil)
for _, id in { "w1_common", "w1_uncommon", "w1_rare", "w1_epic" } do
	local sell, buy = RelicInfo.getSellPrice(id), RelicInfo.getPrice(id)
	check("pas d'arbitrage " .. id, sell ~= nil and buy ~= nil and sell < buy, true)
end

section("RelicFactory (30 000 tirages)")
local N = 30000
local rarityCount, mutationCount, eventCount = {}, {}, 0
for _ = 1, N do
	local roll = RelicFactory.roll()
	rarityCount[roll.rarityId] = (rarityCount[roll.rarityId] or 0) + 1
	if roll.mutationId ~= nil then mutationCount[roll.mutationId] = (mutationCount[roll.mutationId] or 0) + 1 end
	if roll.mutationId == "Frozen" or roll.mutationId == "Pumpkin" then eventCount += 1 end
end
near("Commune ~54 %", 100 * (rarityCount.Common or 0) / N, 54, 1.5)
near("Peu commune ~25 %", 100 * (rarityCount.Uncommon or 0) / N, 25, 1.5)
near("Rare ~12 %", 100 * (rarityCount.Rare or 0) / N, 12, 1.2)
near("Dorée ~5 %", 100 * (mutationCount.Golden or 0) / N, 5, 0.7)
check("mutations d'événement absentes hors événement", eventCount, 0)
local boosted = 0
for _ = 1, N do
	local roll = RelicFactory.roll({ rarityLuck = 99 }) -- plafonné à x5
	local r = RelicInfo.getRarity(roll.rarityId)
	if r and r.order >= 3 then boosted += 1 end
end
near("boost x5 : Rare et plus ~57 %", 100 * boosted / N, 57, 2.5)
local frozen = 0
for _ = 1, N do
	if RelicFactory.roll({ activeEvents = { Winter = true } }).mutationId == "Frozen" then frozen += 1 end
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
data.relics.a = { item = "w1_common", slot = 1 }
data.relics.b = { item = "w1_rare", mutation = "Golden", slot = 2 }
check("vitrine libre (1,2 prises)", MuseumService.findFreeSlot(data), 3)
data.relics.c = { item = "w1_epic", slot = 3 }
check("musée plein", MuseumService.findFreeSlot(data), nil)
check("revenu 2 + 30x2 + 120", MuseumService.getIncomeData(data), 182)
data.relics.d = { item = "w1_secret" } -- sans vitrine
data.relics.f = { item = "item_disparu", slot = 1 } -- item supprimé de la config
check("revenu ignore sans-vitrine et item inconnu", MuseumService.getIncomeData(data), 182)
data.slots = 3
check("vitrine 4 non débloquée", MuseumService.canUseSlot(data, 4), false)
check("vitrine 3 utilisable", MuseumService.canUseSlot(data, 3), true)
check("vitrine 0 inutilisable", MuseumService.canUseSlot(data, 0), false)
-- Note : la limite aux socles réels (displaySlots) est fixée par MuseumService.start() sur l'instance du serveur ;
-- l'outil d'exécution charge sa propre copie du module, on vérifie donc la carte à la place.

section("Carte : musées préconstruits")
local museums = workspace:FindFirstChild("Museums")
check("Workspace.Museums présent", museums ~= nil, true)
if museums then
	local count, badPedestals, badSpawn = 0, 0, 0
	for _, m in museums:GetChildren() do
		if m:IsA("Model") then
			count += 1
			if #m.Pedestals:GetChildren() ~= 6 then badPedestals += 1 end
			if not m:FindFirstChild("Spawn") then badSpawn += 1 end
		end
	end
	check("nombre de musées = Settings.Museum.count", count, Settings.Museum.count)
	check("tous les musées ont 6 socles", badPedestals, 0)
	check("tous les musées ont un Spawn", badSpawn, 0)
end
local conveyor = workspace:FindFirstChild("Conveyor")
check("Workspace.Conveyor présent", conveyor ~= nil, true)
if conveyor then
	check("ConveyorStart présent", conveyor:FindFirstChild("ConveyorStart") ~= nil, true)
	check("ConveyorEnd présent", conveyor:FindFirstChild("ConveyorEnd") ~= nil, true)
end

table.insert(out, string.format("=> %d vérifications, %d échec(s)", total, fails))
return table.concat(out, "\n")
