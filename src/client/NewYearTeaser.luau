--!strict

-- Petit panneau « Event du Nouvel An » au-dessus du Gouffre : il compte les heures avant le premier minuit (Config/NewYear), pour que chacun sache
-- en arrivant qu'un event approche. Il laisse la place au grand compte à rebours (NewYearShow) dans les dernières minutes. Purement local.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BaseUI = require(script.Parent.BaseUI)
local ClassicUI = require(script.Parent.ClassicUI)
local EventClock = require(ReplicatedStorage.Shared.EventClock)
local Locale = require(ReplicatedStorage.Shared.Config.Locale)
local NewYearRules = require(ReplicatedStorage.Shared.NewYearRules)

local NewYearTeaser = {}

local new = BaseUI.new
local player = Players.LocalPlayer

local POSITION = Vector3.new(0, 33, 0) -- au-dessus du Gouffre, plus bas que le panneau de minuit
local SIZE = UDim2.fromScale(46, 14) -- en studs
local COLORS = ColorSequence.new(Color3.fromRGB(150, 90, 230), Color3.fromRGB(84, 42, 150))

-- Sert aussi au panneau de la Nuit des Voleurs (HeistUI).
function NewYearTeaser.build(
	name: string,
	titleKey: string,
	position: Vector3,
	size: UDim2,
	colors: ColorSequence
): (Part, TextLabel)
	local part = new("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.one,
		Position = position,
	})
	local gui = new("BillboardGui", { Size = size, LightInfluence = 0, MaxDistance = 300 }, part)
	local plate = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.96, 0.92),
		BackgroundColor3 = BaseUI.Colors.WHITE,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0.25, 0) }, plate)
	new("UIGradient", {
		Color = colors,
		Rotation = 90,
	}, plate)
	new("UIStroke", { Color = ClassicUI.Theme.frame, Thickness = 2 }, plate)
	local function line(y: number, height: number, color: Color3): TextLabel
		return new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.9, height),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			TextScaled = true,
			TextColor3 = color,
			TextStrokeColor3 = BaseUI.Colors.OUTLINE,
			TextStrokeTransparency = 0.2,
		}, plate)
	end
	line(0.08, 0.33, ClassicUI.Theme.frame).Text = Locale.get(player.LocaleId, titleKey)
	local timer = line(0.42, 0.52, BaseUI.Colors.WHITE)
	part.Parent = Workspace
	return part, timer
end

function NewYearTeaser.start()
	task.spawn(function()
		local part: Part? = nil
		local timer: TextLabel? = nil
		while true do
			local left = NewYearRules.teaserLeft(EventClock.now())
			if left == nil or player:GetAttribute("ExpeditionState") == "inExpedition" then
				if part ~= nil then
					part:Destroy()
					part, timer = nil, nil
				end
			else
				if part == nil then
					part, timer = NewYearTeaser.build("NewYearTeaser", "newYear.teaser", POSITION, SIZE, COLORS)
				end
				local label = timer :: TextLabel
				label.Text = string.format("%d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
			end
			task.wait(0.5)
		end
	end)
end

return NewYearTeaser
