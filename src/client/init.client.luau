--!strict

-- Démarrage du client : affichage du tapis puis interface d'achat.

local ConveyorView = require(script.ConveyorView)
local MuseumView = require(script.MuseumView)
local CarryView = require(script.CarryView)
local BuyUI = require(script.BuyUI)

ConveyorView.start()
MuseumView.start()
CarryView.start()
BuyUI.start()
