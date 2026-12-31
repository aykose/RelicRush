--!strict

-- Socle de la Gangue de nuit, dans SON musée, près de l'entrée (Config/Night). Vide : une invite « Poser » ; posée : elle luit et montre le temps qui
-- reste ; prête : elle brille et s'ouvre. À la toute première pose, une carte « À demain ! » dit ce qui attend le joueur.
-- AFFICHAGE et intention (NightAction) : le serveur décide de tout (NightService). Dessiné pour son propriétaire seulement (performance mobile).

local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Night = require(ReplicatedStorage.Shared.Config.Night)
local NightRules = require(ReplicatedStorage.Shared.NightRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local C = BaseUI.Colors
local new = BaseUI.new

local WOOD = Color3.fromRGB(84, 52, 30)
local BRASS = Color3.fromRGB(214, 168, 72)
local VELVET = Color3.fromRGB(58, 40, 120)
local ROCK = { Color3.fromRGB(104, 84, 190), Color3.fromRGB(84, 66, 164), Color3.fromRGB(128, 106, 214) }
local GLOW = Color3.fromRGB(150, 225, 255)
local TOP = 2.6 -- dessus du socle au-dessus du sol

local NightView = {}

local player = Players.LocalPlayer

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function readyAt(): number?
	local value = player:GetAttribute("NightReadyAt")
	return if type(value) == "number" then value else nil
end

local function myFloor(): BasePart?
	local museums = Workspace:FindFirstChild("Museums")
	for _, museum in if museums ~= nil then museums:GetChildren() else {} do
		if museum:GetAttribute("OwnerUserId") == player.UserId then
			local floor = museum:FindFirstChild("Floor")
			return if floor ~= nil and floor:IsA("BasePart") then floor else nil
		end
	end
	return nil
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local base = { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	for key, value in props do
		base[key] = value
	end
	return new("Part", base, parent)
end

type Stand = {
	floor: BasePart,
	model: Model,
	rock: Model,
	core: BasePart,
	light: PointLight,
	sparkle: ParticleEmitter,
	prompt: ProximityPrompt,
	title: TextLabel,
	detail: TextLabel,
}

local function build(floor: BasePart): Stand
	local model = new("Model", { Name = "NightStand" })
	local base = floor.CFrame * CFrame.new(Night.stand + Vector3.new(0, floor.Size.Y / 2, 0))
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- l'axe d'un cylindre est X
	local function disc(y: number, height: number, width: number, material: Enum.Material, color: Color3): BasePart
		return part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, width, width),
			CFrame = base * CFrame.new(0, y, 0) * upright,
			Material = material,
			Color = color,
		}, model)
	end
	disc(0.2, 0.4, 5.4, Enum.Material.Metal, BRASS)
	disc(1.3, 1.8, 4, Enum.Material.Wood, WOOD).CanCollide = true
	disc(2.3, 0.3, 4.8, Enum.Material.Metal, BRASS)
	disc(2.5, 0.3, 4.3, Enum.Material.Fabric, VELVET)

	local rock = new("Model", { Name = "Rock" }, model)
	local center = base * CFrame.new(0, TOP + 1.2, 0)
	local core = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 2.6,
		CFrame = center,
		Material = Enum.Material.SmoothPlastic,
		Color = ROCK[1],
	}, rock)
	for index = 1, 5 do
		local angle = index / 5 * math.pi * 2
		part({
			Size = Vector3.one * (1.1 + index % 3 * 0.2),
			CFrame = center
				* CFrame.new(math.cos(angle) * 0.85, (index % 2) * 0.6 - 0.2, math.sin(angle) * 0.85)
				* CFrame.Angles(index, index * 2, index * 3),
			Material = Enum.Material.SmoothPlastic,
			Color = ROCK[1 + index % 3],
		}, rock)
		part({
			Size = Vector3.new(0.35, 1.5, 0.35),
			CFrame = center * CFrame.Angles(0, angle + 0.6, 0) * CFrame.new(0, 0.6, 1.3) * CFrame.Angles(0.5, 0.8, 0), -- cristaux qui sortent de la roche
			Material = Enum.Material.Neon,
			Color = GLOW,
		}, rock)
	end
	local light = new("PointLight", { Color = GLOW, Range = 14, Brightness = 1.2, Shadows = false }, core)
	local sparkle = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(GLOW),
		LightEmission = 0.8,
		Size = NumberSequence.new(0.4, 0),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(1, 2.5),
		SpreadAngle = Vector2.new(70, 70),
		Rate = 3,
	}, core)

	-- À hauteur des yeux : Roblox cache une invite dont le point d'attache sort de l'écran.
	local eye = part({ Size = Vector3.one * 0.2, CFrame = base * CFrame.new(0, 4, 0), Transparency = 1 }, model)
	local prompt = new("ProximityPrompt", {
		Style = Enum.ProximityPromptStyle.Custom, -- dessinée par DigPromptUI
		HoldDuration = 0.3,
		MaxActivationDistance = 11,
		RequiresLineOfSight = false,
		Enabled = false,
	}, eye)
	prompt.Triggered:Connect(function()
		Remotes.get(Remotes.Names.NightAction):FireServer()
	end)

	local sign = part({ Size = Vector3.one * 0.2, CFrame = base * CFrame.new(0, 8.4, 0), Transparency = 1 }, model)
	local board = new("BillboardGui", { Size = UDim2.fromScale(9, 2.5), LightInfluence = 0, MaxDistance = 75 }, sign)
	local plate = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = VELVET,
		BackgroundTransparency = 0.1,
	}, board)
	new("UICorner", { CornerRadius = UDim.new(0.25, 0) }, plate)
	new("UIStroke", { Color = C.GOLD, Thickness = 2 }, plate)
	local function line(y: number, height: number, color: Color3): TextLabel
		return new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.9, height),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = color,
			TextStrokeColor3 = C.OUTLINE,
			TextStrokeTransparency = 0.3,
		}, plate)
	end
	local title = line(0.08, 0.36, C.GOLD_LIGHT)
	title.Text = text("night.name")
	local detail = line(0.46, 0.44, C.TEXT)
	model.Parent = Workspace
	return {
		floor = floor,
		model = model,
		rock = rock,
		core = core,
		light = light,
		sparkle = sparkle,
		prompt = prompt,
		title = title,
		detail = detail,
	}
end

local function countdown(at: number, now: number): string
	local hours, minutes = NightRules.timeLeft(at, now)
	return if hours > 0 then text("night.hours", hours, minutes) else text("night.minutes", minutes)
end

local function paint(stand: Stand, at: number, now: number)
	local empty = at == 0
	local ready = not empty and now >= at
	stand.rock.Parent = if empty then nil else stand.model
	stand.light.Brightness = if ready then 4 else 1.2
	stand.sparkle.Rate = if ready then 22 else 3
	stand.detail.Text = if empty
		then text("night.empty", Night.hours)
		elseif ready then text("night.ready")
		else countdown(at, now)
	stand.detail.TextColor3 = if ready then C.FOREST else C.TEXT
	local label = if ready then "night.open" else "night.place"
	if stand.prompt:GetAttribute("NightPrompt") ~= label then
		stand.prompt.Enabled = false -- une invite déjà affichée garde son ancien texte : on la refait
		stand.prompt:SetAttribute("NightPrompt", label)
	else
		stand.prompt.Enabled = empty or ready
	end
end

-- Carte « À demain ! », une seule fois par compte : la Gangue de nuit, et la caisse gratuite du jour 2 (elle existait, personne ne le savait).
local function buildCard(): (GuiObject, (boolean) -> ())
	local gui = new("ScreenGui", {
		Name = "NightGui",
		ResetOnSpawn = false,
		DisplayOrder = 17,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)
	local dim = new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.BACKDROP,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
	}, gui)
	local _, content, closeButton = ClassicUI.window(dim, {
		width = 480,
		height = 336,
		title = text("night.tomorrow"),
		icon = "clock",
	})
	local function line(parent: Instance, y: number, size: number, color: Color3, value: string)
		BaseUI.fit(
			new("TextLabel", {
				Position = UDim2.fromOffset(8, y),
				Size = UDim2.new(1, -16, 0, size + 6),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = size,
				TextColor3 = color,
				Text = value,
				ZIndex = 5,
			}, parent),
			12
		)
	end
	line(content, 6, 20, C.INK_SOFT, text("night.body"))
	local cards: { Frame } = {}
	local function tile(icon: string, title: string, detail: string, special: boolean)
		local card = ClassicUI.card(content, if special then VELVET else ClassicUI.Theme.card, special)
		card.Size = UDim2.fromOffset(200, 156)
		BaseUI.icon(card, icon, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.fromOffset(78, 78),
			ZIndex = 5,
		})
		line(card, 92, 20, C.TEXT, title)
		line(card, 122, 17, C.SEPIA, detail)
		table.insert(cards, card)
	end
	tile("gangue", text("night.gift"), text("night.when", Night.hours), true)
	tile("chest", text("night.crate"), text("night.crateHow"), false)
	local ok = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(230, 50),
		Font = Enum.Font.FredokaOne,
		TextSize = 24,
		Text = text("night.ok"),
	}, content)
	BaseUI.skinButton(ok, "vert")
	local function close()
		dim.Visible = false
	end
	ok.Activated:Connect(close)
	closeButton.Activated:Connect(close)
	-- La caisse n'est promise que si elle est encore devant le joueur.
	return dim,
		function(withCrate: boolean)
			cards[2].Visible = withCrate
			cards[1].Position = UDim2.new(0.5, if withCrate then -208 else -100, 0, 38)
			cards[2].Position = UDim2.new(0.5, 8, 0, 38)
		end
end

-- Fenêtre de Roblox « activer les notifications », après la pose. Roblox décide s'il la montre (13 ans et plus, une fois par 30 jours).
local function askNotifications()
	if next(Night.notifications) == nil then
		return
	end
	local ok, can = pcall(function()
		return ExperienceNotificationService:CanPromptOptInAsync()
	end)
	if not ok or not can then
		return
	end
	ScreenFlow.show("notifications", function(done)
		ExperienceNotificationService.OptInPromptClosed:Once(function()
			Remotes.get(Remotes.Names.NightAction):FireServer("notify")
			done()
		end)
		if not pcall(ExperienceNotificationService.PromptOptIn, ExperienceNotificationService) then
			done()
		end
	end, { priority = ScreenFlow.Priority.welcome, cover = true })
end

function NightView.start()
	if not Settings.Features.pit then
		return
	end
	local dim, arrange = buildCard()
	local stand: Stand? = nil
	local function update()
		local at = readyAt()
		local floor = myFloor()
		if stand ~= nil and (at == nil or stand.floor ~= floor) then
			stand.model:Destroy()
			stand = nil
		end
		if at == nil or floor == nil then
			return
		end
		local current = stand or build(floor)
		stand = current
		paint(current, at, Workspace:GetServerTimeNow())
	end
	local last = readyAt()
	player:GetAttributeChangedSignal("NightReadyAt"):Connect(function()
		local at = readyAt()
		if last == 0 and at ~= nil and at > 0 then
			BaseUI.play("reward")
			if player:GetAttribute("NightOpened") == 0 then
				local daily = player:GetAttribute("DailyNext")
				arrange(type(daily) == "number" and daily <= 2)
				ScreenFlow.show("night", function(done)
					dim.Visible = true
					ScreenFlow.untilHidden(dim, done)
				end, { priority = ScreenFlow.Priority.welcome, cover = true })
			end
			task.spawn(askNotifications) -- passe après la carte (ScreenFlow)
		end
		last = at
		update()
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(update)
			if not ok then
				warn("[NightView] " .. tostring(err))
			end
			task.wait(0.5)
		end
	end)
	-- La Gangue posée respire doucement.
	RunService.RenderStepped:Connect(function()
		if stand ~= nil and stand.rock.Parent ~= nil then
			stand.light.Range = 14 + math.sin(os.clock() * 2) * 3
		end
	end)
end

return NightView
