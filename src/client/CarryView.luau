--!strict

-- Affichage d'une relique PORTÉE par un voleur, pour tous les joueurs : le serveur écrit seulement les attributs
-- CarriedItemId / CarriedMutationId / CarryUntil sur le joueur, ce module dessine la relique au-dessus de sa tête.
-- Pour le voleur local, un compte à rebours (temps restant avant le retour automatique à la victime) s'affiche aussi.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ConveyorView = require(script.Parent.ConveyorView)
local ModelView = require(script.Parent.ModelView)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local CARRY_HEIGHT = 3.4 -- au-dessus du centre de la tête

local CarryView = {}

local folder: Folder
local models: { [Player]: BasePart } = {}
local countdown: TextLabel

local function remove(player: Player)
	local model = models[player]
	if model ~= nil then
		models[player] = nil
		model:Destroy()
	end
end

-- Relit les attributs d'un joueur et (re)crée ou retire sa relique portée.
local function update(player: Player)
	remove(player)
	-- Relique volée, sinon première relique trouvée au Gouffre, que son propriétaire rapporte au musée (PitService).
	local stolen = type(player:GetAttribute("CarriedItemId")) == "string"
	local itemId = player:GetAttribute(if stolen then "CarriedItemId" else "FoundItemId")
	if type(itemId) ~= "string" then
		return
	end
	local mutationId = player:GetAttribute(if stolen then "CarriedMutationId" else "FoundMutationId")
	local description = ConveyorView.describe({
		itemId = itemId,
		mutationId = if type(mutationId) == "string" then mutationId else nil,
	})
	if description == nil then
		return
	end
	local part = Instance.new("Part")
	part.Size = Vector3.new(1.8, 1.8, 1.8)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = description.color
	part.Parent = folder
	part:SetAttribute("ItemId", itemId)
	ModelView.apply(part, itemId, description.color, 0, 0.75, if type(mutationId) == "string" then mutationId else nil)
	models[player] = part
end

local function watch(player: Player)
	for _, name in { "CarriedItemId", "CarriedMutationId", "FoundItemId", "FoundMutationId" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			update(player)
		end)
	end
	update(player)
end

function CarryView.start()
	folder = Instance.new("Folder")
	folder.Name = "CarryVisuals" -- local à ce client, jamais répliqué
	folder.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "CarryHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	countdown = Instance.new("TextLabel")
	countdown.AnchorPoint = Vector2.new(0.5, 0)
	countdown.Position = UDim2.new(0.5, 0, 0, 200) -- sous la bannière du tutoriel (haut) et sous les messages (y 140), pour ne rien chevaucher
	countdown.Size = UDim2.fromOffset(360, 48)
	countdown.BackgroundColor3 = Color3.fromRGB(58, 31, 51)
	countdown.BackgroundTransparency = 0.15
	countdown.Font = Enum.Font.FredokaOne
	countdown.TextSize = 26
	countdown.TextColor3 = Color3.fromRGB(255, 255, 255)
	countdown.TextStrokeColor3 = Color3.fromRGB(58, 31, 51)
	countdown.TextStrokeTransparency = 0.2
	countdown.Visible = false
	countdown.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = countdown

	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(remove)

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for player, model in models do
			local head = player.Character and player.Character:FindFirstChild("Head")
			if head ~= nil and head:IsA("BasePart") then
				model.CFrame = CFrame.new(head.Position + Vector3.new(0, CARRY_HEIGHT, 0))
					* CFrame.Angles(0, clock * 2, 0)
			else
				model.CFrame = CFrame.new(0, -1000, 0) -- personnage absent : on range la relique hors de vue
			end
		end

		local until_ = Players.LocalPlayer:GetAttribute("CarryUntil")
		if type(until_) == "number" and Players.LocalPlayer:GetAttribute("CarriedItemId") ~= nil then
			local remaining = math.max(0, math.ceil(until_ - workspace:GetServerTimeNow()))
			countdown.Text = Locale.get(Players.LocalPlayer.LocaleId, "ui.carry", remaining)
			countdown.Visible = true
		else
			countdown.Visible = false
		end
	end)
end

return CarryView
