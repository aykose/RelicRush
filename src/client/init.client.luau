--!strict

-- Démarrage du client : affichage du tapis puis interface d'achat.

local ConveyorView = require(script.ConveyorView)
local MuseumView = require(script.MuseumView)
local CarryView = require(script.CarryView)
local BuyUI = require(script.BuyUI)
local DefenseUI = require(script.DefenseUI)
local RebirthUI = require(script.RebirthUI)
local TutorialUI = require(script.TutorialUI)
local EnemyView = require(script.EnemyView)
local CombatUI = require(script.CombatUI)
local CrateUI = require(script.CrateUI)
local ExpeditionUI = require(script.ExpeditionUI)
local MazeMapUI = require(script.MazeMapUI)

ConveyorView.start()
MuseumView.start()
CarryView.start()
DefenseUI.start()
BuyUI.start()
RebirthUI.start()
TutorialUI.start()
EnemyView.start()
CombatUI.start()
CrateUI.start()
ExpeditionUI.start()
MazeMapUI.start()
