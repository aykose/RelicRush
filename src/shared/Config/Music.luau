--!strict

-- Musique de fond, jouée en continu pendant tout le jeu (2026-12-23, demande du propriétaire). Lue par client/Music.
-- Les morceaux passent l'un après l'autre, en boucle. Pour changer de musique : remplacer ou ajouter une ligne dans `tracks`.
-- APM Music (compte APMOfficial, bibliothèque sous licence de Roblox, gratuite dans toute expérience) : album « Positive & Playful », même
-- famille que le jingle « victory ». Choisis sur leur description, PAS écoutés : volume à régler à l'oreille.
-- Fichier séparé de Config/Sounds pour que l'écran de chargement n'attende pas ces longs fichiers.

local Music = {
	volume = 0.08, -- baissé de 0,18 à la demande du propriétaire ; les bruitages sont entre 0,3 et 0,7 : la musique reste derrière
	fadeSeconds = 3, -- entrée en fondu au tout début
	gapSeconds = 1.5, -- silence entre deux morceaux
	loadTimeout = 20, -- s : morceau pas chargé après ce délai, on passe au suivant
	tracks = {
		"rbxassetid://9040170097", -- Small Discoveries (a), 1 min 49 : piano, cordes pincées, bois
		"rbxassetid://9040170762", -- Small Discoveries (b), 1 min 48 : même thème, plus léger
	} :: { string },
}

return Music
