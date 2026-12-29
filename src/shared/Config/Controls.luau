--!strict

-- Touches de la MANETTE (2026-12-23). DONNÉES seulement : le clavier, la souris et le tactile gardent leur code dans chaque écran.
-- A (sauter), les deux sticks, L3/R3 et Start sont réservés par Roblox. Select passe dans les boutons de l'écran (navigation de Roblox).
-- Deux actions peuvent partager une touche si elles ne servent jamais au même moment : R2 creuse au Gouffre et lance le pouvoir en Fouille.

local Controls = {}

Controls.Pad = {
	dig = Enum.KeyCode.ButtonR2,
	buy = Enum.KeyCode.ButtonX,
	power = Enum.KeyCode.ButtonR2,
	dodge = Enum.KeyCode.ButtonB,
	net = Enum.KeyCode.ButtonL2, -- L1 et R1 changent d'outil dans la barre d'inventaire de Roblox (2026-12-29)
	home = Enum.KeyCode.DPadLeft,
	upgrades = Enum.KeyCode.DPadRight,
	bag = Enum.KeyCode.DPadUp,
	deposit = Enum.KeyCode.DPadDown,
	tutorialOk = Enum.KeyCode.ButtonY, -- « Compris ! » dans la bulle du tutoriel
	closeMenu = Enum.KeyCode.ButtonB,
}

-- Invites du monde (ProximityPrompt.GamepadKeyCode). Deux invites visibles en même temps n'ont jamais la même touche :
-- vendre et coffre sont sur le même socle ; l'autel des Ailes est à portée d'achat du tapis (X). Les autres invites gardent X (défaut Roblox).
Controls.Prompt = {
	sell = Enum.KeyCode.ButtonY,
	move = Enum.KeyCode.ButtonX,
	steal = Enum.KeyCode.ButtonX,
	wingAltar = Enum.KeyCode.ButtonY,
	trade = Enum.KeyCode.ButtonY, -- près d'un autre joueur ; X achète sur le tapis
}

return Controls
