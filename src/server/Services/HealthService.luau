--!strict

-- Santé des joueurs en expédition : SEUL endroit où elle change. Rien ne vient du client : les dégâts, les soins et l'esquive sont décidés par
-- les autres services serveur (ennemis, boss, pouvoirs) qui appellent damage / heal / beginDodge. La santé est éphémère (jamais sauvegardée) ;
-- une défaite ne retire AUCUNE relique. À 0 le joueur est KO : immobilisé, il peut être relevé par un coéquipier du même groupe resté
-- à portée pendant `reviveSeconds` ; sans réanimation au bout de `downedSeconds` il est retiré de l'expédition (sans aucune perte).
-- Les attributs Health, MaxHealth, Downed et ReviveProgress sont recopiés sur le joueur pour l'AFFICHAGE seulement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local CombatRules = require(ReplicatedStorage.Shared.CombatRules)
local MovementGuard = require(script.Parent.MovementGuard)
local MovementService = require(script.Parent.MovementService)

type Entry = {
	groupId: string,
	character: Model?, -- le personnage avec lequel il est entré : s'il change (reset, mort), il sort de l'expédition
	health: number,
	dodgeStartedAt: number, -- os.clock() du début de la dernière esquive (-math.huge si aucune)
	downedAt: number?, -- os.clock() du KO, nil si debout
	reviveProgress: number, -- secondes de réanimation accumulées
}

type Listener = (Player) -> ()

local SWEEP_INTERVAL = 0.2

local HealthService = {}

local entries: { [Player]: Entry } = {}
local downedListeners: { Listener } = {}
local eliminatedListeners: { Listener } = {}
local started = false

local function publish(player: Player, entry: Entry)
	player:SetAttribute("Health", entry.health)
	player:SetAttribute("MaxHealth", Combat.Player.maxHealth)
	player:SetAttribute("Downed", if entry.downedAt ~= nil then true else nil)
	player:SetAttribute(
		"ReviveProgress",
		if entry.downedAt ~= nil then math.clamp(entry.reviveProgress / Combat.Player.reviveSeconds, 0, 1) else nil
	)
end

local function clearAttributes(player: Player)
	for _, name in { "Health", "MaxHealth", "Downed", "ReviveProgress" } do
		player:SetAttribute(name, nil)
	end
end

local function notifyAll(listeners: { Listener }, player: Player)
	for _, listener in listeners do
		task.spawn(listener, player) -- un écouteur en erreur n'arrête ni les autres ni la boucle
	end
end

-- Le joueur entre en expédition avec la santé pleine. groupId : les joueurs d'un même groupe peuvent se réanimer entre eux.
function HealthService.enter(player: Player, groupId: string)
	-- Une éventuelle entrée précédente est d'abord nettoyée (un joueur KO ne doit pas rester à vitesse 0 avec une santé pleine).
	HealthService.leave(player)
	entries[player] = {
		groupId = groupId,
		character = player.Character,
		health = Combat.Player.maxHealth,
		dodgeStartedAt = -math.huge,
		downedAt = nil,
		reviveProgress = 0,
	}
	publish(player, entries[player])
end

-- Sortie d'expédition (fin, départ, élimination) : tout est remis à zéro, le joueur peut bouger de nouveau.
function HealthService.leave(player: Player)
	if entries[player] == nil then
		return
	end
	entries[player] = nil
	MovementService.clearMultiplier(player, "downed")
	clearAttributes(player)
end

function HealthService.isActive(player: Player): boolean
	return entries[player] ~= nil
end

-- Groupe d'expédition du joueur (nil s'il n'est pas en expédition) et ses membres encore en expédition.
function HealthService.getGroupId(player: Player): string?
	local entry = entries[player]
	return if entry then entry.groupId else nil
end

function HealthService.getGroupMembers(groupId: string): { Player }
	local members = {}
	for player, entry in entries do
		if entry.groupId == groupId then
			table.insert(members, player)
		end
	end
	return members
end

function HealthService.isDowned(player: Player): boolean
	local entry = entries[player]
	return entry ~= nil and entry.downedAt ~= nil
end

function HealthService.getHealth(player: Player): number?
	local entry = entries[player]
	return if entry then entry.health else nil
end

-- Un joueur debout et en expédition peut être visé par les ennemis (un KO ne l'est pas).
function HealthService.isTargetable(player: Player): boolean
	local entry = entries[player]
	return entry ~= nil and entry.downedAt == nil and entry.health > 0
end

-- Début d'une esquive : invulnérabilité courte, SOUS DÉLAI : une esquive demandée trop tôt est refusée (rend false). Appelé par le service de
-- combat, jamais directement par le client.
function HealthService.beginDodge(player: Player): boolean
	local entry = entries[player]
	local now = os.clock()
	if
		entry == nil
		or entry.downedAt ~= nil
		or not CombatRules.isReady(now, entry.dodgeStartedAt, Combat.Player.dodgeCooldown)
	then
		return false
	end
	entry.dodgeStartedAt = now
	return true
end

-- Inflige des dégâts. Rend les dégâts réellement subis (0 si invulnérable, KO ou hors expédition).
function HealthService.damage(player: Player, amount: number): number
	local entry = entries[player]
	if entry == nil or entry.downedAt ~= nil or not (amount > 0) then
		return 0
	end
	local before = entry.health
	local invulnerable = CombatRules.isInvulnerable(os.clock(), entry.dodgeStartedAt)
	entry.health = CombatRules.applyDamage(before, amount, invulnerable)
	local dealt = before - entry.health
	if entry.health <= 0 then
		-- KO : le joueur reste dans l'expédition, immobilisé, en attendant d'être relevé.
		entry.downedAt = os.clock()
		entry.reviveProgress = 0
		MovementService.setMultiplier(player, "downed", 0)
		publish(player, entry)
		notifyAll(downedListeners, player)
		return dealt
	end
	publish(player, entry)
	return dealt
end

-- Soigne un joueur debout (un KO ne se soigne pas : il faut le relever).
function HealthService.heal(player: Player, amount: number)
	local entry = entries[player]
	if entry == nil or entry.downedAt ~= nil then
		return
	end
	entry.health = CombatRules.applyHeal(entry.health, amount)
	publish(player, entry)
end

-- Écouteurs : un joueur vient de tomber KO / vient d'être retiré de l'expédition faute de réanimation.
-- Sort le joueur de l'expédition comme un KO non relevé (abandon volontaire) : mêmes écouteurs que l'élimination, donc même règle de coût. Rend false s'il n'est pas en expédition.
function HealthService.eliminate(player: Player): boolean
	if entries[player] == nil then
		return false
	end
	HealthService.leave(player)
	notifyAll(eliminatedListeners, player)
	return true
end

function HealthService.onDowned(listener: Listener)
	table.insert(downedListeners, listener)
end

function HealthService.onEliminated(listener: Listener)
	table.insert(eliminatedListeners, listener)
end

local function getRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root ~= nil and root:IsA("BasePart") then root else nil
end

-- Y a-t-il un coéquipier DEBOUT du même groupe à portée du joueur KO ? Sa position doit être jugée fiable par le garde de mouvement.
local function hasHelper(downed: Player, entry: Entry): boolean
	local downedRoot = getRoot(downed)
	if downedRoot == nil then
		return false
	end
	for other, otherEntry in entries do
		if
			other ~= downed
			and otherEntry.groupId == entry.groupId
			and otherEntry.downedAt == nil
			and otherEntry.health > 0
		then
			local root = getRoot(other)
			-- Écrit en positif : une distance NaN refuse.
			if
				root ~= nil
				and (root.Position - downedRoot.Position).Magnitude <= Combat.Player.reviveRange
				and MovementGuard.checkNow(other)
			then
				return true
			end
		end
	end
	return false
end

local function sweep(rawDt: number)
	local now = os.clock()
	-- Un gros lag ne doit pas créditer plusieurs secondes de réanimation d'un coup.
	local dt = math.min(rawDt, 2 * SWEEP_INTERVAL)
	local eliminated: { Player } = {}
	for player, entry in entries do
		if player.Character ~= entry.character then
			-- Reset ou mort : le joueur n'est plus dans l'arène avec ce personnage, il sort de l'expédition (sans aucune perte).
			table.insert(eliminated, player)
			continue
		end
		local downedAt = entry.downedAt
		if downedAt ~= nil then
			entry.reviveProgress = CombatRules.reviveProgress(entry.reviveProgress, dt, hasHelper(player, entry))
			if entry.reviveProgress >= Combat.Player.reviveSeconds then
				-- Relevé : santé partielle, de nouveau mobile et ciblable.
				entry.downedAt = nil
				entry.reviveProgress = 0
				entry.health = CombatRules.reviveHealth()
				MovementService.clearMultiplier(player, "downed")
			elseif now - downedAt >= Combat.Player.downedSeconds then
				table.insert(eliminated, player)
			end
			publish(player, entry)
		end
	end
	for _, player in eliminated do
		HealthService.leave(player)
		notifyAll(eliminatedListeners, player)
	end
end

-- À appeler après MovementService.init().
function HealthService.start()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player)
		entries[player] = nil -- le joueur part : aucun état à conserver (les attributs partent avec lui)
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(SWEEP_INTERVAL)
			if next(entries) ~= nil then
				local ok, err = pcall(sweep, dt)
				if not ok then
					warn(`[HealthService] contrôle échoué : {err}`)
				end
			end
		end
	end)
end

return HealthService
