--!strict

-- Habille une relique de son modèle 3D (Config/RelicModels) au lieu de la gemme. La pièce racine (la gemme, ancrée, déjà déplacée et animée par MuseumView) reste le support : le modèle est une
-- MeshPart soudée dessus, colorée par la rareté (les modèles sont monochromes). Le chargement du maillage est ASYNCHRONE (AssetService:CreateMeshPartAsync) : pendant l'attente, ou si le
-- chargement échoue, ou si la relique n'a pas de modèle, la gemme reste visible : rien ne casse, rien ne bloque. Les maillages chargés sont gardés en cache (un gabarit par modèle).
-- Tout est local au client (affichage) ; le serveur ne sait rien des modèles.

local AssetService = game:GetService("AssetService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)

local ModelView = {}

local templates: { [string]: MeshPart } = {}
local loading: { [string]: { (MeshPart?) -> () } } = {} -- clé de modèle -> fonctions à appeler quand le chargement finit

local function createMesh(meshId: string): MeshPart?
	local ok, result = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId))
	end)
	if ok and result ~= nil then
		return result
	end
	warn(`[ModelView] chargement du modèle {meshId} impossible : {tostring(result)}`)
	return nil
end

-- Rend le gabarit s'il est en cache ; sinon lance le chargement et rappelle `onReady` quand il est prêt (nil si échec).
local function withTemplate(key: string, meshId: string, onReady: (MeshPart?) -> ()): MeshPart?
	local cached = templates[key]
	if cached ~= nil then
		return cached
	end
	local waiting = loading[key]
	if waiting ~= nil then
		table.insert(waiting, onReady)
		return nil
	end
	loading[key] = { onReady }
	task.spawn(function()
		local mesh = createMesh(meshId)
		if mesh ~= nil then
			templates[key] = mesh
		end
		local callbacks = loading[key] or {}
		loading[key] = nil
		for _, callback in callbacks do
			callback(mesh)
		end
	end)
	return nil
end

-- Retire le modèle d'une pièce racine (au retour dans le pool) : la gemme redevient visible au prochain `apply`.
function ModelView.clear(root: BasePart)
	local skin = root:FindFirstChild("Skin")
	if skin ~= nil then
		skin:Destroy()
	end
end

-- Habille `root` pour la relique `itemId`. `transparency` : celle voulue pour la relique (fantôme pendant un vol). Sans modèle prêt, la gemme garde cette transparence.
-- `scale` (optionnel, 1 par défaut) : multiplie la taille d'affichage (une relique portée est plus petite).
function ModelView.apply(root: BasePart, itemId: string, color: Color3, transparency: number, scale: number?)
	ModelView.clear(root)
	root.Transparency = transparency
	local def = RelicModels.get(itemId)
	if def == nil then
		return
	end
	local key = RelicModels.Aliases[itemId] or itemId
	local function build(template: MeshPart)
		-- La pièce racine a pu être rendue au pool ou réutilisée pour une autre relique pendant le chargement.
		if root.Parent == nil or root:GetAttribute("ItemId") ~= itemId or root:FindFirstChild("Skin") ~= nil then
			return
		end
		local skin = template:Clone()
		skin.Name = "Skin"
		skin.Size = def.size * RelicModels.displayStuds * (scale or 1)
		skin.Color = color
		skin.Material = Enum.Material.SmoothPlastic
		skin.Transparency = transparency
		skin.Anchored = false
		skin.CanCollide = false
		skin.CanQuery = false
		skin.CanTouch = false
		skin.CastShadow = false
		skin.Massless = true
		skin.CFrame = root.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = skin
		weld.Parent = skin
		skin.Parent = root
		root.Transparency = 1 -- la gemme s'efface derrière le modèle
	end
	local ready = withTemplate(key, def.mesh, function(template)
		if template ~= nil then
			build(template)
		end
	end)
	if ready ~= nil then
		build(ready)
	end
end

return ModelView
