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
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	local indoorAir: { [string]: any } = {}
	for property in Look.templeAir do
		indoorAir[property] = if air ~= nil then (air :: any)[property] else nil
	end
	local outside = false

	local function apply(dig: boolean, temple: boolean)
		TweenService:Create(Lighting, FADE, if temple then Look.temple elseif dig then Look.dig else Look.hub):Play()
		if temple ~= outside then
			outside = temple
			LightingMood.setDaylight(not temple) -- le décor reflété du musée laisse la place au vrai ciel
			local sky = Lighting:FindFirstChildOfClass("Sky")
			if sky ~= nil and temple then
				for _, side in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
					(sky :: any)["Skybox" .. side] = Look.templeSky:format(string.lower(side))
				end
			end
			if air ~= nil then
				TweenService:Create(air, FADE, if temple then Look.templeAir else indoorAir):Play()
			end
		end
		if bloom ~= nil then
			TweenService:Create(bloom, FADE, { Intensity = if dig then Look.digBloom else Look.hubBloom }):Play()
		end
		if grade ~= nil then
			TweenService
				:Create(grade, FADE, if temple then Look.templeGrade elseif dig then Look.digGrade else Look.hubGrade)
				:Play()
		end
		for _, effect in Lighting:GetChildren() do
			if effect:IsA("SunRaysEffect") then
				effect.Enabled = not dig
			end
		end
	end

	local function update()
		local dig = player:GetAttribute("ExpeditionState") == "inExpedition"
		-- `ExpeditionDig` s'efface à la fin, avant les cartes : on reste dehors tant qu'on est dans le temple.
		local temple = dig
			and (
				player:GetAttribute("ExpeditionDig") == "Aztec"
				or (outside and player:GetAttribute("ExpeditionEnding") == true)
			)
		apply(dig, temple)
	end
	for _, name in { "ExpeditionState", "ExpeditionDig", "ExpeditionEnding" } do
		player:GetAttributeChangedSignal(name):Connect(update)
	end
	update()
end

return LightingMood
