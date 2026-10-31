--!strict

-- Affichage des reliques posées sur les socles des musées. Le serveur ne crée aucun modèle : il écrit seulement les
-- attributs ItemId / MutationId / OwnerUserId sur chaque socle (Workspace.Museums.<musée>.Pedestals.Slot_N). Ce module
-- lit ces attributs (état initial ET changements), recycle l'ancien modèle avant d'en poser un nouveau, et anime tout
-- dans une seule boucle. Les attributs sont la seule vérité : si un modèle et un attribut divergent, l'attribut gagne.

local RunService = game:GetService("RunService")

local ConveyorView = require(script.Parent.ConveyorView)

local DISPLAY_HEIGHT = 3.4 -- hauteur du centre de la relique au-dessus du centre du socle
local MODEL_SIZE = Vector3.new(2.2, 2.2, 2.2)

local MuseumView = {}

local folder: Folder
local models: { [Instance]: BasePart } = {} -- socle -> modèle affiché
local phases: { [Instance]: number } = {}
local pool: { BasePart } = {}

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
	return part
end

local function clear(pedestal: Instance)
	local model = models[pedestal]
	if model ~= nil then
		models[pedestal] = nil
		phases[pedestal] = nil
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
	models[pedestal] = model
	phases[pedestal] = math.random() * math.pi * 2
end

local function watch(pedestal: Instance)
	if not pedestal:IsA("BasePart") or pedestal:GetAttribute("Slot") == nil then
		return
	end
	update(pedestal)
	pedestal:GetAttributeChangedSignal("ItemId"):Connect(function()
		update(pedestal)
	end)
	pedestal:GetAttributeChangedSignal("MutationId"):Connect(function()
		update(pedestal)
	end)
	pedestal.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			clear(pedestal)
		end
	end)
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
