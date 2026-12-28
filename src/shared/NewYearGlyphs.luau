--!strict

-- Chiffres et lettres en 3D du spectacle de minuit (NewYearShow) : règles PURES. Chaque signe est dessiné par des traits (hauteur 1) ; `layout` rend les
-- morceaux à fabriquer : des barres et des ronds aux jointures. Ajouter un signe = ajouter une ligne dans `build`.

local NewYearGlyphs = {}

type Point = { number } -- { x, y }, y = 0 en bas
type Glyph = { width: number, strokes: { { Point } } }
export type Piece = { x: number, y: number, angle: number, length: number } -- length = 0 : un rond

NewYearGlyphs.STROKE = 0.19 -- épaisseur du trait
local GAP = 0.15
local LINE = 1.55
local SPACE = 0.3

-- Arc d'ellipse, angles en degrés (0 = droite, 90 = haut).
local function arc(cx: number, cy: number, rx: number, ry: number, from: number, to: number, count: number): { Point }
	local points = {}
	for index = 0, count do
		local angle = math.rad(from + (to - from) * index / count)
		table.insert(points, { cx + math.cos(angle) * rx, cy + math.sin(angle) * ry })
	end
	return points
end

local function join(...: { Point }): { Point }
	local all = {}
	for _, points in { ... } do
		for _, point in points do
			table.insert(all, point)
		end
	end
	return all
end

-- `detail` : finesse des courbes (1 = normal ; plus haut pour un grand chiffre seul).
local function build(detail: number): { [string]: Glyph }
	local function curve(cx: number, cy: number, rx: number, ry: number, from: number, to: number, count: number)
		return arc(cx, cy, rx, ry, from, to, math.ceil(count * detail))
	end
	local E_STROKES = { { { 0.5, 1 }, { 0, 1 }, { 0, 0 }, { 0.5, 0 } }, { { 0, 0.5 }, { 0.42, 0.5 } } }

	local glyphs: { [string]: Glyph } = {
		["0"] = { width = 0.6, strokes = { curve(0.3, 0.5, 0.3, 0.5, 0, 360, 18) } },
		["1"] = { width = 0.28, strokes = { { { 0, 0.78 }, { 0.28, 1 }, { 0.28, 0 } } } },
		["2"] = {
			width = 0.6,
			strokes = { join(curve(0.3, 0.7, 0.3, 0.3, 170, -35, 9), { { 0, 0 }, { 0.6, 0 } }) },
		},
		["3"] = {
			width = 0.58,
			strokes = { join(curve(0.28, 0.76, 0.26, 0.24, 155, -90, 9), curve(0.28, 0.26, 0.3, 0.26, 90, -155, 10)) },
		},
		["4"] = { width = 0.62, strokes = { { { 0.45, 0 }, { 0.45, 1 }, { 0, 0.3 }, { 0.62, 0.3 } } } },
		["5"] = {
			width = 0.6,
			strokes = {
				join({ { 0.54, 1 }, { 0.1, 1 }, { 0.06, 0.55 } }, curve(0.28, 0.32, 0.32, 0.32, 115, -150, 11)),
			},
		},
		["6"] = { width = 0.6, strokes = { curve(0.3, 0.3, 0.3, 0.3, 0, 360, 14), { { 0.42, 1 }, { 0.04, 0.42 } } } },
		["7"] = { width = 0.58, strokes = { { { 0, 1 }, { 0.58, 1 }, { 0.2, 0 } } } },
		["8"] = {
			width = 0.6,
			strokes = { curve(0.3, 0.77, 0.24, 0.23, 0, 360, 13), curve(0.3, 0.27, 0.3, 0.27, 0, 360, 14) },
		},
		["9"] = { width = 0.6, strokes = { curve(0.3, 0.7, 0.3, 0.3, 0, 360, 14), { { 0.56, 0.58 }, { 0.18, 0 } } } },
		[":"] = { width = 0, strokes = { { { 0, 0.25 } }, { { 0, 0.72 } } } },
		["!"] = { width = 0, strokes = { { { 0, 1 }, { 0, 0.36 } }, { { 0, 0 } } } },
		A = { width = 0.7, strokes = { { { 0, 0 }, { 0.35, 1 }, { 0.7, 0 } }, { { 0.12, 0.32 }, { 0.58, 0.32 } } } },
		B = {
			width = 0.57,
			strokes = {
				join({ { 0, 0.52 }, { 0, 1 } }, curve(0.28, 0.76, 0.24, 0.24, 90, -90, 6), { { 0, 0.52 } }),
				join({ { 0, 0.52 }, { 0, 0 } }, curve(0.3, 0.26, 0.27, 0.26, -90, 90, 6)),
			},
		},
		E = { width = 0.5, strokes = E_STROKES },
		["É"] = { width = 0.5, strokes = { E_STROKES[1], E_STROKES[2], { { 0.2, 1.27 }, { 0.38, 1.4 } } } },
		H = {
			width = 0.58,
			strokes = { { { 0, 0 }, { 0, 1 } }, { { 0.58, 0 }, { 0.58, 1 } }, { { 0, 0.5 }, { 0.58, 0.5 } } },
		},
		N = { width = 0.6, strokes = { { { 0, 0 }, { 0, 1 }, { 0.6, 0 }, { 0.6, 1 } } } },
		O = { width = 0.76, strokes = { curve(0.38, 0.5, 0.38, 0.5, 0, 360, 16) } },
		P = {
			width = 0.55,
			strokes = { join({ { 0, 0 }, { 0, 1 } }, curve(0.28, 0.72, 0.27, 0.28, 90, -90, 7), { { 0, 0.44 } }) },
		},
		R = {
			width = 0.58,
			strokes = {
				join({ { 0, 0 }, { 0, 1 } }, curve(0.28, 0.72, 0.27, 0.28, 90, -90, 7), { { 0, 0.44 } }),
				{ { 0.28, 0.44 }, { 0.58, 0 } },
			},
		},
		W = { width = 0.96, strokes = { { { 0, 1 }, { 0.24, 0 }, { 0.48, 0.8 }, { 0.72, 0 }, { 0.96, 1 } } } },
		Y = { width = 0.66, strokes = { { { 0, 1 }, { 0.33, 0.5 }, { 0.66, 1 } }, { { 0.33, 0.5 }, { 0.33, 0 } } } },
	}
	return glyphs
end

local GLYPHS = build(1)
local SMOOTH = build(2)

function NewYearGlyphs.has(char: string): boolean
	return char == " " or char == "\n" or GLYPHS[char] ~= nil
end

local function characters(value: string): { string }
	local list = {}
	for _, code in utf8.codes(value) do
		table.insert(list, utf8.char(code))
	end
	return list
end
NewYearGlyphs.characters = characters

-- Morceaux du texte, centrés sur (0, 0), pour des lettres de hauteur 1. Un signe inconnu compte comme une espace.
function NewYearGlyphs.layout(value: string, smooth: boolean?): { Piece }
	local glyphs = if smooth then SMOOTH else GLYPHS
	local pieces: { Piece } = {}
	local lines = string.split(value, "\n")
	for row, line in lines do
		local first = #pieces + 1
		local x = 0
		local right = 0
		for _, char in characters(line) do
			local glyph = glyphs[char]
			if glyph == nil then
				x += SPACE
				continue
			end
			local bottom = ((#lines + 1) / 2 - row) * LINE - 0.5
			for _, stroke in glyph.strokes do
				for index, point in stroke do
					local px, py = x + point[1], bottom + point[2]
					local previous = stroke[index - 1]
					if previous ~= nil then
						local dx, dy = point[1] - previous[1], point[2] - previous[2]
						table.insert(pieces, {
							x = px - dx / 2,
							y = py - dy / 2,
							angle = math.atan2(dy, dx),
							length = math.sqrt(dx * dx + dy * dy),
						})
					end
					table.insert(pieces, { x = px, y = py, angle = 0, length = 0 })
				end
			end
			right = x + glyph.width
			x = right + NewYearGlyphs.STROKE + GAP
		end
		for index = first, #pieces do
			pieces[index].x -= right / 2
		end
	end
	return pieces
end

return NewYearGlyphs
