--!strict

-- MANETTE (2026-12-23). Trois rôles :
-- 1. Gamepad.bind / Gamepad.button : une touche de manette lance une action du jeu (InputAction de Roblox), jamais pendant qu'un menu est ouvert.
-- 2. Gamepad.badge : la petite image de la touche sur un bouton, seulement quand le joueur SE SERT d'une manette.
-- 3. Gamepad.start : TOUTES les fenêtres deviennent navigables. Chaque fenêtre du jeu a un fond nommé « Dim » (plus la carte « Welcome ») :
--    à l'ouverture un bouton est choisi, la sélection reste dans la fenêtre, B la ferme. Aucun code à ajouter dans un nouvel écran.
--    Une fenêtre qui ne doit pas se fermer d'un coup pose `GamepadKeepOpen = true` sur son fond : B va alors sur sa croix.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Controls = require(ReplicatedStorage.Shared.Config.Controls)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local BaseUI = require(script.Parent.BaseUI)

local Gamepad = {}

local player = Players.LocalPlayer
local CHECK_SECONDS = 0.15 -- rythme de vérification de la sélection (les listes se reconstruisent pendant qu'une fenêtre est ouverte)

function Gamepad.active(): boolean
	return BaseUI.usingGamepad() -- branchée ne suffit pas : il faut s'en servir
end

-- Visible pour de vrai : lui, tous ses parents, et son ScreenGui allumé.
local function shown(object: GuiObject): boolean
	local current: Instance? = object
	while current ~= nil do
		if current:IsA("GuiObject") then
			if not current.Visible then
				return false
			end
		elseif current:IsA("ScreenGui") then
			return current.Enabled
		end
		current = current.Parent
	end
	return false
end

-- FENÊTRES ----------------------------------------------------------------------------------------------------------------------

type Window = { root: GuiObject, scope: Instance, order: number, openedAt: number }
local windows: { [GuiObject]: Window } = {}

local function topWindow(): Window?
	local best: Window? = nil
	for root, window in windows do
		if not shown(root) then
			window.openedAt = 0
			continue
		end
		if window.openedAt == 0 then
			window.openedAt = os.clock()
		end
		if
			best == nil
			or window.order > best.order
			or (window.order == best.order and window.openedAt > best.openedAt)
		then
			best = window
		end
	end
	return best
end

-- L'écran de chargement bloque la souris ; il doit bloquer la manette aussi.
local function loading(): boolean
	local playerGui = player:FindFirstChild("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("LoadingScreen") ~= nil
end

-- Le jeu écoute les touches d'action : ni menu ouvert, ni navigation dans les boutons de l'écran.
function Gamepad.playing(): boolean
	return GuiService.SelectedObject == nil and not GuiService.MenuIsOpen and topWindow() == nil and not loading()
end

local function selectable(object: Instance, scope: Window): boolean
	return (object:IsA("GuiButton") or object:IsA("TextBox"))
		and object ~= scope.root
		and object.Selectable
		and object.AbsoluteSize.X > 4
		and object.AbsoluteSize.Y > 4
		and shown(object)
end

-- Bouton choisi : le plus proche de l'ancien choix (liste reconstruite), sinon le premier en haut à gauche. La croix en dernier recours.
local function pick(window: Window, near: Vector2?): GuiObject?
	local best: GuiObject? = nil
	local bestScore = math.huge
	for _, object in window.scope:GetDescendants() do
		if selectable(object, window) then
			local button = object :: GuiObject
			local center = button.AbsolutePosition + button.AbsoluteSize / 2
			local score = if near ~= nil then (center - near).Magnitude else center.Y * 4 + center.X
			if button.Name == "Close" then
				score += 1e6
			end
			if score < bestScore then
				best, bestScore = button, score
			end
		end
	end
	return best
end

-- Une liste qui contient des boutons n'est pas un choix elle-même (sinon la croix s'y arrête sans rien montrer). Elle défile toute seule vers
-- le bouton choisi. Une liste de texte seul reste choisissable : c'est le seul moyen de la faire défiler.
local function skipLists(scope: Instance)
	for _, object in scope:GetDescendants() do
		if object:IsA("ScrollingFrame") then
			object.Selectable = object:FindFirstChildWhichIsA("GuiButton", true) == nil
		end
	end
end

local function watch(root: GuiObject)
	if windows[root] ~= nil then
		return
	end
	local gui = root:FindFirstAncestorOfClass("ScreenGui")
	if gui == nil then
		return
	end
	-- Fenêtre permanente : la carte est DANS le fond. Carte ponctuelle (BaseUI.modal) : elle est à côté du fond, dans le même ScreenGui.
	local inside = root:FindFirstChildWhichIsA("GuiObject") ~= nil
	windows[root] = { root = root, scope = if inside then root else gui, order = gui.DisplayOrder, openedAt = 0 }
	if root:IsA("GuiButton") then
		root.Selectable = false -- le fond bloque les clics, ce n'est pas un choix
	end
	root.Destroying:Connect(function()
		windows[root] = nil
	end)
end

-- TOUCHES -----------------------------------------------------------------------------------------------------------------------

local context: InputContext? = nil

local function newAction(name: string, keyCode: Enum.KeyCode): InputAction
	local parent = context
	if parent == nil then
		parent = Instance.new("InputContext")
		local created = parent :: InputContext
		created.Name = "RelicRushGamepad"
		created.Parent = ReplicatedStorage
		context = created
	end
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.Name = "Gamepad"
	binding.KeyCode = keyCode
	binding.Parent = action
	action.Parent = parent
	return action
end

-- `pressed` est appelé à l'appui si le joueur est en train de jouer ; `released` toujours (un maintien ne reste jamais bloqué).
function Gamepad.bind(name: string, keyCode: Enum.KeyCode, pressed: () -> (), released: (() -> ())?)
	local action = newAction(name, keyCode)
	action.Pressed:Connect(function()
		if Gamepad.playing() then
			pressed()
		end
	end)
	if released ~= nil then
		action.Released:Connect(released)
	end
end

-- Texte propre à l'appareil quand il existe (« .pad » manette, « .mouse » souris), sinon le texte normal (tactile).
function Gamepad.textKey(key: string): string
	local input = UserInputService.PreferredInput
	-- Manette branchée mais pas utilisée : texte du téléphone ou de la souris, selon l'écran.
	local mouse = input == Enum.PreferredInput.KeyboardAndMouse
		or (input == Enum.PreferredInput.Gamepad and not UserInputService.TouchEnabled)
	local variant = if Gamepad.active() then key .. ".pad" elseif mouse then key .. ".mouse" else key
	return if Locale.Strings.en[variant] ~= nil then variant else key
end

-- Image de la touche (symboles PlayStation ou lettres Xbox, fournie par Roblox) : à gauche ou à droite du bouton, ou sur son coin (boutons ronds).
export type Side = "left" | "right" | "corner"
function Gamepad.badge(button: GuiObject, keyCode: Enum.KeyCode, size: number, side: Side)
	local image = Instance.new("ImageLabel")
	image.Name = "PadKey"
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = if side == "left"
		then UDim2.new(0, -size / 2 - 6, 0.5, 0)
		elseif side == "right" then UDim2.new(1, size / 2 + 6, 0.5, 0)
		else UDim2.fromOffset(6, 6)
	image.Size = UDim2.fromOffset(size, size)
	image.BackgroundTransparency = 1
	image.ZIndex = 30
	image.Parent = button
	local function refresh()
		image.Visible = Gamepad.active()
		if image.Visible then
			image.Image = UserInputService:GetImageForKeyCode(keyCode)
		end
	end
	BaseUI.onPreferredInputChanged(refresh)
	refresh()
end

-- Un bouton de l'écran a aussi sa touche : même action, seulement quand le bouton est visible.
function Gamepad.button(
	name: string,
	button: GuiObject,
	keyCode: Enum.KeyCode,
	action: () -> (),
	side: Side,
	badgeSize: number?,
	badgeOn: GuiObject?
)
	Gamepad.badge(badgeOn or button, keyCode, badgeSize or 34, side)
	Gamepad.bind(name, keyCode, function()
		if shown(button) then
			action()
		end
	end)
end

-- DÉMARRAGE ---------------------------------------------------------------------------------------------------------------------

local function buildCursor(): Frame
	local cursor = Instance.new("Frame")
	cursor.Name = "PadCursor"
	cursor.Size = UDim2.new(1, 8, 1, 8)
	cursor.Position = UDim2.fromOffset(-4, -4)
	cursor.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = cursor
	local stroke = Instance.new("UIStroke")
	stroke.Color = BaseUI.Colors.WHITE
	stroke.Thickness = 4
	stroke.Parent = cursor
	return cursor
end

function Gamepad.start()
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.SelectionImageObject = buildCursor()

	local function consider(instance: Instance)
		if (instance.Name == "Dim" or instance.Name == "Welcome") and instance:IsA("GuiObject") then
			task.defer(watch, instance) -- différé : le contenu est posé juste après le fond
		end
	end
	playerGui.DescendantAdded:Connect(consider)
	for _, instance in playerGui:GetDescendants() do
		consider(instance)
	end

	local closeAction = newAction("CloseMenu", Controls.Pad.closeMenu)
	closeAction.Pressed:Connect(function()
		local window = topWindow()
		if window == nil then
			GuiService.SelectedObject = nil -- sort de la navigation dans les boutons de l'écran
			return
		end
		local close = window.scope:FindFirstChild("Close", true)
		if close == nil or not close:IsA("GuiObject") then
			return -- carte à choix (relique révélée, remplacer...) : elle se ferme par ses boutons
		end
		if window.root:GetAttribute("GamepadKeepOpen") == true then
			GuiService.SelectedObject = close
			return
		end
		BaseUI.playClick()
		window.root.Visible = false
	end)

	-- La sélection suit la fenêtre du dessus.
	local ours = false -- la sélection en cours vient d'une fenêtre
	local lastTop: Window? = nil
	local lastCenter: Vector2? = nil
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			local top = if Gamepad.active() and not loading() then topWindow() else nil
			if top ~= lastTop then
				lastTop = top
				lastCenter = nil
				if top ~= nil then
					skipLists(top.scope)
				end
			end
			local selected = GuiService.SelectedObject
			if top == nil then
				if ours then
					ours = false
					GuiService.SelectedObject = nil
				end
				continue
			end
			if selected ~= nil and selected:IsDescendantOf(top.scope) and shown(selected) then
				lastCenter = selected.AbsolutePosition + selected.AbsoluteSize / 2
			else
				GuiService.SelectedObject = pick(top, lastCenter)
			end
			ours = true
		end
	end)
end

return Gamepad
