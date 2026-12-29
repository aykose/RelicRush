--!strict

-- FILM DE MINUIT (Nouvel An 2027) : lecteur. Même heure pour tout le serveur (NewYear.Shows + filmDelay), ou à la demande (« Revoir le film »).
-- Montage : Config/Film et FilmRules ; décors : FilmSets, FilmEye. Affichage seulement : le serveur ne sait rien du film, il ferme juste les Tombeaux
-- avant et lance le bonus après. Tout ce qui est changé (caméra, lumière, écrans, contrôles) est rendu à la fin, même si on passe le film.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Film = require(ReplicatedStorage.Shared.Config.Film)
local FilmEye = require(script.Parent.FilmEye)
local FilmKit = require(script.Parent.FilmKit)
local FilmRules = require(ReplicatedStorage.Shared.FilmRules)
local FilmSets = require(script.Parent.FilmSets)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Music = require(script.Parent.Music)
local NewYear = require(ReplicatedStorage.Shared.Config.NewYear)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)

local NewYearFilm = {}

local STEP = "NewYearFilm"
local PREPARE_SECONDS = 75 -- décors construits à l'avance
local TITLE_HEIGHT = 0.25 -- taille des grands titres, part de la hauteur (au-delà de 100 px, seul UIScale agrandit les lettres)
local BARS = 0.105 -- bandes noires, part de la hauteur

local new = BaseUI.new
local player = Players.LocalPlayer

local builders: { [string]: (boolean) -> FilmKit.FilmSet } = {
	gallery = FilmSets.gallery,
	egypt = FilmSets.egypt,
	trade = FilmSets.trade,
	door = FilmSets.door,
	vortex = FilmSets.vortex,
	eye = FilmEye.build,
}
local sets: { [string]: FilmKit.FilmSet } = {}
local preparing, ready = false, false
local replaying = false -- la boucle de `start` ne range pas les décors pendant ce temps
local stop: (() -> ())? = nil
local music: AudioPlayer? = nil

local function text(key: string): string
	return Locale.get(player.LocaleId, key)
end

-- Lettres écartées, comme au générique d'un film.
local function spaced(value: string): string
	local letters = {}
	for _, code in utf8.codes(value) do
		table.insert(letters, utf8.char(code))
	end
	return table.concat(letters, "\u{200A}")
end

-- Le joueur retrouve son personnage de dos, pas le dernier angle du film.
local function behindPlayer(camera: Camera)
	local character = player.Character
	if character ~= nil then
		local pivot = character:GetPivot()
		local head = pivot.Position + Vector3.new(0, 2, 0)
		camera.CFrame = CFrame.lookAt(head - pivot.LookVector * 14 + Vector3.new(0, 5, 0), head)
	end
end

local function clearSets()
	for _, set in sets do
		set.folder:Destroy()
	end
	table.clear(sets)
	if music ~= nil then
		music:Destroy()
		music = nil
	end
	ready = false
end

-- Musique du film, créée avec les décors : elle a une minute pour se charger, donc aucun trou au lancement.
local function filmMusic(): AudioPlayer
	if music ~= nil then
		return music
	end
	local audio = Instance.new("AudioPlayer")
	audio.Name = "FilmMusic"
	audio.Asset = Film.music
	audio.Volume = 0 -- monte peu à peu dans la boucle du film
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = audio
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = output
	wire.Parent = audio
	audio.Parent = SoundService
	music = audio
	return audio
end

-- Construit tous les décors, un par image, pour ne pas figer le jeu.
local function prepare()
	if ready or preparing then
		while preparing do
			task.wait(0.1)
		end
		return
	end
	preparing = true
	local lite = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	filmMusic()
	FilmKit.loadRelics(FilmSets.Relics)
	for _, sound in { "boom", "cheer", "fireworks" } do
		BaseUI.loadSound(sound) -- prêts à l'instant de minuit
	end
	for name, build in builders do
		local ok, result = pcall(build, lite)
		if ok then
			sets[name] = result
		else
			warn(`[NewYearFilm] décor {name} : {result}`)
		end
		task.wait(0.15)
	end
	task.spawn(function()
		local folders: { Instance } = {}
		for _, set in sets do
			table.insert(folders, set.folder)
		end
		pcall(function()
			ContentProvider:PreloadAsync(folders)
		end)
	end)
	preparing, ready = false, true
end

-- Vol au-dessus du vrai Grand Hall, dans les feux d'artifice, puis plongée dans le Gouffre.
local function hallView(t: number): FilmKit.View
	local around = math.rad(35 + t * 17)
	local dive = FilmRules.ramp(t, 6.4, 9)
	local radius = 165 - 75 * FilmRules.ramp(t, 0, 6.6)
	local high = 178 - 96 * FilmRules.ramp(t, 0, 6.8)
	local eye = Vector3.new(math.cos(around) * radius, high, math.sin(around) * radius)
	local look = Vector3.new(0, 66, 0)
	local over = Vector3.new(6 * math.cos(around), 90 - 84 * dive, 6 * math.sin(around))
	return {
		frame = CFrame.lookAt(eye:Lerp(over, dive), look:Lerp(Vector3.new(0, -60, 0), dive)),
		fov = 62 + 22 * dive,
	}
end

-- ÉCRAN ---------------------------------------------------------------------------------------------------------------------------
local function buildScreen(): (ScreenGui, (number) -> ())
	local gui = new("ScreenGui", {
		Name = "FilmGui",
		ResetOnSpawn = false,
		DisplayOrder = 1000,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	-- Prend tous les clics : on ne joue pas sans voir.
	new("TextButton", {
		Name = "Shield",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Modal = true,
	}, gui)
	-- Bords assombris.
	for _, side in { { 0, 0 }, { 180, 1 } } do
		local edge = new("Frame", {
			AnchorPoint = Vector2.new(side[2], 0),
			Position = UDim2.fromScale(side[2], 0),
			Size = UDim2.fromScale(0.28, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
		}, gui)
		new("UIGradient", { Rotation = side[1], Transparency = NumberSequence.new(0.35, 1) }, edge)
	end
	local black = new("Frame", {
		Name = "Black",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, gui)
	local bars = {}
	for _, y in { 0, 1 } do
		table.insert(
			bars,
			new("Frame", {
				AnchorPoint = Vector2.new(0, y),
				Position = UDim2.fromScale(0, y),
				Size = UDim2.fromScale(1, 0),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				ZIndex = 3,
			}, gui)
		)
	end
	-- Ombre douce derrière les textes : lisibles sur toutes les images.
	local function shade(y: number, width: number, height: number): ImageLabel
		return new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(width, height),
			BackgroundTransparency = 1,
			Image = FilmKit.GLOW,
			ImageColor3 = Color3.new(0, 0, 0),
			ImageTransparency = 1,
			ZIndex = 4,
		}, gui)
	end
	local titleShade, lineShade = shade(0.5, 0.9, 0.8), shade(0.8, 1.1, 0.36)
	local serif = Font.fromEnum(Enum.Font.Garamond)
	local function label(
		name: string,
		y: number,
		height: number,
		width: number,
		bold: boolean
	): (TextLabel, UIGradient, UIScale)
		local item = new("TextLabel", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(width, height),
			BackgroundTransparency = 1,
			FontFace = Font.new(serif.Family, if bold then Enum.FontWeight.Bold else Enum.FontWeight.Regular),
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextTransparency = 1,
			Text = "",
			ZIndex = 4,
		}, gui)
		local shine = new("UIGradient", { Rotation = 12 }, item)
		return item, shine, new("UIScale", {}, item)
	end
	local title, titleShine, titleScale = label("Title", 0.43, 0.1, 0.1, false)
	title.TextScaled = false
	title.TextSize = 100
	title.TextWrapped = false
	local sub, subShine = label("Sub", 0.645, 0.07, 0.8, true)
	local line, lineShine, lineScale = label("Line", 0.8, 0.082, 0.88, true)
	local rule = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.585),
		Size = UDim2.fromOffset(0, 2),
		BackgroundColor3 = FilmKit.GOLD,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, gui)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
	local white = new("Frame", {
		Name = "White",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 246, 224),
		BorderSizePixel = 0,
		ZIndex = 5,
	}, gui)

	-- Or avec un reflet qui traverse le texte.
	local function sweep(gradient: UIGradient, x: number, gold: boolean)
		local base = if gold then Color3.fromRGB(236, 178, 74) else Color3.fromRGB(240, 226, 200)
		local at = math.clamp(x, 0.02, 0.98)
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, base),
			ColorSequenceKeypoint.new(math.max(0.01, at - 0.12), base),
			ColorSequenceKeypoint.new(at, Color3.fromRGB(255, 252, 235)),
			ColorSequenceKeypoint.new(math.min(0.99, at + 0.12), base),
			ColorSequenceKeypoint.new(1, base),
		})
	end
	-- Largeur de chaque grand titre à 100 px, mesurée UNE seule fois. La relire à chaque image (TextBounds) faisait sauter le texte :
	-- elle dépend de l'échelle qu'elle sert à calculer.
	local widths: { [string]: number } = {}
	for _, caption in Film.Captions do
		if caption.kind == "date" then
			task.spawn(function()
				local words = spaced(text(caption.title))
				local ok, bounds = pcall(function()
					local params = Instance.new("GetTextBoundsParams")
					params.Text, params.Font, params.Size, params.Width = words, title.FontFace, 100, 1e5
					return TextService:GetTextBoundsAsync(params)
				end)
				widths[words] = if ok then bounds.X else nil
			end)
		end
	end
	local flash = not GuiService.ReducedMotionEnabled
	local function draw(t: number)
		black.BackgroundTransparency = 1 - FilmRules.black(t)
		white.BackgroundTransparency = 1 - FilmRules.white(t) * (if flash then 1 else 0.3)
		local bar = BARS * FilmRules.ramp(t, 0.2, 1.4) * (1 - FilmRules.ramp(t, Film.duration - 1, Film.duration))
		for _, item in bars do
			item.Size = UDim2.fromScale(1, bar)
		end
		local caption, alpha = FilmRules.captionAt(t)
		local big = caption ~= nil and caption.kind == "date"
		title.TextTransparency = if big then 1 - alpha else 1
		sub.TextTransparency = 1
		rule.Visible = false
		titleShade.ImageTransparency = if big then 1 - 0.4 * alpha else 1
		lineShade.ImageTransparency = if caption ~= nil and not big then 1 - 0.8 * alpha else 1
		line.TextTransparency = if caption ~= nil and not big then 1 - alpha else 1
		if caption == nil then
			return
		end
		local age = t - caption.from
		if big then
			title.Text = spaced(text(caption.title))
			-- Taille fixe : le texte apparaît en fondu, seul le reflet bouge.
			local wide = widths[title.Text] or (utf8.len(title.Text) or 1) * 50 -- estimation tant que la mesure n'est pas arrivée
			title.Size = UDim2.fromOffset(wide, 110) -- le reflet balaie la largeur du mot
			titleScale.Scale = math.min(gui.AbsoluteSize.Y * TITLE_HEIGHT / 100, gui.AbsoluteSize.X * 0.84 / wide)
			sweep(titleShine, age * 0.75 - 0.1, true)
			local subKey = caption.sub
			if subKey ~= nil then
				sub.Text = spaced(text(subKey))
				sub.TextTransparency = 1 - math.min(alpha, FilmRules.ramp(age, 0.45, 1.1))
				sweep(subShine, age * 0.6 - 0.5, false)
				rule.Visible = true
				rule.BackgroundTransparency = 1 - alpha
				rule.Size = UDim2.new(0.5 * FilmRules.ramp(age, 0.15, 0.9), 0, 0, 2)
			end
		else
			line.Text = text(caption.title)
			lineScale.Scale = if caption.kind == "whisper" then 1.12 else 1
			sweep(lineShine, age * 0.4 - 0.1, false)
		end
	end
	return gui, draw
end

-- SON -----------------------------------------------------------------------------------------------------------------------------
local function playCue(cue: Film.Cue)
	local sound = Instance.new("Sound")
	sound.SoundId = cue.id
	sound.Volume = cue.volume
	sound.PlaybackSpeed = cue.speed
	sound.Parent = SoundService
	sound:Play()
	task.delay((cue.seconds or 8) - 0.6, function()
		game:GetService("TweenService"):Create(sound, TweenInfo.new(0.6), { Volume = 0 }):Play()
		task.wait(0.7)
		sound:Destroy()
	end)
end

-- Personne ne bouge pendant le film. Les contrôles de Roblox ne sont plus toujours un PlayerModule accessible : on fige donc le
-- personnage, sur place et seulement chez ce joueur. Rend de quoi le libérer.
local function freeze(): () -> ()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") or root.Anchored then
		return function() end
	end
	root.Anchored = true
	return function()
		root.Anchored = false
	end
end

-- L'écran du jeu va doucement au noir, puis le film prend la suite. Rend de quoi enlever ce voile.
local function veil(): () -> ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FilmVeil"
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999 -- juste sous FilmGui
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 1
	black.BorderSizePixel = 0
	black.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local fade = TweenInfo.new(Film.Blend.veil, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	game:GetService("TweenService"):Create(black, fade, { BackgroundTransparency = 0 }):Play()
	task.wait(Film.Blend.veil)
	return function()
		gui:Destroy()
	end
end

-- LECTURE -------------------------------------------------------------------------------------------------------------------------
-- `clock` rend le temps du film. Rend la main à la fin.
local function run(liveClock: () -> number, unveil: () -> ())
	if stop ~= nil then
		unveil()
		return
	end
	local function clock(): number
		-- Studio seulement : l'attribut « FilmTime » de Workspace fige le film sur une image, pour régler un plan.
		local frozen = if RunService:IsStudio() then Workspace:GetAttribute("FilmTime") else nil
		return if type(frozen) == "number" then frozen else liveClock()
	end
	local camera = Workspace.CurrentCamera
	local gui, draw = buildScreen()
	draw(clock())
	unveil()

	-- Tout ce qu'il faudra rendre.
	local undo: { () -> () } = {}
	local function set(object: any, property: string, value: any)
		local before = object[property]
		object[property] = value
		table.insert(undo, function()
			object[property] = before
		end)
	end
	table.insert(undo, function()
		behindPlayer(camera) -- après le retour en « Custom » (les annulations se font à l'envers)
	end)
	set(camera, "FieldOfView", camera.FieldOfView)
	set(camera, "CameraType", Enum.CameraType.Scriptable)
	-- Toute l'interface du jeu est cachée, même celle qui s'allume ou se crée pendant le film (tutoriel, cadeaux, annonces).
	local playerGui = player:WaitForChild("PlayerGui")
	local hidden: { [ScreenGui]: boolean } = {}
	local links: { RBXScriptConnection } = {}
	local function hide(other: Instance)
		if not other:IsA("ScreenGui") or other == gui then
			return
		end
		local function check()
			if other.Enabled then
				hidden[other] = true
				other.Enabled = false
			end
		end
		check()
		table.insert(links, other:GetPropertyChangedSignal("Enabled"):Connect(check))
	end
	for _, other in playerGui:GetChildren() do
		hide(other)
	end
	table.insert(links, playerGui.ChildAdded:Connect(hide))
	table.insert(undo, function()
		for _, link in links do
			link:Disconnect()
		end
		for other in hidden do
			other.Enabled = true
		end
	end)
	set(ProximityPromptService, "Enabled", false)
	for _, kind in Enum.CoreGuiType:GetEnumItems() do
		if kind ~= Enum.CoreGuiType.All and StarterGui:GetCoreGuiEnabled(kind) then
			StarterGui:SetCoreGuiEnabled(kind, false)
			table.insert(undo, function()
				StarterGui:SetCoreGuiEnabled(kind, true)
			end)
		end
	end
	table.insert(undo, freeze())
	set(GuiService, "TouchControlsEnabled", false)
	Music.duck(true, 1.5)
	table.insert(undo, function()
		Music.duck(false, Film.Blend.gameBack)
	end)
	table.insert(undo, function()
		player:SetAttribute("Film", nil)
	end)
	-- Lumière : les réglages du jeu sont gardés, les effets du film les remplacent sur le plateau.
	local rest: { [string]: any } = {}
	for _, set_ in sets do
		for property in set_.look do
			rest[property] = (Lighting :: any)[property]
		end
	end
	local effects: { PostEffect } = {}
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("PostEffect") and effect.Enabled then
			table.insert(effects, effect)
		end
	end
	local bloom = new("BloomEffect", { Intensity = 0.4, Size = 32, Threshold = 1.4, Enabled = false }, Lighting)
	local grade = new("ColorCorrectionEffect", {
		Contrast = 0.08,
		Saturation = -0.06,
		TintColor = Color3.fromRGB(255, 247, 236),
		Enabled = false,
	}, Lighting)
	local depth =
		new("DepthOfFieldEffect", { FarIntensity = 0, NearIntensity = 0, InFocusRadius = 9, Enabled = false }, Lighting)
	local rays = new("SunRaysEffect", { Intensity = 0.16, Spread = 0.7, Enabled = false }, Lighting)
	-- Plateau en extérieur : ciel d'origine de Roblox et brume. Le ciel du jeu attend de côté, il revient à la fin.
	local gameSky = Lighting:FindFirstChildOfClass("Sky")
	local gameAir = Lighting:FindFirstChildOfClass("Atmosphere")
	local airRest: { [string]: any } = {}
	local filmSky = new("Sky", { Name = "FilmSky", StarCount = 0, SunAngularSize = 15 }, nil)
	local function setAir(air: { [string]: any }?)
		if gameSky ~= nil then
			gameSky.Parent = if air ~= nil then nil else Lighting
		end
		filmSky.Parent = if air ~= nil then Lighting else nil
		rays.Enabled = air ~= nil
		if gameAir ~= nil then
			for property, value in airRest do
				(gameAir :: any)[property] = value
			end
			table.clear(airRest)
			for property, value in air or {} do
				airRest[property] = (gameAir :: any)[property];
				(gameAir :: any)[property] = value
			end
		end
	end
	local place = ""
	local function goTo(name: string)
		if place == name then
			return
		end
		place = name
		local stage = name ~= "hall"
		player:SetAttribute("Film", if stage then "stage" else "hall")
		for property, value in rest do
			(Lighting :: any)[property] = value
		end
		local current = sets[name]
		if current ~= nil then
			for property, value in current.look do
				(Lighting :: any)[property] = value
			end
		end
		setAir(if current ~= nil then current.air else nil)
		for _, effect in effects do
			effect.Enabled = not stage
		end
		bloom.Enabled, grade.Enabled, depth.Enabled = stage, stage, stage
	end
	table.insert(undo, function()
		goTo("hall")
		for _, effect in { bloom, grade, depth, rays, filmSky } :: { Instance } do
			effect:Destroy()
		end
	end)

	local audio = filmMusic()
	local opened = os.clock()
	local cueIndex = 1
	while Film.Cues[cueIndex] ~= nil and Film.Cues[cueIndex].at < clock() - 0.3 do
		cueIndex += 1
	end
	local done = Instance.new("BindableEvent")
	local finished = false
	stop = function()
		finished = true
		done:Fire()
	end

	local calm = GuiService.ReducedMotionEnabled
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, function()
		local t = math.max(0, clock())
		if t >= Film.duration then
			if stop ~= nil then
				stop()
			end
			return
		end
		if audio.IsReady and not audio.IsPlaying and t < 80 then
			audio.TimePosition = t
			audio:Play()
		elseif audio.IsPlaying and math.abs(audio.TimePosition - t) > 0.25 then
			audio.TimePosition = t -- resté en arrière (chargement, image figée)
		end
		audio.Volume = Film.musicVolume * math.clamp((os.clock() - opened) / Film.Blend.musicIn, 0, 1) ^ 1.5
		while Film.Cues[cueIndex] ~= nil and Film.Cues[cueIndex].at <= t do
			playCue(Film.Cues[cueIndex])
			cueIndex += 1
		end
		draw(t)
		-- À la toute fin, le jeu réapparaît sous le noir.
		local shot, u = FilmRules.shotAt(t)
		local name = if t > Film.duration - 1.2 or sets[shot.set] == nil then "hall" else shot.set
		goTo(name)
		local view: FilmKit.View
		if t > Film.duration - 1.2 then
			if camera.CameraType ~= Enum.CameraType.Custom then
				behindPlayer(camera)
				camera.CameraType = Enum.CameraType.Custom
			end
			return
		elseif name == "hall" then
			view = hallView(math.min(t, 9))
		else
			view = sets[name].view(shot.id, u, t)
		end
		local shake = if calm then 0 else FilmRules.shake(t)
		-- Caméra tenue à la main, plus les coups.
		local sway = CFrame.Angles(
			math.noise(t * 0.45, 1) * 0.012 + math.noise(t * 14, 5) * 0.035 * shake,
			math.noise(t * 0.4, 2) * 0.014 + math.noise(t * 13, 6) * 0.035 * shake,
			math.noise(t * 0.3, 3) * 0.008 + math.noise(t * 12, 7) * 0.03 * shake
		)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = view.frame * (if calm then CFrame.identity else sway)
		-- Écran étroit : on élargit pour garder le cadre.
		local ratio = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		camera.FieldOfView = math.clamp(view.fov * math.clamp(1.7 / ratio, 1, 1.5), 20, 100)
		if view.sun ~= nil then
			Lighting.Brightness = view.sun
		end
		depth.FocusDistance = view.focus or 40
		depth.FarIntensity = view.blur or 0
		bloom.Intensity = 0.4 + 0.5 * math.min(1, shake)
	end)
	if not finished then
		done.Event:Wait()
	end
	RunService:UnbindFromRenderStep(STEP)
	audio:Stop()
	for index = #undo, 1, -1 do
		local ok, problem = pcall(undo[index])
		if not ok then
			warn(`[NewYearFilm] {problem}`)
		end
	end
	gui:Destroy()
	stop = nil
	clearSets()
end

function NewYearFilm.isPlaying(): boolean
	return stop ~= nil
end

-- « Revoir le film ».
function NewYearFilm.replay()
	if stop ~= nil or preparing or replaying or player:GetAttribute("ExpeditionState") == "inExpedition" then
		return
	end
	replaying = true
	prepare()
	local unveil = veil()
	local start = os.clock()
	run(function()
		return os.clock() - start
	end, unveil)
	replaying = false
end

function NewYearFilm.start()
	task.spawn(function()
		local played = 0
		local quiet = false
		while true do
			local now = EventClock.now()
			local show = NewYearRules.showAt(now)
			if show == nil then
				played = 0 -- Studio : l'heure peut revenir avant minuit, le film rejoue
			end
			-- La musique du jeu s'éteint pendant le décompte ; elle revient si le film ne se joue pas (Fouille).
			local since = if show ~= nil then now - show else math.huge
			local before = NewYear.filmDelay - since -- secondes avant le film
			local hush = NewYearRules.nextShow(now, 10) ~= nil
				or since < Film.Blend.partyQuiet
				or (before < Film.Blend.surpriseOut and before > -1)
			if hush ~= quiet then
				quiet = hush
				local out = if show == nil then Film.Blend.gameOut else Film.Blend.surpriseOut - 0.5
				Music.duck(hush, if hush then out else Film.Blend.gameBack)
			end
			if NewYearRules.nextShow(now, PREPARE_SECONDS) ~= nil then
				if not ready and stop == nil then
					prepare()
				end
			elseif show ~= nil and show ~= played then
				local begins = show + NewYear.filmDelay
				if now >= begins + Film.joinBefore then
					played = show -- arrivé trop tard : bouton « Revoir »
				elseif
					now >= begins - Film.Blend.veil
					and stop == nil
					and player:GetAttribute("ExpeditionState") ~= "inExpedition"
				then
					played = show
					prepare()
					run(function()
						return EventClock.now() - begins
					end, veil())
				end
			elseif ready and stop == nil and show == nil and not replaying then
				clearSets()
			end
			task.wait(0.1)
		end
	end)
end

return NewYearFilm
