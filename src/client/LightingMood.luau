--!strict

-- Éclairage général, purement CLIENT : le rendu du musée (Config/Look.hub) et celui des Fouilles (Config/Look.dig, éclairées par le feu et les
-- lampes), avec un fondu entre les deux. Le serveur n'est pas concerné.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Look = require(ReplicatedStorage.Shared.Config.Look)

local player = Players.LocalPlayer
local FADE = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local LightingMood = {}

-- Décor reflété par les matières et rayons des fenêtres. Coupés pendant la pluie de météorites : il fait nuit, la coupole s'ouvre et on verrait
-- ces images à la place du ciel.
function LightingMood.setDaylight(on: boolean)
	local rotunda = Workspace:FindFirstChild("Rotunda")
	local golden = rotunda and rotunda:FindFirstChild("GoldenLight")
	if golden ~= nil then
		for _, item in golden:GetDescendants() do
			if item:IsA("Beam") or item:IsA("Light") then
				item.Enabled = on
			end
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky == nil then
		return
	end
	for property, image in Look.sky do
		(sky :: any)[property] = if on then image else ""
	end
end

function LightingMood.start()
	for property, value in Look.hub do
		(Lighting :: any)[property] = value
	end
	LightingMood.setDaylight(true)

	local bloom = Lighting:FindFirstChild("Bloom")
	local grade = Lighting:FindFirstChild("WarmTone")
	if bloom ~= nil and bloom:IsA("BloomEffect") then
		bloom.Threshold = Look.bloomThreshold
	end

	-- Au retour, on rend TOUT l'éclairage du musée (l'heure aussi : une pluie de météorites a pu finir pendant la Fouille).
	local function apply(dig: boolean)
		TweenService:Create(Lighting, FADE, if dig then Look.dig else Look.hub):Play()
		if bloom ~= nil then
			TweenService:Create(bloom, FADE, { Intensity = if dig then Look.digBloom else Look.hubBloom }):Play()
		end
		if grade ~= nil then
			TweenService:Create(grade, FADE, if dig then Look.digGrade else Look.hubGrade):Play()
		end
		for _, effect in Lighting:GetChildren() do
			if effect:IsA("SunRaysEffect") then
				effect.Enabled = not dig
			end
		end
	end

	local function update()
		apply(player:GetAttribute("ExpeditionState") == "inExpedition")
	end
	player:GetAttributeChangedSignal("ExpeditionState"):Connect(update)
	update()
end

return LightingMood
