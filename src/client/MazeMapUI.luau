--!strict

-- Mini-carte du labyrinthe et flèche vers le boss (module 7e). La carte ne montre que les cellules DÉCOUVERTES par le groupe, telles que le serveur les envoie
-- (remote LabyrinthMap) : un carré par cellule, coloré selon son type, avec les passages qui mènent vers des cellules encore inconnues (carrés sombres). Un point
-- blanc marque le joueur (position calculée à partir de sa position dans le monde). Quand les combats sont vaincus, le serveur publie ExpeditionHint (prochaine cellule
-- du chemin vers le boss) : la flèche en haut de l'écran s'oriente vers elle d'après la caméra. Le client ne décide rien, il dessine. Gros éléments, lisibles à un pouce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EgyptUI = require(script.Parent.EgyptUI)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- Taille de la carte : proportionnelle à la HAUTEUR de l'écran (un téléphone en paysage n'a que ~300 pixels de haut), bornée pour rester lisible. La carte est à
-- GAUCHE : le côté droit est pris par les boutons de combat (pouvoir, esquive) et le saut.
local CELL_FRACTION = 0.05 -- côté d'une cellule = 5 % de la hauteur de l'écran
local CELL_MIN, CELL_MAX = 14, 28
local CELL = 20 -- côté d'une cellule (pixels), recalculé à chaque dessin
local GAP = 5 -- espace entre deux cellules (là où passe un passage)
local PADDING = 6
local C = EgyptUI.Colors
-- Couleur de fond de chaque type de cellule ; l'icône dessinée dessus (en formes, voir drawIcon) dit le reste : départ = soleil, combat = épées croisées, boss = pyramide,
-- trésor = coffre, piège = pointes, vaincu = coche verte.
local COLORS: { [string]: Color3 } = {
	start = Color3.fromRGB(214, 168, 60),
	hall = Color3.fromRGB(66, 80, 124),
	combat = Color3.fromRGB(176, 58, 58),
	boss = Color3.fromRGB(122, 62, 196),
	treasure = Color3.fromRGB(196, 146, 36),
	trap = Color3.fromRGB(208, 108, 40),
}
local COLOR_UNKNOWN = Color3.fromRGB(34, 42, 72)
local COLOR_CLEARED = Color3.fromRGB(48, 138, 86)

local MazeMapUI = {}

local player = Players.LocalPlayer

type MapCell = { c: number, r: number, k: string, cl: boolean, ex: { { number } } }
type MapData = {
	cols: number,
	rows: number,
	ox: number,
	oz: number,
	pitchX: number,
	pitchZ: number,
	cells: { MapCell },
	boss: { number }?,
}

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

-- Position d'une cellule dans la carte (la rangée 0, au sud, est en bas).
local function cellPosition(data: MapData, col: number, row: number): Vector2
	return Vector2.new(PADDING + col * (CELL + GAP), PADDING + (data.rows - 1 - row) * (CELL + GAP))
end

function MazeMapUI.start()
	local gui = new("ScreenGui", {
		Name = "MazeMapGui",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	local frame = new("Frame", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(12, 62), -- sous les boutons Roblox (menu, chat) en haut à gauche
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.15,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
	new("UIStroke", { Color = C.GOLD, Thickness = 2 }, frame)
	local canvas = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frame)
	local marker = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 10,
		Visible = false,
	}, frame)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, marker)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, marker)

	-- Flèche vers le boss : un triangle (texte) au centre-haut, avec le mot « Boss ».
	local arrowHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 46),
		Size = UDim2.fromOffset(84, 64),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local arrow = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(46, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 44,
		TextColor3 = C.GOLD_LIGHT,
		Text = "▲",
	}, arrowHolder)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, arrow)
	local arrowText = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(84, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.Antique,
		TextSize = 17,
		TextColor3 = C.SAND,
		Text = Locale.get(player.LocaleId, "labyrinth.hint.boss"),
	}, arrowHolder)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, arrowText)

	local data: MapData? = nil

	-- Petite barre centrée (positions et tailles en FRACTIONS de la tuile, donc l'icône suit la taille de la carte).
	local function bar(
		parent: Instance,
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		rotation: number?,
		anchor: Vector2?
	): Frame
		local b = new("Frame", {
			AnchorPoint = anchor or Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			Rotation = rotation or 0,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
		}, parent)
		return b
	end

	-- Icône d'une tuile, dessinée en formes.
	local function drawIcon(tile: Frame, kind: string, cleared: boolean)
		local white = Color3.fromRGB(250, 246, 236)
		if cleared then
			-- Coche : un trait court qui descend vers la droite, puis un trait long qui remonte (barres verticales tournées : -45 = « \ », +45 = « / »).
			bar(tile, 0.3, 0.6, 0.14, 0.3, white, -45)
			bar(tile, 0.6, 0.51, 0.14, 0.55, white, 45)
		elseif kind == "start" then
			local disk = bar(tile, 0.5, 0.5, 0.5, 0.5, C.GOLD_LIGHT)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, disk)
			local core = bar(tile, 0.5, 0.5, 0.2, 0.2, white)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, core)
		elseif kind == "combat" then
			-- Épées croisées : deux lames et leurs gardes (barres perpendiculaires près du bas).
			bar(tile, 0.5, 0.46, 0.11, 0.8, white, 45)
			bar(tile, 0.5, 0.46, 0.11, 0.8, white, -45)
			bar(tile, 0.27, 0.72, 0.1, 0.3, C.GOLD_LIGHT, -45)
			bar(tile, 0.73, 0.72, 0.1, 0.3, C.GOLD_LIGHT, 45)
		elseif kind == "boss" then
			bar(tile, 0.5, 0.74, 0.7, 0.17, white)
			bar(tile, 0.5, 0.55, 0.48, 0.17, white)
			bar(tile, 0.5, 0.36, 0.26, 0.17, white)
		elseif kind == "treasure" then
			bar(tile, 0.5, 0.38, 0.64, 0.26, C.GOLD_LIGHT)
			bar(tile, 0.5, 0.64, 0.64, 0.3, Color3.fromRGB(120, 76, 28))
			bar(tile, 0.5, 0.52, 0.16, 0.16, C.TURQUOISE, 45)
		elseif kind == "trap" then
			-- Mini-grille de dalles (comme la vraie salle) dont une est rouge vif.
			bar(tile, 0.3, 0.3, 0.28, 0.28, white)
			bar(tile, 0.7, 0.3, 0.28, 0.28, white)
			bar(tile, 0.3, 0.7, 0.28, 0.28, white)
			bar(tile, 0.7, 0.7, 0.28, 0.28, Color3.fromRGB(150, 24, 24))
		end
	end

	local function redraw()
		canvas:ClearAllChildren()
		local map = data
		if map == nil then
			frame.Visible = false
			return
		end
		local camera = workspace.CurrentCamera
		local height = if camera ~= nil then camera.ViewportSize.Y else 600
		CELL = math.clamp(math.floor(height * CELL_FRACTION), CELL_MIN, CELL_MAX)
		GAP = math.max(3, math.floor(CELL / 4))
		marker.Size = UDim2.fromOffset(math.max(8, math.floor(CELL * 0.45)), math.max(8, math.floor(CELL * 0.45)))
		frame.Size = UDim2.fromOffset(
			PADDING * 2 + map.cols * CELL + (map.cols - 1) * GAP,
			PADDING * 2 + map.rows * CELL + (map.rows - 1) * GAP
		)
		local known: { [string]: boolean } = {}
		for _, cell in map.cells do
			known[cell.c .. "," .. cell.r] = true
		end
		-- Une tuile : fond en dégradé aux couleurs du type, filet doré, icône ; « ? » pour une cellule encore inconnue.
		local function tile(col: number, row: number, color: Color3, kind: string?, cleared: boolean, unknown: boolean)
			local at = cellPosition(map, col, row)
			local box = new("Frame", {
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(CELL, CELL),
				BackgroundColor3 = color,
			}, canvas)
			new("UICorner", { CornerRadius = UDim.new(0, math.max(3, math.floor(CELL / 5))) }, box)
			new("UIStroke", {
				Color = if unknown then C.GOLD_DARK else C.GOLD,
				Thickness = 1.5,
				Transparency = if unknown then 0.4 else 0,
			}, box)
			EgyptUI.vertical(box, color:Lerp(Color3.new(1, 1, 1), 0.22), color:Lerp(Color3.new(0, 0, 0), 0.25))
			if unknown then
				new("TextLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.Antique,
					TextSize = math.max(10, math.floor(CELL * 0.7)),
					TextColor3 = C.SAND_DARK,
					Text = "?",
				}, box)
			elseif kind ~= nil then
				drawIcon(box, kind, cleared)
			end
		end
		for _, cell in map.cells do
			-- Passages : un trait sable de la cellule vers chaque voisine ; une voisine inconnue apparaît en tuile sombre (le boss, une fois révélé, en violet).
			for _, exit in cell.ex do
				local ec, er = exit[1], exit[2]
				local from, to = cellPosition(map, cell.c, cell.r), cellPosition(map, ec, er)
				local mid = (from + to) / 2 + Vector2.new(CELL / 2, CELL / 2)
				local horizontal = er == cell.r
				new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(mid.X, mid.Y),
					Size = if horizontal
						then UDim2.fromOffset(GAP + 4, math.max(4, GAP))
						else UDim2.fromOffset(math.max(4, GAP), GAP + 4),
					BackgroundColor3 = C.SAND_DARK,
					BorderSizePixel = 0,
				}, canvas)
				if not known[ec .. "," .. er] then
					local isBoss = map.boss ~= nil and map.boss[1] == ec and map.boss[2] == er
					if isBoss then
						tile(ec, er, COLORS.boss, "boss", false, false)
					else
						tile(ec, er, COLOR_UNKNOWN, nil, false, true)
					end
				end
			end
		end
		for _, cell in map.cells do
			tile(
				cell.c,
				cell.r,
				if cell.cl then COLOR_CLEARED else (COLORS[cell.k] or COLORS.hall),
				cell.k,
				cell.cl,
				false
			)
		end
		frame.Visible = true
	end

	-- Invites des coffres (créées par le serveur) : textes traduits ici (le serveur ne connaît pas la langue du joueur).
	local function styleChestPrompt(instance: Instance)
		if instance:IsA("ProximityPrompt") and instance:GetAttribute("Chest") == true then
			instance.ActionText = Locale.get(player.LocaleId, "labyrinth.chest.open")
			instance.ObjectText = Locale.get(player.LocaleId, "labyrinth.chest.name")
		end
	end
	task.spawn(function()
		local labyrinths = workspace:WaitForChild("Labyrinths", 30)
		if labyrinths ~= nil then
			labyrinths.DescendantAdded:Connect(styleChestPrompt)
			for _, descendant in labyrinths:GetDescendants() do
				styleChestPrompt(descendant)
			end
		end
	end)

	local remote = Remotes.get(Remotes.Names.LabyrinthMap)
	remote.OnClientEvent:Connect(function(payload: any)
		-- Données du serveur : on vérifie la forme avant de dessiner (un champ manquant ne doit jamais planter l'interface).
		if
			type(payload) == "table"
			and type(payload.cols) == "number"
			and type(payload.rows) == "number"
			and type(payload.cells) == "table"
		then
			data = payload :: MapData
			redraw()
		end
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		local inRun = player:GetAttribute("ExpeditionState") == "inExpedition"
		gui.Enabled = inRun
		if not inRun then
			if data ~= nil then
				data = nil
				canvas:ClearAllChildren()
			end
			frame.Visible = false
			marker.Visible = false
			arrowHolder.Visible = false
			return
		end
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		if root == nil or not root:IsA("BasePart") then
			return
		end
		-- Point du joueur sur la carte.
		local map = data
		if map ~= nil and frame.Visible then
			local col = (root.Position.X - map.ox) / map.pitchX
			local row = -(root.Position.Z - map.oz) / map.pitchZ
			local at = cellPosition(map, col, row) + Vector2.new(CELL / 2, CELL / 2)
			marker.Position = UDim2.fromOffset(at.X, at.Y)
			marker.Visible = col >= -0.6 and col <= map.cols - 0.4 and row >= -0.6 and row <= map.rows - 0.4
		else
			marker.Visible = false
		end
		-- Flèche : de la position du joueur vers le prochain point donné par le serveur, relativement à la caméra.
		local hint = player:GetAttribute("ExpeditionHint")
		local camera = workspace.CurrentCamera
		if typeof(hint) == "Vector3" and camera ~= nil and player:GetAttribute("ExpeditionBossHealth") == nil then
			local toHint = Vector3.new(hint.X - root.Position.X, 0, hint.Z - root.Position.Z)
			local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			if toHint.Magnitude > 3 and look.Magnitude > 0.01 then
				local angle = math.atan2(toHint.X, -toHint.Z) - math.atan2(look.X, -look.Z)
				arrow.Rotation = math.deg(angle)
				arrowHolder.Visible = true
			else
				arrowHolder.Visible = false
			end
		else
			arrowHolder.Visible = false
		end
	end)
end

return MazeMapUI
