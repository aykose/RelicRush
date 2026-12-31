--!strict

-- Invites des Fouilles (2026-12-27) : entrer par la porte du Tombeau, ramasser un morceau, ouvrir un coffre ; et « Échanger » près d'un joueur. Le même bouton que Pouvoir et Esquive (couleurs et forme de la Fouille), avec l'image de
-- ce qu'on gagne et le geste dessous, à la place de l'invite grise de Roblox. Une barre se remplit pendant le maintien. Affichage seulement : l'invite reste un
-- ProximityPrompt du serveur, qui mesure lui-même le maintien et la distance (ExpeditionService).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BaseUI = require(script.Parent.BaseUI)
local DigKit = require(script.Parent.DigKit)
local DigLooks = require(ReplicatedStorage.Shared.Config.DigLooks)
local Labyrinth = require(ReplicatedStorage.Shared.Config.Labyrinth)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)

local new = BaseUI.new
local GAMEPAD_BUTTON = "X"

local DigPromptUI = {}

local player = Players.LocalPlayer

-- Un coffre ou un morceau posé par le serveur (attribut « Chest » = son type) : on dessine nous-mêmes son invite.
local function adopt(instance: Instance)
	if instance:IsA("ProximityPrompt") and type(instance:GetAttribute("Chest")) == "string" then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

type Face = { look: DigLooks.DigLook, icon: string, label: string, height: number? }

-- Ce que montre l'invite, ou nil si elle n'est pas à nous.
local function faceOf(prompt: ProximityPrompt): Face?
	local digId = prompt:GetAttribute("TombDig") -- porte du Tombeau (TombUI)
	if type(digId) == "string" then
		local look = DigLooks.get(digId)
		local done = player:GetAttribute("TombDone") == true
		return {
			look = look,
			icon = if done then "lock" else look.relic,
			label = Locale.get(player.LocaleId, if done then "tomb.door.done" else "tomb.enter"),
			height = 0, -- au fond du puits la caméra est serrée : plus haut, le bouton sortait de l'écran
		}
	end
	if prompt:GetAttribute("TradeWith") ~= nil then -- un autre joueur, dans le hall ou un musée (TradeUI) : couleurs du musée
		return {
			look = DigLooks.get("Classic"),
			icon = "friends",
			label = Locale.get(player.LocaleId, "trade.button"),
			height = 0,
		}
	end
	local night = prompt:GetAttribute("NightPrompt") -- Gangue de nuit (NightView) : la clé du geste, poser ou ouvrir
	if type(night) == "string" then
		return {
			look = DigLooks.get("Classic"),
			icon = "gangue",
			label = Locale.get(player.LocaleId, night),
			height = 0,
		}
	end
	local kind = prompt:GetAttribute("Chest")
	if type(kind) ~= "string" then
		return nil
	end
	local look = DigKit.look()
	if kind == "piece" then
		return { look = look, icon = look.relic, label = Locale.get(player.LocaleId, "dig.prompt.piece") }
	end
	local config = (Labyrinth.Chests :: any)[kind]
	return {
		look = look,
		icon = "chest",
		label = Locale.get(player.LocaleId, "dig.prompt.chest", if config ~= nil then config.fragments else 0),
	}
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, face: Face): () -> ()
	local look = face.look
	local gui = new("BillboardGui", {
		Name = "DigPrompt",
		Adornee = prompt.Parent,
		Size = UDim2.fromOffset(150, 122),
		StudsOffsetWorldSpace = Vector3.new(0, face.height or 3, 0),
		AlwaysOnTop = true,
		Active = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	local button = new("TextButton", {
		Name = "Take",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(68, 68),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(look.buttonRadius, 0) }, button)
	new("UIGradient", { Color = ColorSequence.new(look.buttonTop, look.buttonBottom), Rotation = 90 }, button)
	new("UIStroke", {
		Color = look.buttonRim,
		Thickness = 4,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, button)
	BaseUI.icon(button, face.icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.86, 0.86),
	})
	-- La touche à maintenir, au clavier et à la manette ; au doigt, le bouton suffit.
	if inputType ~= Enum.ProximityPromptInputType.Touch then
		DigKit.text(button, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -2, 0, 4),
			Size = UDim2.fromOffset(28, 28),
			TextSize = 24,
			ZIndex = 4,
			Text = if inputType == Enum.ProximityPromptInputType.Gamepad
				then GAMEPAD_BUTTON
				else prompt.KeyboardKeyCode.Name,
		})
	end
	DigKit.text(gui, {
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 18,
		Text = face.label,
	})
	local bar = DigKit.bar(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 108),
		Size = UDim2.fromOffset(90, 9),
		Visible = false,
	}, { Color3.fromRGB(255, 236, 160), Color3.fromRGB(232, 170, 50) })
	bar.stroke.Thickness = 2.5
	bar.set(1)
	local fill = bar.frame:FindFirstChild("Fill") :: Frame

	local connections: { RBXScriptConnection } = {}
	local progress: Tween? = nil
	table.insert(
		connections,
		prompt.PromptButtonHoldBegan:Connect(function()
			fill.Size = UDim2.fromScale(0, 1)
			bar.frame.Visible = true
			local tween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), {
				Size = UDim2.fromScale(1, 1),
			})
			progress = tween
			tween:Play()
		end)
	)
	table.insert(
		connections,
		prompt.PromptButtonHoldEnded:Connect(function()
			if progress ~= nil then
				progress:Cancel()
			end
			bar.frame.Visible = false
		end)
	)
	local holding = false
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			holding = true
			prompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(input)
		if
			holding
			and (
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			holding = false
			prompt:InputHoldEnd()
		end
	end)
	return function()
		if holding then
			prompt:InputHoldEnd()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end
end

function DigPromptUI.start()
	task.spawn(function()
		local labyrinths = workspace:WaitForChild("Labyrinths", 30)
		if labyrinths ~= nil then
			labyrinths.DescendantAdded:Connect(adopt)
			for _, descendant in labyrinths:GetDescendants() do
				adopt(descendant)
			end
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		local face = faceOf(prompt)
		if face == nil then
			return
		end
		local remove = build(prompt, inputType, face)
		prompt.PromptHidden:Once(remove)
	end)
end

return DigPromptUI
