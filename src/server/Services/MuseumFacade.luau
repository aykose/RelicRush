--!strict

-- Façade d'un musée de joueur : applique FacadeRules aux pièces de la place (couronne et enseigne posées sur le dernier étage, bandeau du
-- 2e niveau caché à 1 étage, colonnes allongées). Le dessin d'ORIGINE est mémorisé une fois (capture) et chaque application repart de lui :
-- passer de 1 à 6 étages puis revenir à 1 ne cumule jamais d'erreur. Une pièce cachée est retirée du musée (Parent = nil), pas transparente :
-- elle ne coûte plus rien aux téléphones. Ce qui se construit ou se joue dans le musée (sol, socles, étages) n'est jamais touché.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FacadeRules = require(ReplicatedStorage.Shared.FacadeRules)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)

local MuseumFacade = {}

type Piece = {
	part: BasePart,
	parent: Instance,
	cframe: CFrame,
	size: Vector3,
	bottom: number, -- hauteurs dans le repère du sol
	top: number,
	axis: Vector3, -- axe LOCAL de la pièce qui est vertical (un cylindre de colonne est couché : son axe X)
	behindBack: boolean,
}

local captured: { [Model]: { Piece } } = {}

local function verticalExtent(rotation: CFrame, size: Vector3): (number, Vector3)
	local x, y, z = math.abs(rotation.XVector.Y), math.abs(rotation.YVector.Y), math.abs(rotation.ZVector.Y)
	local axis = if x > y and x > z then Vector3.xAxis elseif z > y then Vector3.zAxis else Vector3.yAxis
	return x * size.X + y * size.Y + z * size.Z, axis
end

-- Resserre l'avant (colonnes, fronton, enseigne) vers l'axe du musée : dans la place, les façades de deux musées voisins se croisaient
-- (2026-12-28, « un petit espace entre les musées »). Les murs et le sol ne bougent pas.
local function narrowFront(model: Model, floor: BasePart)
	local scale = Settings.Museum.facade.frontScale
	local parts: { Instance } = { model:FindFirstChild("Sign") :: Instance }
	local facade = model:FindFirstChild("Facade")
	if facade ~= nil then
		for _, part in facade:GetDescendants() do
			table.insert(parts, part)
		end
	end
	for _, part in parts do
		if part:IsA("BasePart") then
			local relative = floor.CFrame:ToObjectSpace(part.CFrame)
			if relative.Position.Z < -floor.Size.Z / 2 then -- devant le sol : seulement la façade avant
				if math.abs(relative.Position.X) < 1 then
					part.Size *= Vector3.new(scale, 1, 1) -- pièce centrée (fronton, enseigne) : plus étroite
				end
				part.CFrame = floor.CFrame * (relative + Vector3.new(relative.Position.X * (scale - 1), 0, 0)) -- colonne : rapprochée, même grosseur
			end
		end
	end
end

-- Mémorise le dessin d'origine. À appeler une fois par musée, avant toute construction d'étage.
function MuseumFacade.capture(model: Model)
	local floor = model:FindFirstChild("Floor")
	if captured[model] ~= nil or floor == nil or not floor:IsA("BasePart") then
		return
	end
	narrowFront(model, floor)
	local pieces: { Piece } = {}
	local function add(part: BasePart)
		local relative = floor.CFrame:ToObjectSpace(part.CFrame)
		local height, axis = verticalExtent(relative, part.Size)
		local piece: Piece = {
			part = part,
			parent = part.Parent :: Instance,
			cframe = part.CFrame,
			size = part.Size,
			bottom = relative.Position.Y - height / 2,
			top = relative.Position.Y + height / 2,
			axis = axis,
			behindBack = relative.Position.Z > floor.Size.Z / 2 + Settings.Museum.facade.vaultDepth,
		}
		if FacadeRules.classify(piece.bottom, piece.top) ~= "keep" then
			table.insert(pieces, piece)
		end
	end
	local facade = model:FindFirstChild("Facade")
	if facade ~= nil then
		for _, part in facade:GetDescendants() do
			if part:IsA("BasePart") then
				add(part)
			end
		end
	end
	local sign = model:FindFirstChild("Sign")
	if sign ~= nil and sign:IsA("BasePart") then
		add(sign)
	end
	captured[model] = pieces
end

-- Met la façade à la hauteur de `floors` étages.
function MuseumFacade.apply(model: Model, floors: number)
	for _, piece in captured[model] or {} do
		local kind, delta, visible = FacadeRules.plan(piece.bottom, piece.top, floors, piece.behindBack)
		local part = piece.part
		if kind == "shaft" then
			part.Size = piece.size + piece.axis * delta
			part.CFrame = piece.cframe + Vector3.new(0, delta / 2, 0)
		elseif kind == "crown" then
			part.CFrame = piece.cframe + Vector3.new(0, delta, 0)
		end
		part.Parent = if visible then piece.parent else nil
	end
end

return MuseumFacade
