--!strict

-- Sons du Gouffre (étape 5c, 2026-12-21) avec la nouvelle API audio de Roblox (AudioPlayer -> Wire -> AudioDeviceOutput pour les sons
-- « dans la tête » du joueur, AudioEmitter pour les sons placés dans le monde, entendus par l'AudioListener de la caméra).
-- Les identifiants et volumes sont dans Config/Sounds.Pit. Tout est local : chaque joueur n'entend que ses coups, et le reste du monde
-- (casses lointaines, feux) selon la distance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local PitAudio = {}

local POOL_SIZE = 3 -- coups rapprochés : 3 lecteurs par son, pris à tour de rôle (sinon chaque coup coupe le précédent)

local folder: Folder? = nil
local output: AudioDeviceOutput? = nil
local pools: { [string]: { players: { AudioPlayer }, next: number } } = {}
local playCount: { [AudioPlayer]: number } = {}
local loops: { [string]: AudioPlayer } = {}

local function ensureOutput(): (Folder, AudioDeviceOutput)
	if folder == nil or folder.Parent == nil then
		-- Les sons placés dans le monde (AudioEmitter) sont entendus par l'auditeur de la caméra : SoundService.DefaultListenerLocation
		-- vaut « Camera » dans la place (réglé dans Studio : un script du jeu n'a pas le droit de le changer).
		local holder = Instance.new("Folder")
		holder.Name = "PitAudio"
		holder.Parent = SoundService
		local device = Instance.new("AudioDeviceOutput")
		device.Parent = holder
		folder, output = holder, device
	end
	return folder :: Folder, output :: AudioDeviceOutput
end

local function wire(source: Instance, target: Instance, parent: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = parent
end

local function newPlayer(def: Sounds.PitSound, parent: Instance): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = def.id
	player.Volume = def.volume
	player.PlaybackSpeed = def.speed or 1
	player.Looping = def.loop == true
	player.Parent = parent
	return player
end

-- Son court « dans la tête » (coup, casse, éboulis, Tombeau). `volumeScale` baisse un son lointain.
function PitAudio.play(name: string, volumeScale: number?)
	local def = Sounds.Pit[name]
	if def == nil then
		return
	end
	local holder, device = ensureOutput()
	local pool = pools[name]
	if pool == nil then
		local players: { AudioPlayer } = {}
		for _ = 1, POOL_SIZE do
			local player = newPlayer(def, holder)
			wire(player, device, player)
			table.insert(players, player)
		end
		pool = { players = players, next = 1 }
		pools[name] = pool
	end
	local current = pool :: { players: { AudioPlayer }, next: number }
	local player = current.players[current.next]
	current.next = current.next % #current.players + 1
	player.Volume = def.volume * (volumeScale or 1)
	player.TimePosition = 0
	player:Play()
	local limit = def.seconds
	if limit ~= nil then
		local mine = (playCount[player] or 0) + 1
		playCount[player] = mine
		task.delay(limit, function()
			if playCount[player] == mine then
				player:Stop()
			end
		end)
	end
end

-- Ambiance en boucle (2D) : allumée ou éteinte en fondu. Rien ne se passe si elle est déjà dans cet état.
function PitAudio.setLoop(name: string, on: boolean)
	local def = Sounds.Pit[name]
	if def == nil then
		return
	end
	local holder, device = ensureOutput()
	local player = loops[name]
	if player == nil then
		if not on then
			return
		end
		local created = newPlayer(def, holder)
		created.Looping = true
		created.Volume = 0
		wire(created, device, created)
		loops[name] = created
		player = created
	end
	local loop = player :: AudioPlayer
	if on then
		if not loop.IsPlaying then
			loop:Play()
		end
		TweenService:Create(loop, TweenInfo.new(1.5), { Volume = def.volume }):Play()
	else
		local fade = TweenService:Create(loop, TweenInfo.new(1.5), { Volume = 0 })
		fade.Completed:Once(function()
			if loop.Volume <= 0.001 then
				loop:Stop()
			end
		end)
		fade:Play()
	end
end

-- Son en boucle placé dans le monde (feu d'un brasero) : l'émetteur est dans `holder` (une pièce ou une attache), il disparaît avec lui.
function PitAudio.attachLoop(name: string, holder: Instance)
	local def = Sounds.Pit[name]
	if def == nil then
		return
	end
	ensureOutput()
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = holder
	local player = newPlayer(def, holder)
	player.Looping = true
	wire(player, emitter, player)
	-- Départ décalé : les feux ne crépitent pas tous ensemble.
	task.defer(function()
		if player.Parent ~= nil then
			player.TimePosition = math.random() * 10
			player:Play()
		end
	end)
end

return PitAudio
