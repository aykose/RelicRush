--!strict

-- Règles PURES du parrainage (refonte 2026-12-19, section 8). L'invitation passe par l'invitation Roblox officielle (SocialService) avec des
-- données de lancement « ref:<UserId> ». Le serveur ne croit PAS ces données seules : il vérifie que le parrain est bien un ami Roblox de
-- l'invité et que l'invité est nouveau (sinon n'importe qui pourrait se faire parrainer en boucle).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

export type Check = {
	inviterId: number,
	inviteeId: number,
	areFriends: boolean, -- Player:IsFriendsWith, vérifié par le serveur
	inviteePlayTimeBefore: number, -- secondes de jeu de l'invité AVANT cette session
	inviteeAlreadyReferred: boolean, -- l'invité a déjà donné une récompense de parrainage (une seule fois dans sa vie)
	sessionSeconds: number, -- durée de jeu de l'invité dans cette session
	inviterRewardsToday: number,
}

local ReferralRules = {}

local PREFIX = "ref:"

function ReferralRules.encode(inviterId: number): string
	return PREFIX .. tostring(inviterId)
end

-- Lit les données de lancement. Rend l'identifiant du parrain ou nil (tout ce qui est mal formé est ignoré).
function ReferralRules.decode(launchData: any): number?
	if type(launchData) ~= "string" or #launchData > 32 or string.sub(launchData, 1, #PREFIX) ~= PREFIX then
		return nil
	end
	local digits = string.sub(launchData, #PREFIX + 1)
	if not string.match(digits, "^%d+$") then
		return nil
	end
	local id = tonumber(digits)
	if id == nil or id <= 0 or id > 2 ^ 53 then
		return nil
	end
	return id
end

-- Rend la clé du refus, ou nil si les deux joueurs doivent être récompensés maintenant.
function ReferralRules.check(c: Check): string?
	if c.inviterId == c.inviteeId then
		return "err.referral.self"
	end
	if not c.areFriends then
		return "err.referral.notFriends"
	end
	if c.inviteeAlreadyReferred then
		return "err.referral.already"
	end
	if c.inviteePlayTimeBefore > Social2.Referral.newPlayerMaxPlayTime then
		return "err.referral.notNew"
	end
	if c.inviterRewardsToday >= Social2.Referral.maxRewardsPerDay then
		return "err.referral.dailyCap"
	end
	if c.sessionSeconds < Social2.Referral.minSessionSeconds then
		return "err.referral.wait"
	end
	return nil
end

return ReferralRules
