--!strict

-- Habille une relique de son modèle 3D (Config/RelicModels) au lieu de la gemme. La pièce racine (la gemme, ancrée, déjà déplacée et animée par MuseumView) reste le support : le modèle est une
-- MeshPart soudée dessus, colorée par la rareté (les modèles sont monochromes). Le chargement du maillage est ASYNCHRONE (AssetService:CreateMeshPartAsync) : pendant l'attente, ou si le
-- chargement échoue, ou si la relique n'a pas de modèle, la gemme reste visible : rien ne casse, rien ne bloque. Les maillages chargés sont gardés en cache (un gabarit par modèle).
-- Tout est local au client (affichage) ; le serveur ne sait rien des modèles.

local AssetService = game:GetService("AssetService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RelicModels = require(ReplicatedStorage.Shared.Config.RelicModels)
local RelicInfo = require(ReplicatedStorage.Shared.RelicInfo)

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
-- `mutationId` (optionnel) : relique mutée -> aura à la couleur de la mutation. Retour du 2026-12-22 (« musée trop lumineux, et les
-- reliques dedans » + « aura pour les reliques mutées ») : l'aura de RARETÉ sur chaque relique (insensible à la lumière) éclairait tout
-- le musée ; elle n'existe plus que sur les reliques mutées, et elle y est un peu plus nette pour se voir de loin.
function ModelView.apply(
	root: BasePart,
	itemId: string,
	color: Color3,
	transparency: number,
	scale: number?,
	mutationId: string?
)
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
		-- Modèle v2 : les couleurs du monde sont dans la texture (aucune teinte). Modèle v1 sans texture : teinté par la rareté.
		skin.Material = Enum.Material.SmoothPlastic
		if def.texture ~= nil then
			skin.TextureID = def.texture
			skin.Color = Color3.new(1, 1, 1)
		elseif def.color ~= nil then
			skin.Color = def.color -- relique en or massif (Le Sarcophage d'or)
			skin.Material = Enum.Material.Metal
		else
			skin.Color = color
		end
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
		-- Aura des reliques mutées seulement (un seul ImageLabel : pas de limite de nombre, contrairement à Highlight).
		local mutation = if mutationId ~= nil then RelicInfo.getMutation(mutationId) else nil
		if mutation ~= nil then
			local aura = Instance.new("BillboardGui")
			aura.Name = "Aura"
			aura.Size = UDim2.fromScale(
				RelicModels.displayStuds * (scale or 1) * RelicModels.auraScale,
				RelicModels.displayStuds * (scale or 1) * RelicModels.auraScale
			)
			aura.AlwaysOnTop = false
			aura.LightInfluence = 0
			aura.MaxDistance = 70
			aura.Adornee = skin
			local glow = Instance.new("ImageLabel")
			glow.Size = UDim2.fromScale(1, 1)
			glow.BackgroundTransparency = 1
			glow.Image = RelicModels.auraImage
			glow.ImageColor3 = mutation.color
			glow.ImageTransparency = math.clamp(
				RelicModels.mutationAuraTransparency + transparency * (1 - RelicModels.mutationAuraTransparency),
				0,
				1
			)
			glow.Parent = aura
			aura.Parent = skin
		end
		-- Tableau : la toile plane (avec sa peinture en TextureID quand elle en a une) est une pièce séparée soudée au cadre.
		local canvasDef = RelicModels.canvasOf(itemId)
		if canvasDef ~= nil then
			local unit = RelicModels.displayStuds * (scale or 1)
			local function attach(canvasTemplate: MeshPart?)
				if canvasTemplate == nil or skin.Parent == nil or skin:FindFirstChild("Canvas") ~= nil then
					return
				end
				local canvas = canvasTemplate:Clone()
				canvas.Name = "Canvas"
				canvas.Size = canvasDef.size * unit
				canvas.Color = if canvasDef.image ~= nil then Color3.new(1, 1, 1) else RelicModels.canvasColor
				canvas.TextureID = canvasDef.image or ""
				canvas.Material = Enum.Material.SmoothPlastic
				canvas.Transparency = transparency
				canvas.Anchored = false
				canvas.CanCollide = false
				canvas.CanQuery = false
				canvas.CanTouch = false
				canvas.CastShadow = false
				canvas.Massless = true
				canvas.CFrame = skin.CFrame * CFrame.new(canvasDef.offset * unit)
				local canvasWeld = Instance.new("WeldConstraint")
				canvasWeld.Part0 = skin
				canvasWeld.Part1 = canvas
				canvasWeld.Parent = canvas
				canvas.Parent = skin
			end
			local canvasReady = withTemplate(key .. "_canvas", canvasDef.mesh, attach)
			if canvasReady ~= nil then
				attach(canvasReady)
			end
		end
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

-- Aperçu 3D d'une relique dans un ViewportFrame (écran de révélation) : la pièce tourne doucement. Rend nil si la relique n'a pas de modèle (l'appelant garde son icône) ; sinon le cadre
-- est créé tout de suite et se remplit quand le maillage est chargé (ou reste vide si le chargement échoue).
-- `onStill` (Catalogue, 2026-12-22) : la relique reste IMMOBILE, de face un peu tournée (une grille de 32 aperçus ne coûte rien, Roblox ne les
-- redessine pas) ; appelée quand le modèle est là, pour retirer l'icône d'attente.
function ModelView.preview(
	parent: GuiObject,
	itemId: string,
	color: Color3,
	props: { [string]: any },
	onStill: (() -> ())?
): ViewportFrame?
	local def = RelicModels.get(itemId)
	if def == nil then
		return nil
	end
	local viewport = Instance.new("ViewportFrame")
	for key, value in props do
		(viewport :: any)[key] = value
	end
	viewport.BackgroundTransparency = 1
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(0.7, 0.55, 1.9), Vector3.new(0, 0.05, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = parent
	local key = RelicModels.Aliases[itemId] or itemId
	local function build(template: MeshPart?)
		if template == nil or viewport.Parent == nil then
			return
		end
		local mesh = template:Clone()
		mesh.Size = def.size
		mesh.Material = Enum.Material.SmoothPlastic
		if def.texture ~= nil then
			mesh.TextureID = def.texture
			mesh.Color = Color3.new(1, 1, 1)
		elseif def.color ~= nil then
			mesh.Color = def.color
			mesh.Material = Enum.Material.Metal
		else
			mesh.Color = color
		end
		mesh.Anchored = true
		-- L'avant des modèles est à -Z et la caméra à +Z : un demi-tour montre la face.
		mesh.CFrame = if onStill ~= nil then CFrame.Angles(0, math.pi, 0) else CFrame.new()
		mesh.Parent = viewport
		-- Tableau : la toile tourne avec le cadre.
		local canvasDef = RelicModels.canvasOf(itemId)
		local canvasMesh: MeshPart? = nil
		if canvasDef ~= nil then
			local canvasTemplate = withTemplate(key .. "_canvas", canvasDef.mesh, function(loaded)
				if loaded ~= nil and viewport.Parent ~= nil and canvasMesh == nil then
					local made = loaded:Clone()
					made.Size = canvasDef.size
					made.Color = if canvasDef.image ~= nil then Color3.new(1, 1, 1) else RelicModels.canvasColor
					made.TextureID = canvasDef.image or ""
					made.Anchored = true
					made.CFrame = mesh.CFrame * CFrame.new(canvasDef.offset)
					made.Parent = viewport
					canvasMesh = made
				end
			end)
			if canvasTemplate ~= nil then
				local made = canvasTemplate:Clone()
				made.Size = canvasDef.size
				made.Color = if canvasDef.image ~= nil then Color3.new(1, 1, 1) else RelicModels.canvasColor
				made.TextureID = canvasDef.image or ""
				made.Anchored = true
				made.CFrame = mesh.CFrame * CFrame.new(canvasDef.offset)
				made.Parent = viewport
				canvasMesh = made
			end
		end
		if onStill ~= nil then
			onStill()
			return
		end
		local angle = math.pi - 0.5 -- commence de face (l'avant des modèles est à -Z)
		local connection: RBXScriptConnection
		connection = game:GetService("RunService").RenderStepped:Connect(function(dt)
			if viewport.Parent == nil then
				connection:Disconnect()
				return
			end
			angle += dt * 0.9
			mesh.CFrame = CFrame.Angles(0, angle, 0)
			if canvasMesh ~= nil and canvasDef ~= nil then
				canvasMesh.CFrame = mesh.CFrame * CFrame.new(canvasDef.offset)
			end
		end)
	end
	local ready = withTemplate(key, def.mesh, build)
	if ready ~= nil then
		build(ready)
	end
	return viewport
end

return ModelView
