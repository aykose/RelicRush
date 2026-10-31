--!strict

-- Sauvegarde : une table par joueur, verrou de session via ProfileStore, autosave 60 s et à la sortie.
-- Règle d'or : un joueur dont le profil ne se charge pas est expulsé, jamais lancé avec un profil vide.
-- Les autres services lisent/modifient les données via DataService.get ; ProfileStore sauvegarde la table.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProfileStore = require(script.Parent.Parent.Libs.ProfileStore)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

export type RelicRecord = {
	item: string, -- identifiant dans Relics.Items ; la rareté et le revenu sont recalculés depuis la config
	mutation: string?, -- identifiant dans Mutations.List
	slot: number?, -- numéro de vitrine, nil = pas posée
}

export type PlayerData = {
	version: number,
	coins: number,
	slots: number,
	relics: { [string]: RelicRecord }, -- clé = GUID unique
	playTime: number, -- secondes jouées cumulées
	lastSeen: number, -- os.time() de la dernière sauvegarde
}

type LoadedCallback = (player: Player, data: PlayerData) -> ()

local DataService = {}

local TEMPLATE: PlayerData = {
	version = Settings.Data.schemaVersion,
	coins = Settings.Economy.startingCoins,
	slots = Settings.Museum.startingSlots,
	relics = {},
	playTime = 0,
	lastSeen = 0,
}

-- En Studio on écrit dans un autre DataStore pour ne pas polluer les vraies sauvegardes.
local storeName = Settings.Data.storeName .. (if RunService:IsStudio() then "_Studio" else "")
ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Settings.Data.autosaveInterval)
local store = ProfileStore.New(storeName, TEMPLATE)

local profiles: { [Player]: any } = {}
local sessionStart: { [Player]: number } = {}
local loadedCallbacks: { LoadedCallback } = {}
local removingCallbacks: { LoadedCallback } = {}

local function fire(callbacks: { LoadedCallback }, player: Player, data: PlayerData)
	for _, callback in callbacks do
		task.spawn(callback, player, data)
	end
end

local function loadPlayer(player: Player)
	local profile = store:StartSessionAsync(tostring(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		if player.Parent == Players then
			player:Kick(Locale.get(player.LocaleId, "err.dataLoad"))
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(Locale.get(player.LocaleId, "err.dataLoad"))
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	local data = profile.Data :: PlayerData
	sessionStart[player] = os.time()

	-- Juste avant chaque sauvegarde : horodatage et temps de jeu à jour.
	profile.OnSave:Connect(function()
		local now = os.time()
		data.playTime += now - (sessionStart[player] or now)
		sessionStart[player] = now
		data.lastSeen = now
	end)

	profiles[player] = profile
	fire(loadedCallbacks, player, data)
end

local function releasePlayer(player: Player)
	local profile = profiles[player]
	if profile ~= nil then
		fire(removingCallbacks, player, profile.Data :: PlayerData)
		profile:EndSession()
	end
	profiles[player] = nil
	sessionStart[player] = nil
end

-- Données du joueur si son profil est chargé et actif, sinon nil.
function DataService.get(player: Player): PlayerData?
	local profile = profiles[player]
	if profile ~= nil and profile:IsActive() then
		return profile.Data :: PlayerData
	end
	return nil
end

-- À enregistrer avant start(). Appelé une fois que le profil du joueur est chargé.
function DataService.onLoaded(callback: LoadedCallback)
	table.insert(loadedCallbacks, callback)
end

-- Appelé juste avant la fin de session du joueur (les données sont encore modifiables).
function DataService.onRemoving(callback: LoadedCallback)
	table.insert(removingCallbacks, callback)
end

function DataService.start()
	Players.PlayerAdded:Connect(loadPlayer)
	Players.PlayerRemoving:Connect(releasePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
end

return DataService
