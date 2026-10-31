--!strict

-- Mise en forme des nombres pour l'interface (pièces, prix, revenu). Fonctions pures.

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

local Format = {}

-- 999 -> "999", 1250 -> "1.25K", 5_000_000 -> "5M", 40_000_000 -> "40M".
function Format.number(value: number): string
	if value ~= value then
		return "0"
	end
	if value < 1000 then
		return tostring(math.max(0, math.floor(value)))
	end
	local scaled = value
	local index = 1
	while scaled >= 1000 and index < #SUFFIXES do
		scaled /= 1000
		index += 1
	end
	local text
	if scaled < 10 then
		text = string.format("%.2f", scaled)
	elseif scaled < 100 then
		text = string.format("%.1f", scaled)
	else
		text = string.format("%d", math.floor(scaled))
	end
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text .. SUFFIXES[index]
end

return Format
