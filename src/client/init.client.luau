--!strict

-- Démarrage du client : affichage du tapis puis interface d'achat.

local ConveyorView = require(script.ConveyorView)
local BuyUI = require(script.BuyUI)

ConveyorView.start()
BuyUI.start()
