-- Guides des guichets : Bacon Hair (coiffure officielle Roblox 63690008) avec une tenue par menu. À exécuter en mode Édition ; rejouable.
-- À lancer APRÈS build_hub_booths (qui remet les anciens guides à casquette). Les poses des bras de la version en place ont été faites à la main : non recréées ici.
-- La tête et les cheveux sont HORS du personnage (modèle GuideHead) : dans le personnage, le Humanoid double la tête en jeu et elle avale les cheveux.
local Players, ServerStorage = game:GetService("Players"), game:GetService("ServerStorage")
local OUTFITS = {
	shop = { 138703413121284, 99858390543813 },
	market = { 104394078093282, 75445588778111 },
	quests = { 122477393462646, 108974672217218 },
	rebirth = { 113806374091620, 114754774333191 },
	catalogue = { 95760406769920, 80196385201112 },
	crates = { 95046682992367, 96994953505255 },
	season = { 126899322456456, 137137924258659 },
	daily = { 135346994500838, 129355548825572 },
}
local SKIN = Color3.fromRGB(255, 204, 153)
local old = ServerStorage:FindFirstChild("OldGuides") or Instance.new("Folder")
old.Name = "OldGuides"
old.Parent = ServerStorage
local log = {}
for menu, ids in OUTFITS do
	local booth = workspace.MenuHub["Booth_" .. menu]
	local before = booth["Guide_" .. menu]
	local cf, size = before:GetBoundingBox()
	local feet = cf.Position.Y - size.Y / 2
	local d = Instance.new("HumanoidDescription")
	d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = 1.05, 1, 1, 1
	d.HairAccessory = "63690008"
	d.Face = 144075659
	for _, k in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(d :: any)[k] = SKIN
	end
	local rig = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	rig.Name = "Guide_" .. menu
	for _, c in rig:GetDescendants() do
		if c:IsA("LuaSourceContainer") or c:IsA("Shirt") or c:IsA("Pants") then
			c:Destroy()
		end
	end
	local shirt, pants = Instance.new("Shirt"), Instance.new("Pants")
	shirt.ShirtTemplate, pants.PantsTemplate = "rbxassetid://" .. ids[1], "rbxassetid://" .. ids[2]
	shirt.Parent, pants.Parent = rig, rig
	local h = rig:FindFirstChildOfClass("Humanoid")
	h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local _, s0 = rig:GetBoundingBox()
	rig:ScaleTo(rig:GetScale() * 10.2 / s0.Y)
	rig:PivotTo(before:GetPivot())
	local c1, s1 = rig:GetBoundingBox()
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, feet - (c1.Position.Y - s1.Y / 2), 0))
	for _, p in rig:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		end
	end
	local head = rig.Head
	local top = Instance.new("Model")
	top.Name = "GuideHead"
	local classic = Instance.new("Part")
	classic.Name = "ClassicHead"
	classic.Color = SKIN
	classic.Size = Vector3.new(head.Size.Y * 2, head.Size.Y, head.Size.Y) / 1.2
	classic.CFrame = head.CFrame
	classic.Anchored, classic.CanCollide, classic.CanTouch, classic.CanQuery = true, false, false, false
	local shape = Instance.new("SpecialMesh")
	shape.MeshType, shape.Scale, shape.Parent = Enum.MeshType.Head, Vector3.one * 1.25, classic
	local face = Instance.new("Decal")
	face.Texture, face.Face, face.Parent = "rbxasset://textures/face.png", Enum.NormalId.Front, classic
	classic.Parent = top
	head.Transparency = 1
	local accessory = rig:FindFirstChildOfClass("Accessory")
	local hair = accessory.Handle
	hair.CFrame = head.CFrame * head.HairAttachment.CFrame * hair.HairAttachment.CFrame:Inverse()
	for _, c in hair:GetChildren() do
		if not c:IsA("SurfaceAppearance") then
			c:Destroy()
		end
	end
	hair.Name, hair.Parent = "Hair", top
	accessory:Destroy()
	local previous = booth:FindFirstChild("GuideHead")
	if previous then
		previous:Destroy()
	end
	top.Parent = booth
	local kept = old:FindFirstChild(before.Name)
	if kept then
		before:Destroy()
	else
		before.Parent = old
	end
	rig.Parent = booth
	local j = {}
	for _, q in rig:GetDescendants() do
		if q:IsA("Motor6D") or q:IsA("AnimationConstraint") then
			j[q.ClassName] = (j[q.ClassName] or 0) + 1
		end
	end
	table.insert(
		log,
		menu .. " " .. tostring(s1) .. " M6=" .. tostring(j.Motor6D) .. " AC=" .. tostring(j.AnimationConstraint)
	)
end
game:GetService("ChangeHistoryService"):SetWaypoint("Guides Bacon Hair")
return table.concat(log, "\n")
