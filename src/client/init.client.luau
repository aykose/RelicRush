--!strict

-- Démarrage du client : affichage du tapis puis interface d'achat.

local ConveyorView = require(script.ConveyorView)
local MuseumView = require(script.MuseumView)
local BuyUI = require(script.BuyUI)

ConveyorView.start()
MuseumView.start()
BuyUI.start()
