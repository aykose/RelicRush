--!strict

-- Roulette d'ouverture des caisses (module 10). THÈME SELON LA CAISSE : la caisse d'Égypte garde le thème égyptien (briques dans EgyptUI), la caisse universelle (et les futures caisses
-- hors Égypte) prend le thème de base (BaseUI, mêmes fonctions). `ui` et `C` désignent le thème de la roulette en cours. Le SERVEUR a déjà tiré, posé les reliques et débité le stock : ce module ne fait que MONTRER
-- le résultat qu'il envoie (CrateResult), jamais le décider. Une seule relique : une bande de cartes défile et ralentit pour s'arrêter pile sous le repère doré, sur la vraie relique (les
-- autres cartes sont des figurants tirés au hasard selon les chances affichées de la caisse). Plusieurs reliques (ouverture par lot) : des cartes dorées face cachée se retournent une
-- à une. Toucher l'écran pendant l'animation la termine tout de suite. À la fin : nom, rareté, revenu, mention « en attente d'une vitrine » ; éclats et flash dans la couleur de la
-- rareté pour les belles prises ; boutons « en ouvrir encore » (si du stock reste) et « OK ».

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConveyorView = require(script.Parent.ConveyorView)
local BaseUI = require(script.Parent.BaseUI)
local CrateRevealUI = require(script.Parent.CrateRevealUI)
local EgyptUI = require(script.Parent.EgyptUI)
local ModelView = require(script.Parent.ModelView)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Format = require(ReplicatedStorage.Shared.Format)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local new = EgyptUI.new
local ui: any = EgyptUI -- thème de la roulette en cours (choisi dans play)
local C: any = EgyptUI.Colors
local K = BaseUI.Colors -- couleurs du kit (audit de style 2026-12-20)

local CARD_WIDTH = 380 -- largeur de la fenêtre modale
local CARD_W, CARD_H = 92, 92 -- cartes de la bande (une seule relique)
local CARD_GAP = 8
local REEL_H = 104
local REEL_CARDS = 40 -- cartes sur la bande
local LANDING_INDEX = 34 -- la vraie relique est la 34e carte
local SPIN_SECONDS = 3.6
local GRID_W, GRID_H, GRID_GAP = 60, 58, 5 -- cartes du lot
local GRID_COLUMNS = 5
local FLIP_DELAY = 0.3
local BUTTON_HEIGHT = 50
local GOOD_ORDER = 4 -- Épique et au-dessus : éclats et flash

local CrateRouletteUI = {}

local player = Players.LocalPlayer

-- Caisse « Aile au choix » : l'Aile choisie dans la fenêtre des caisses (attribut LOCAL écrit par CrateUI, jamais lu par le serveur) est renvoyée au « rouvrir » ; le serveur la revérifie.
local function crateWingChoice(crateId: string): string?
	for _, crate in Crates.List do
		if crate.id == crateId and crate.wing == Crates.ChooseWing then
			local choice = player:GetAttribute("CrateWingChoice")
			return if type(choice) == "string" then choice else nil
		end
	end
	return nil
end
local current: ScreenGui? = nil

type Entry = {
	itemId: string,
	mutationId: string?,
	placed: boolean,
	known: boolean, -- déjà possédée avant cette ouverture
}

type CardInfo = {
	name: string,
	color: Color3,
	shown: Color3, -- couleur lisible sur fond sombre (la rareté Secrète est presque noire)
	rarityName: string,
	order: number,
	income: number,
}

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

function CrateRouletteUI.close()
	if current ~= nil then
		current:Destroy()
		current = nil
	end
end

local function infoOf(itemId: string, mutationId: string?): CardInfo?
	local description = ConveyorView.describe({ itemId = itemId, mutationId = mutationId })
	local rarity = RelicInfo.getItemRarity(itemId)
	if description == nil or rarity == nil then
		return nil
	end
	return {
		name = description.name,
		color = description.color,
		shown = EgyptUI.readable(description.color),
		-- Une variante secrète se dit partout où la rareté s'affiche (résultat, lot, révélation).
		rarityName = if RelicInfo.isVariant(itemId)
			then `{description.rarityName} · {text("secret.variant")}`
			else description.rarityName,
		order = rarity.order,
		income = description.income,
	}
end

-- Lecture prudente du résultat envoyé par le serveur : entrées invalides ignorées, au plus maxBatchOpen.
local function readEntries(list: any): { Entry }
	local entries: { Entry } = {}
	if type(list) ~= "table" then
		return entries
	end
	for _, raw in list do
		if type(raw) == "table" and type(raw.itemId) == "string" and infoOf(raw.itemId, nil) ~= nil then
			table.insert(entries, {
				itemId = raw.itemId,
				mutationId = if type(raw.mutationId) == "string" then raw.mutationId else nil,
				placed = raw.placed == true,
				known = raw.known == true,
			})
			if #entries >= Crates.Rewards.maxBatchOpen then
				break
			end
		end
	end
	return entries
end

-- Figurant de la bande : une relique tirée au hasard selon les chances AFFICHÉES de la caisse (purement visuel : le vrai résultat vient du serveur).
local function fillerItem(rng: Random, crateId: string): string
	local crate = Crates.List[1]
	for _, candidate in Crates.List do
		if candidate.id == crateId then
			crate = candidate
		end
	end
	local roll = rng:NextNumber() * 100
	local chosen = "Common"
	local cumulative = 0
	for _, rarity in Relics.Rarities do
		cumulative += crate.weights[rarity.id] or 0
		if roll <= cumulative then
			chosen = rarity.id
			break
		end
	end
	local pool: { string } = {}
	for _, item in Relics.Items do
		if item.rarity == chosen and item.wing == crate.wing then
			table.insert(pool, item.id)
		end
	end
	if #pool == 0 then
		for _, item in Relics.Items do
			if item.wing == crate.wing then
				table.insert(pool, item.id)
			end
		end
	end
	return pool[rng:NextInteger(1, math.max(1, #pool))] or Relics.Items[1].id
end

-- Une carte de relique : dégradé aux couleurs de la rareté, la relique en 3D (immobile), nom. Sans modèle : la gemme.
local function relicCard(
	parent: Instance,
	itemId: string,
	info: CardInfo,
	width: number,
	height: number,
	small: boolean
): Frame
	local card = new("Frame", {
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = info.color:Lerp(Color3.new(0, 0, 0), 0.55),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
	new("UIStroke", { Color = info.shown, Thickness = 2 }, card)
	ui.vertical(card, info.color:Lerp(Color3.new(0, 0, 0), 0.25), info.color:Lerp(Color3.new(0, 0, 0), 0.7))
	local side = if small then 32 else 58
	local preview = ModelView.preview(card, itemId, info.shown, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		Size = UDim2.fromOffset(side, side),
	}, function() end)
	if preview == nil then
		ui.gem(
			card,
			if small then 22 else 34,
			UDim2.new(0.5, 0, 0, if small then 3 else 8),
			Vector2.new(0.5, 0),
			info.shown
		)
	end
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.new(1, -6, 0, if small then 24 else 30),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = if small then 10 else 13,
		TextColor3 = C.TEXT,
		TextWrapped = true,
		Text = info.name,
	}, card)
	return card
end

-- Carte face cachée (ouverture par lot) : dos doré avec un point d'interrogation.
local function cardBack(parent: Instance): Frame
	local back = new("Frame", {
		Size = UDim2.fromOffset(GRID_W, GRID_H),
		BackgroundColor3 = C.GOLD,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, back)
	new("UIStroke", { Color = C.GOLD_DARK, Thickness = 2 }, back)
	ui.vertical(back, C.GOLD_LIGHT, C.GOLD)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 32,
		TextColor3 = C.INK,
		Text = "?",
	}, back)
	return back
end

local function hexOf(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

function CrateRouletteUI.play(crateId: string, list: any)
	local entries = readEntries(list)
	if #entries == 0 then
		return
	end
	CrateRouletteUI.close()
	local crateConfig = nil
	for _, candidate in Crates.List do
		if candidate.id == crateId then
			crateConfig = candidate
		end
	end
	ui = if crateConfig ~= nil and crateConfig.theme == "egypt" then EgyptUI else BaseUI
	C = ui.Colors
	local rng = Random.new()
	local single = #entries == 1
	local infos: { CardInfo } = {}
	local best = 1
	for _, entry in entries do
		local info = infoOf(entry.itemId, entry.mutationId)
		if info ~= nil then
			table.insert(infos, info)
			if info.order > infos[best].order then
				best = #infos
			end
		end
	end
	if #infos == 0 then
		return
	end
	local bestInfo = infos[best]
	local good = bestInfo.order >= GOOD_ORDER
	local accent = if good then bestInfo.shown else C.GOLD
	local accentLight = if good then bestInfo.shown:Lerp(Color3.new(1, 1, 1), 0.5) else C.GOLD_LIGHT

	local rows = math.ceil(#infos / GRID_COLUMNS)
	local height = if single
		then 86 + REEL_H + 8 + 56 + BUTTON_HEIGHT + 40
		else 86 + rows * GRID_H + (rows - 1) * GRID_GAP + 6 + 48 + BUTTON_HEIGHT + 34
	local gui, card, fit = ui.modal("CrateRouletteGui", player:WaitForChild("PlayerGui"), {
		width = CARD_WIDTH,
		height = height,
		accent = accent,
		accentLight = accentLight,
		title = text("ui.crates.result"),
	}, if good then 0.14 else 0.07)
	current = gui

	-- Ce qui est montré en bas, une fois l'animation finie.
	local done = false
	local finishers: { () -> () } = {}
	local buttons = ui.buttonBar(card, BUTTON_HEIGHT)
	buttons.Visible = false
	local stock = player:GetAttribute("Crate_" .. crateId)
	stock = if type(stock) == "number" then stock else 0
	if stock >= 1 then
		local count = math.min(Crates.Rewards.maxBatchOpen, stock)
		ui.button(buttons, text("ui.crates.open", count), true, 1, 0.5).Activated:Connect(function()
			CrateRouletteUI.close()
			Remotes.get(Remotes.Names.CrateOpen):FireServer(crateId, count, crateWingChoice(crateId))
		end)
	end
	ui.button(buttons, text("ui.ok"), stock < 1, 2, if stock >= 1 then 0.5 else 1).Activated
		:Connect(CrateRouletteUI.close)

	-- Le bloc de résultat (rempli à la fin) et l'indice « touche pour passer ».
	local result = new("TextLabel", {
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(
			0.5,
			0,
			0,
			86 + (if single then REEL_H + 8 else rows * GRID_H + (rows - 1) * GRID_GAP + 6)
		),
		Size = UDim2.new(1, -44, 0, if single then 56 else 48),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = if single then 17 else 15,
		TextColor3 = K.SEPIA,
		TextWrapped = true,
		RichText = true,
		Text = "",
	}, card)
	local hint = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -34),
		Size = UDim2.new(1, -60, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextSize = 14,
		TextColor3 = K.INK_SOFT,
		Text = text("roulette.skip"),
	}, card)

	local function finish()
		if done then
			return
		end
		done = true
		for _, run in finishers do
			run()
		end
		hint.Visible = false
		-- Une seule relique NOUVELLE : l'écran de révélation prend le relais. Déjà possédée (2026-12-27) : pas de deuxième animation, on reste ici.
		local showCard = single and not entries[1].known
		buttons.Visible = not showCard
		-- Texte de fin.
		if single then
			local info, entry = infos[1], entries[1]
			local lines = {
				`<font color="{hexOf(info.shown)}"><b>{info.name}</b></font>`,
				`{info.rarityName}  -  {text("ui.income", Format.number(info.income))}`,
			}
			if entry.known then
				lines[2] ..= `  -  {text("relic.owned")}`
			end
			if not entry.placed then
				table.insert(lines, text("ui.crates.placedWait"))
			end
			result.Text = table.concat(lines, "\n")
			if not showCard then
				return
			end
			task.delay(0.8, function()
				if gui.Parent == nil then
					return
				end
				CrateRouletteUI.close()
				CrateRevealUI.show(crateId, {
					itemId = entry.itemId,
					name = info.name,
					color = info.shown,
					rarityName = info.rarityName,
					order = info.order,
					income = info.income,
					placed = entry.placed,
				})
			end)
		else
			local counts: { [string]: { info: CardInfo, count: number } } = {}
			local waiting = 0
			for index, info in infos do
				local slot = counts[info.rarityName]
				if slot == nil then
					slot = { info = info, count = 0 }
					counts[info.rarityName] = slot
				end
				slot.count += 1
				if not entries[index].placed then
					waiting += 1
				end
			end
			local sorted: { { info: CardInfo, count: number } } = {}
			for _, slot in counts do
				table.insert(sorted, slot)
			end
			table.sort(sorted, function(a, b)
				return a.info.order > b.info.order
			end)
			local parts: { string } = {}
			for _, slot in sorted do
				table.insert(
					parts,
					`<font color="{hexOf(slot.info.shown)}">{slot.info.rarityName} x{slot.count}</font>`
				)
			end
			local line = table.concat(parts, "  -  ")
			if waiting > 0 then
				line ..= "\n" .. text("ui.crates.waiting", waiting)
			end
			result.Text = line
		end
		if good then
			ui.sparkles(
				gui,
				card,
				fit,
				{ bestInfo.shown, bestInfo.shown:Lerp(Color3.new(1, 1, 1), 0.5), C.GOLD_LIGHT },
				22 + 4 * bestInfo.order
			)
		end
	end

	-- Toucher l'écran termine l'animation.
	local skip = new(
		"TextButton",
		{ Name = "Skip", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 },
		card
	)
	skip.Activated:Connect(function()
		if done then
			return
		end
		finish()
	end)
	table.insert(finishers, function()
		skip.Visible = false
	end)

	if single then
		-- Bande : des cartes qui défilent, la vraie relique en 34e position.
		local reel = new("Frame", {
			Name = "Reel",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 86),
			Size = UDim2.new(1, -44, 0, REEL_H),
			BackgroundColor3 = C.NIGHT,
			ClipsDescendants = true,
		}, card)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, reel)
		new("UIStroke", { Color = C.GOLD, Thickness = 2 }, reel)
		local strip = new("Frame", {
			Name = "Strip",
			Size = UDim2.fromOffset(REEL_CARDS * (CARD_W + CARD_GAP), REEL_H),
			BackgroundTransparency = 1,
		}, reel)
		local pitch = CARD_W + CARD_GAP
		local cards: { Frame } = {}
		for index = 1, REEL_CARDS do
			local landing = index == LANDING_INDEX
			local itemId = if landing then entries[1].itemId else fillerItem(rng, crateId)
			local info = if landing then infos[1] else infoOf(itemId, nil)
			if info ~= nil then
				local c = relicCard(strip, itemId, info, CARD_W, CARD_H, false)
				c.Position = UDim2.fromOffset((index - 1) * pitch, (REEL_H - CARD_H) / 2)
				cards[index] = c
			end
		end
		-- Repère doré au centre (trait et deux pointes).
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0, 3, 1, 0),
			BackgroundColor3 = C.GOLD_LIGHT,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, reel)
		for _, top in { true, false } do
			new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, if top then 0 else 1),
				Size = UDim2.fromOffset(14, 14),
				Rotation = 45,
				BackgroundColor3 = C.GOLD,
				ZIndex = 2,
			}, reel)
		end
		-- Position : la carte d'atterrissage doit finir pile au centre de la fenêtre.
		local viewport = CARD_WIDTH - 44 -- largeur locale de la fenêtre de la bande (AbsoluteSize varie pendant l'apparition de la carte)
		local startX = viewport / 2 - CARD_W / 2
		local endX = viewport / 2 - ((LANDING_INDEX - 1) * pitch + CARD_W / 2)
		strip.Position = UDim2.fromOffset(startX, 0)
		local spin = TweenService:Create(
			strip,
			TweenInfo.new(SPIN_SECONDS, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Position = UDim2.fromOffset(endX, 0) }
		)
		spin:Play()
		table.insert(finishers, function()
			spin:Cancel()
			strip.Position = UDim2.fromOffset(endX, 0)
			local landed = cards[LANDING_INDEX]
			if landed ~= nil then
				-- La carte gagnante grossit et s'entoure d'un halo de sa couleur.
				local pulse = new("UIScale", { Scale = 1 }, landed)
				TweenService
					:Create(
						pulse,
						TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{ Scale = 1.12 }
					)
					:Play()
				local halo = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = infos[1].shown,
					BackgroundTransparency = 0.55,
					ZIndex = 0,
				}, landed)
				new("UICorner", { CornerRadius = UDim.new(1, 0) }, halo)
				TweenService
					:Create(halo, TweenInfo.new(0.7), { Size = UDim2.fromScale(2.4, 2.4), BackgroundTransparency = 1 })
					:Play()
				task.delay(0.8, function()
					halo:Destroy()
				end)
			end
		end)
		task.spawn(function()
			task.wait(SPIN_SECONDS + 0.2)
			if gui.Parent ~= nil then
				finish()
			end
		end)
	else
		-- Lot : des cartes dorées face cachée qui se retournent une à une.
		local grid = new("Frame", {
			Name = "Grid",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 86),
			Size = UDim2.new(1, -44, 0, rows * GRID_H + (rows - 1) * GRID_GAP),
			BackgroundTransparency = 1,
		}, card)
		local slots: { Frame } = {}
		for index = 1, #infos do
			local column = (index - 1) % GRID_COLUMNS
			local row = (index - 1) // GRID_COLUMNS
			local rowCount = if row == rows - 1 then (#infos - row * GRID_COLUMNS) else GRID_COLUMNS
			local rowWidth = rowCount * GRID_W + (rowCount - 1) * GRID_GAP
			local slot = new("Frame", {
				Name = "Slot" .. index,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(
					0.5,
					-rowWidth / 2 + column * (GRID_W + GRID_GAP) + GRID_W / 2,
					0,
					row * (GRID_H + GRID_GAP)
				),
				Size = UDim2.fromOffset(GRID_W, GRID_H),
				BackgroundTransparency = 1,
			}, grid)
			cardBack(slot)
			slots[index] = slot
		end
		local function reveal(index: number, animated: boolean)
			local slot = slots[index]
			if slot == nil or slot:GetAttribute("Revealed") == true then
				return
			end
			slot:SetAttribute("Revealed", true)
			local function swap()
				slot:ClearAllChildren()
				local face = relicCard(slot, entries[index].itemId, infos[index], GRID_W, GRID_H, true)
				if infos[index].order >= GOOD_ORDER and animated then
					local pulse = new("UIScale", { Scale = 1 }, face)
					TweenService:Create(
						pulse,
						TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true),
						{ Scale = 1.15 }
					):Play()
				end
				return face
			end
			if not animated then
				swap()
				return
			end
			local back = slot:FindFirstChildWhichIsA("Frame")
			if back == nil then
				swap()
				return
			end
			local close = TweenService:Create(
				back,
				TweenInfo.new(0.1),
				{ Size = UDim2.fromOffset(0, GRID_H), Position = UDim2.fromOffset(GRID_W / 2, 0) }
			)
			close:Play()
			close.Completed:Wait()
			if gui.Parent == nil then
				return
			end
			local face = swap()
			face.Size = UDim2.fromOffset(0, GRID_H)
			face.Position = UDim2.fromOffset(GRID_W / 2, 0)
			TweenService:Create(
				face,
				TweenInfo.new(0.12),
				{ Size = UDim2.fromOffset(GRID_W, GRID_H), Position = UDim2.fromOffset(0, 0) }
			):Play()
		end
		table.insert(finishers, function()
			for index = 1, #infos do
				reveal(index, false)
			end
		end)
		task.spawn(function()
			task.wait(0.4)
			for index = 1, #infos do
				if gui.Parent == nil or done then
					return
				end
				reveal(index, true)
				task.wait(FLIP_DELAY)
			end
			task.wait(0.2)
			if gui.Parent ~= nil then
				finish()
			end
		end)
	end
end

function CrateRouletteUI.start()
	Remotes.get(Remotes.Names.CrateResult).OnClientEvent:Connect(function(crateId: any, list: any)
		if type(crateId) == "string" then
			CrateRouletteUI.play(crateId, list)
		end
	end)
end

return CrateRouletteUI
