--!strict

-- Règles PURES des Clubs (guildes légères, refonte 2026-12-19, section 8) et des bonus de proximité dans le Gouffre.
-- Le nom d'un Club est un texte de joueur : le serveur le fait AUSSI passer par TextService (filtrage obligatoire) avant de l'afficher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social2 = require(ReplicatedStorage.Shared.Config.Social2)

local ClubRules = {}

-- Nom : lettres, chiffres et espaces simples, longueur bornée. Rend la clé du refus ou nil.
function ClubRules.validateName(name: any): string?
	if type(name) ~= "string" then
		return "err.club.name"
	end
	local config = Social2.Clubs
	if #name < config.nameMin or #name > config.nameMax then
		return "err.club.nameLength"
	end
	if not string.match(name, "^[%w][%w ]*[%w]$") or string.find(name, "  ", 1, true) then
		return "err.club.name"
	end
	return nil
end

-- Tag : exactement tagLength lettres ou chiffres, mis en majuscules.
function ClubRules.normalizeTag(tag: any): string?
	if type(tag) ~= "string" or #tag ~= Social2.Clubs.tagLength or not string.match(tag, "^%w+$") then
		return nil
	end
	return string.upper(tag)
end

function ClubRules.canJoin(memberCount: number): boolean
	return memberCount < Social2.Clubs.maxMembers
end

-- Semaine (UTC, commence le lundi) pour l'objectif hebdomadaire. Le 1er janvier 1970 était un jeudi : décalage de 3 jours.
function ClubRules.weekNumber(now: number): number
	return math.floor((now / 86400 + 3) / 7)
end

function ClubRules.goalReached(blocksThisWeek: number): boolean
	return blocksThisWeek >= Social2.Clubs.weeklyGoalBlocks
end

-- Multiplicateur de chance de Gangue dû à la compagnie (s'ajoute aux potions et événements côté serveur).
function ClubRules.companyLuck(clubmateInPit: boolean, friendNearby: boolean): number
	local bonus = 0
	if clubmateInPit then
		bonus += Social2.Clubs.nearbyLuckBonus
	end
	if friendNearby then
		bonus += Social2.Clubs.friendNearbyLuckBonus
	end
	return 1 + bonus
end

return ClubRules
