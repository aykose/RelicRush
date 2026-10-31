--!strict

-- Affichage des reliques posées sur les socles des musées. Le serveur ne crée aucun modèle : il écrit seulement les
-- attributs ItemId / MutationId / OwnerUserId sur chaque socle (Workspace.Museums.<musée>.Pedestals.Slot_N). Ce module
-- lit ces attributs (état initial ET changements), recycle l'ancien modèle avant d'en poser un nouveau, et anime tout
-- dans une seule boucle. Les attributs sont la seule vérité : si un modèle et un attribut divergent, l'attribut gagne.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ConveyorView = require(script.Parent.ConveyorView)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local DISPLAY_HEIGHT = 3.4 -- hauteur du centre de la relique au-dessus du centre du socle
local MODEL_SIZE = Vector3.new(2.2, 2.2, 2.2)

local MuseumView = {}

local folder: Folder
local models: { [Instance]: BasePart } = {} -- socle -> modèle affiché
local phases: { [Instance]: number } = {}
local pool: { BasePart } = {}
local watched: { [Instance]: { RBXScriptConnection } } = {} -- socles observés et leurs connexions
local dirty: { [Instance]: boolean } = {} -- socles dont la mise à jour est déjà planifiée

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
	gui.Size = UDim2.fromOffset(170, 38)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 45

	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.TextStrokeTransparency = 0.3
	text.Parent = gui

	gui.Parent = part

	-- Vente : maintien sur la relique (1,5 s) = confirmation. Créée ici, activée seulement sur ses propres reliques
	-- vendables. Le client n'envoie que le numéro de vitrine ; le serveur décide de tout (prix, droit de vendre).
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.HoldDuration = Settings.Museum.sellHold
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		local slot = part:GetAttribute("Slot")
		local itemId = part:GetAttribute("ItemId")
		if type(slot) == "number" and type(itemId) == "string" then
			Remotes.get(Remotes.Names.SellRelic):FireServer(slot, itemId)
		end
	end)
	return part
end

local function clear(pedestal: Instance)
	local model = models[pedestal]
	if model ~= nil then
		models[pedestal] = nil
		phases[pedestal] = nil
		local prompt = model:FindFirstChild("SellPrompt")
		if prompt ~= nil and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = false
		end
		model.Parent = nil
		table.insert(pool, model)
	end
end

-- Reconstruit l'affichage d'un socle depuis ses attributs.
local function update(pedestal: Instance)
	clear(pedestal) -- l'ancien modèle part toujours d'abord : pas de fantôme après un vol ou un retrait

	local itemId = pedestal:GetAttribute("ItemId")
	if type(itemId) ~= "string" then
		return
	end
	local mutationId = pedestal:GetAttribute("MutationId")
	local description = ConveyorView.describe({
		itemId = itemId,
		mutationId = if type(mutationId) == "string" then mutationId else nil,
	})
	if description == nil then
		return
	end

	local model = table.remove(pool) or createModel()
	model.Color = description.color
	local gui = model:FindFirstChild("Label") :: BillboardGui
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.Text = description.name
	label.TextColor3 = description.color
	model.Parent = folder

	-- L'invite de vente n'existe que sur mes propres reliques vendables (règle de prix partagée avec le serveur).
	local prompt = model:FindFirstChild("SellPrompt") :: ProximityPrompt
	model:SetAttribute("Slot", pedestal:GetAttribute("Slot"))
	model:SetAttribute("ItemId", itemId)
	local sellPrice = RelicInfo.getSellPrice(itemId, if type(mutationId) == "string" then mutationId else nil)
	if sellPrice ~= nil and pedestal:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
		prompt.ObjectText = description.name
		prompt.ActionText = Locale.get(Players.LocalPlayer.LocaleId, "ui.sell", Format.number(sellPrice))
		prompt.Enabled = true
	else
		prompt.Enabled = false
	end
	models[pedestal] = model
	phases[pedestal] = math.random() * math.pi * 2
end

-- Plusieurs attributs changent à la suite (ItemId puis MutationId) : on regroupe en une seule mise à jour par
-- image, pour ne jamais afficher « nouvelle relique avec l'ancienne mutation ».
local function scheduleUpdate(pedestal: Instance)
	if dirty[pedestal] then
		return
	end
	dirty[pedestal] = true
	task.defer(function()
		dirty[pedestal] = nil
		if watched[pedestal] ~= nil then
			update(pedestal)
		end
	end)
end

local function watch(pedestal: Instance)
	if watched[pedestal] ~= nil or not pedestal:IsA("BasePart") or pedestal:GetAttribute("Slot") == nil then
		return -- déjà observé (socle re-parenté) ou pas un socle
	end
	local connections: { RBXScriptConnection } = {}
	watched[pedestal] = connections
	table.insert(
		connections,
		pedestal:GetAttributeChangedSignal("ItemId"):Connect(function()
			scheduleUpdate(pedestal)
		end)
	)
	table.insert(
		connections,
		pedestal:GetAttributeChangedSignal("MutationId"):Connect(function()
			scheduleUpdate(pedestal)
		end)
	)
	table.insert(
		connections,
		pedestal:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			scheduleUpdate(pedestal)
		end)
	)
	table.insert(
		connections,
		pedestal.AncestryChanged:Connect(function(_, parent)
			if parent == nil then
				-- Socle retiré : on oublie tout. S'il revient, DescendantAdded le ré-observe et le redessine.
				clear(pedestal)
				for _, connection in connections do
					connection:Disconnect()
				end
				watched[pedestal] = nil
			end
		end)
	)
	update(pedestal)
end

function MuseumView.start()
	folder = Instance.new("Folder")
	folder.Name = "MuseumVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace

	local museums = workspace:WaitForChild("Museums")
	for _, descendant in museums:GetDescendants() do
		watch(descendant)
	end
	museums.DescendantAdded:Connect(watch)

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for pedestal, model in models do
			local base = (pedestal :: BasePart).Position + Vector3.new(0, DISPLAY_HEIGHT, 0)
			local bob = math.sin(clock * 1.6 + phases[pedestal]) * 0.25
			model.CFrame = CFrame.new(base + Vector3.new(0, bob, 0))
				* CFrame.Angles(0, clock * 0.8 + phases[pedestal], 0)
		end
	end)
end

return MuseumView
