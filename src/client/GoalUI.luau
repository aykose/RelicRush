--!strict

-- Bandeau d'objectif en haut de l'écran (2026-12-31), à la place de la bulle du tutoriel une fois celui-ci fini : un but, son avancement, son cadeau.
-- Le toucher mène au bon endroit. Quand tout est fini, il disparaît ; il revient seulement pour dire « ta Gangue de nuit est prête ».
-- AFFICHAGE seulement : le serveur compte et verse (GoalService), ce module lit les attributs GoalStep, GoalProgress et NightReadyAt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Format)
local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local BaseUI = require(script.Parent.BaseUI)
local ScreenFlow = require(script.Parent.ScreenFlow)

local C = BaseUI.Colors
local new = BaseUI.new

local GoalUI = {}

local player = Players.LocalPlayer

local WIDTH, HEIGHT = 340, 50
local DONE_SECONDS = 2.8 -- « Objectif réussi ! » avant l'objectif suivant
local REWARD_ICONS: { [string]: string } = { coins = "coin", dynamite = "bolt", crate = "chest", fragments = "gem" }

local function text(key: string, ...: any): string
	return Locale.get(player.LocaleId, key, ...)
end

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

function GoalUI.start()
	local gui = new("ScreenGui", {
		Name = "GoalGui",
		ResetOnSpawn = false,
		DisplayOrder = 8,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, player:WaitForChild("PlayerGui"))
	BaseUI.hideInExpedition(gui)

	-- Cadre à la taille réelle (la pile du haut lit sa hauteur), carte réduite dedans sur petit écran.
	local holder = new("Frame", {
		Name = "Goal",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local card = new("TextButton", {
		Name = "Card",
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundColor3 = C.PARCH,
		AutoButtonColor = false,
		Text = "",
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
	BaseUI.brass(card, 2)
	local scale = new("UIScale", {}, card)
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.84, 1)
		holder.Size = UDim2.fromOffset(WIDTH * scale.Scale, HEIGHT * scale.Scale)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local icon = BaseUI.icon(card, "amphora", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 7, 0.5, 0),
		Size = UDim2.fromOffset(38, 38),
	})
	local function label(y: number, height: number, size: number, color: Color3): TextLabel
		return new("TextLabel", {
			Position = UDim2.fromOffset(52, y),
			Size = UDim2.new(1, -52 - 92, 0, height),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
		}, card)
	end
	local title = label(4, 17, 15, C.SEPIA)
	local body = BaseUI.fit(label(21, 24, 19, C.TEXT), 13)
	-- Le cadeau, à droite.
	local reward = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(82, 38),
		BackgroundColor3 = C.PARCH_DARK,
	}, card)
	new("UICorner", { CornerRadius = UDim.new(0, 9) }, reward)
	local rewardIcon = BaseUI.icon(reward, "gift", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		Size = UDim2.fromOffset(22, 22),
	})
	local rewardText = BaseUI.fit(
		new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -1),
			Size = UDim2.new(1, -6, 0, 15),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextSize = 14,
			TextColor3 = C.GOLD_LIGHT,
		}, reward),
		9
	)

	local function showReward(goal: Goals.Goal)
		rewardIcon.Image = Icons.get(REWARD_ICONS[goal.reward.kind] or "gift")
		rewardText.Text = text("goal.reward." .. goal.reward.kind, Format.number(goal.reward.amount))
	end

	local action = ""
	local lastStep: number? = nil -- dernier numéro vu : il augmente = un objectif vient d'être réussi
	local doneUntil = 0
	local waiting: Goals.Goal? = nil -- réussi pendant une grande carte : on le fête quand elle se ferme

	local function refresh()
		local step = number("GoalStep")
		local progress = number("GoalProgress")
		if lastStep ~= nil and lastStep > 0 and step == lastStep + 1 then
			local passed = Goals.List[lastStep]
			-- La Gangue de nuit peut être passée sans être posée (Goal.skipAt) : rien à fêter.
			if passed.measure ~= "night" or number("NightReadyAt") > 0 then
				waiting = passed
			end
		end
		lastStep = step
		local done = waiting
		if done ~= nil and not ScreenFlow.isCovering() then
			waiting = nil
			doneUntil = os.clock() + DONE_SECONDS
			icon.Image = Icons.get("check")
			title.Text = text("goal.done")
			title.TextColor3 = C.FOREST
			body.Text = text(done.textKey, done.target)
			showReward(done)
			reward.Visible = true
			action = ""
			BaseUI.play("reward")
			scale.Scale *= 1.12 -- un seul « pop »
			TweenService:Create(
				scale,
				TweenInfo.new(0.35, Enum.EasingStyle.Back),
				{ Scale = math.clamp(gui.AbsoluteSize.X / 1100, 0.84, 1) }
			):Play()
		end
		local celebrating = os.clock() < doneUntil
		local goal = Goals.List[step]
		local readyAt = number("NightReadyAt")
		local nightReady = readyAt > 0 and Workspace:GetServerTimeNow() >= readyAt
		if not celebrating then
			title.TextColor3 = C.SEPIA
			if nightReady then
				icon.Image = Icons.get("gangue")
				title.Text = text("night.name")
				body.Text = text("night.readyBanner")
				reward.Visible = false
				action = "home"
			elseif goal ~= nil then
				icon.Image = Icons.get(goal.icon)
				title.Text = text("goal.title", step, #Goals.List)
					.. (if goal.target > 1 and goal.measure == "restored" then `   {progress} / {goal.target}` else "")
				body.Text = text(goal.textKey, goal.target)
				showReward(goal)
				reward.Visible = true
				action = goal.action
			end
			-- Sans cadeau à droite, le texte prend toute la place.
			body.Size = UDim2.new(1, if reward.Visible then -144 else -60, 0, 24)
		end
		holder.Visible = BaseUI.tutorialDone()
			and (celebrating or nightReady or goal ~= nil)
			and not ScreenFlow.isCovering() -- jamais par-dessus une grande carte
	end

	card.Activated:Connect(function()
		local panel = string.match(action, "^panel:(.+)$")
		if panel ~= nil then
			BaseUI.openPanel(panel)
		elseif action == "home" then
			Remotes.get(Remotes.Names.GoHome):FireServer()
		end
	end)

	ScreenFlow.stack(holder, -1) -- tout en haut, à la place de la bulle du tutoriel (jamais les deux) : il ne bouge pas quand un message passe dessous
	for _, name in { "GoalStep", "GoalProgress", "NightReadyAt", "TutorialStep" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	ScreenFlow.changed:Connect(refresh)
	task.spawn(function()
		while gui.Parent ~= nil do
			refresh() -- fin de « réussi », Gangue de nuit qui devient prête
			task.wait(0.5)
		end
	end)
end

return GoalUI
