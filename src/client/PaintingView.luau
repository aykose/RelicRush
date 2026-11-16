--!strict

-- GRAND CADRE : sur le grand tableau qui ferme la salle du boss de la Fouille Classique, un affichage montre les morceaux du tableau trouvés par l'équipe (un vide comblé par morceau).
-- Pur affichage local : il ne lit que les attributs publiés par le serveur (ExpeditionPiecesFound / ExpeditionPiecesTotal) et n'ouvre rien ; le serveur reste seul juge des morceaux.
-- Le tableau est la pièce « Door » portant l'attribut Painting dans l'arène (voir tools/studio/build_classic_arena.luau). Rien n'est affiché hors d'une expédition ou si la Fouille n'a pas de morceaux.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PaintingView = {}

local player = Players.LocalPlayer

local EMPTY_COLOR = Color3.fromRGB(38, 30, 26)
local FOUND_COLOR = Color3.fromRGB(240, 196, 80)
local FRAME_COLOR = Color3.fromRGB(150, 110, 40)
local GUI_NAME = "PaintingPieces"

local currentDoor: BasePart? = nil
local guis: { SurfaceGui } = {}
local slots: { { Frame } } = {} -- un tableau de cases par face

local function clearGuis()
	for _, gui in guis do
		gui:Destroy()
	end
	table.clear(guis)
	table.clear(slots)
end

-- La porte du tableau la plus proche du joueur (le joueur est dans son arène : les autres arènes sont loin).
local function findPainting(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local labyrinths = workspace:FindFirstChild("Labyrinths")
	if root == nil or not root:IsA("BasePart") or labyrinths == nil then
		return nil
	end
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, descendant in labyrinths:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name == "Door" and descendant:GetAttribute("Painting") == true then
			local distance = (descendant.Position - root.Position).Magnitude
			if distance < bestDistance then
				bestDistance = distance
				best = descendant
			end
		end
	end
	return best
end

local function build(door: BasePart, total: number)
	clearGuis()
	-- La porte est mince sur un axe : les grandes faces sont les deux de l'axe le plus fin.
	local size = door.Size
	local faces: { Enum.NormalId }
	if size.X <= size.Z then
		faces = { Enum.NormalId.Right, Enum.NormalId.Left }
	else
		faces = { Enum.NormalId.Front, Enum.NormalId.Back }
	end
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Name = GUI_NAME
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Adornee = door
		gui.Parent = door

		local row = Instance.new("Frame")
		row.AnchorPoint = Vector2.new(0.5, 0.5)
		row.Position = UDim2.fromScale(0.5, 0.5)
		row.Size = UDim2.fromScale(0.8, 0.3)
		row.BackgroundTransparency = 1
		row.Parent = gui
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0.04, 0)
		layout.Parent = row

		local faceSlots: { Frame } = {}
		for _ = 1, total do
			local slot = Instance.new("Frame")
			slot.Size = UDim2.fromScale(math.min(0.3, 0.9 / total), 1)
			slot.BackgroundColor3 = EMPTY_COLOR
			slot.BorderSizePixel = 0
			slot.Parent = row
			local stroke = Instance.new("UIStroke")
			stroke.Color = FRAME_COLOR
			stroke.Thickness = 4
			stroke.Parent = slot
			table.insert(faceSlots, slot)
		end
		table.insert(guis, gui)
		table.insert(slots, faceSlots)
	end
	currentDoor = door
end

local function refresh()
	local total = player:GetAttribute("ExpeditionPiecesTotal")
	local found = player:GetAttribute("ExpeditionPiecesFound")
	if type(total) ~= "number" or total <= 0 or type(found) ~= "number" then
		if currentDoor ~= nil then
			clearGuis()
			currentDoor = nil
		end
		return
	end
	if currentDoor == nil or currentDoor.Parent == nil or #guis == 0 or #slots[1] ~= total then
		local door = findPainting()
		if door == nil then
			return
		end
		build(door, total)
	end
	for _, faceSlots in slots do
		for index, slot in faceSlots do
			slot.BackgroundColor3 = if index <= found then FOUND_COLOR else EMPTY_COLOR
		end
	end
end

function PaintingView.start()
	player:GetAttributeChangedSignal("ExpeditionPiecesFound"):Connect(refresh)
	player:GetAttributeChangedSignal("ExpeditionPiecesTotal"):Connect(refresh)
	-- Le joueur est téléporté dans l'arène après les attributs : on réessaie tant qu'il y a des morceaux à montrer et pas de tableau trouvé.
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 1 then
			return
		end
		elapsed = 0
		if currentDoor == nil or currentDoor.Parent == nil then
			refresh()
		end
	end)
	refresh()
end

return PaintingView
