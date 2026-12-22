--!strict

-- Codes cadeaux côté SERVEUR (CodeRules ; mode d'emploi : docs/CODES.md). Le client n'envoie que le texte tapé (CodeRedeem). Ordre :
--   1. refus immédiats (inconnu, déjà utilisé, fini) ;
--   2. une place est RÉSERVÉE dans le compteur global du code (DataStore, UpdateAsync : jamais plus de `max`, tous serveurs confondus) ;
--   3. de retour de l'attente, tout est revérifié, puis versé et noté dans le profil dans la même section, sans yield ;
--   4. si le versement est impossible (stock plein, joueur parti), la place est rendue.
-- Un plantage entre 2 et 3 perd au pire une place du code ; jamais une récompense en double.

local ConfigService = game:GetService("ConfigService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CodeRules = require(ReplicatedStorage.Shared.CodeRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local CrateService = require(script.Parent.CrateService)
local DailyService = require(script.Parent.DailyService)
local DataService = require(script.Parent.DataService)

local CONFIG_KEY = "promoCodes"
local COOLDOWN = 1 -- secondes entre deux essais
local MAX_WRONG = 8 -- codes inconnus d'affilée avant une pause (on ne devine pas les codes au hasard)
local BLOCK_SECONDS = 60
local RETRY_SECONDS = 60 -- configuration illisible au démarrage : nouvel essai

local CodeService = {}

local codes: { [string]: CodeRules.Entry } = {}
local busy: { [Player]: boolean } = {}
local lastTry: { [Player]: number } = {}
local wrong: { [Player]: number } = {}
local blockedUntil: { [Player]: number } = {}
local notifyRemote: RemoteEvent

-- Studio a SON compteur : un test n'use jamais un vrai code.
local STORE_NAME = if RunService:IsStudio() then "PromoCodes_Studio" else "PromoCodes_v1"

-- Studio SEULEMENT : codes de test (sans effet sur un vrai serveur).
local STUDIO_CODES = {
	["TEST-CADEAU"] = { max = 1000000, fragments = 50, crates = 1 },
	["TEST-RELIQUE"] = { max = 1000000, relic = "", mutation = "Gilded" }, -- relique remplie au démarrage
	["TEST-EPUISE"] = { max = 1, fragments = 10 }, -- marche une seule fois, puis « trop tard » dans tous les Play suivants
	["TEST-FINI"] = { max = 10, ends = "2026-01-01", fragments = 10 },
}

local function notify(player: Player, key: string)
	notifyRemote:FireClient(player, key)
end

local function load(raw: any)
	local parsed, problems = CodeRules.parse(raw)
	for _, problem in problems do
		warn("[CodeService] code refusé dans promoCodes : " .. problem)
	end
	if RunService:IsStudio() then
		for name, entry in CodeRules.parse(STUDIO_CODES) do
			parsed[name] = parsed[name] or entry
		end
	end
	codes = parsed
end

-- Réserve une utilisation. Rend true, false (épuisé) ou nil (DataStore injoignable).
local function reserve(code: string, max: number): boolean?
	local full = false
	local ok, err = pcall(function()
		DataStoreService:GetDataStore(STORE_NAME):UpdateAsync(code, function(current)
			local nextCount = CodeRules.reserve(current, max)
			full = nextCount == nil
			return nextCount -- nil : rien n'est écrit
		end)
	end)
	if not ok then
		warn(`[CodeService] compteur de {code} : {err}`)
		return nil
	end
	return not full
end

local function giveBack(code: string)
	task.spawn(function()
		local ok, err = pcall(function()
			DataStoreService:GetDataStore(STORE_NAME):UpdateAsync(code, function(current)
				return if type(current) == "number" then math.max(0, current - 1) else nil
			end)
		end)
		if not ok then
			warn(`[CodeService] place de {code} non rendue : {err}`)
		end
	end)
end

local function redeem(player: Player, raw: any)
	local now = os.clock()
	if now < (blockedUntil[player] or 0) then
		notify(player, "err.code.wait")
		return
	end
	local before = DataService.get(player)
	if before == nil then
		return
	end
	local code = CodeRules.normalize(raw)
	local entry = if code ~= nil then codes[code] else nil
	local refusal = CodeRules.refusal(entry, code ~= nil and before.codes[code] == true, os.time())
	if refusal ~= nil or code == nil or entry == nil then
		if entry == nil then
			wrong[player] = (wrong[player] or 0) + 1
			if wrong[player] >= MAX_WRONG then
				wrong[player] = 0
				blockedUntil[player] = now + BLOCK_SECONDS
			end
		end
		notify(player, refusal or "err.code.unknown")
		return
	end
	wrong[player] = 0
	local reserved = reserve(code, entry.max)
	if reserved ~= true then
		notify(player, if reserved == nil then "err.code.retry" else "err.code.empty")
		return
	end
	-- Retour d'une attente : le joueur a pu partir, sa session a pu être fermée.
	local data = if player.Parent == Players then DataService.get(player) else nil
	if data == nil or data.codes[code] == true then
		giveBack(code)
		return
	end
	if not DailyService.grantParts(player, data, { parts = entry.parts }) then
		giveBack(code)
		notify(player, "err.playgift.full")
		return
	end
	data.codes[code] = true
	if entry.relic ~= nil then
		CrateService.grantRelic(player, data, entry.relic, entry.mutation) -- jamais refusée : vitrine libre, sinon Réserve
	end
	notify(player, if entry.relic ~= nil then "ok.code.relic" else "ok.code.claimed")
	AnalyticsHub.event(player, "CodeRedeemed", 1)
end

-- À appeler après DailyService.init() et CrateService.init(), avant DataService.start().
function CodeService.init()
	notifyRemote = Remotes.get(Remotes.Names.Notify)
	Remotes.get(Remotes.Names.CodeRedeem).OnServerEvent:Connect(function(player: Player, raw: any)
		local now = os.clock()
		if not Settings.Features.codes or busy[player] or now - (lastTry[player] or -math.huge) < COOLDOWN then
			return
		end
		lastTry[player] = now
		busy[player] = true
		local ok, err = pcall(redeem, player, raw)
		busy[player] = nil
		if not ok then
			warn(`[CodeService] {player.Name} : {err}`)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastTry[player] = nil
		wrong[player] = nil
		blockedUntil[player] = nil
	end)
end

function CodeService.start()
	if not Settings.Features.codes then
		return
	end
	STUDIO_CODES["TEST-RELIQUE"].relic = require(ReplicatedStorage.Shared.Config.Relics).Items[1].id
	load(nil) -- codes de Studio disponibles tout de suite
	task.spawn(function()
		while true do
			local ok, snapshot = pcall(function()
				return ConfigService:GetConfigAsync()
			end)
			if ok and snapshot ~= nil then
				load(snapshot:GetValue(CONFIG_KEY))
				-- Un code ajouté, changé ou retiré arrive sur les serveurs ouverts sans les relancer (5 min au plus).
				snapshot.UpdateAvailable:Connect(function()
					snapshot:Refresh()
					load(snapshot:GetValue(CONFIG_KEY))
				end)
				return
			end
			warn("[CodeService] configuration illisible : " .. tostring(snapshot))
			task.wait(RETRY_SECONDS)
		end
	end)
end

return CodeService
