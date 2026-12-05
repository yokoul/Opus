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
-- Diagnostic des métiers, deuxième passe : Forever a les fonctions modernes (C_TradeSkillUI, GetProfessions), pas celles
-- de Classic. /opus diagmetiers, puis ouvrir ses métiers un à un ; tout part dans OpusDB.diagMetiers, lisible après un
-- /reload. Provisoire : sert à préparer l'onglet Métiers.

local diagMetiers

-- une valeur du jeu, réduite à ce qui se sauvegarde : les tables copiées sur cinq niveaux, sans fonctions
local function Copie (v, niveau)
	local t = type(v)
	if t == "function" or t == "userdata" then return "<" .. t .. ">" end
	if t ~= "table" then return v end
	if (niveau or 0) >= 5 then return "<table>" end
	local c, n = {}, 0
	for k, x in pairs(v) do
		n = n + 1
		if n > 40 then c["…"] = true break end
		c[type(k) == "number" and k or tostring(k)] = Copie(x, (niveau or 0) + 1)
	end
	return c
end

-- le retour d'une fonction du jeu, nil compris : { n = nombre de valeurs, [1] = …, [2] = … }
local function Rendu (ok, ...)
	if not ok then return { erreur = tostring((...)) } end
	local n = select("#", ...)
	local rendu = { n = n }
	for k = 1, math.min(n, 12) do rendu[k] = Copie((select(k, ...))) end
	return rendu
end

local function Essai (f, ...)
	if type(f) ~= "function" then return { absente = true } end
	return Rendu(pcall(f, ...))
end

local function Connu (id)
	local r = {}
	if IsPlayerSpell then r.joueur = select(2, pcall(IsPlayerSpell, id)) end
	if IsSpellKnown then r.connu = select(2, pcall(IsSpellKnown, id)) end
	if C_SpellBook and C_SpellBook.IsSpellKnown then r.livre = select(2, pcall(C_SpellBook.IsSpellKnown, id)) end
	return r
end

-- ce qui se lit sans ouvrir de fenêtre : les métiers du personnage, leurs niveaux, et ce que le jeu sait déjà des recettes
local function LireSansFenetre (d)
	local T = C_TradeSkillUI
	d.professions = Essai(GetProfessions)
	d.metiers = {}
	for k = 1, d.professions.n or 0 do
		local index = d.professions[k]
		if index then
			local m = { index = index, info = Essai(GetProfessionInfo, index) }
			local ligne = m.info[7]
			if ligne and T then
				m.parLigne = Essai(T.GetProfessionInfoBySkillLineID, ligne)
				m.sorts = Essai(T.GetProfessionSpells, ligne)
			end
			d.metiers[#d.metiers + 1] = m
		end
	end
	if T then
		d.lignesDeMetier = Essai(T.GetAllProfessionTradeSkillLines)
		d.recettesAvant = Essai(T.GetAllRecipeIDs)
		d.pretAvant = Essai(T.IsTradeSkillReady)
		d.baseAvant = Essai(T.GetBaseProfessionInfo)
		d.guilde = Essai(T.IsGuildTradeSkillsEnabled)
	end
end

local function LireFenetre (d, evenement)
	local T = C_TradeSkillUI
	local f = { evenement = evenement, t = time(), recettes = {}, detail = {} }
	f.pret = Essai(T.IsTradeSkillReady)
	f.base = Essai(T.GetBaseProfessionInfo)
	f.enfant = Essai(T.GetChildProfessionInfo)
	f.enfants = Essai(T.GetChildProfessionInfos)
	f.lie, f.deGuilde, f.pnj = Essai(T.IsTradeSkillLinked), Essai(T.IsTradeSkillGuild), Essai(T.IsNPCCrafting)
	f.lienListe = Essai(T.GetTradeSkillListLink)
	f.categories = Essai(T.GetCategories)
	local ok, ids = pcall(T.GetAllRecipeIDs)
	ids = ok and type(ids) == "table" and ids or {}
	f.total, f.apprises = #ids, 0
	f.connus = { joueur = 0, connu = 0, livre = 0 }
	for _, id in ipairs(ids) do
		local ok2, info = pcall(T.GetRecipeInfo, id)
		if ok2 and type(info) == "table" and info.learned then
			f.apprises = f.apprises + 1
			local c = Connu(id)
			for k in pairs(f.connus) do if c[k] == true then f.connus[k] = f.connus[k] + 1 end end
			local ok3, s = pcall(T.GetRecipeSchematic, id, false)
			local objet = ok3 and type(s) == "table" and s.outputItemID or nil
			-- toutes les apprises, en court : id de la recette, nom, objet fabriqué, catégorie
			if #f.recettes < 700 then f.recettes[#f.recettes + 1] = { id, info.name, objet or false, info.categoryID or false } end
			if #f.detail < 6 then
				f.detail[#f.detail + 1] = { id = id, info = Copie(info), schema = ok3 and Copie(s) or tostring(s),
					lienObjet = Essai(T.GetRecipeItemLink, id), lienRecette = Essai(T.GetRecipeLink, id),
					sortie = Essai(T.GetRecipeOutputItemData, id), recharge = Essai(T.GetRecipeCooldown, id),
					ligne = Essai(T.GetTradeSkillLineForRecipe, id), categorie = info.categoryID and Essai(T.GetCategoryInfo, info.categoryID),
					source = Essai(T.GetRecipeSourceText, id), connu = c }
			end
		elseif ok2 and type(info) == "table" and not f.nonApprise then
			f.nonApprise = { id = id, info = Copie(info), connu = Connu(id) }
		end
	end
	d.fenetres[#d.fenetres + 1] = f
	local nom = type(f.base[1]) == "table" and (f.base[1].professionName or f.base[1].parentProfessionName) or "?"
	Opus.Msg(("diagnostic des métiers : %s : %d recette(s) apprise(s) sur %d. Ouvre le métier suivant, puis /reload."):format(tostring(nom), f.apprises, f.total))
end

local EVENEMENTS = { "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_CLOSE",
	"SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED", "TRADE_SKILL_DATA_SOURCE_CHANGING", "SPELLS_CHANGED" }

Opus.Commande("diagmetiers", "diagmetiers", "ce que le jeu laisse lire des métiers : lance la commande, ouvre tes métiers un à un, puis /reload", function ()
	local d = { passe = 2, t = time(), version = Opus.build or Opus.version, perso = UnitName("player"), interface = select(4, GetBuildInfo()),
		evenements = {}, refuses = {}, fenetres = {}, moderne = C_TradeSkillUI ~= nil }
	LireSansFenetre(d)
	Opus.db.diagMetiers = d
	if not C_TradeSkillUI then Opus.Msg("diagnostic des métiers : C_TradeSkillUI absent, rien à lire à l'ouverture.") return end
	if not diagMetiers then
		diagMetiers = CreateFrame("Frame")
		diagMetiers:SetScript("OnEvent", function (_, evenement, ...)
			local dd = Opus.db.diagMetiers
			if not dd then return end
			if #dd.evenements < 200 then dd.evenements[#dd.evenements + 1] = evenement .. " " .. tostring((...)) end
			-- une lecture par ouverture, une demi-seconde après : la liste est alors complète
			if evenement == "TRADE_SKILL_SHOW" and not dd.attente then
				dd.attente = true
				C_Timer.After(0.5, function () dd.attente = nil LireFenetre(dd, evenement .. " +0,5 s") end)
			end
		end)
	end
	for _, evenement in ipairs(EVENEMENTS) do
		if not pcall(diagMetiers.RegisterEvent, diagMetiers, evenement) then d.refuses[#d.refuses + 1] = evenement end
	end
	Opus.Msg(("diagnostic des métiers : %d métier(s) lus sans ouvrir de fenêtre. Ouvre maintenant chacun de tes métiers, puis /reload."):format(#d.metiers))
end)
