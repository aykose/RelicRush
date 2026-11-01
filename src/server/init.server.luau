--!strict

-- Démarrage du serveur : crée les RemoteEvents, branche les services, puis les lance dans l'ordre.
-- Les services s'enregistrent (init) AVANT DataService.start(), pour ne manquer aucun joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.create()

local Services = script.Services
local DataService = require(Services.DataService)
local EconomyService = require(Services.EconomyService)
local ConveyorService = require(Services.ConveyorService)
local MuseumService = require(Services.MuseumService)
local SellService = require(Services.SellService)
local StealService = require(Services.StealService)
local MovementService = require(Services.MovementService)
local AlarmService = require(Services.AlarmService)
local VaultService = require(Services.VaultService)
local RebirthService = require(Services.RebirthService)
local TutorialService = require(Services.TutorialService)
local TutorialDummyService = require(Services.TutorialDummyService)
local HealthService = require(Services.HealthService)
local EnemyService = require(Services.EnemyService)
local CombatService = require(Services.CombatService)
local ExpeditionLobbyService = require(Services.ExpeditionLobbyService)
local ExpeditionService = require(Services.ExpeditionService)
local CrateService = require(Services.CrateService)
local RewardService = require(Services.RewardService)

MovementService.init()
EconomyService.init()
MuseumService.init()
ConveyorService.init()
SellService.init()
AlarmService.init()
StealService.init()
VaultService.init()
RebirthService.init()
TutorialService.init()
TutorialDummyService.init()
CombatService.init()
ExpeditionLobbyService.init()
CrateService.init()
ExpeditionService.init()
RewardService.init()

MuseumService.start() -- avant DataService : le musée est assigné avant l'apparition du personnage
DataService.start()
EconomyService.start()
ConveyorService.start()
StealService.start()
HealthService.start()
EnemyService.start()
CombatService.start()
ExpeditionLobbyService.start()
ExpeditionService.start()
CrateService.start()
