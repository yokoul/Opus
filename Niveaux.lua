-- Niveaux.lua : les montées de niveau des membres de la guilde. L'addon relève le roster chaque minute et note chaque
-- niveau gagné depuis le relevé précédent ; il annonce le niveau 60 dans la discussion, en notification et au milieu de l'écran (au choix,
-- aussi les paliers de 10, ou tous les niveaux : /opus niveaux).
-- Un niveau vu juste après un relevé récent est daté à la minute près ; vu après une absence (le joueur a monté pendant
-- qu'on n'était pas connecté), il est seulement « vu le » et n'est pas annoncé.
-- Les dates passent d'un membre à l'autre : « L » (des montées), « l » (demande de rattrapage à la connexion).
local _, Opus = ...

local FS, RS = Opus.FS, Opus.RS
local NIVEAU_MAX = 60
local PRECIS = 15 * 60            -- un relevé précédent plus ancien : la montée n'est plus datée précisément
local RATTRAPAGE_MAX = 300        -- montées renvoyées au plus pour une demande

local function Donnees ()
	local guilde = GetGuildInfo("player")
	if not guilde or not Opus.db then return nil end
	local d = Opus.db.niveaux[guilde] or { suivi = {}, dings = {} }
	Opus.db.niveaux[guilde] = d
	return d
end

-- retient une montée : une date précise l'emporte sur une date approchée, et la plus ancienne des deux sinon
local function Retenir (d, nom, niveau, t, approche)
	local liste = d.dings[nom] or {}
	d.dings[nom] = liste
	local e = liste[niveau]
	if e then
		local avant, nouvelle = e.a == true, approche == true
		if not ((avant and not nouvelle) or (avant == nouvelle and t < e.t)) then return false end
	end
	liste[niveau] = { t = t, a = approche or nil }
	return true
end

-- les montées d'un membre, du plus haut niveau au plus bas : { { niveau, t, approche } }
function Opus.Montees (nom)
	local d = Donnees()
	local liste = {}
	for niveau, e in pairs(d and d.dings[nom] or {}) do liste[#liste + 1] = { niveau = niveau, t = e.t, approche = e.a } end
	table.sort(liste, function (a, b) return a.niveau > b.niveau end)
	return liste
end

------------------------------------------------------------------------
-- annonces : réglables par /opus niveaux (60 par défaut, paliers, tous, aucun)
------------------------------------------------------------------------

local MODES = { ["60"] = "le niveau 60 seulement", paliers = "les paliers de 10 (10, 20… 60)", tous = "tous les niveaux", aucun = "aucune" }

-- de avant à niveau : le niveau à annoncer selon le réglage, ou nil
local function AAnnoncer (avant, niveau)
	local mode = Opus.db.annonceNiveaux or "60"
	if mode == "tous" then return niveau end
	if mode == "60" then return niveau >= NIVEAU_MAX and niveau or nil end
	if mode == "paliers" then
		local palier = niveau - niveau % 10
		return palier > avant and palier >= 10 and palier or nil
	end
	return nil
end

local function Annoncer (m, avant, niveau)
	niveau = AAnnoncer(avant, niveau)
	if not niveau then return end
	local nom = Opus.Couleur(m.classe) .. m.nom .. "|r"
	if niveau >= NIVEAU_MAX then
		Opus.Msg(("%s |cffffd100atteint le niveau %d ! Félicitations !|r"):format(nom, niveau))
		if RaidNotice_AddMessage and RaidWarningFrame then
			RaidNotice_AddMessage(RaidWarningFrame, ("%s atteint le niveau %d !"):format(nom, niveau), ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.82, b = 0 })
		end
		pcall(PlaySound, 888)       -- le son de montée de niveau
	else
		Opus.Msg(("%s passe niveau %d."):format(nom, niveau))
	end
	-- la notification en haut de l'écran ; un clic ouvre sa fiche
	if Opus.Notification then
		Opus.Notification(niveau >= NIVEAU_MAX and "Niveau 60 !" or "Montée de niveau", ("%s passe niveau %d."):format(nom, niveau),
			Opus.OuvrirGuilde and function () Opus.OuvrirGuilde("voies", m.nom) end)
	end
end

------------------------------------------------------------------------
-- relevé du roster
------------------------------------------------------------------------

function Opus.ReleverNiveaux ()
	local d = Donnees()
	if not d then return end
	local maintenant, moi = time(), Opus.MonNom()
	for _, m in ipairs(Opus.Membres()) do
		local niveau, s = tonumber(m.niveau), d.suivi[m.nom]
		if niveau and niveau > 0 then
			if s and niveau > s.n and niveau <= NIVEAU_MAX then
				local precis = maintenant - s.t <= PRECIS
				for n = s.n + 1, niveau do Retenir(d, m.nom, n, maintenant, not precis) end
				if precis and m.nom ~= moi then Annoncer(m, s.n, niveau) end
			end
			d.suivi[m.nom] = { n = niveau, t = maintenant }
		end
	end
end

------------------------------------------------------------------------
-- partage : rattrapage à la connexion
------------------------------------------------------------------------

local function Encoder (nom, niveau, e)
	return table.concat({ (Opus.MotMsg(nom, 48):gsub(":", " ")), niveau, e.t, e.a and 1 or 0 }, ":")
end

local function Envoyer (liste)
	local entete = "L"
	local message = entete
	for _, x in ipairs(liste) do
		local r = Encoder(x.nom, x.niveau, x.e)
		if #message + 1 + #r > Opus.MAX_MSG then Opus.Envoyer(message) message = entete end
		message = message .. RS .. r
	end
	if message ~= entete then Opus.Envoyer(message) end
end

Opus.recepteurs.L = function (enregistrements, _, _, canal)
	local d = Donnees()
	if canal ~= "GUILD" or not d then return end
	local limite, change = time() + 86400, false
	for i = 2, #enregistrements do
		local nom, niveau, t, a = strsplit(":", enregistrements[i])
		niveau, t = tonumber(niveau), tonumber(t)
		-- un membre de la guilde, un niveau qu'il a déjà atteint, une date vraisemblable
		local m = nom and Opus.TrouverMembre(nom)
		if m and niveau and t and niveau >= 2 and niveau <= math.min(NIVEAU_MAX, m.niveau) and t <= limite then
			change = Retenir(d, m.nom, niveau, t, a == "1") or change
		end
	end
	if change and Opus.Rafraichir then Opus.Rafraichir() end
end

local function PlusRecente (d)
	local t = 0
	for _, liste in pairs(d.dings) do for _, e in pairs(liste) do t = math.max(t, e.t) end end
	return t
end

-- une demande : qui a des montées plus récentes que la plus récente du demandeur les renvoie
Opus.recepteurs.l = function (_, champs, _, canal)
	local d, depuis = Donnees(), tonumber(champs[2]) or 0
	if canal ~= "GUILD" or not d or PlusRecente(d) <= depuis then return end
	local choix = {}
	for nom, liste in pairs(d.dings) do
		-- une heure de marge : les horloges des joueurs ne sont pas toutes à l'heure
		for niveau, e in pairs(liste) do
			if e.t > depuis - 3600 then choix[#choix + 1] = { nom = nom, niveau = niveau, e = e } end
		end
	end
	table.sort(choix, function (a, b) return a.e.t > b.e.t end)
	while #choix > RATTRAPAGE_MAX do table.remove(choix) end
	Opus.Repondre(champs[3], "GUILD", function () Envoyer(choix) end)
end

local connecte = false
Opus.Ecoute("PLAYER_ENTERING_WORLD", function ()
	if connecte then return end
	connecte = true
	-- le roster est relu chaque minute : c'est ce qui date les montées
	C_Timer.NewTicker(60, function () if IsInGuild() then Opus.DemanderListe() end end)
	C_Timer.After(50, function ()
		local d = Donnees()
		if d then Opus.Envoyer(table.concat({ "l", PlusRecente(d), Opus.NouvelId() }, FS)) end
	end)
end)

Opus.Ecoute("GUILD_ROSTER_UPDATE", function () Opus.ReleverNiveaux() end)

Opus.Commande("niveaux", "niveaux [60|paliers|tous|aucun]", "annonce des montées de niveau de la guilde : le 60 (par défaut), les paliers de 10, tous les niveaux, ou aucune", function (reste)
	reste = (reste or ""):lower()
	if MODES[reste] then Opus.db.annonceNiveaux = reste end
	Opus.Msg("annonce des montées de niveau : " .. MODES[Opus.db.annonceNiveaux or "60"] .. Opus.Gris(" (/opus niveaux 60, paliers, tous ou aucun)"))
end)

------------------------------------------------------------------------
-- Diagnostic des métiers : ce que Forever laisse lire (compétences du personnage, recettes à l'ouverture d'une fenêtre
-- de métier). /opus diagmetiers, puis ouvrir ses métiers un à un ; tout part dans OpusDB.diagMetiers, lisible après un
-- /reload. Provisoire : sert à préparer l'onglet Métiers.

local diagMetiers

-- le retour d'une fonction du jeu, nil compris : { n = nombre de valeurs, [1] = …, [2] = … }
local function Rendu (ok, ...)
	if not ok then return { erreur = tostring((...)) } end
	local n = select("#", ...)
	local rendu = { n = n }
	for k = 1, math.min(n, 12) do
		local v = select(k, ...)
		if type(v) == "table" or type(v) == "function" then v = type(v) end
		rendu[k] = v
	end
	return rendu
end

local function Essai (nom, ...)
	local f = _G[nom]
	if type(f) ~= "function" then return { absente = true } end
	return Rendu(pcall(f, ...))
end

local FONCTIONS = { "GetNumSkillLines", "GetSkillLineInfo", "GetProfessions", "GetProfessionInfo", "GetTradeSkillLine",
	"GetNumTradeSkills", "GetTradeSkillInfo", "GetTradeSkillItemLink", "GetTradeSkillRecipeLink", "GetTradeSkillNumReagents",
	"GetTradeSkillReagentInfo", "GetTradeSkillReagentItemLink", "GetTradeSkillNumMade", "GetTradeSkillCooldown",
	"ExpandTradeSkillSubClass", "GetTradeSkillSubClasses", "GetTradeSkillInvSlots", "SetTradeSkillSubClassFilter",
	"GetCraftDisplaySkillLine", "GetCraftName", "GetNumCrafts", "GetCraftInfo", "GetCraftItemLink", "GetCraftRecipeLink",
	"GetCraftNumReagents", "GetCraftReagentInfo", "GetCraftReagentItemLink", "GetCraftSkillLine", "ExpandCraftSkillLine",
	"IsTradeSkillLinked", "GetSpellInfo", "GetNumSpellTabs" }

local function LireCompetences (d)
	d.competences = {}
	local n = Essai("GetNumSkillLines")
	d.nCompetences = n
	for i = 1, tonumber(n[1]) or 0 do d.competences[i] = Essai("GetSkillLineInfo", i) end
	d.professions = Essai("GetProfessions")
end

-- la fenêtre de métier ouverte : ses lignes (en-têtes compris), les liens et les composants des premières recettes
local function LireFenetre (d, genre, evenement)
	local f = { genre = genre, evenement = evenement, t = time(), lignes = {} }
	if genre == "metier" then
		f.ligne = Essai("GetTradeSkillLine")
		f.n = Essai("GetNumTradeSkills")
		f.lie = Essai("IsTradeSkillLinked")
		f.sousClasses = Essai("GetTradeSkillSubClasses")
		for i = 1, tonumber(f.n[1]) or 0 do
			local l = { info = Essai("GetTradeSkillInfo", i) }
			if #f.lignes < 400 then
				l.objet = Essai("GetTradeSkillItemLink", i)[1]
				l.recette = Essai("GetTradeSkillRecipeLink", i)[1]
			end
			if i <= 12 then
				l.fabriques = Essai("GetTradeSkillNumMade", i)
				l.nComposants = Essai("GetTradeSkillNumReagents", i)
				l.composants = {}
				for j = 1, tonumber(l.nComposants[1]) or 0 do
					l.composants[j] = { info = Essai("GetTradeSkillReagentInfo", i, j), lien = Essai("GetTradeSkillReagentItemLink", i, j)[1] }
				end
			end
			f.lignes[i] = l
		end
	else
		f.ligne = Essai("GetCraftDisplaySkillLine")
		f.nom = Essai("GetCraftName")
		f.n = Essai("GetNumCrafts")
		for i = 1, tonumber(f.n[1]) or 0 do
			local l = { info = Essai("GetCraftInfo", i), objet = Essai("GetCraftItemLink", i)[1], recette = Essai("GetCraftRecipeLink", i)[1] }
			if i <= 12 then
				l.nComposants = Essai("GetCraftNumReagents", i)
				l.composants = {}
				for j = 1, tonumber(l.nComposants[1]) or 0 do
					l.composants[j] = { info = Essai("GetCraftReagentInfo", i, j), lien = Essai("GetCraftReagentItemLink", i, j)[1] }
				end
			end
			f.lignes[i] = l
		end
	end
	if C_TradeSkillUI then
		f.moderne = {}
		for nom, v in pairs(C_TradeSkillUI) do if type(v) == "function" then f.moderne[#f.moderne + 1] = nom end end
		table.sort(f.moderne)
		local ok, ids = pcall(function () return C_TradeSkillUI.GetAllRecipeIDs() end)
		f.moderneRecettes = ok and type(ids) == "table" and #ids or tostring(ids)
	end
	d.fenetres[#d.fenetres + 1] = f
	local nom = f.ligne[1] or (f.nom and f.nom[1]) or "?"
	Opus.Msg(("diagnostic des métiers : %s (%s, %s) : %s ligne(s) lue(s). Ouvre le métier suivant, puis /reload."):format(
		tostring(nom), genre, evenement, tostring(f.n[1] or "?")))
end

local EVENEMENTS = { TRADE_SKILL_SHOW = "metier", TRADE_SKILL_UPDATE = "metier", TRADE_SKILL_LIST_UPDATE = "metier",
	CRAFT_SHOW = "art", CRAFT_UPDATE = "art", TRADE_SKILL_CLOSE = false, CRAFT_CLOSE = false, SKILL_LINES_CHANGED = false,
	TRADE_SKILL_DATA_SOURCE_CHANGED = "metier", NEW_RECIPE_LEARNED = false, LEARNED_SPELL_IN_TAB = false }

Opus.Commande("diagmetiers", "diagmetiers", "ce que le jeu laisse lire des métiers : lance la commande, ouvre tes métiers un à un, puis /reload", function ()
	local d = { t = time(), version = Opus.build or Opus.version, perso = UnitName("player"), interface = select(4, GetBuildInfo()),
		api = {}, evenements = {}, refuses = {}, fenetres = {}, moderne = C_TradeSkillUI ~= nil, sorts = C_SpellBook ~= nil }
	for _, nom in ipairs(FONCTIONS) do d.api[nom] = type(_G[nom]) == "function" end
	LireCompetences(d)
	Opus.db.diagMetiers = d
	if not diagMetiers then
		diagMetiers = CreateFrame("Frame")
		diagMetiers:SetScript("OnEvent", function (_, evenement, ...)
			local dd = Opus.db.diagMetiers
			if not dd then return end
			if #dd.evenements < 200 then dd.evenements[#dd.evenements + 1] = evenement .. " " .. tostring((...)) end
			local genre = EVENEMENTS[evenement]
			-- une lecture par ouverture : la première mise à jour qui suit l'ouverture, où la liste est complète
			if evenement == "TRADE_SKILL_SHOW" or evenement == "CRAFT_SHOW" then
				dd.attente = { genre = genre, evenement = evenement }
				C_Timer.After(0.5, function ()
					if dd.attente then local a = dd.attente dd.attente = nil LireFenetre(dd, a.genre, a.evenement .. " +0,5 s") end
				end)
			end
		end)
	end
	for evenement in pairs(EVENEMENTS) do
		if not pcall(diagMetiers.RegisterEvent, diagMetiers, evenement) then d.refuses[#d.refuses + 1] = evenement end
	end
	local n = 0
	for _, c in ipairs(d.competences) do if c[1] then n = n + 1 end end
	Opus.Msg(("diagnostic des métiers : %d ligne(s) de compétences lues. Ouvre maintenant chacun de tes métiers (enchantement compris), puis /reload."):format(n))
end)
