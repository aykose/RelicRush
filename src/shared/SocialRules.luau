--!strict

-- Règles PURES du bonus d'amis (brief : +10 % de revenu par ami présent dans le serveur, maximum +50 %). Partagé serveur (qui applique) et client (qui affiche). Aucun accès au jeu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local SocialRules = {}

-- Bonus de revenu (0 à friendBonusMax) pour `friendCount` amis présents. Un nombre invalide (NaN, négatif) donne 0.
-- `perFriend` et `max` : valeurs d'un event (Nouvel An), sinon les réglages habituels.
function SocialRules.friendBonus(friendCount: number, perFriend: number?, max: number?): number
	if friendCount ~= friendCount or friendCount <= 0 then
		return 0
	end
	return math.min(
		math.floor(friendCount) * (perFriend or Settings.Social.friendBonusPerFriend),
		max or Settings.Social.friendBonusMax
	)
end

return SocialRules
