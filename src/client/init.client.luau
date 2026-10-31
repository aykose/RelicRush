--!strict

-- Démarrage du client : affichage du tapis puis interface d'achat.

local ConveyorView = require(script.ConveyorView)
local MuseumView = require(script.MuseumView)
local CarryView = require(script.CarryView)
local BuyUI = require(script.BuyUI)
local DefenseUI = require(script.DefenseUI)

ConveyorView.start()
MuseumView.start()
CarryView.start()
DefenseUI.start()
BuyUI.start()
