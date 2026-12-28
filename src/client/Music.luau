--!strict

-- Musique de fond (2026-12-23) : un seul lecteur 2D (AudioPlayer -> Wire -> AudioDeviceOutput) qui enchaîne les morceaux de Config/Music
-- sans jamais s'arrêter (musée, Gouffre, Fouilles). Rangé dans SoundService : il survit à la réapparition du personnage. Local à chaque joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.Music)

local Music = {}

local started = false
local ducked = false
local current: AudioPlayer? = nil

-- Éteint la musique de fond en `seconds` secondes (film de minuit), puis la rend.
function Music.duck(on: boolean, seconds: number)
	ducked = on
	if current ~= nil then
		TweenService:Create(
			current,
			TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Volume = if on then 0 else Config.volume }
		):Play()
	end
end

function Music.start()
	if started or #Config.tracks == 0 then
		return
	end
	started = true

	local folder = Instance.new("Folder")
	folder.Name = "Music"
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = folder
	local player = Instance.new("AudioPlayer")
	player.Name = "Player"
	player.Volume = 0
	player.Parent = folder
	current = player
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	folder.Parent = SoundService

	task.spawn(function()
		local index = 1
		local faded = false
		while true do
			player.Asset = Config.tracks[index]
			player.TimePosition = 0
			local waited = 0
			while not player.IsReady and waited < Config.loadTimeout do
				waited += task.wait(0.25)
			end
			if player.IsReady then
				player:Play()
				if not faded then
					faded = true
					TweenService
						:Create(
							player,
							TweenInfo.new(Config.fadeSeconds),
							{ Volume = if ducked then 0 else Config.volume }
						)
						:Play()
				end
				player.Ended:Wait()
			end
			index = index % #Config.tracks + 1
			task.wait(Config.gapSeconds)
		end
	end)
end

return Music
