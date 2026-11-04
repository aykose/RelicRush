--!strict

-- Conformité Roblox côté SERVEUR : lit la politique de chaque joueur (PolicyService:GetPolicyInfoForPlayerAsync) une fois à l'arrivée, la garde en mémoire et la publie
-- en attributs d'AFFICHAGE (le serveur ne les relit jamais ; le client s'en sert seulement pour masquer ou proposer une autre offre).
-- Tant que la réponse n'est pas arrivée, ou si l'appel échoue, la décision est RESTRICTIVE (voir PolicyRules). Aucune caisse ne se paie en Robux pour l'instant et l'échange n'existe pas encore :
-- ce service est le point d'appel UNIQUE que la boutique de caisses (étape 4) et l'échange (MAJ 3) devront consulter avant d'agir.

local Players = game:GetService("Players")
local PolicyServiceRoblox = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PolicyRules = require(ReplicatedStorage.Shared.PolicyRules)

local PolicyService = {}

local decisions: { [Player]: PolicyRules.Decision } = {}

local function publish(player: Player, decision: PolicyRules.Decision)
	player:SetAttribute("PaidRandomRestricted", decision.paidRandomRestricted)
	player:SetAttribute("PaidTradingAllowed", decision.paidTradingAllowed)
end

local function load(player: Player)
	decisions[player] = PolicyRules.Restrictive
	publish(player, PolicyRules.Restrictive)
	local ok, info = pcall(function()
		return PolicyServiceRoblox:GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok then
		warn(`[PolicyService] politique indisponible pour {player.Name} : on reste restrictif`)
		return
	end
	if player.Parent == nil then
		return
	end
	local decision = PolicyRules.decide(info)
	decisions[player] = decision
	publish(player, decision)
end

function PolicyService.decisionFor(player: Player): PolicyRules.Decision
	return decisions[player] or PolicyRules.Restrictive
end

-- Les caisses payantes en tirage aléatoire ne doivent être proposées que si cette fonction rend true.
function PolicyService.mayOfferPaidRandom(player: Player): boolean
	return PolicyRules.mayOfferPaidRandom(PolicyService.decisionFor(player))
end

-- Une relique/objet payant peut-il être échangé par ce joueur ? (À consulter pour les DEUX joueurs d'un échange.)
function PolicyService.mayTrade(player: Player, itemIsPaid: boolean): boolean
	return PolicyRules.mayTrade(PolicyService.decisionFor(player), itemIsPaid)
end

function PolicyService.init()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(load, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		decisions[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
end

return PolicyService
