--!strict

-- Entonnoirs du tableau de bord Roblox (Config/Funnels, mode d'emploi : docs/FUNNELS.md). Mesure seulement : rien ici ne change le jeu.
-- Ce qui se lit dans le profil (progression, quêtes, Rebirth prêt) est relu toutes les POLL secondes ; le reste est annoncé par les services.
-- Le client n'annonce que les fenêtres ouvertes (UiOpened, liste blanche). Une étape n'est envoyée qu'une fois par session d'entonnoir.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventClock = require(ReplicatedStorage.Shared.EventClock)
local FunnelRules = require(ReplicatedStorage.Shared.FunnelRules)
local Funnels = require(ReplicatedStorage.Shared.Config.Funnels)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Restore = require(ReplicatedStorage.Shared.Config.Restore)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local AnalyticsHub = require(script.Parent.AnalyticsHub)
local DataService = require(script.Parent.DataService)
local MuseumService = require(script.Parent.MuseumService)

local POLL = 5 -- secondes
local WINDOW_COOLDOWN = 0.2

local FunnelService = {}

type Session = { id: string, step: number }
type State = {
	sessions: { [string]: Session }, -- session en cours de chaque entonnoir
	restoring: Session?, -- voyage dont les Gangues sont à l'Atelier
	windows: { [string]: boolean }, -- fenêtres déjà comptées dans cette visite
	lastWindow: number,
	joinedAt: number,
	place: string,
	tutorialStep: string,
	rebirths: number,
}
local states: { [Player]: State } = {}

local function log(player: Player, name: string, session: Session, step: number, fields: { string }?)
	if step <= session.step then
		return
	end
	-- Chaque étape est envoyée, même si plusieurs sont franchies d'un coup.
	for index = session.step + 1, step do
		AnalyticsHub.funnelStep(player, name, session.id, index, Funnels.Steps[name][index], fields)
	end
	session.step = step
end

local function open(player: Player, name: string, id: string?): Session?
	local state = states[player]
	if state == nil then
		return nil
	end
	local session: Session = { id = id or HttpService:GenerateGUID(false), step = 0 }
	state.sessions[name] = session
	return session
end

-- Session de cet identifiant (nouvelle si l'identifiant a changé : autre jour, autre niveau).
local function keyed(player: Player, name: string, id: string): Session?
	local state = states[player]
	if state == nil then
		return nil
	end
	local session = state.sessions[name]
	if session ~= nil and session.id == id then
		return session
	end
	return open(player, name, id)
end

local function rebirthSession(player: Player, level: number): Session?
	return keyed(player, "Rebirth", `{player.UserId}:{level}`)
end

local function rebirthFields(level: number): { string }
	return { `Rebirth - {level}` }
end

-- GOUFFRE -------------------------------------------------------------------------------------------------------------------------
function FunnelService.blockBroken(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	local session = state.sessions.DigLoop or open(player, "DigLoop")
	if session ~= nil then
		log(player, "DigLoop", session, 1, rebirthFields(state.rebirths))
	end
end

function FunnelService.gangueFound(player: Player)
	local state = states[player]
	local session = if state ~= nil then state.sessions.DigLoop else nil
	if session ~= nil then
		log(player, "DigLoop", session, 2)
	end
end

function FunnelService.deposited(player: Player)
	local state = states[player]
	local session = if state ~= nil then state.sessions.DigLoop else nil
	if state ~= nil and session ~= nil then
		log(player, "DigLoop", session, 3)
		state.sessions.DigLoop = nil -- le prochain bloc commence un nouveau voyage
		state.restoring = session
	end
end

function FunnelService.revealed(player: Player)
	local state = states[player]
	if state ~= nil and state.restoring ~= nil then
		log(player, "DigLoop", state.restoring, 4)
		state.restoring = nil
	end
end

-- ACHATS EN ROBUX ---------------------------------------------------------------------------------------------------------------
local function purchaseStep(player: Player, step: number)
	local state = states[player]
	if state == nil then
		return
	end
	local session = state.sessions.RobuxPurchase or open(player, "RobuxPurchase")
	if session ~= nil then
		log(player, "RobuxPurchase", session, step)
	end
end

-- `item` vient de Config/Products (vérifié par MonetizationService), jamais du texte brut du client.
function FunnelService.itemTapped(player: Player, item: string)
	purchaseStep(player, 2)
	AnalyticsHub.event(player, "RobuxItemTapped", 1, { `Item - {item}` })
end

function FunnelService.promptShown(player: Player)
	purchaseStep(player, 3)
end

function FunnelService.purchased(player: Player)
	-- Reçu livré à une connexion suivante : aucune fenêtre ouverte dans cette visite, rien à compter.
	local state = states[player]
	if state ~= nil and state.sessions.RobuxPurchase ~= nil then
		purchaseStep(player, 4)
	end
end

-- TOMBEAU -------------------------------------------------------------------------------------------------------------------------
function FunnelService.tombOpened(wing: string)
	for _, player in Players:GetPlayers() do
		local session = open(player, "Tomb")
		if session ~= nil then
			log(player, "Tomb", session, 1, { `Wing - {wing}`, rebirthFields(states[player].rebirths)[1] })
		end
	end
end

-- 2 porte passée, 3 Fouille commencée, 4 salle du boss, 5 victoire.
function FunnelService.tomb(player: Player, step: number)
	local state = states[player]
	if state == nil then
		return
	end
	local session = state.sessions.Tomb or open(player, "Tomb") -- arrivé après l'ouverture
	if session ~= nil then
		log(player, "Tomb", session, step)
	end
end

-- CAISSES ET REBIRTH ------------------------------------------------------------------------------------------------------------
function FunnelService.crateOpened(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	local session = state.sessions.Crates or open(player, "Crates")
	if session ~= nil then
		log(player, "Crates", session, 3)
	end
end

function FunnelService.rebirthDone(player: Player, newLevel: number)
	local state = states[player]
	local session = rebirthSession(player, newLevel - 1)
	if state == nil or session == nil then
		return
	end
	log(player, "Rebirth", session, 4, rebirthFields(newLevel - 1))
	state.rebirths = newLevel
	local nextSession = rebirthSession(player, newLevel)
	if nextSession ~= nil then
		log(player, "Rebirth", nextSession, 1, rebirthFields(newLevel))
	end
end

-- 1 connecté pendant l'event, 2 fenêtre ouverte, 3 à 7 palier pris. L'étape atteinte est gardée dans le profil.
function FunnelService.newYear(player: Player, step: number)
	local data = DataService.get(player)
	if data == nil or data.newYear.step >= step then
		return
	end
	log(
		player,
		"NewYear",
		{ id = `{player.UserId}:ny2027`, step = data.newYear.step },
		step,
		rebirthFields(data.rebirths)
	)
	data.newYear.step = step
end

-- FENÊTRES ----------------------------------------------------------------------------------------------------------------------
local function handleWindow(player: Player, name: any)
	local state = states[player]
	if state == nil or type(name) ~= "string" or Funnels.Windows[name] ~= true then
		return
	end
	local now = os.clock()
	if now - state.lastWindow < WINDOW_COOLDOWN then
		return
	end
	state.lastWindow = now
	if not state.windows[name] then
		state.windows[name] = true -- une fois par visite et par fenêtre : combien de joueurs la découvrent
		AnalyticsHub.event(player, "WindowOpened", 1, { `Window - {name}`, rebirthFields(state.rebirths)[1] })
	end
	if Funnels.SellingWindows[name] then
		local session = open(player, "RobuxPurchase")
		if session ~= nil then
			log(player, "RobuxPurchase", session, 1, { `Window - {name}`, rebirthFields(state.rebirths)[1] })
		end
	end
	if name == "rebirth" then
		local session = rebirthSession(player, state.rebirths)
		if session ~= nil then
			log(player, "Rebirth", session, 2, rebirthFields(state.rebirths))
		end
	elseif name == "newYear" and NewYearRules.isOn(EventClock.now()) then
		FunnelService.newYear(player, 2)
	elseif name == "crates" then
		local session = open(player, "Crates")
		if session ~= nil then
			log(player, "Crates", session, 1, rebirthFields(state.rebirths))
		end
	end
end

-- LECTURE DU PROFIL ---------------------------------------------------------------------------------------------------------------
local function placeOf(player: Player): string
	if player:GetAttribute("ExpeditionState") == "inExpedition" then
		return "Dig"
	end
	if MuseumService.isInsideOwnMuseum(player) then
		return "Own museum"
	end
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") and root.Position.Y < -5 then
		return "Pit"
	end
	return "Hub"
end

local function hasCrate(data: DataService.PlayerData): boolean
	for _, count in data.loot.crates do
		if count > 0 then
			return true
		end
	end
	return false
end

local function poll(player: Player, state: State, data: DataService.PlayerData)
	state.place = placeOf(player)
	state.rebirths = data.rebirths
	local tutorialStep = Tutorial.Steps[data.tutorial.step]
	state.tutorialStep = if tutorialStep ~= nil then tutorialStep.id else "done"

	local pit = data.pit
	local step = FunnelRules.progression(data.funnelStep, {
		restored = pit.restored,
		upgraded = pit.pickaxe > 1 or pit.backpack > 1 or pit.speed > 1 or pit.tables > Restore.Tables.startCount,
		coins = data.coins,
		firstThreshold = RebirthRules.threshold(0),
		rebirths = data.rebirths,
	})
	if step > data.funnelStep then
		log(player, "Progression", { id = tostring(player.UserId), step = data.funnelStep }, step)
		data.funnelStep = step
	end

	if data.quests.day > 0 then
		local quests = keyed(player, "DailyQuests", `{player.UserId}:{data.quests.day}`)
		if quests ~= nil then
			log(player, "DailyQuests", quests, FunnelRules.quests(data.quests), rebirthFields(data.rebirths))
		end
	end

	local rebirth = rebirthSession(player, data.rebirths)
	if rebirth ~= nil then
		log(player, "Rebirth", rebirth, 1, rebirthFields(data.rebirths))
		-- Prêt : compté seulement après la fenêtre ouverte (jamais d'étape inventée).
		if rebirth.step == 2 and RebirthRules.canRebirth(data.coins, data.rebirths) then
			local evaluation = RebirthRules.evaluate(
				RebirthRules.withReserve(data.relics, data.loot.reserve),
				data.rebirths,
				MuseumService.isLocked
			)
			if evaluation.available and evaluation.ok then
				log(player, "Rebirth", rebirth, 3)
			end
		end
	end

	local crates = state.sessions.Crates
	if crates ~= nil and crates.step == 1 and hasCrate(data) then
		log(player, "Crates", crates, 2)
	end
end

-- À la sortie : combien de minutes, où, et à quelle étape du tutoriel. C'est la mesure la plus directe de « où ils quittent ».
local function onLeft(player: Player)
	local state = states[player]
	if state == nil then
		return
	end
	states[player] = nil
	AnalyticsHub.event(player, "LeftGame", math.floor((os.clock() - state.joinedAt) / 60), {
		`Tutorial - {state.tutorialStep}`,
		`Place - {state.place}`,
		`Rebirth - {state.rebirths}`,
	})
end

-- État d'un joueur, pour les tests Studio.
function FunnelService.debugState(player: Player): State?
	return states[player]
end

-- À appeler après Remotes.create(), avant DataService.start().
function FunnelService.init()
	Remotes.get(Remotes.Names.UiOpened).OnServerEvent:Connect(handleWindow)
	DataService.onLoaded(function(player, data)
		local state: State = {
			sessions = {},
			restoring = nil,
			windows = {},
			lastWindow = 0,
			joinedAt = os.clock(),
			place = "Hub",
			tutorialStep = "done",
			rebirths = data.rebirths,
		}
		states[player] = state
		if data.tutorial.step == 1 then
			AnalyticsHub.funnel(player, 1, "joined") -- point de départ de l'entonnoir d'accueil ; la suite vient de TutorialService
		end
		poll(player, state, data)
	end)
	Players.PlayerRemoving:Connect(onLeft)
	task.spawn(function()
		while true do
			task.wait(POLL)
			for player, state in table.clone(states) do
				local data = DataService.get(player)
				if data ~= nil then
					local ok, err = pcall(poll, player, state, data)
					if not ok then
						warn(`[FunnelService] {err}`)
					end
				end
			end
		end
	end)
end

return FunnelService
