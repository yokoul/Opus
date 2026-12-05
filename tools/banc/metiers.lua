-- Metiers.lua sur un faux jeu : les métiers lus à la connexion, les recettes à l'ouverture de la fenêtre, et rien de
-- lu dans la fenêtre d'un autre (lien de métier)
local addon = arg[1] or "."
local ecoutes, cmds = {}, {}
-- un client : son Opus, ses messages envoyés (le canal de guilde du banc les porte à l'autre)
local enLigne = { ["Moi Meme"] = true, ["Autre Joueur"] = true }
local function Client (nom)
	local o = { db = { recettes = {} }, Msg = function () end, Normal = tostring, Gris = tostring, envoyes = {}, recepteurs = {},
		FS = ";", RS = "~", MAX_MSG = 250, ecoutes = {}, cmds = {} }
	o.Ecoute = function (e, f) o.ecoutes[e] = o.ecoutes[e] or f end
	o.Commande = function (mot, _, _, f) o.cmds[mot] = f end
	o.MonNom = function () return nom end
	o.Envoyer = function (m) o.envoyes[#o.envoyes + 1] = m end
	o.EstMembre = function (n, expediteur) return n == expediteur end
	o.TrouverMembre = function (n) return enLigne[n] ~= nil and { nom = n, enLigne = enLigne[n], classe = "MAGE" } or nil end
	return o
end
local Opus = Client("Moi Meme")
ecoutes, cmds = Opus.ecoutes, Opus.cmds
time = os.time
local horloge = 1000
GetTime = function () return horloge end
IsInGuild = function () return true end
C_Timer = { After = function (_, f) f() end, NewTimer = function (_, f) f() return { Cancel = function () end } end }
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

-- le partage : un second client, sans métier, reçoit l'annonce, demande les recettes et les reçoit
local function Porter (de, vers, nom)
	local n = #de.envoyes
	for _, m in ipairs(de.envoyes) do
		local enregistrements, champs = {}, {}
		for e in (m .. "~"):gmatch("(.-)~") do enregistrements[#enregistrements + 1] = e end
		for c in (enregistrements[1] .. ";"):gmatch("(.-);") do champs[#champs + 1] = c end
		if vers.recepteurs[champs[1]] then vers.recepteurs[champs[1]](enregistrements, champs, nom) end
	end
	de.envoyes = {}
	return n
end
GetProfessions = function () return 6 end
local Autre = Client("Autre Joueur")
assert(loadfile(addon .. "/Metiers.lua"))(nil, Autre)
Opus.envoyes = {}
Opus.PublierMetiers()
Dire(#Opus.envoyes == 1 and Opus.envoyes[1]:match("^T;Moi Meme;HUNTER;165:180:225:1:4:%d+$") ~= nil, "l'annonce : " .. tostring(Opus.envoyes[1]))
Porter(Opus, Autre, "Moi Meme")
local am, _, distant = Autre.MetiersDe("Moi Meme")
Dire(distant and #am == 1 and am[1].nom == "Travail du cuir" and am[1].niveau == 180 and am[1].n == 4 and not am[1].aJour and #am[1].recettes == 0,
	"l'autre client connaît le métier, son niveau et le nombre de recettes, pas encore les recettes")
Dire(#Autre.ArtisansConnus() == 0 and #Autre.Artisans() == 1 and Autre.Artisans()[1].distant, "il est dans les artisans de la guilde, pas dans ses personnages")
Dire(Autre.DemanderRecettes("Moi Meme", 165) == "demande" and Autre.DemanderRecettes("Moi Meme", 165) == "attente", "la demande part une fois")
-- un imposteur annonce à la place d'un autre : refusé
Autre.recepteurs.T(nil, { "T", "Moi Meme", "MAGE", "171:300:300:1:9:5" }, "Un Tiers")
Dire(#Autre.MetiersDe("Moi Meme") == 1, "on n'annonce que son propre personnage")
Porter(Autre, Opus, "Autre Joueur")
Dire(#Opus.envoyes >= 1 and Opus.envoyes[1]:match("^t;Moi Meme;165;%d+;1;%d+~") ~= nil, "l'artisan répond : " .. #Opus.envoyes .. " message(s)")
local long = 0
for _, m in ipairs(Opus.envoyes) do long = math.max(long, #m) end
Dire(long <= 250, "aucun message ne dépasse 250 octets (" .. long .. ")")
Porter(Opus, Autre, "Moi Meme")
am = Autre.MetiersDe("Moi Meme")
local noms = {}
for _, r in ipairs(am[1].recettes) do noms[#noms + 1] = tostring(r[1]) .. "=" .. tostring(r[3]) end
table.sort(noms)
Dire(am[1].aJour and table.concat(noms, " ") == "10=279978 11=5 12=2304 13=false", "les recettes arrivent, avec leur objet : " .. table.concat(noms, " "))
Dire(Autre.DemanderRecettes("Moi Meme", 165) == nil, "à jour : plus rien à demander")
-- une grosse liste : plusieurs messages, tous sous la limite, et tout arrive
local grosses = {}
for i = 1, 120 do grosses[i] = { 1229000 + i, "Recette " .. i, 279000 + i, "" } end
Opus.db.metiers["Moi Meme"].metiers[165].recettes = grosses
Opus.db.metiers["Moi Meme"].metiers[165].lu = os.time() + 10
horloge = horloge + 200
Opus.PublierMetiers()
Porter(Opus, Autre, "Moi Meme")
Dire(not Autre.MetiersDe("Moi Meme")[1].aJour and Autre.DemanderRecettes("Moi Meme", 165) == "demande", "une lecture plus récente est annoncée : on redemande")
Porter(Autre, Opus, "Autre Joueur")
long = 0
for _, m in ipairs(Opus.envoyes) do long = math.max(long, #m) end
local n = Porter(Opus, Autre, "Moi Meme")
am = Autre.MetiersDe("Moi Meme")
Dire(n > 1 and long <= 250 and #am[1].recettes == 120 and am[1].aJour, ("120 recettes en %d messages de %d octets au plus"):format(n, long))
-- partage coupé : ni annonce, ni réponse
Opus.cmds.metiers("partage non")
horloge = horloge + 200
Opus.PublierMetiers()
Opus.recepteurs.t({ "t;?;Moi Meme;165" }, { "t", "?", "Moi Meme", "165" }, "Autre Joueur")
Dire(#Opus.envoyes == 0, "partage coupé : rien n'est envoyé")
-- hors ligne : on ne demande pas
enLigne["Moi Meme"] = false
Autre.db.metiers["Moi Meme"].metiers[165].lu = os.time() + 99
Dire(Autre.DemanderRecettes("Moi Meme", 165) == "absent", "artisan hors ligne : pas de demande")
