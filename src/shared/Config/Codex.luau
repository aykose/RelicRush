--!strict

-- Catalogue (Codex) : une relique est « découverte » dès qu'elle a été possédée une fois (jamais retirée, même après vente, vol ou Rebirth). Chaque SET de reliques découvertes d'une même
-- Aile donne un bonus de revenu permanent. Décision (conseil, 2026-11-02) : +5 % par set de 8, plafonné ; l'Égypte (24 reliques) donne donc 3 sets = +15 % au maximum aujourd'hui.
-- Le plafond ne sert qu'aux Ailes à venir : à recalibrer après la bêta fermée.

return {
	setSize = 8, -- reliques découvertes d'une même Aile pour valider un set
	bonusPerSet = 0.05, -- +5 % de revenu par set
	maxBonus = 0.25, -- plafond du bonus total (toutes Ailes confondues)
}
