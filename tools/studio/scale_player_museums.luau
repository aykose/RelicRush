-- Agrandit les 11 musées de JOUEURS (Workspace.Museums, hors musée des Services) à l'échelle Settings.Museum.scale : sol, murs, piliers et poutres de la façade, socles, salle de coffres, point
-- d'apparition, enseigne. Chaque musée est un Model : Model:ScaleTo agrandit tout autour de son pivot. Le bord AVANT du sol (côté plaza) reste ensuite au même endroit : le musée est décalé vers
-- l'extérieur de la moitié de l'agrandissement de sa profondeur (les musées sont tournés vers le centre de la plaza). Rejouable : ScaleTo est absolu (rien ne change si l'échelle est déjà
-- la bonne) et le décalage n'a lieu qu'une fois par échelle (attribut ScaleApplied). Le code qui en dépend lit la même valeur : Settings.Museum.scale (MuseumLayout, portées, hauteur d'affichage).
-- À exécuter en mode EDIT (outil execute_luau). Penser à enregistrer la place (Ctrl+S) : le décor vit dans la place, pas dans git.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SCALE = require(ReplicatedStorage.Shared.Config.Settings:Clone()).Museum.scale

local out = {}
for _, museum in workspace.Museums:GetChildren() do
	if museum:IsA("Model") and museum:GetAttribute("Services") ~= true then
		local floor = museum:FindFirstChild("Floor") :: BasePart
		local previous = museum:GetAttribute("ScaleApplied")
		if previous ~= SCALE and floor ~= nil then
			-- Bord avant du sol AVANT : on s'en sert pour recaler après l'agrandissement.
			local front = floor.CFrame * CFrame.new(0, 0, -floor.Size.Z / 2)
			museum:ScaleTo(SCALE)
			local newFront = floor.CFrame * CFrame.new(0, 0, -floor.Size.Z / 2)
			-- Décalage horizontal qui ramène le bord avant à sa place d'origine (vers l'extérieur de la plaza).
			local delta = Vector3.new(front.Position.X - newFront.Position.X, 0, front.Position.Z - newFront.Position.Z)
			museum:PivotTo(museum:GetPivot() + delta)
			museum:SetAttribute("ScaleApplied", SCALE)
			table.insert(out, string.format("%s : x%.2f, décalé de %.1f studs", museum.Name, SCALE, delta.Magnitude))
		else
			table.insert(out, museum.Name .. " : déjà à l'échelle " .. tostring(previous))
		end
	end
end
return table.concat(out, "\n")
