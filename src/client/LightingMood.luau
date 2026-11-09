--!strict

-- Ambiance SOMBRE pendant une expédition (2026-11-10, demande de l'utilisateur : « baisse la luminosité, qu'on s'éclaire avec des torches murales »). Purement CLIENT : l'éclairage du musée (Lighting, effets)
-- est mémorisé au démarrage puis rétabli en douceur à la fin de l'expédition. Sous le toit des labyrinthes il ne reste que l'ambiance générale et les lumières des torches : on baisse donc l'ambiance,
-- la lueur (Bloom), la saturation et la brume. Le serveur n'est pas concerné.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local FADE = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local LightingMood = {}

local MOOD = {
	Brightness = 0.25,
	Ambient = Color3.fromRGB(9, 7, 6),
	OutdoorAmbient = Color3.fromRGB(16, 12, 10),
	EnvironmentDiffuseScale = 0.04,
	EnvironmentSpecularScale = 0.04,
	ExposureCompensation = -0.15,
}

function LightingMood.start()
	local rest: { [string]: any } = {}
	for property in MOOD do
		rest[property] = (Lighting :: any)[property]
	end
	-- Effets de l'éclairage du musée : lueur, étalonnage, rayons de soleil, brume.
	local bloomRest: { [Instance]: number } = {}
	local colorRest: { [Instance]: { number } } = {}
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("BloomEffect") then
			bloomRest[effect] = effect.Intensity
		elseif effect:IsA("ColorCorrectionEffect") then
			colorRest[effect] = { effect.Saturation, effect.Brightness }
		end
	end

	local function apply(dark: boolean)
		local goal: { [string]: any } = if dark then MOOD else rest
		TweenService:Create(Lighting, FADE, goal):Play()
		for effect, intensity in bloomRest do
			TweenService:Create(effect, FADE, { Intensity = if dark then intensity * 0.25 else intensity }):Play()
		end
		for effect, values in colorRest do
			TweenService:Create(effect, FADE, {
				Saturation = if dark then values[1] - 0.12 else values[1],
				Brightness = if dark then values[2] - 0.05 else values[2],
			}):Play()
		end
		for _, effect in Lighting:GetChildren() do
			if effect:IsA("SunRaysEffect") then
				effect.Enabled = not dark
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
