--!strict

-- Règles PURES de la présentation des boutons (Config/Guide) : quel bouton montrer, lequel présenter. Aucun service, testées par Lune.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local Guide = require(ReplicatedStorage.Shared.Config.Guide)

export type Context = {
	tutorialDone: boolean,
	goal: number, -- numéro de l'objectif en cours (0 = pas encore reçu)
	rebirths: number,
	seen: { [string]: boolean }, -- présentations déjà faites
	bag: number, -- Gangues dans le sac
	working: number, -- Gangues à l'Atelier : en attente, en cours ou prêtes
	cards: boolean, -- une carte (relique trouvée...) est ouverte ou vient de l'être
	toolsWait: number, -- secondes depuis que le joueur peut améliorer sa pioche
	atHome: boolean, -- dans son musée
	canBuyPickaxe: boolean,
	giftReady: boolean,
}

local GuideRules = {}

-- Débutant : le tutoriel est fini, les premiers objectifs ne le sont pas.
function GuideRules.isBeginner(ctx: Context): boolean
	return ctx.tutorialDone and ctx.rebirths == 0 and ctx.goal <= #Goals.List
end

-- L'objectif « Améliore ta pioche » est là et le joueur a les pièces.
function GuideRules.toolsWanted(ctx: Context): boolean
	return ctx.goal >= 3 and ctx.canBuyPickaxe
end

-- Ce bouton est-il utile maintenant ?
function GuideRules.isDue(id: string, ctx: Context): boolean
	if ctx.goal < 1 then
		return false
	elseif id == "g_bag" then
		return ctx.bag >= 1
	elseif id == "g_home" then
		return ctx.bag >= Guide.HomeBag and not ctx.atHome
	elseif id == "g_workshop" then
		return ctx.bag >= 1 and ctx.atHome
	elseif id == "g_tools" then
		return GuideRules.toolsWanted(ctx)
			and not ctx.cards
			and (ctx.working == 0 or ctx.toolsWait >= Guide.ToolsMaxWait)
	elseif id == "g_gifts" then
		return ctx.goal >= Guide.GiftGoal and ctx.giftReady
	end
	return false
end

-- Le prochain bouton à présenter, ou nil.
function GuideRules.nextEntry(ctx: Context): Guide.Entry?
	if not GuideRules.isBeginner(ctx) then
		return nil
	end
	for _, entry in Guide.List do
		if not ctx.seen[entry.id] and GuideRules.isDue(entry.id, ctx) then
			return entry
		end
	end
	return nil
end

-- Ce bouton doit-il être à l'écran ? `id` vient de Guide.List ou de Guide.Later.
function GuideRules.isShown(id: string, ctx: Context): boolean
	if not ctx.tutorialDone then
		return false
	elseif not GuideRules.isBeginner(ctx) then
		return true
	end
	local goal = Guide.Later[id]
	if goal ~= nil then
		return ctx.goal >= goal
	end
	return ctx.seen[id] == true or GuideRules.isDue(id, ctx)
end

-- Premier objectif, la Gangue de nuit : le chemin au sol mène à son socle.
function GuideRules.wantsNight(ctx: Context): boolean
	return GuideRules.isBeginner(ctx) and ctx.goal == 1
end

-- Rien dans le sac ni sur les tables pendant l'objectif « 3 reliques » : le chemin au sol mène au Gouffre.
function GuideRules.wantsPit(ctx: Context): boolean
	return GuideRules.isBeginner(ctx) and ctx.goal == 2 and ctx.bag == 0 and ctx.working == 0
end

return GuideRules
