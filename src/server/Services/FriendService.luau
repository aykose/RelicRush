--!strict

-- Bonus d'amis (brief : +10 % de revenu par ami présent dans le serveur, maximum +50 %). Le serveur détermine les amitiés lui-même (Player:IsFriendsWith, appel réseau, en arrière-plan) à
-- l'arrivée de chaque joueur et les oublie à son départ ; le client n'envoie rien. L'amitié est symétrique et ne compte que si les DEUX joueurs sont présents. Le bonus est publié en
-- attribut (FriendBonus : 0 à 0,5) pour l'affichage ; EconomyService le lit via FriendService.bonus. Un échec réseau compte comme « pas amis » (jamais de bonus sans preuve).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local SocialRules = require(ReplicatedStorage.Shared.SocialRules)

local FriendService = {}

local friends: { [Player]: { [Player]: boolean } } = {}
local changedListeners: { (Player) -> () } = {}

local function count(player: Player): number
	local total = 0
	for _ in friends[player] or {} do
		total += 1
	end
	return total
end

-- Bonus de revenu actuel du joueur (0 à friendBonusMax).
function FriendService.bonus(player: Player): number
	return SocialRules.friendBonus(count(player), NewYearRules.friendBonus(EventClock.now()))
end

-- Les deux joueurs sont-ils amis Roblox (paire déjà vérifiée sur ce serveur) ? Sert au bonus de proximité du Gouffre.
function FriendService.areFriends(a: Player, b: Player): boolean
	local set = friends[a]
	return set ~= nil and set[b] == true
end

-- Écouteur appelé (player) quand le bonus d'un joueur change (EconomyService s'en sert pour réactualiser le revenu affiché).
function FriendService.onChanged(listener: (Player) -> ())
	table.insert(changedListeners, listener)
end

local function refresh(player: Player)
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute("FriendBonus", FriendService.bonus(player))
	for _, listener in changedListeners do
		task.spawn(listener, player)
	end
end

-- Début ou fin d'un event : la valeur d'un ami change pour tout le monde.
function FriendService.refreshAll()
	for player in table.clone(friends) do
		refresh(player)
	end
end

local function link(a: Player, b: Player)
	local setA, setB = friends[a], friends[b]
	if setA == nil or setB == nil or setA[b] then
		return
	end
	setA[b] = true
	setB[a] = true
	refresh(a)
	refresh(b)
end

-- Vérifie une paire (peut attendre le réseau) ; ne fait rien si l'un des deux est parti entre-temps.
local function check(a: Player, b: Player)
	local ok, result = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	if ok and result == true and a.Parent == Players and b.Parent == Players then
		link(a, b)
	end
end

local function onAdded(player: Player)
	friends[player] = {}
	player:SetAttribute("FriendBonus", 0)
	for _, other in Players:GetPlayers() do
		if other ~= player and friends[other] ~= nil then
			task.spawn(check, player, other)
		end
	end
end

local function onRemoving(player: Player)
	local theirs = friends[player]
	friends[player] = nil
	if theirs ~= nil then
		for other in theirs do
			local set = friends[other]
			if set ~= nil then
				set[player] = nil
				refresh(other)
			end
		end
	end
end

-- À appeler avant DataService.start() (les joueurs déjà présents sont pris en compte).
function FriendService.init()
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(onRemoving)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
end
return FriendService
