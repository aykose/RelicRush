--!strict

-- Mini-carte du labyrinthe et flèche vers le boss (module 7e). La carte ne montre que les cellules DÉCOUVERTES par le groupe, telles que le serveur les envoie
-- (remote LabyrinthMap) : un carré par cellule, d'UNE couleur selon son type (sans icône), avec les passages qui mènent vers des cellules encore inconnues (carrés sombres). Un point
-- blanc marque le joueur (position calculée à partir de sa position dans le monde). Quand les combats sont vaincus, le serveur publie ExpeditionHint (prochaine cellule
-- du chemin vers le boss) : la flèche en haut de l'écran s'oriente vers elle d'après la caméra. Le client ne décide rien, il dessine. Gros éléments, lisibles à un pouce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EgyptUI = require(script.Parent.EgyptUI)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- Taille de la carte : proportionnelle à la HAUTEUR de l'écran (un téléphone en paysage n'a que ~300 pixels de haut), bornée pour rester lisible. La carte est à
-- GAUCHE : le côté droit est pris par les boutons de combat (pouvoir, esquive) et le saut.
local CELL_FRACTION = 0.05 -- côté d'une cellule = 5 % de la hauteur de l'écran
local CELL_MIN, CELL_MAX = 14, 28
local CELL = 20 -- côté d'une cellule (pixels), recalculé à chaque dessin
local GAP = 5 -- espace entre deux cellules (là où passe un passage)
local PADDING = 6
local BaseUI = require(script.Parent.BaseUI)
local C = EgyptUI.Colors
local K = BaseUI.Colors -- couleurs du kit (audit de style 2026-12-20) : même nuit, même contour que les autres écrans
-- UNE COULEUR PAR TYPE DE CELLULE, sans icône (décision de l'utilisateur : plus lisible sur mobile). Palette ÉGYPTIENNE chaude (2026-11-16), teintes bien écartées : départ = calcaire clair,
-- couloir = grès, combat = rouge ocre, boss = indigo (Anubis), trésor = or vif, piège = rose scarabée, salle vaincue = turquoise, inconnu = brun très sombre.
local COLORS_EGYPT: { [string]: Color3 } = {
	start = Color3.fromRGB(238, 228, 198),
	hall = Color3.fromRGB(190, 142, 84),
	combat = Color3.fromRGB(205, 52, 38),
	boss = Color3.fromRGB(96, 56, 176),
	treasure = Color3.fromRGB(255, 208, 40),
	trap = Color3.fromRGB(222, 70, 132),
	puzzle = Color3.fromRGB(64, 196, 210), -- énigme d'équipe (mode B)
}
-- Thème CLASSIQUE (Fouille Classique) : les teintes d'origine, bleu nuit et rouge.
local COLORS_CLASSIC: { [string]: Color3 } = {
	start = Color3.fromRGB(236, 226, 196),
	hall = Color3.fromRGB(62, 82, 140),
	combat = Color3.fromRGB(212, 48, 48),
	boss = Color3.fromRGB(140, 68, 224),
	treasure = Color3.fromRGB(255, 204, 32),
	trap = Color3.fromRGB(214, 62, 168),
	puzzle = Color3.fromRGB(64, 196, 210), -- énigme d'équipe (mode B)
}
local COLORS = COLORS_CLASSIC
local COLOR_UNKNOWN = Color3.fromRGB(28, 34, 60)
local COLOR_CLEARED = Color3.fromRGB(46, 160, 92)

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

	EgyptUI.registerGui(gui)
	local frame = new("Frame", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(12, 76), -- sous les boutons Roblox (menu, chat) en haut à gauche, et sous la frise
		BackgroundColor3 = C.NIGHT,
		BackgroundTransparency = 0.08,
		Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
	new("UIStroke", { Color = C.GOLD, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	new("UIGradient", { Color = ColorSequence.new(C.LAPIS, C.NIGHT), Rotation = 90 }, frame)
	-- Frise de hiéroglyphes au-dessus de la carte (bande dorée, comme sur les cartes modales) et grès en fond.
	EgyptUI.decor(new("ImageLabel", {
		Name = "Sandstone",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_sandstone"),
		ImageColor3 = C.SAND_DARK,
		ImageTransparency = 0.9,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(48, 48),
		Active = false,
	}, frame))
	EgyptUI.decor(new("ImageLabel", {
		Name = "Frieze",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(0, -3),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		Image = Icons.get("tile_hiero"),
		ImageColor3 = C.GOLD,
		ImageTransparency = 0.25,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(48, 12),
		Active = false,
	}, frame))
	local canvas = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frame)
	local marker = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = C.GOLD_LIGHT, -- disque solaire doré : le joueur
		ZIndex = 10,
		Visible = false,
	}, frame)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, marker)
	new("UIStroke", { Color = C.INK, Thickness = 2.5 }, marker)

	-- Flèche vers le boss : un triangle (texte) au centre-haut, avec le mot « Boss ».
	local arrowHolder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 46),
		Size = UDim2.fromOffset(96, 74),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	-- Médaillon doré (disque à double contour) qui porte la flèche ; seule la flèche tourne.
	local medallion = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, arrowHolder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, medallion)
	new("UIStroke", { Color = C.INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, medallion)
	new("UIGradient", { Color = ColorSequence.new(C.GOLD_LIGHT, C.GOLD_DARK), Rotation = 90 }, medallion)
	local arrow = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(40, 40),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 34,
		TextColor3 = C.INK,
		Text = "▲",
	}, medallion)
	-- Pastille avec le mot « Boss ».
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(84, 22),
		BackgroundColor3 = K.PARCH,
	}, arrowHolder)
	-- Audit de style (2026-12-20) : pastille nuit à contour épais, comme le reste de l'interface.
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	new("UIStroke", { Color = K.OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pill)
	new("UIGradient", { Color = ColorSequence.new(K.PARCH_LIGHT, K.PARCH), Rotation = 90 }, pill)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextColor3 = C.TEXT,
		Text = Locale.get(player.LocaleId, "labyrinth.hint.boss"),
	}, pill)

	local data: MapData? = nil

	local function redraw()
		canvas:ClearAllChildren()
		local egypt = EgyptUI.Theme == "egypt"
		COLORS = if egypt then COLORS_EGYPT else COLORS_CLASSIC
		COLOR_UNKNOWN = if egypt then Color3.fromRGB(44, 26, 16) else Color3.fromRGB(28, 34, 60)
		COLOR_CLEARED = if egypt then Color3.fromRGB(48, 176, 150) else Color3.fromRGB(46, 160, 92)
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
		-- Une tuile : un carré arrondi en dégradé à la couleur du type, avec un filet doré (plus discret pour une cellule inconnue).
		local function tile(col: number, row: number, color: Color3, unknown: boolean)
			local at = cellPosition(map, col, row)
			local box = new("Frame", {
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(CELL, CELL),
				BackgroundColor3 = color,
			}, canvas)
			new("UICorner", { CornerRadius = UDim.new(0, math.max(3, math.floor(CELL / 5))) }, box)
			new("UIStroke", {
				Color = if unknown then C.GOLD_DARK else C.GOLD_LIGHT,
				Thickness = 1.5,
				Transparency = if unknown then 0.5 else 0,
			}, box)
			EgyptUI.vertical(box, color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.new(0, 0, 0), 0.2))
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
					tile(ec, er, if isBoss then COLORS.boss else COLOR_UNKNOWN, not isBoss)
				end
			end
		end
		for _, cell in map.cells do
			tile(cell.c, cell.r, if cell.cl then COLOR_CLEARED else (COLORS[cell.k] or COLORS.hall), false)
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
