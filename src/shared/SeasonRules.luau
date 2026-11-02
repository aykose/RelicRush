--!strict

-- Règles PURES du Pass de Saison, partagées serveur / client : phase de la saison, palier atteint, plafonds d'XP, droit de réclamer. Aucune écriture de sauvegarde en dehors de la table
-- `state` passée en argument (data.season). Le serveur est la seule autorité ; le client ne fait qu'afficher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Season = require(ReplicatedStorage.Shared.Config.Season)

local SeasonRules = {}

export type State = {
	id: number, -- saison à laquelle appartient cette progression
	xp: number,
	premium: boolean, -- piste premium débloquée (vérifiée auprès de Roblox par MonetizationService)
	claimedFree: { [number]: boolean },
	claimedPremium: { [number]: boolean },
	day: number, -- jour UTC des compteurs quotidiens ci-dessous
	dayXp: number,
	dayRelicXp: number,
	dayExpeditions: number,
	loginDay: number, -- dernier jour où l'XP de connexion a été donné
	rebirthDone: boolean, -- XP de Rebirth déjà reçu cette saison
}

local DAY = 86400

function SeasonRules.newState(seasonId: number): State
	return {
		id = seasonId,
		xp = 0,
		premium = false,
		claimedFree = {},
		claimedPremium = {},
		day = 0,
		dayXp = 0,
		dayRelicXp = 0,
		dayExpeditions = 0,
		loginDay = 0,
		rebirthDone = false,
	}
end

function SeasonRules.dayNumber(now: number): number
	return math.floor(now / DAY)
end

-- Fin de la saison (début du délai de grâce) et fin du délai de grâce.
function SeasonRules.endsAt(): number
	return Season.Current.startUnix + Season.Current.durationDays * DAY
end

function SeasonRules.graceEndsAt(): number
	return SeasonRules.endsAt() + Season.Current.claimGraceDays * DAY
end

-- "upcoming" (pas commencée), "active" (XP et réclamation), "grace" (réclamation seulement), "over" (close).
function SeasonRules.phase(now: number): string
	if now < Season.Current.startUnix then
		return "upcoming"
	elseif now < SeasonRules.endsAt() then
		return "active"
	elseif now < SeasonRules.graceEndsAt() then
		return "grace"
	end
	return "over"
end

-- Palier atteint (0 à tierCount) pour un total d'XP.
function SeasonRules.tierFor(xp: number): number
	if xp ~= xp or xp < 0 then
		return 0
	end
	return math.min(Season.tierCount, math.floor(xp / Season.xpPerTier))
end

local function resetDaily(state: State, today: number)
	if state.day ~= today then
		state.day, state.dayXp, state.dayRelicXp, state.dayExpeditions = today, 0, 0, 0
	end
end

-- Ajoute de l'XP d'une source, en respectant les plafonds (par source, par jour, total). Rend l'XP RÉELLEMENT ajouté (0 si refusé).
-- source : "relic" (rarityId), "expedition" (outcome), "rebirth", "login". N'a d'effet que pendant la phase « active ».
function SeasonRules.grantXp(state: State, source: string, detail: string?, now: number): number
	if SeasonRules.phase(now) ~= "active" or state.id ~= Season.Current.id then
		return 0
	end
	local today = SeasonRules.dayNumber(now)
	resetDaily(state, today)
	local sources = Season.Sources
	local amount = 0
	if source == "relic" then
		amount = sources.relicByRarity[detail or ""] or 0
		amount = math.min(amount, sources.relicDailyCap - state.dayRelicXp)
	elseif source == "expedition" then
		if state.dayExpeditions >= sources.expeditionDailyCount then
			return 0
		end
		amount = if detail == "victory" then sources.expeditionVictory else sources.expeditionDefeat
	elseif source == "rebirth" then
		if state.rebirthDone then
			return 0
		end
		amount = sources.rebirth
	elseif source == "login" then
		if state.loginDay == today then
			return 0
		end
		amount = sources.login
	end
	-- Le Rebirth (une fois par saison) n'est pas rogné par le plafond du jour : sinon son bonus unique serait gâché.
	if source ~= "rebirth" then
		amount = math.min(amount, sources.dailyCap - state.dayXp)
	end
	amount = math.min(amount, Season.tierCount * Season.xpPerTier - state.xp)
	if amount <= 0 then
		return 0
	end
	state.xp += amount
	state.dayXp += amount
	if source == "relic" then
		state.dayRelicXp += amount
	elseif source == "expedition" then
		state.dayExpeditions += 1
	elseif source == "rebirth" then
		state.rebirthDone = true
	elseif source == "login" then
		state.loginDay = today
	end
	return amount
end

-- Récompense d'un palier sur une piste ("free" ou "premium"), nil s'il n'y en a pas.
function SeasonRules.rewardAt(track: string, tier: number): Season.Reward?
	local row = Season.Tiers[tier]
	if row == nil then
		return nil
	end
	return if track == "premium" then row.premium else row.free
end

-- Peut-on réclamer ce palier maintenant ? Rend (ok, clé de refus).
function SeasonRules.canClaim(state: State, track: string, tier: number, now: number): (boolean, string?)
	if track ~= "free" and track ~= "premium" then
		return false, "err.tryAgain"
	end
	if type(tier) ~= "number" or tier ~= math.floor(tier) or tier < 1 or tier > Season.tierCount then
		return false, "err.tryAgain"
	end
	local phase = SeasonRules.phase(now)
	if (phase ~= "active" and phase ~= "grace") or state.id ~= Season.Current.id then
		return false, "err.season.closed"
	end
	if SeasonRules.rewardAt(track, tier) == nil then
		return false, "err.tryAgain"
	end
	if tier > SeasonRules.tierFor(state.xp) then
		return false, "err.season.locked"
	end
	if track == "premium" and not state.premium then
		return false, "err.season.premium"
	end
	local claimed = if track == "premium" then state.claimedPremium else state.claimedFree
	if claimed[tier] == true then
		return false, "err.season.claimed"
	end
	return true, nil
end

-- Pièces d'un palier « coins » : `minutes` de revenu actuel, avec un minimum, jamais NaN ni négatif.
function SeasonRules.coinsFor(reward: Season.Reward, incomePerSecond: number): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	return math.max(Season.coinsFloor, math.floor(income * 60 * (reward.minutes or 0)))
end

-- Liste « 1,4,7 » des paliers réclamés (publiée au client) et lecture inverse.
function SeasonRules.encodeClaimed(claimed: { [number]: boolean }): string
	local list = {}
	for tier in claimed do
		table.insert(list, tier)
	end
	table.sort(list)
	return table.concat(list, ",")
end

function SeasonRules.decodeClaimed(text: any): { [number]: boolean }
	local claimed: { [number]: boolean } = {}
	if type(text) == "string" then
		for part in string.gmatch(text, "[^,]+") do
			local tier = tonumber(part)
			if tier ~= nil then
				claimed[tier] = true
			end
		end
	end
	return claimed
end

return SeasonRules
