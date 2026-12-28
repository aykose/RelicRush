--!strict

-- Affichage des reliques posées sur les socles des musées. Le serveur ne crée aucun modèle : il écrit seulement les
-- attributs ItemId / MutationId / OwnerUserId sur chaque socle (Workspace.Museums.<musée>.Pedestals.Slot_N). Ce module
-- lit ces attributs (état initial ET changements), recycle l'ancien modèle avant d'en poser un nouveau, et anime tout
-- dans une seule boucle. Les attributs sont la seule vérité : si un modèle et un attribut divergent, l'attribut gagne.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local ConveyorView = require(script.Parent.ConveyorView)
local EgyptUI = require(script.Parent.EgyptUI)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RebirthRules = require(ReplicatedStorage.Shared.RebirthRules)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ModelView = require(script.Parent.ModelView)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local VaultRules = require(ReplicatedStorage.Shared.VaultRules)

local DISPLAY_HEIGHT = 4.4 * Settings.Museum.scale -- hauteur du centre de la relique au-dessus du centre du socle : 4,4 à l'échelle 1 (reliques de 6 studs sur un socle de 3) ; suit l'échelle des musées (socle plus haut, relique à sa grande taille RelicModels.beltScale)
local MODEL_SIZE = Vector3.new(2.2, 2.2, 2.2)
local ANIMATE_RANGE = 70 -- studs : au-delà, la relique n'est plus animée (elle reste posée)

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

	-- Plaque plus petite sur téléphone : à taille fixe, celles des deux rangées se recouvraient.
	local camera = workspace.CurrentCamera
	local scale = if camera then math.clamp(camera.ViewportSize.Y / 700, 0.72, 1) else 1
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(170 * scale, 64 * scale) -- nom (38) puis revenu (24)
	gui.SizeOffset = Vector2.new(0, 13 / 64) -- la plaque grandit vers le haut : elle ne descend pas sur la relique
	gui.StudsOffset = Vector3.new(0, 4 + RelicModels.displayStuds * (RelicModels.beltScale - 1) / 2, 4) -- au-dessus du modèle agrandi (6 x beltScale studs de haut) et 4 studs vers la caméra : la relique ne cache pas le revenu
	gui.AlwaysOnTop = false
	gui.MaxDistance = 45

	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.new(1, 0, 0, 38 * scale)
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
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(58, 31, 51)
	stroke.Thickness = 2
	stroke.Parent = text

	-- Revenu par seconde, juste sous le nom (2026-12-28) : on voit d'un coup d'œil quelle relique vendre.
	local income = Instance.new("TextLabel")
	income.Name = "Income"
	income.AnchorPoint = Vector2.new(0.5, 1)
	income.Position = UDim2.fromScale(0.5, 1)
	income.Size = UDim2.fromOffset(0, 24 * scale)
	income.AutomaticSize = Enum.AutomaticSize.X
	income.BackgroundColor3 = BaseUI.Colors.OUTLINE
	income.BackgroundTransparency = 0.1
	income.TextColor3 = BaseUI.Colors.GOLD_LIGHT
	income.TextSize = math.round(19 * scale)
	income.Font = Enum.Font.FredokaOne
	income.Parent = gui
	local incomeCorner = Instance.new("UICorner")
	incomeCorner.CornerRadius = UDim.new(1, 0)
	incomeCorner.Parent = income
	local incomePadding = Instance.new("UIPadding")
	incomePadding.PaddingLeft = UDim.new(0, 10)
	incomePadding.PaddingRight = UDim.new(0, 10)
	incomePadding.Parent = income

	gui.Parent = part

	-- Vente : maintien sur la relique (1,5 s) = confirmation. Créée ici, activée seulement sur ses propres reliques
	-- vendables. Le client n'envoie que le numéro de vitrine ; le serveur décide de tout (prix, droit de vendre).
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.HoldDuration = Settings.Museum.sellHold
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Controls.Prompt.sell
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, -45) -- empilée au-dessus de l'invite de coffre (même socle)
	prompt.Enabled = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		local slot = part:GetAttribute("Slot")
		local itemId = part:GetAttribute("ItemId")
		if type(slot) == "number" and type(itemId) == "string" then
			Remotes.get(Remotes.Names.SellRelic):FireServer(slot, itemId)
		end
	end)

	-- Coffre : maintien = confirmation du déplacement vitrine <-> coffre. Le client n'envoie que le numéro du socle et l'item
	-- qu'il y voit ; le serveur choisit la destination et décide de tout (distance, délai, vol en cours).
	local move = Instance.new("ProximityPrompt")
	move.Name = "MovePrompt"
	move.HoldDuration = Settings.Vault.moveHold
	move.KeyboardKeyCode = Enum.KeyCode.R
	move.GamepadKeyCode = Controls.Prompt.move
	move.MaxActivationDistance = Settings.Vault.moveRange
	move.RequiresLineOfSight = false
	move.Enabled = false
	move.UIOffset = Vector2.new(0, 45) -- empilée sous l'invite de vente (même socle)
	move.Parent = part
	move.Triggered:Connect(function()
		local slot = part:GetAttribute("Slot")
		local itemId = part:GetAttribute("ItemId")
		if type(slot) == "number" and type(itemId) == "string" then
			Remotes.get(Remotes.Names.MoveRelic):FireServer(slot, itemId)
		end
	end)

	-- Vol : maintien de 3 s sur la relique d'un AUTRE joueur. Le client signale seulement le début, la fin et l'abandon ;
	-- le serveur mesure lui-même la durée, la distance et les protections, puis décide.
	local steal = Instance.new("ProximityPrompt")
	steal.Name = "StealPrompt"
	steal.HoldDuration = Settings.Steal.holdSeconds
	steal.KeyboardKeyCode = Enum.KeyCode.G
	steal.GamepadKeyCode = Controls.Prompt.steal
	steal.MaxActivationDistance = Settings.Steal.range
	steal.RequiresLineOfSight = false
	steal.Enabled = false
	steal.Parent = part
	local completed = false
	steal.PromptButtonHoldBegan:Connect(function()
		completed = false
		local slot = part:GetAttribute("Slot")
		local owner = part:GetAttribute("OwnerUserId")
		if type(slot) == "number" and type(owner) == "number" then
			Remotes.get(Remotes.Names.StealBegin):FireServer(owner, slot)
		end
	end)
	steal.Triggered:Connect(function()
		completed = true
		Remotes.get(Remotes.Names.StealCommit):FireServer()
	end)
	steal.PromptButtonHoldEnded:Connect(function()
		-- Le relâchement peut précéder ou suivre « Triggered » : on laisse un instant avant d'annuler un maintien terminé.
		task.delay(0.15, function()
			if not completed then
				Remotes.get(Remotes.Names.StealCancel):FireServer()
			end
		end)
	end)
	return part
end

local function clear(pedestal: Instance)
	local model = models[pedestal]
	if model ~= nil then
		models[pedestal] = nil
		phases[pedestal] = nil
		for _, name in { "SellPrompt", "StealPrompt", "MovePrompt" } do
			local prompt = model:FindFirstChild(name)
			if prompt ~= nil and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = false
			end
		end
		ModelView.clear(model)
		model.Parent = nil
		table.insert(pool, model)
	end
end

-- L'invite « Voler » n'existe que sur la relique d'un autre joueur, non déjà visée, et seulement si je ne porte rien.
local function applyStealPrompt(model: BasePart)
	local prompt = model:FindFirstChild("StealPrompt") :: ProximityPrompt
	local player = Players.LocalPlayer
	local owner = model:GetAttribute("OwnerUserId")
	local slot = model:GetAttribute("Slot")
	local canSteal = type(owner) == "number"
		and owner ~= 0
		and not (type(slot) == "number" and VaultRules.isVaultSlot(slot)) -- un coffre n'est jamais volable
		and owner ~= player.UserId
		and model:GetAttribute("Stolen") ~= true
		and player:GetAttribute("CarriedItemId") == nil
	if canSteal then
		prompt.ObjectText = tostring(model:GetAttribute("DisplayName") or "")
		prompt.ActionText = Locale.get(player.LocaleId, "ui.steal")
	end
	prompt.Enabled = canSteal
end

-- Écrit le revenu sous le nom ; nil le cache (relique d'entraînement, vol en cours).
local function setIncome(gui: Instance, perSecond: number?)
	local income = gui:FindFirstChild("Income") :: TextLabel
	income.Visible = perSecond ~= nil
	if perSecond ~= nil then
		income.Text = Locale.get(Players.LocalPlayer.LocaleId, "ui.perSecondPlus", Format.number(perSecond))
	end
end

-- Reconstruit l'affichage d'un socle depuis ses attributs.
local function update(pedestal: Instance)
	clear(pedestal) -- l'ancien modèle part toujours d'abord : pas de fantôme après un vol ou un retrait

	-- Coffre non débloqué (pass absent) : socle grisé et translucide, pour que le joueur voie qu'il n'est pas utilisable.
	local slotId = pedestal:GetAttribute("Slot")
	if type(slotId) == "number" and VaultRules.isVaultSlot(slotId) and pedestal:IsA("BasePart") then
		pedestal.Transparency = if pedestal:GetAttribute("Locked") == true then 0.65 else 0
	end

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
	local stolen = pedestal:GetAttribute("Stolen") == true -- vol en cours : la relique est « fantôme » chez son propriétaire
	model.Color = description.color
	model.Transparency = if stolen then 0.75 else 0
	local gui = model:FindFirstChild("Label") :: BillboardGui
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.Text = if stolen
		then description.name .. " " .. Locale.get(Players.LocalPlayer.LocaleId, "ui.stolen")
		else description.name
	label.TextColor3 = EgyptUI.readable(description.color)
	-- Même revenu de base que « Mes reliques » ; un coffre n'en rapporte qu'une part.
	local factor = if type(slotId) == "number" and VaultRules.isVaultSlot(slotId)
		then VaultRules.incomeFactor(slotId)
		else 1
	setIncome(gui, if stolen then nil else math.floor(description.income * factor))
	model.Parent = folder
	model:SetAttribute("OwnerUserId", pedestal:GetAttribute("OwnerUserId"))
	model:SetAttribute("Stolen", if stolen then true else nil)
	model:SetAttribute("DisplayName", description.name)

	-- L'invite de vente n'existe que sur mes propres reliques vendables (règle de prix partagée avec le serveur).
	local prompt = model:FindFirstChild("SellPrompt") :: ProximityPrompt
	model:SetAttribute("Slot", pedestal:GetAttribute("Slot"))
	model:SetAttribute("ItemId", itemId)
	ModelView.apply(
		model,
		itemId,
		description.color,
		if stolen then 0.75 else 0,
		RelicModels.beltScale,
		if type(mutationId) == "string" then mutationId else nil
	)
	local sellPrice = RelicInfo.getSellPrice(itemId, if type(mutationId) == "string" then mutationId else nil)
	if sellPrice ~= nil and pedestal:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
		prompt.ObjectText = description.name
		local requiredNow =
			RebirthRules.isRequiredItem(itemId, tonumber(Players.LocalPlayer:GetAttribute("Rebirths")) or 0)
		-- Prévention simple (pas d'interdiction) : la vente d'une relique exigée par le prochain Rebirth est signalée dans l'invite.
		prompt.ActionText = Locale.get(
			Players.LocalPlayer.LocaleId,
			if requiredNow then "ui.sell.required" else "ui.sell",
			Format.number(sellPrice)
		)
		local rarity = RelicInfo.getItemRarity(itemId)
		local precious = type(mutationId) == "string"
			or (rarity ~= nil and rarity.order >= Settings.Museum.preciousFromOrder)
		prompt.HoldDuration = if precious then Settings.Museum.sellHoldPrecious else Settings.Museum.sellHold
		prompt.Enabled = true
	else
		prompt.Enabled = false
	end
	applyStealPrompt(model)

	-- Coffre : l'invite n'existe que sur MES reliques, hors vol en cours (le serveur re-vérifie tout).
	local movePrompt = model:FindFirstChild("MovePrompt") :: ProximityPrompt
	local slotNumber = pedestal:GetAttribute("Slot")
	local mine = pedestal:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId and not stolen
	if mine and type(slotNumber) == "number" then
		movePrompt.ObjectText = description.name
		movePrompt.ActionText = Locale.get(
			Players.LocalPlayer.LocaleId,
			if VaultRules.isVaultSlot(slotNumber) then "ui.vault.out" else "ui.vault.in"
		)
	end
	movePrompt.Enabled = mine
	model.CFrame = CFrame.new((pedestal :: BasePart).Position + Vector3.new(0, DISPLAY_HEIGHT, 0)) -- posée tout de suite (les lointaines ne sont plus animées)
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
		pedestal:GetAttributeChangedSignal("Stolen"):Connect(function()
			scheduleUpdate(pedestal)
		end)
	)
	table.insert(
		connections,
		pedestal:GetAttributeChangedSignal("Locked"):Connect(function()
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

-- Affiche une relique (flottante, comme dans les musées) sur un socle posé hors des musées : sert au socle d'entraînement du tutoriel. Aucune invite de vente, de coffre ni de vol.
function MuseumView.showStatic(pedestal: BasePart, itemId: string)
	clear(pedestal)
	local description = ConveyorView.describe({ itemId = itemId, mutationId = nil })
	if description == nil then
		return
	end
	local model = table.remove(pool) or createModel()
	model.Color = description.color
	model.Transparency = 0
	local gui = model:FindFirstChild("Label") :: BillboardGui
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.Text = description.name
	label.TextColor3 = EgyptUI.readable(description.color)
	setIncome(gui, nil)
	model.Parent = folder
	model.CFrame = CFrame.new(pedestal.Position + Vector3.new(0, DISPLAY_HEIGHT, 0))
	model:SetAttribute("ItemId", itemId)
	ModelView.apply(model, itemId, description.color, 0, RelicModels.beltScale)
	models[pedestal] = model
	phases[pedestal] = 0
end

function MuseumView.hideStatic(pedestal: BasePart)
	clear(pedestal)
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

	-- Quand je commence ou finis de porter une relique, les invites « Voler » apparaissent ou disparaissent partout.
	Players.LocalPlayer:GetAttributeChangedSignal("CarriedItemId"):Connect(function()
		for _, model in models do
			applyStealPrompt(model)
		end
	end)

	-- Animation (flottement et rotation) : seulement les reliques PROCHES de la caméra (< ANIMATE_RANGE studs) et une image sur deux ; les autres restent posées à leur place
	-- (audit performance 2026-11-05 : jusqu'à 330 reliques animées à chaque image sur un téléphone d'entrée de gamme).
	local frame = 0
	RunService.RenderStepped:Connect(function()
		frame += 1
		if frame % 2 ~= 0 then
			return
		end
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local cameraPosition = camera.CFrame.Position
		local clock = os.clock()
		for pedestal, model in models do
			local pedestalPosition = (pedestal :: BasePart).Position
			if (pedestalPosition - cameraPosition).Magnitude <= ANIMATE_RANGE then
				local bob = math.sin(clock * 1.6 + phases[pedestal]) * 0.25
				model.CFrame = CFrame.new(pedestalPosition + Vector3.new(0, DISPLAY_HEIGHT + bob, 0))
					* CFrame.Angles(0, clock * 0.8 + phases[pedestal], 0)
			end
		end
	end)
end

return MuseumView
