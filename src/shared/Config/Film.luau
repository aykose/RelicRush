--!strict

-- Film de minuit (Nouvel An 2027, demande du propriétaire le 2026-12-28) : MONTAGE seulement (temps, textes, sons). Décors : client/FilmSets et
-- client/FilmEye ; lecture : client/NewYearFilm. Les temps sont en secondes depuis le début de la MUSIQUE : chaque plan coupe sur un de ses temps forts,
-- mesurés dans Studio (un tous les 2,52 s, l'explosion à 50,1 s, puis trois coups isolés dans le silence).

local Film = {}

-- « Epic Modern Trailer », APM Music (bibliothèque sous licence de Roblox).
Film.music = "rbxassetid://1839498813"
Film.musicVolume = 0.75
-- Passage du jeu au film : la musique du jeu s'éteint pendant le décompte, la foule de minuit baisse, l'écran va au noir,
-- et la musique du film monte peu à peu.
Film.Blend = {
	gameOut = 9, -- secondes, pendant les 10 dernières du décompte
	partyQuiet = 9, -- après minuit, la foule est seule ; puis la musique du jeu revient, comme si c'était fini
	surpriseOut = 4, -- elle s'éteint de nouveau juste avant le film
	gameBack = 3, -- retour de la musique du jeu après le film
	veil = 1.2, -- l'écran va au noir avant la première image
	musicIn = 4.5, -- montée de la musique du film
}
Film.duration = 84
Film.joinBefore = 30 -- un joueur arrivé pendant les 30 premières secondes prend le film en route ; après, il a le bouton « Revoir »

export type Shot = { at: number, set: string, id: string }
Film.Shots = {
	{ at = 0, set = "hall", id = "sky" }, -- le ciel de minuit, puis la plongée dans le Gouffre
	{ at = 9.08, set = "gallery", id = "alley" },
	{ at = 14.15, set = "gallery", id = "statue" },
	{ at = 16.7, set = "gallery", id = "painting" },
	{ at = 19.2, set = "gallery", id = "crane" },
	{ at = 24.25, set = "egypt", id = "alley" },
	{ at = 29.3, set = "egypt", id = "statue" },
	{ at = 31.8, set = "egypt", id = "mask" },
	{ at = 36.86, set = "trade", id = "swap" },
	{ at = 41.85, set = "door", id = "seal" },
	{ at = 50.13, set = "vortex", id = "title" },
	{ at = 54.6, set = "eye", id = "calm" }, -- noir et silence, puis le fond du Gouffre
	{ at = 62.16, set = "eye", id = "crack" },
	{ at = 66.9, set = "eye", id = "eye" }, -- l'œil s'ouvre à 68,56
	{ at = 77.1, set = "eye", id = "date" }, -- noir : la date
} :: { Shot }

-- `kind` : "line" (phrase en bas), "date" (grand titre au centre), "whisper" (phrase du leak).
export type Caption = { from: number, to: number, kind: string, title: string, sub: string? }
Film.Captions = {
	{ from = 9.6, to = 13.9, kind = "line", title = "film.dug" },
	{ from = 14.4, to = 18.9, kind = "line", title = "film.restored" },
	{ from = 19.6, to = 23.9, kind = "line", title = "film.built" },
	{ from = 26.75, to = 31.5, kind = "line", title = "film.egypt" },
	{ from = 37.1, to = 41.6, kind = "date", title = "film.date1", sub = "film.date1.sub" },
	{ from = 44.35, to = 48.4, kind = "date", title = "film.date2", sub = "film.date2.sub" },
	{ from = 50.4, to = 54.3, kind = "date", title = "film.title", sub = "film.title.sub" },
	{ from = 71.2, to = 76.9, kind = "whisper", title = "film.leak" },
	{ from = 77.3, to = 82.6, kind = "date", title = "film.leak.date" },
} :: { Caption }

-- Bruitages (Pro Sound Effects, fournis par Roblox). `seconds` : coupé après.
export type Cue = { at: number, id: string, volume: number, speed: number, seconds: number? }
Film.Cues = {
	{ at = 41.85, id = "rbxassetid://9125874634", volume = 0.45, speed = 0.8, seconds = 6 }, -- pierre qui bouge
	{ at = 50.13, id = "rbxassetid://9125484367", volume = 0.9, speed = 0.9 },
	{ at = 55.5, id = "rbxassetid://9112795463", volume = 0.7, speed = 0.8, seconds = 22 }, -- grondement
	{ at = 62.16, id = "rbxassetid://9125874634", volume = 1, speed = 0.75, seconds = 5 },
	{ at = 65.4, id = "rbxassetid://9118587493", volume = 0.9, speed = 0.6 }, -- les dalles tombent
	{ at = 68.56, id = "rbxassetid://9113973119", volume = 1, speed = 0.45 }, -- souffle de la bête
	{ at = 73.6, id = "rbxassetid://9119302978", volume = 0.6, speed = 0.7, seconds = 3.2 }, -- sifflement
	{ at = 77.1, id = "rbxassetid://9125484367", volume = 1, speed = 0.7 },
} :: { Cue }

-- Coups qui secouent l'image : { temps, force }.
Film.Hits = {
	{ 0, 0.5 },
	{ 24.25, 0.4 },
	{ 34.35, 0.6 },
	{ 46.95, 0.5 },
	{ 50.13, 1 },
	{ 62.16, 1.3 },
	{ 65.4, 1 },
	{ 68.56, 0.7 },
} :: { { number } }

return Film
