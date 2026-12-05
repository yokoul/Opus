-- Metiers.lua sur un faux jeu : les métiers lus à la connexion, les recettes à l'ouverture de la fenêtre, et rien de
-- lu dans la fenêtre d'un autre (lien de métier)
local addon = arg[1] or "."
local ecoutes, cmds = {}, {}
local Opus = { db = {}, Msg = function () end, Normal = tostring, Gris = tostring,
	Ecoute = function (e, f) ecoutes[e] = f end, Commande = function (mot, _, _, f) cmds[mot] = f end, MonNom = function () return "Moi Meme" end }
time = os.time
C_Timer = { After = function (_, f) f() end }
UnitClass = function () return "Chasseur", "HUNTER" end
local niveau = 172
GetProfessions = function () return 6, nil, 5 end
GetProfessionInfo = function (i)
	if i == 6 then return "Travail du cuir", 1, niveau, 225, 1, 0, 165 end
	return "Cuisine", 1, 209, 225, 1, 0, 185
end
local lie = false
local RECETTES = { [10] = { "Tente du camp", true, 279978 }, [11] = { "Cape", false, 5 }, [12] = { "Armure légère", true, 2304 }, [13] = { "Ench. de cape", true, nil } }
C_TradeSkillUI = {
	IsTradeSkillReady = function () return true end,
	IsTradeSkillLinked = function () return lie end,
	GetBaseProfessionInfo = function () return { professionID = 165, professionName = "Travail du cuir", skillLevel = niveau, maxSkillLevel = 225, isPrimaryProfession = true } end,
	GetAllRecipeIDs = function () return { 10, 11, 12, 13 } end,
	GetRecipeInfo = function (id) return { recipeID = id, name = RECETTES[id][1], learned = RECETTES[id][2] } end,
	GetRecipeSchematic = function (id)
		return { outputItemID = RECETTES[id][3], reagentSlotSchematics = {
			{ reagentType = 1, quantityRequired = 5, reagents = { { itemID = 2318 } } },
			{ reagentType = 0, quantityRequired = 1, reagents = { { itemID = 999 } } },
			{ reagentType = 1, quantityRequired = 2, reagents = { { itemID = 2320 } } } } }
	end,
}
assert(loadfile(addon .. "/Metiers.lua"))(nil, Opus)

local function Dire (ok, quoi) print((ok and "ok     " or "ÉCHEC  ") .. quoi) end
Opus.db.diagMetiers = { 1 }
ecoutes.PLAYER_ENTERING_WORLD()
local ms, classe = Opus.MetiersDe("Moi Meme")
Dire(Opus.db.diagMetiers == nil, "le relevé du diagnostic est retiré")
Dire(#ms == 2 and ms[1].nom == "Travail du cuir" and ms[1].principal and ms[1].niveau == 172 and ms[2].nom == "Cuisine" and not ms[2].principal and classe == "HUNTER",
	"connexion : deux métiers, le principal d'abord, avec leur niveau")
Dire(ms[1].lu == nil and #ms[1].recettes == 0, "sans fenêtre, pas de recettes")

ecoutes.TRADE_SKILL_SHOW()
ms = Opus.MetiersDe("Moi Meme")
local r = ms[1].recettes
Dire(#r == 3 and r[1][2] == "Armure légère" and r[3][2] == "Tente du camp", "ouverture : les trois recettes apprises, triées par nom")
Dire(r[3][1] == 10 and r[3][3] == 279978 and r[3][4] == "2318:5,2320:2", "une recette : son numéro, son objet, ses composants de base")
Dire(r[2][2] == "Ench. de cape" and r[2][3] == false, "un enchantement : pas d'objet")
local c = Opus.ComposantsDe(r[3])
Dire(#c == 2 and c[1][1] == 2318 and c[1][2] == 5, "les composants se relisent")
Dire(ms[1].lu ~= nil, "le métier porte la date de lecture")

-- la fenêtre d'un autre joueur (lien) : rien ne change
RECETTES[11][2] = true
lie = true
ecoutes.TRADE_SKILL_LIST_UPDATE()
Dire(#Opus.MetiersDe("Moi Meme")[1].recettes == 3, "la fenêtre d'un autre joueur n'est pas lue")
lie = false
ecoutes.NEW_RECIPE_LEARNED()
Dire(#Opus.MetiersDe("Moi Meme")[1].recettes == 4, "une recette apprise fenêtre ouverte est relue")

-- un métier monte, l'autre est oublié : les recettes du premier restent, le second disparaît
niveau = 180
GetProfessions = function () return 6 end
ecoutes.SKILL_LINES_CHANGED()
ms = Opus.MetiersDe("Moi Meme")
Dire(#ms == 1 and ms[1].niveau == 180 and #ms[1].recettes == 4, "niveau mis à jour, métier oublié retiré, recettes gardées")
-- le jeu ne répond pas encore : on ne retire rien
GetProfessions = function () return nil end
ecoutes.SKILL_LINES_CHANGED()
Dire(#Opus.MetiersDe("Moi Meme") == 1, "sans réponse du jeu, rien n'est retiré")
Dire(Opus.ArtisansConnus()[1] == "Moi Meme", "le personnage est dans la liste des artisans")
cmds.metiers()
