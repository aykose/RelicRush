--!strict

-- Clubs côté SERVEUR (Config/Social2.Clubs, ClubRules). Le Club sauvegardé (ClubStore) fait foi pour ses membres ; la sauvegarde du joueur garde
-- seulement son identifiant et les coffres pris. Chaque serveur garde en mémoire les Clubs des joueurs présents et les relit toutes les
-- SYNC_SECONDS, en y ajoutant d'un coup les blocs cassés depuis. Le client n'envoie que des intentions (ClubAction).
-- Le nom ne change jamais après la création : ce texte ne peut pas servir à discuter (règle Roblox sur les textes de joueurs).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local ClubRules = require(ReplicatedStorage.Shared.ClubRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Social2 = require(ReplicatedStorage.Shared.Config.Social2)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local ClubStore = require(script.Parent.ClubStore)
local DailyService = require(script.Parent.DailyService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

type Club = ClubRules.Club

local SYNC_SECONDS = 60
local LIST_SECONDS = 30 -- la liste des Clubs ouverts est relue au plus à ce rythme
local LIST_SIZE = 10
local NAME_COOLDOWN = 60 -- s entre deux noms proposés : règle Roblox (un texte de joueur par minute)
local ACTION_COOLDOWN = 0.5
local INVITE_COOLDOWN = 3
local INVITE_SECONDS = 60
local DIGGING_SECONDS = 30 -- « il creuse » : a cassé un bloc depuis moins longtemps

local ClubService = {}

local clubs: { [string]: Club } = {} -- Clubs des joueurs présents
local pending: { [string]: { [string]: number } } = {} -- [Club][UserId] : blocs pas encore sauvegardés
local locked: { [string]: boolean } = {}
local shownNames: { [string]: { name: string, tag: string } } = {} -- nom et tag filtrés par Roblox
local invites: { [Player]: { [string]: number } } = {} -- [invité][Club] : fin (os.clock)
local busy: { [Player]: boolean } = {}
local lastAction: { [Player]: number } = {}
local lastName: { [Player]: number } = {}
local lastInvite: { [Player]: number } = {}
local lastDig: { [Player]: number } = {}
local listCache: { any } = {}
local listAt = -math.huge

local function notify(player: Player, key: string, ...: any)
	Remotes.get(Remotes.Names.Notify):FireClient(player, key, ...)
end

-- Texte de joueur tel que Roblox permet de le montrer à tous ; nil = Roblox ne répond pas.
local function filtered(value: string, userId: number): string?
	if userId < 0 and RunService:IsStudio() then
		return value -- faux joueur d'un test à plusieurs : Roblox refuse de filtrer pour lui
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(value, userId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

-- Refiltré une fois par serveur (les règles de Roblox changent). Rien n'est montré tant que Roblox n'a pas répondu.
local function namesOf(club: Club, userId: number): { name: string, tag: string }?
	local known = shownNames[club.id]
	if known ~= nil then
		return known
	end
	local name, tag = filtered(club.name, userId), filtered(club.tag, userId)
	if name == nil or tag == nil then
		return nil
	end
	local result = { name = name, tag = tag }
	shownNames[club.id] = result
	return result
end

local function publish(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local club = if data.club.id ~= nil then clubs[data.club.id] else nil
	local names = if club ~= nil then namesOf(club, player.UserId) else nil
	if player.Parent ~= Players or DataService.get(player) ~= data or (club ~= nil and data.club.id ~= club.id) then
		return -- parti ou sorti du Club pendant le filtrage
	end
	player:SetAttribute("ClubId", if club ~= nil then club.id else nil)
	player:SetAttribute("ClubName", if names ~= nil then names.name else nil)
	player:SetAttribute("ClubTag", if names ~= nil then names.tag else nil)
	local remote = Remotes.get(Remotes.Names.ClubState)
	if club == nil then
		remote:FireClient(player, nil)
		return
	end
	local week = ClubRules.weekNumber(os.time())
	local members = {}
	for key, member in club.members do
		table.insert(members, {
			userId = tonumber(key),
			blocks = if club.week == week then member.blocks else 0,
			joined = member.joined,
		})
	end
	remote:FireClient(player, {
		id = club.id,
		name = if names ~= nil then names.name else "...",
		tag = if names ~= nil then names.tag else "...",
		owner = club.owner,
		open = club.open,
		members = members,
		blocks = if club.week == week then club.blocks else 0,
		claimed = data.club.claims[tostring(week)] or 0,
		claimable = ClubRules.claimable(club, player.UserId, data.club.claims, week),
		endsAt = ClubRules.weekEnd(week),
	})
end

local function presentMembers(id: string): { Player }
	local result: { Player } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil and data.club.id == id then
			table.insert(result, player)
		end
	end
	return result
end

-- Le Club vient d'être lu ou écrit : mémoire, membres exclus depuis un autre serveur, affichage.
local function received(id: string, club: Club?)
	clubs[id] = club
	for _, player in presentMembers(id) do
		local data = DataService.get(player)
		if data ~= nil and (club == nil or club.members[tostring(player.UserId)] == nil) then
			data.club.id = nil
			notify(player, "club.removed")
		end
		task.spawn(publish, player)
	end
	if club == nil or #presentMembers(id) == 0 then
		clubs[id] = nil
	end
end

-- Une seule lecture ou écriture à la fois par Club sur ce serveur : une vieille réponse n'écrase jamais une plus récente.
local function exclusive<T...>(id: string, action: () -> T...): T...
	while locked[id] do
		task.wait(0.05)
	end
	locked[id] = true
	local results = table.pack(pcall(action))
	locked[id] = nil
	if not results[1] then
		error(results[2], 0)
	end
	return (table.unpack :: any)(results, 2, results.n)
end

local function refreshListing(club: Club)
	local listed = club.open and next(club.members) ~= nil and ClubRules.canJoin(ClubRules.count(club))
	ClubStore.list(club.id, if listed then os.time() else nil)
end

-- Change un Club. `change` rend la clé d'un refus (rien n'est écrit) ou nil. Rend cette clé, ou nil si c'est sauvegardé.
-- `done` est appelé SANS attente après l'écriture, avant l'affichage.
local function modify(id: string, change: (Club) -> string?, done: (() -> ())?): string?
	return exclusive(id, function(): string?
		local refusal: string? = nil
		local ok, club = ClubStore.update(id, function(current)
			refusal = nil
			if current == nil then
				refusal = "err.club.gone"
				return nil
			end
			ClubRules.roll(current, ClubRules.weekNumber(os.time()))
			refusal = change(current)
			return if refusal == nil then current else nil
		end)
		if not ok then
			return "err.club.retry"
		elseif refusal ~= nil or club == nil then
			return refusal or "err.club.gone"
		end
		if done ~= nil then
			done()
		end
		received(id, club)
		if next(club.members) == nil then
			ClubStore.remove(id)
		end
		refreshListing(club)
		return nil
	end)
end

-- Relit le Club et y ajoute les blocs cassés sur ce serveur.
local function sync(id: string)
	exclusive(id, function()
		local amounts = pending[id]
		pending[id] = nil
		local ok, club
		if amounts ~= nil then
			ok, club = ClubStore.update(id, function(current)
				if current ~= nil then
					ClubRules.roll(current, ClubRules.weekNumber(os.time()))
					ClubRules.addBlocks(current, amounts)
				end
				return current
			end)
		else
			ok, club = ClubStore.read(id)
		end
		if ok then
			received(id, club)
			if club ~= nil and amounts ~= nil then
				refreshListing(club)
			end
		elseif amounts ~= nil then
			-- Roblox ne répond pas : les blocs attendent le prochain essai.
			local again = pending[id] or {}
			for key, amount in amounts do
				again[key] = (again[key] or 0) + amount
			end
			pending[id] = again
		end
	end)
end

local function syncAll()
	local ids: { [string]: boolean } = {}
	for id in pending do
		ids[id] = true
	end
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data ~= nil and data.club.id ~= nil then
			ids[data.club.id] = true
		end
	end
	local left = 0
	for id in ids do
		left += 1
		task.spawn(function()
			local ok, err = pcall(sync, id)
			if not ok then
				warn(`[ClubService] {id} : {err}`)
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(0.1)
	end
end

local actions: { [string]: (Player, DataService.PlayerData, any, any, any) -> string? } = {}

function actions.create(player, data, name: any, tag: any, open: any): string?
	if data.club.id ~= nil then
		return "err.club.already"
	end
	local refusal = ClubRules.validateName(name)
	local cleanTag = ClubRules.normalizeTag(tag)
	if refusal ~= nil or cleanTag == nil then
		return refusal or "err.club.tag"
	elseif not EconomyService.canAfford(player, Social2.Clubs.createPrice) then
		return "err.notEnoughCoins"
	elseif os.clock() - (lastName[player] or -math.huge) < NAME_COOLDOWN then
		return "err.club.wait"
	end
	lastName[player] = os.clock()
	local shownName, shownTag = filtered(name, player.UserId), filtered(cleanTag, player.UserId)
	if shownName == nil or shownTag == nil then
		return "err.club.retry"
	elseif shownName ~= name or shownTag ~= cleanTag then
		return "err.club.badText"
	end
	local id = HttpService:GenerateGUID(false)
	local ok, club = ClubStore.update(id, function()
		return ClubRules.newClub(id, name, cleanTag, open == true, player.UserId, os.time())
	end)
	if not ok or club == nil then
		return "err.club.retry"
	end
	-- Retour d'une attente : toujours là, et toujours assez de pièces ? Paiement et entrée dans la même section, sans yield.
	local now = DataService.get(player)
	if now == nil or now.club.id ~= nil or not EconomyService.spend(player, Social2.Clubs.createPrice) then
		ClubStore.remove(id)
		return "err.notEnoughCoins"
	end
	now.club.id = id
	shownNames[id] = { name = shownName, tag = shownTag }
	received(id, club)
	refreshListing(club)
	notify(player, "ok.club.created")
	AnalyticsHub.event(player, "ClubJoined", 1, { "How - created" })
	return nil
end

function actions.join(player, data, id: any): string?
	if type(id) ~= "string" or #id > 40 then
		return "err.club.gone"
	elseif data.club.id ~= nil then
		return "err.club.already"
	end
	local mine = invites[player]
	local invited = mine ~= nil and (mine[id] or 0) > os.clock()
	local entered = false
	local refusal = modify(id, function(club)
		return ClubRules.addMember(club, player.UserId, invited, os.time())
	end, function()
		local now = DataService.get(player)
		if now ~= nil and now.club.id == nil then
			now.club.id = id
			entered = true
		end
	end)
	if refusal ~= nil then
		return refusal
	elseif not entered then
		-- Parti pendant l'écriture : sa place est rendue.
		modify(id, function(club)
			ClubRules.removeMember(club, player.UserId)
			return nil
		end)
		return nil
	end
	invites[player] = nil
	notify(player, "ok.club.joined")
	AnalyticsHub.event(player, "ClubJoined", 1, { if invited then "How - invited" else "How - open" })
	return nil
end

function actions.leave(player, data): string?
	local id = data.club.id
	if id == nil then
		return nil
	end
	local refusal = modify(id, function(club)
		ClubRules.removeMember(club, player.UserId)
		return nil
	end, function()
		data.club.id = nil
	end)
	if refusal == "err.club.gone" then
		data.club.id = nil
	elseif refusal ~= nil then
		return refusal
	end
	publish(player)
	notify(player, "ok.club.left")
	return nil
end

-- Réservé au chef : vérifié dans le Club SAUVEGARDÉ, au moment de l'écriture.
local function asOwner(player: Player, data: DataService.PlayerData, change: (Club) -> ()): string?
	if data.club.id == nil then
		return "err.club.gone"
	end
	return modify(data.club.id, function(club)
		if club.owner ~= player.UserId then
			return "err.club.notOwner"
		end
		change(club)
		return nil
	end)
end

function actions.kick(player, data, userId: any): string?
	if type(userId) ~= "number" or userId ~= userId or userId == player.UserId then
		return nil
	end
	return asOwner(player, data, function(club)
		ClubRules.removeMember(club, userId)
	end)
end

function actions.setOpen(player, data, open: any): string?
	return asOwner(player, data, function(club)
		club.open = open == true
	end)
end

-- Tout membre peut inviter un joueur du même serveur : c'est le bouton qui fait grandir un petit Club.
function actions.invite(player, data, userId: any): string?
	local target = if type(userId) == "number" and userId == userId then Players:GetPlayerByUserId(userId) else nil
	local theirs = if target ~= nil then DataService.get(target) else nil
	local id = data.club.id
	local names = if id ~= nil then shownNames[id] else nil
	if id == nil or names == nil or target == nil or theirs == nil then
		return "err.club.retry"
	elseif theirs.club.id ~= nil then
		return "err.club.theyHave"
	elseif os.clock() - (lastInvite[player] or -math.huge) < INVITE_COOLDOWN then
		return "err.club.wait"
	end
	lastInvite[player] = os.clock()
	local list = invites[target] or {}
	local again = (list[id] or 0) > os.clock()
	list[id] = os.clock() + INVITE_SECONDS
	invites[target] = list
	if not again then -- jamais deux fenêtres pour la même invitation
		Remotes.get(Remotes.Names.ClubInvite)
			:FireClient(target, id, names.name, names.tag, player.DisplayName, INVITE_SECONDS)
	end
	notify(player, "ok.club.invited")
	return nil
end

-- Prend tous les coffres disponibles. Le cadeau et sa note dans la sauvegarde : même section, sans yield.
function actions.claim(player, data): string?
	local club = if data.club.id ~= nil then clubs[data.club.id] else nil
	if club == nil then
		return "err.club.retry"
	end
	local taken = 0
	for _, claim in ClubRules.claimable(club, player.UserId, data.club.claims, ClubRules.weekNumber(os.time())) do
		if not DailyService.grantParts(player, data, { parts = Social2.Clubs.Tiers[claim.tier].parts }) then
			notify(player, "err.playgift.full")
			break
		end
		data.club.claims[tostring(claim.week)] = claim.tier
		taken += 1
		AnalyticsHub.event(player, "ClubChest", claim.tier)
	end
	if taken > 0 then
		notify(player, "ok.club.chest")
	end
	publish(player)
	return nil
end

-- Clubs ouverts, le plus actif d'abord.
function actions.list(player): string?
	if os.clock() - listAt >= LIST_SECONDS then
		listAt = os.clock()
		local ok, ids = ClubStore.listed(LIST_SIZE)
		if not ok or ids == nil then
			listAt = -math.huge
			return "err.club.retry"
		end
		local entries = {}
		local week = ClubRules.weekNumber(os.time())
		for _, id in ids do
			local readOk, club = ClubStore.read(id)
			if readOk and club == nil then
				ClubStore.list(id, nil) -- effacé : il sort de la liste
			elseif club ~= nil then
				local names = namesOf(club, player.UserId)
				if names ~= nil then
					table.insert(entries, {
						id = id,
						name = names.name,
						tag = names.tag,
						members = ClubRules.count(club),
						blocks = if club.week == week then club.blocks else 0,
					})
				end
			end
		end
		listCache = entries
	end
	Remotes.get(Remotes.Names.ClubList):FireClient(player, listCache)
	return nil
end

-- Un bloc cassé (PitService). Sauvegardé avec les autres toutes les SYNC_SECONDS.
function ClubService.blockBroken(player: Player)
	if not Settings.Features.clubs then
		return
	end
	lastDig[player] = os.clock()
	local data = DataService.get(player)
	local id = if data ~= nil then data.club.id else nil
	if id ~= nil then
		local amounts = pending[id] or {}
		local key = tostring(player.UserId)
		amounts[key] = (amounts[key] or 0) + 1
		pending[id] = amounts
	end
end

-- Un autre membre du même Club creuse-t-il en ce moment sur ce serveur ?
function ClubService.clubmateDigging(player: Player): boolean
	local id = player:GetAttribute("ClubId")
	if id == nil then
		return false
	end
	for other, at in lastDig do
		if other ~= player and os.clock() - at <= DIGGING_SECONDS and other:GetAttribute("ClubId") == id then
			return true
		end
	end
	return false
end

-- Tests Studio (DevHooks) : sauvegarde tout de suite.
ClubService.debugSync = syncAll

-- À appeler après Remotes.create() et DailyService.init(), avant DataService.start().
function ClubService.init()
	if not Settings.Features.clubs then
		return
	end
	Remotes.get(Remotes.Names.ClubAction).OnServerEvent
		:Connect(function(player: Player, name: any, a: any, b: any, c: any)
			local action = if type(name) == "string" then actions[name] else nil
			local data = DataService.get(player)
			if
				action == nil
				or data == nil
				or busy[player]
				or os.clock() - (lastAction[player] or -math.huge) < ACTION_COOLDOWN
			then
				return
			end
			lastAction[player] = os.clock()
			busy[player] = true
			local ok, refusal = pcall(action, player, data, a, b, c)
			busy[player] = nil
			if not ok then
				warn(`[ClubService] {name} : {refusal}`)
				notify(player, "err.club.retry")
			elseif refusal ~= nil then
				notify(player, refusal)
			end
		end)
	DataService.onLoaded(function(_, data)
		if data.club.id ~= nil then
			sync(data.club.id)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local id = player:GetAttribute("ClubId")
		for _, map in { invites, busy, lastAction, lastName, lastInvite, lastDig } :: { { [Player]: any } } do
			map[player] = nil
		end
		if type(id) == "string" and pending[id] ~= nil then
			sync(id)
		end
	end)
end

function ClubService.start()
	if not Settings.Features.clubs then
		return
	end
	task.spawn(function()
		while true do
			task.wait(SYNC_SECONDS)
			syncAll()
		end
	end)
	game:BindToClose(syncAll)
end

return ClubService
