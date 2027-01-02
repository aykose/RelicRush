--!strict

-- Mini-carte de la Fouille, flèche vers le boss et bouton Quitter (maquette validée le 2026-12-27). La carte ne montre que les salles DÉCOUVERTES par le groupe,
-- telles que le serveur les envoie (remote LabyrinthMap) : une case par salle, avec son icône, les couloirs, « ? » pour une salle encore inconnue et un cadenas quand sa porte est encore fermée. Aucun cadre
-- derrière : on voit le jeu au travers. Toucher la carte l'agrandit au centre, toucher encore la referme. Un point bleu et blanc marque le joueur. Quand les
-- combats sont vaincus, le serveur publie ExpeditionHint : la flèche en haut de l'écran s'oriente vers ce point. Le client ne décide rien, il dessine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MazeMapUI = {}

local player = Players.LocalPlayer
local new = BaseUI.new

type MapCell = { c: number, r: number, k: string, cl: boolean, ex: { { any } }, at: Vector3?, size: Vector3? } -- at, size : salle à étage ; ex : { colonne, rangée, porte encore fermée ? }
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

-- Repère de la scène (1000 × 490, voir DigKit).
local SMALL = Vector2.new(176, 190) -- place de la petite carte, à gauche
local BIG = Vector2.new(620, 400) -- place de la carte agrandie, au centre
local TOP_PIXELS = 64 -- vrais pixels : sous les boutons de Roblox (menu, chat)
local CELL_PART = 60 / 76 -- part d'une case prise par la salle, le reste est le couloir
local ORDER_SMALL, ORDER_BIG = 5, 20
local CONFIRM_SECONDS = 3

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

function MazeMapUI.start()
	local gui = new("ScreenGui", {
		Name = "MazeMapGui",
		ResetOnSpawn = false,
		DisplayOrder = ORDER_SMALL,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ClipToDeviceSafeArea = false,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))
	local stage, stageScale = DigKit.stage(gui)

	-- Voile derrière la carte agrandie : le toucher la referme.
	local fade = new("TextButton", {
		Name = "Fade",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 400, 1, 400),
		BackgroundColor3 = Color3.fromRGB(15, 4, 4),
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		Visible = false,
	}, stage)
	local frame = new("TextButton", {
		Name = "Map",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 2,
	}, stage)
	local canvas = new("Frame", { Name = "Canvas", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frame)
	local marker = new("Frame", {
		Name = "Me",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 10,
		Visible = false,
	}, frame)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, marker)
	local markerStroke = new("UIStroke", { Color = Color3.fromRGB(29, 111, 224), Thickness = 3 }, marker)

	-- QUITTER, juste sous la carte. Deux appuis (le premier le passe au rouge pendant 3 s) pour ne pas partir par accident ; le serveur vérifie tout et applique
	-- la règle d'un KO non relevé (l'expédition compte pour le joueur).
	local quit = new("TextButton", {
		Name = "Quit",
		BackgroundColor3 = Color3.fromRGB(29, 8, 6),
		BackgroundTransparency = 0.3,
		AutoButtonColor = false,
		Font = Enum.Font.FredokaOne,
		TextSize = 21,
		TextColor3 = Color3.new(1, 1, 1),
	}, stage)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, quit)
	local quitStroke = new("UIStroke", { Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, quit)
	BaseUI.juice(quit)
	local confirming = false
	local confirmToken = 0
	local function setConfirming(value: boolean)
		confirming = value
		confirmToken += 1
		quit.Text = text(if value then "ui.abandon.again" else "ui.abandon.long")
		quit.Size = UDim2.fromOffset(if value then 270 else 190, 48)
		quit.BackgroundColor3 = if value then Color3.fromRGB(190, 34, 44) else Color3.fromRGB(29, 8, 6)
		quit.BackgroundTransparency = if value then 0 else 0.3
	end
	setConfirming(false)
	quit.Activated:Connect(function()
		if confirming then
			setConfirming(false)
			Remotes.get(Remotes.Names.ExpeditionAbandon):FireServer()
			return
		end
		setConfirming(true)
		local token = confirmToken
		task.delay(CONFIRM_SECONDS, function()
			if token == confirmToken then
				setConfirming(false)
			end
		end)
	end)

	-- Flèche vers le boss : une grande flèche dorée en haut au centre, sans cadre, avec « Vers le boss » dessous.
	local arrowHolder = new("Frame", {
		Name = "Arrow",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(200, 96),
		BackgroundTransparency = 1,
		Visible = false,
	}, stage)
	local arrow, arrowStroke = DigKit.text(arrowHolder, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(66, 66),
		TextSize = 60,
		TextColor3 = Color3.fromRGB(255, 216, 96),
		Text = "▲",
	}, 5)
	local hintLabel, hintStroke = DigKit.text(arrowHolder, {
		Position = UDim2.fromOffset(0, 68),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 21,
		Text = text("labyrinth.hint.boss"),
	})

	local data: MapData? = nil
	local big = false
	local pitch = 58 -- d'une salle à la suivante
	-- La carte est cadrée sur les salles connues (et leurs voisines « ? ») : pas de grand vide au début d'une Fouille.
	local minCol, maxCol, minRow, maxRow = 0, 0, 0, 0
	local function measure(map: MapData)
		minCol, maxCol, minRow, maxRow = math.huge, -math.huge, math.huge, -math.huge
		local function include(col: number, row: number)
			minCol, maxCol = math.min(minCol, col), math.max(maxCol, col)
			minRow, maxRow = math.min(minRow, row), math.max(maxRow, row)
		end
		for _, cell in map.cells do
			include(cell.c, cell.r)
			for _, exit in cell.ex do
				include(exit[1], exit[2])
			end
		end
	end

	-- Centre d'une salle dans la carte (la rangée la plus au sud est en bas).
	local function center(col: number, row: number): Vector2
		return Vector2.new((col - minCol + 0.5) * pitch, (maxRow - row + 0.5) * pitch)
	end

	local function redraw()
		canvas:ClearAllChildren()
		local map = data
		local look = DigKit.look()
		local top = TOP_PIXELS / stageScale()
		gui.DisplayOrder = if big then ORDER_BIG else ORDER_SMALL
		fade.Visible = big and map ~= nil
		quit.Position = UDim2.fromOffset(26, top)
		if map == nil or #map.cells == 0 then
			frame.Visible = false
			return
		end
		local room = if big then BIG else SMALL
		measure(map)
		local cols, rows = maxCol - minCol + 1, maxRow - minRow + 1
		pitch = math.floor(math.min(room.X / math.max(cols, 3), room.Y / math.max(rows, 3))) -- 3 au moins : jamais des salles géantes
		local size = Vector2.new(cols * pitch, rows * pitch)
		frame.Size = UDim2.fromOffset(size.X, size.Y)
		frame.AnchorPoint = if big then Vector2.new(0.5, 0.5) else Vector2.zero
		frame.Position = if big then UDim2.fromScale(0.5, 0.5) else UDim2.fromOffset(22, top)
		quit.Position = UDim2.fromOffset(26, top + size.Y + 10)
		quit.Visible = not big
		local cellSize = math.floor(pitch * CELL_PART)
		marker.Size = UDim2.fromOffset(pitch * 0.27, pitch * 0.27)
		markerStroke.Thickness = math.max(2.5, pitch * 0.07)

		local known: { [string]: boolean } = {}
		for _, cell in map.cells do
			known[cell.c .. "," .. cell.r] = true
		end
		-- Une salle : un carré de couleur, son contour, et une icône ou un signe.
		local function tile(col: number, row: number, color: Color3, iconName: string?, sign: string?)
			local at = center(col, row)
			local box = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(at.X, at.Y),
				Size = UDim2.fromOffset(cellSize, cellSize),
				BackgroundColor3 = color,
				ZIndex = 3,
			}, canvas)
			new("UICorner", { CornerRadius = UDim.new(look.mapRadius, 0) }, box)
			new("UIStroke", { Color = look.mapLine, Thickness = math.max(2, pitch * 0.05) }, box)
			if iconName ~= nil then
				BaseUI.icon(box, iconName, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.86, 0.86),
				})
			elseif sign ~= nil then
				new("TextLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = cellSize * 0.68,
					TextColor3 = if sign == "?" then look.mapLine else Color3.new(1, 1, 1),
					Text = sign,
				}, box)
			end
		end
		local icons: { [string]: string } = {
			combat = look.power,
			boss = look.boss,
			puzzle = "question",
			search = look.relic,
			treasure = "chest",
		}
		for _, cell in map.cells do
			for _, exit in cell.ex do
				local ec, er, shut = exit[1], exit[2], exit[3] == true
				local mid = (center(cell.c, cell.r) + center(ec, er)) / 2
				-- Couloir : un trait sombre puis un trait clair par-dessus.
				for layer, width in { pitch * 0.32, pitch * 0.2 } do
					new("Frame", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(mid.X, mid.Y),
						Size = if er == cell.r then UDim2.fromOffset(pitch, width) else UDim2.fromOffset(width, pitch),
						BackgroundColor3 = if layer == 1 or shut then look.mapLine else look.mapHall,
						BorderSizePixel = 0,
						ZIndex = layer,
					}, canvas)
				end
				if not known[ec .. "," .. er] then
					known[ec .. "," .. er] = true -- une seule case, même si deux salles y mènent
					if map.boss ~= nil and map.boss[1] == ec and map.boss[2] == er then
						tile(ec, er, DigLooks.MapKinds.boss, icons.boss)
					elseif shut then
						tile(ec, er, DigLooks.MapKinds.shut, "lock")
					else
						tile(ec, er, DigLooks.MapKinds.unknown, nil, "?")
					end
				elseif shut then
					-- Deux salles déjà vues, porte fermée entre elles (combat en cours) : le cadenas est sur le couloir.
					BaseUI.icon(canvas, "lock", {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromOffset(mid.X, mid.Y),
						Size = UDim2.fromOffset(pitch * 0.42, pitch * 0.42),
						ZIndex = 6,
					})
				end
			end
		end
		for _, cell in map.cells do
			if cell.cl then
				tile(cell.c, cell.r, DigLooks.MapKinds.cleared, "check")
			else
				tile(
					cell.c,
					cell.r,
					DigLooks.MapKinds[cell.k] or look.mapHall,
					icons[cell.k],
					if cell.k == "trap" then "!" else nil
				)
			end
		end
		frame.Visible = true
	end
	local function setBig(value: boolean)
		if big ~= value then
			big = value
			redraw()
		end
	end
	frame.Activated:Connect(function()
		BaseUI.playClick()
		setBig(not big)
	end)
	fade.Activated:Connect(function()
		setBig(false)
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		redraw()
	end)
	DigKit.onLook(function()
		local outline = DigKit.look().outline
		for _, stroke in { quitStroke, arrowStroke, hintStroke } do
			stroke.Color = outline
		end
		redraw()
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
			-- Temple à étages : la flèche mène d'abord à la salle suivante
			local staged = payload.cells[1] ~= nil and payload.cells[1].at ~= nil
			hintLabel.Text =
				text(if staged and payload.boss == nil then "labyrinth.hint.next" else "labyrinth.hint.boss")
			redraw()
		end
	end)

	local accumulator = 0
	local placed = Vector2.zero -- dernier point du joueur dans un temple à étages
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		local inRun = player:GetAttribute("ExpeditionState") == "inExpedition"
			and player:GetAttribute("ExpeditionEnding") ~= true -- les cartes de fin prennent tout l'écran
		gui.Enabled = inRun
		if not inRun then
			if data ~= nil then
				data = nil
				big = false
				setConfirming(false)
				redraw()
			end
			quit.Visible = true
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
			for _, cell in map.cells do
				local middle, size = cell.at, cell.size
				if middle ~= nil and size ~= nil then
					-- Temple à étages : la salle où il est, sinon la dernière
					local off = root.Position - middle
					local inside = math.abs(off.X) <= size.X / 2
						and math.abs(off.Z) <= size.Z / 2
						and off.Y >= -3
						and off.Y <= size.Y
					if inside then
						placed = Vector2.new(cell.c + off.X / size.X * 0.7, cell.r - off.Z / size.Z * 0.7)
					end
					col, row = placed.X, placed.Y
				end
			end
			local at = center(col, row)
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
