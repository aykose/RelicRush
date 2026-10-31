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

EconomyService.init()
ConveyorService.init()

DataService.start()
EconomyService.start()
ConveyorService.start()
