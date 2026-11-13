-- Allonge les 11 musées de JOUEURS vers le fond (côté extérieur de la plaza) pour faire de la place à 10 vitrines de plus : le sol tenait 20 vitrines alors que les Rebirths en donnent jusqu'à
-- 30 (Settings.Museum.maxSlots). Deux rangées de plus (z = 21 et 29 dans le repère de base de MuseumLayout : 6 + 4 places, l'allée centrale reste libre jusqu'à la salle de coffres) = 30.
-- La profondeur ajoutée est EXTRA_BASE x Settings.Museum.scale. Le bord AVANT du sol (la porte) ne bouge pas :
--   * les pièces qui couvrent toute la profondeur (murs latéraux, corniches) sont ÉTIRÉES ;
--   * les pièces du fond (murs du fond, salle de coffres et ses socles 101+) sont DÉCALÉES vers le fond ;
--   * les socles de vitrine 1 à 99 et le point d'apparition ne bougent pas.
-- Rejouable : l'attribut DepthExtended mémorise la profondeur déjà ajoutée (rien n'est refait si elle est identique). À exécuter en mode EDIT (outil execute_luau).
-- Penser à enregistrer la place (Ctrl+S) : le décor vit dans la place, pas dans git. MuseumLayout contient les positions des vitrines 21 à 30.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SCALE = require(ReplicatedStorage.Shared.Config.Settings:Clone()).Museum.scale
local EXTRA_BASE = 16
local EXTRA = EXTRA_BASE * SCALE

local out = {}
for _, museum in workspace.Museums:GetChildren() do
	if museum:IsA("Model") and museum:GetAttribute("Services") ~= true then
		if museum:GetAttribute("DepthExtended") == EXTRA then
			table.insert(out, museum.Name .. " : déjà allongé")
			continue
		end
		local floor = museum:FindFirstChild("Floor") :: BasePart
		local frame = floor.CFrame -- repère du sol AVANT toute modification
		local forward = frame:VectorToWorldSpace(Vector3.new(0, 0, 1)) -- vers le fond du musée
		local stretched, moved = 0, 0
		for _, part in museum:GetDescendants() do
			if part:IsA("BasePart") and part ~= floor and part.Name ~= "Spawn" then
				local isLowSlot = false
				if part.Parent ~= nil and part.Parent.Name == "Pedestals" then
					local number = tonumber(string.match(part.Name, "^Slot_(%d+)$"))
					isLowSlot = number ~= nil and number < 100
				end
				if not isLowSlot then
					local rel = frame:ToObjectSpace(part.CFrame)
					-- Axe de la pièce qui pointe le long du Z du sol, et son étendue dans cette direction.
					local axes = { rel.XVector.Z, rel.YVector.Z, rel.ZVector.Z }
					local axis, best = 1, 0
					for i, value in axes do
						if math.abs(value) > best then
							axis, best = i, math.abs(value)
						end
					end
					local sizes = { part.Size.X, part.Size.Y, part.Size.Z }
					local extentZ = 0
					for i, value in axes do
						extentZ += math.abs(value) * sizes[i]
					end
					if extentZ >= 30 * SCALE then
						-- Couvre toute la profondeur : on l'étire vers le fond (le bord avant reste en place).
						sizes[axis] += EXTRA
						part.Size = Vector3.new(sizes[1], sizes[2], sizes[3])
						part.CFrame = part.CFrame + forward * (EXTRA / 2)
						stretched += 1
					elseif rel.Position.Z > 10 * SCALE then
						part.CFrame = part.CFrame + forward * EXTRA
						moved += 1
					end
				end
			end
		end
		floor.Size = Vector3.new(floor.Size.X, floor.Size.Y, floor.Size.Z + EXTRA)
		floor.CFrame = frame + forward * (EXTRA / 2)
		museum:SetAttribute("DepthExtended", EXTRA)
		table.insert(out, string.format("%s : sol %s, %d pièces étirées, %d décalées", museum.Name, tostring(floor.Size), stretched, moved))
	end
end
return string.format("profondeur ajoutée %.1f studs\n%s", EXTRA, table.concat(out, "\n"))
