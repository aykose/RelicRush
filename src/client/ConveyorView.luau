--!strict

-- Affichage du tapis côté client (option B) : le serveur n'envoie que {id, itemId, mutationId, spawnTime}, chaque
-- relique est animée localement avec la formule partagée ConveyorPath et l'horloge serveur. Les modèles sont
-- réutilisés (pool) : aucune création/destruction par relique.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local ModelView = require(script.Parent.ModelView)
local EgyptUI = require(script.Parent.EgyptUI)
local CodexRules = require(ReplicatedStorage.Shared.CodexRules)
local ConveyorPath = require(ReplicatedStorage.Shared.ConveyorPath)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)

export type ViewRelic = {
	id: string,
	itemId: string,
	mutationId: string?,
	spawnTime: number,
	phase: number, -- décalage d'angle du point d'apparition (reçu du serveur ; 0 = départ fixe)
}

-- Ce qu'il faut pour décrire une relique (une ViewRelic ou le contenu d'un socle de musée).
export type RelicRef = {
	itemId: string,
	mutationId: string?,
}

export type Description = {
	name: string, -- ex. "Dorée Relique rare"
	rarityName: string,
	color: Color3,
	price: number,
	income: number,
}

local SNAPSHOT_ATTEMPTS = 4
local SNAPSHOT_WAIT = 3 -- secondes avant de redemander (le serveur limite à une demande toutes les 2 s)
local MODEL_SIZE = Vector3.new(2.4, 2.4, 2.4)

local ConveyorView = {}

local relics: { [string]: ViewRelic } = {}
local models: { [string]: BasePart } = {}
local phases: { [string]: number } = {}
local pool: { BasePart } = {}
local folder: Folder
local snapshotReceived = false
local owned: CodexRules.Codex = {} -- reliques déjà possédées (Catalogue), lues sur l'attribut « Codex » écrit par le serveur

local function createModel(): BasePart
	local part = Instance.new("Part")
	part.Size = MODEL_SIZE
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(150, 56)
	-- Au-dessus de la relique agrandie : 3,6 pour displayStuds, plus la moitié de la hauteur gagnée par beltScale.
	gui.StudsOffset = Vector3.new(0, 3.6 + RelicModels.displayStuds * (RelicModels.beltScale - 1) / 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 30 -- seuls les noms proches s'affichent : de loin, ils se chevauchaient (la couleur de la relique suffit)

	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromOffset(150, 34)
	-- Plaque cartoon : fond violet foncé translucide, coins ronds, nom dans la couleur de la rareté.
	text.BackgroundColor3 = Color3.fromRGB(58, 31, 51)
	text.BackgroundTransparency = 0.2
	text.TextScaled = true
	text.Font = Enum.Font.FredokaOne
	text.TextStrokeTransparency = 1
	text.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = text
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 3)
	padding.PaddingBottom = UDim.new(0, 3)
	padding.Parent = text

	-- « Déjà possédée » sous le nom (retour du 2026-12-27) : on voit de loin ce qui manque encore au Catalogue.
	local note = Instance.new("TextLabel")
	note.Name = "Owned"
	note.AnchorPoint = Vector2.new(0.5, 0)
	note.Position = UDim2.new(0.5, 0, 0, 36)
	note.Size = UDim2.fromOffset(120, 20)
	note.BackgroundColor3 = BaseUI.Colors.OUTLINE
	note.BackgroundTransparency = 0.15
	note.Font = Enum.Font.FredokaOne
	note.TextSize = 13
	note.TextColor3 = BaseUI.Colors.GOLD_LIGHT
	note.Text = Locale.get(Players.LocalPlayer.LocaleId, "relic.owned")
	note.Visible = false
	local noteCorner = Instance.new("UICorner")
	noteCorner.CornerRadius = UDim.new(0, 8)
	noteCorner.Parent = note
	note.Parent = gui

	gui.Parent = part
	return part
end

-- Vrai si le joueur a déjà possédé cette relique (Catalogue : jamais retirée, ni vente, ni vol, ni Rebirth).
function ConveyorView.isOwned(itemId: string): boolean
	return owned[itemId] == true
end

local function showOwned(model: BasePart, itemId: string)
	local gui = model:FindFirstChild("Label")
	local note = gui and gui:FindFirstChild("Owned")
	if note ~= nil and note:IsA("GuiObject") then
		note.Visible = ConveyorView.isOwned(itemId)
	end
end

-- Texte, couleur, prix et revenu d'une relique, dans la langue du joueur. nil si l'item est inconnu.
function ConveyorView.describe(relic: RelicRef): Description?
	local item = RelicInfo.getItem(relic.itemId)
	local rarity = RelicInfo.getItemRarity(relic.itemId)
	if item == nil or rarity == nil then
		return nil
	end
	local localeId = Players.LocalPlayer.LocaleId
	local mutation = if relic.mutationId then RelicInfo.getMutation(relic.mutationId) else nil
	local name = Locale.get(localeId, item.nameKey)
	if mutation ~= nil then
		name = Locale.get(localeId, mutation.nameKey) .. " " .. name
	end
	return {
		name = name,
		rarityName = Locale.get(localeId, rarity.nameKey),
		color = if mutation then mutation.color else rarity.color,
		price = rarity.price,
		income = RelicInfo.getIncome(relic.itemId, relic.mutationId) or 0,
	}
end

local function release(id: string)
	relics[id] = nil
	phases[id] = nil
	local model = models[id]
	if model ~= nil then
		models[id] = nil
		ModelView.clear(model)
		model.Parent = nil
		table.insert(pool, model)
	end
end

local function add(payload: any)
	if type(payload) ~= "table" or type(payload.id) ~= "string" or type(payload.itemId) ~= "string" then
		return
	end
	if type(payload.spawnTime) ~= "number" or relics[payload.id] ~= nil then
		return -- doublon (RelicSpawned et snapshot) ou donnée invalide
	end
	local relic: ViewRelic = {
		id = payload.id,
		itemId = payload.itemId,
		mutationId = if type(payload.mutationId) == "string" then payload.mutationId else nil,
		spawnTime = payload.spawnTime,
		phase = if type(payload.phase) == "number" then payload.phase else 0,
	}
	local description = ConveyorView.describe(relic)
	if description == nil then
		return
	end

	local model = table.remove(pool) or createModel()
	model.Color = description.color
	local gui = model:FindFirstChild("Label") :: BillboardGui
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.Text = description.name
	label.TextColor3 = EgyptUI.readable(description.color)
	showOwned(model, relic.itemId)
	model.Parent = folder
	model:SetAttribute("ItemId", relic.itemId)
	ModelView.apply(model, relic.itemId, description.color, 0, RelicModels.beltScale, relic.mutationId)

	relics[relic.id] = relic
	models[relic.id] = model
	phases[relic.id] = math.random() * math.pi * 2
end

-- Toutes les reliques actuellement sur le tapis, par identifiant. Ne pas modifier la table.
function ConveyorView.getRelics(): { [string]: ViewRelic }
	return relics
end

-- Position monde d'une relique (sans le léger flottement visuel).
function ConveyorView.getWorldPosition(relic: ViewRelic, serverNow: number): Vector3
	return ConveyorPath.getPosition(relic.spawnTime, serverNow, relic.phase)
end

local function step()
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	for id, relic in relics do
		if not ConveyorPath.isOnBelt(relic.spawnTime, now) then
			release(id)
		else
			local model = models[id]
			if model ~= nil then
				local position = ConveyorView.getWorldPosition(relic, now)
				local bob = math.sin(clock * 2 + phases[id]) * 0.3
				model.CFrame = CFrame.new(position + Vector3.new(0, bob, 0)) * CFrame.Angles(0, clock + phases[id], 0)
			end
		end
	end
end

-- Demande l'état du tapis une fois les écouteurs branchés ; recommence si la réponse tarde.
local function requestSnapshot()
	local request = Remotes.get(Remotes.Names.RequestSnapshot)
	for _ = 1, SNAPSHOT_ATTEMPTS do
		request:FireServer()
		local waited = 0
		while not snapshotReceived and waited < SNAPSHOT_WAIT do
			waited += task.wait(0.25)
		end
		if snapshotReceived then
			return
		end
	end
end

function ConveyorView.start()
	local conveyor = workspace:WaitForChild("Conveyor")
	conveyor:WaitForChild("ConveyorStart") -- le décor doit exister (la position des reliques vient de ConveyorPath)

	folder = Instance.new("Folder")
	folder.Name = "RelicVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace

	local player = Players.LocalPlayer
	local function refreshOwned()
		owned = CodexRules.decode(player:GetAttribute("Codex"))
		for id, relic in relics do
			local model = models[id]
			if model ~= nil then
				showOwned(model, relic.itemId)
			end
		end
	end
	player:GetAttributeChangedSignal("Codex"):Connect(refreshOwned)
	refreshOwned()

	Remotes.get(Remotes.Names.ConveyorSnapshot).OnClientEvent:Connect(function(list: any)
		snapshotReceived = true
		if type(list) ~= "table" then
			return
		end
		for _, payload in list do
			add(payload)
		end
	end)
	Remotes.get(Remotes.Names.RelicSpawned).OnClientEvent:Connect(add)
	Remotes.get(Remotes.Names.RelicTaken).OnClientEvent:Connect(function(relicId: any)
		if type(relicId) == "string" then
			release(relicId)
		end
	end)

	RunService.RenderStepped:Connect(step)
	task.spawn(requestSnapshot)
end

return ConveyorView
