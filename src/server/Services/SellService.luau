--!strict

-- Vente d'une relique depuis sa vitrine. Le client envoie seulement le numéro de vitrine ; le serveur retrouve la
-- relique dans la SAUVEGARDE (jamais dans les attributs du socle), applique la règle de prix partagée (RelicInfo) et
-- fait le retrait et le crédit dans une seule section sans yield : jamais de relique perdue ni dupliquée.
-- Étape 2 : une relique volée ou en transit devra être refusée ici.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MuseumService = require(script.Parent.MuseumService)
local QuestService = require(script.Parent.QuestService)

local SellService = {}

local lastSale: { [Player]: number } = {}
local notifyRemote: RemoteEvent

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function handleSell(player: Player, slot: any, itemId: any)
	-- Arguments : un numéro de vitrine entier et l'item que le joueur croit y voir, sinon on ignore sans répondre.
	-- L'item évite qu'une demande en retard vende une AUTRE relique arrivée entre-temps dans la même vitrine.
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > 1000 then
		return
	end
	if type(itemId) ~= "string" or #itemId == 0 or #itemId > 64 then
		return
	end

	-- Cadence : une vente toutes les sellCooldown secondes par joueur.
	local clock = os.clock()
	if clock - (lastSale[player] or -math.huge) < Settings.Museum.sellCooldown then
		return
	end
	lastSale[player] = clock

	local data = DataService.get(player)
	if data == nil or not MuseumService.hasMuseum(player) then
		notify(player, "err.tryAgain")
		return
	end

	-- La relique est cherchée dans la sauvegarde du joueur lui-même, jamais dans l'état d'un socle.
	local relicId: string? = nil
	local record: DataService.RelicRecord? = nil
	if MuseumService.slotInUse(data, slot) then
		for id, candidate in data.relics do
			if candidate.slot == slot then
				relicId, record = id, candidate
				break
			end
		end
	end
	if relicId == nil or record == nil or record.item ~= itemId then
		notify(player, "err.cannotSell")
		return
	end
	-- Une relique visée ou volée est verrouillée : ni vente ni « blanchiment » d'un butin.
	if MuseumService.isLocked(relicId) then
		notify(player, "err.cannotSell")
		return
	end

	local price = RelicInfo.getSellPrice(record.item, record.mutation)
	if price == nil or price <= 0 then
		notify(player, "err.cannotSell")
		return
	end

	-- Crédit d'abord ; si lui échoue, rien n'est retiré. Aucun yield jusqu'à la fin : la sauvegarde ne peut pas voir
	-- un état à moitié fait.
	if not EconomyService.add(player, price) then
		notify(player, "err.tryAgain")
		return
	end
	if not MuseumService.removeRelic(player, relicId) then
		EconomyService.spend(player, price) -- ne devrait pas arriver (aucun yield) : on annule le crédit
		notify(player, "err.tryAgain")
		return
	end
	EconomyService.refreshIncome(player)
	QuestService.onRelicSold(player)
	notify(player, "ok.sold")
end

-- À appeler après Remotes.create().
function SellService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.SellRelic).OnServerEvent:Connect(handleSell)
	Players.PlayerRemoving:Connect(function(player)
		lastSale[player] = nil
	end)
end

return SellService
