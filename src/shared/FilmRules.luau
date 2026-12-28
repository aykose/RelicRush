--!strict

-- Règles PURES du film de minuit (Config/Film) : plan en cours, apparition des textes, secousses. Tout dépend seulement du temps `t`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Film = require(ReplicatedStorage.Shared.Config.Film)

local FilmRules = {}

function FilmRules.ease(x: number): number
	local v = math.clamp(x, 0, 1)
	return v * v * (3 - 2 * v)
end

-- 0 avant `from`, 1 après `to`, en douceur.
function FilmRules.ramp(t: number, from: number, to: number): number
	return FilmRules.ease((t - from) / (to - from))
end

-- Plan en cours et son avancement (0 à 1).
function FilmRules.shotAt(t: number): (Film.Shot, number)
	local index = 1
	for i, shot in Film.Shots do
		if t >= shot.at then
			index = i
		end
	end
	local shot = Film.Shots[index]
	local following = Film.Shots[index + 1]
	local finish = if following ~= nil then following.at else Film.duration
	return shot, math.clamp((t - shot.at) / (finish - shot.at), 0, 1)
end

-- Texte affiché (nil : aucun) et son opacité.
function FilmRules.captionAt(t: number): (Film.Caption?, number)
	for _, caption in Film.Captions do
		if t >= caption.from and t < caption.to then
			local enter = if caption.kind == "date" then 0.25 else 0.8
			return caption,
				math.min(
					FilmRules.ramp(t, caption.from, caption.from + enter),
					1 - FilmRules.ramp(t, caption.to - 0.5, caption.to)
				)
		end
	end
	return nil, 0
end

-- Force de la secousse : chaque coup s'éteint en une seconde environ.
function FilmRules.shake(t: number): number
	local force = 0
	for _, hit in Film.Hits do
		local age = t - hit[1]
		if age >= 0 and age < 3 then
			force += hit[2] * math.exp(-age * 3)
		end
	end
	return force
end

-- Écran blanc (éclairs) et noir (coupes), de 0 à 1.
function FilmRules.white(t: number): number
	local value = 0
	for _, flash in { { 50.13, 1.1, 1 }, { 24.25, 0.5, 0.5 }, { 36.86, 0.4, 0.4 } } do
		local age = t - flash[1]
		if age >= 0 and age < flash[2] then
			value = math.max(value, flash[3] * (1 - FilmRules.ease(age / flash[2])))
		end
	end
	return math.max(value, FilmRules.ramp(t, 49.55, 50.1) * (if t < 50.13 then 1 else 0))
end

function FilmRules.black(t: number): number
	local value = if t < 9.08 then FilmRules.ramp(t, 8.35, 8.95) else 1 - FilmRules.ramp(t, 9.08, 9.7)
	value = math.max(value, 1 - FilmRules.ramp(t, 0, 1.4)) -- ouverture au noir (pas de flash blanc, demande du propriétaire)
	if t >= 54.3 then
		value = if t < 77.1 then 1 - FilmRules.ramp(t, 56, 59) else 1
	end
	if t > Film.duration - 1.2 then
		value = 1 - FilmRules.ramp(t, Film.duration - 1.2, Film.duration)
	end
	return value
end

return FilmRules
