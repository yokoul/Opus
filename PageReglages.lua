-- PageReglages.lua : l'onglet « Réglages ». Ce qui ne se faisait que par /opus : ses préférences (annonces de niveau,
-- rôles, minimap), le partage (banque, liaisons Discord), la durée des essais (chef de guilde), les outils du chef et
-- des officiers, et les diagnostics. Chaque bouton passe par la même commande que /opus, pour qu'il n'y ait qu'un seul chemin.
local _, Opus = ...

local function Commande (texte) SlashCmdList.OPUS(texte) end

local NIVEAUX = { { "60", "Le niveau 60 seulement" }, { "paliers", "Les paliers de 10" }, { "tous", "Tous les niveaux" }, { "aucun", "Aucune" } }
local NOTIFS = { { "toutes", "Toutes" }, { "aucune", "Aucune" } }
local DUREES = { { 5, "5 secondes" }, { 10, "10 secondes" }, { 20, "20 secondes" }, { 0, "Jusqu'à un clic" } }
local ROLES = { { "tank", "Tank" }, { "soin", "Soigneur" }, { "degats", "Dégâts" } }
local NOMS_ROLES = { tank = "tank", soin = "soigneur", degats = "dégâts" }

local X_CONTROLE = 300           -- colonne des réglages, à droite des libellés

local function RafraichirReglages (cadre)
	cadre.niveaux:GenerateMenu()
	cadre.notifs:GenerateMenu()
	cadre.dureeNotif:GenerateMenu()
	cadre.styleBoutons:GenerateMenu()
	-- ses rôles : ceux qu'il a cochés ; rien de coché, celui de sa spé
	-- sans déclaration, la case du rôle de sa spé est cochée : on n'a plus qu'à ajouter les autres
	local declares = {}
	for _, r in ipairs(Opus.ListeRoles(Opus.db.monRole)) do declares[r] = true end
	local spe = Opus.MaSpe and Opus.MaSpe()
	local deSpe = spe and Opus.RoleDeSpe(spe.arbre)
	local auto = next(declares) == nil
	if auto and deSpe then declares[deSpe] = true end
	for r, c in pairs(cadre.roles) do c:SetChecked(declares[r] == true) end
	cadre.roleAide:SetText(auto and (deSpe and ("Selon ta spé (" .. NOMS_ROLES[deSpe] .. ") : coche aussi ce que tu sais jouer.")
		or "Ta spé ne dit pas ton rôle : coche ce que tu joues.") or "Ce que tu sais jouer en donjon.")
	cadre.minimap:SetChecked(not Opus.db.minimap.cache)

	-- la durée des essais : réglage de la guilde, modifiable par le chef seulement
	local chef = IsGuildLeader()
	local essais = Opus.GradesEssai()
	for i, d in ipairs(cadre.durees) do
		local g = essais[i]
		d.grade = g and g.nom
		d.nom:SetShown(g ~= nil) d.saisie:SetShown(g ~= nil)
		if g then
			d.nom:SetText(g.nom)
			d.saisie:SetEnabled(chef)
			if not d.saisie:HasFocus() then d.saisie:SetText(Opus.DureeEssai(g.nom)) end
		end
	end
	cadre.dureesAide:SetText(#essais == 0 and "Aucun grade d'essai dans la grille." or
		chef and "Partagée à toute la guilde." or "Réglée par le chef de guilde, partagée à tous.")

	local n = #Opus.db.banque.evenements
	cadre.banque:SetText(("%d opération(s) relevée(s) · %d membre(s) avec l'addon ces 7 jours"):format(n, Opus.Pairs()))
	local etat = Opus.EtatDiscord()
	cadre.discord:SetText(etat or Opus.Gris("Aucune liaison : un officier colle le code de /persoadmin export."))

	local officier = Opus.PeutConfigurer()
	cadre.import:SetEnabled(officier)
	for _, w in ipairs(cadre.officiers) do w:SetShown(officier) end
	cadre.horsOfficiers:SetShown(not officier)
	return cadre.hauteur
end

local function ConstruireReglages (cadre)
	local largeur = Opus.LARGEUR - 30

	local y = -4
	local function Section (texte)
		local s = cadre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		s:SetPoint("TOPLEFT", 4, y) s:SetText(texte)
		y = y - 26
		return s
	end
	local function Libelle (texte, aide)
		local t, a = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlight"), nil
		t:SetPoint("TOPLEFT", 16, y - 4) t:SetText(texte)
		if aide then
			a = cadre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			a:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2) a:SetWidth(X_CONTROLE - 30) a:SetJustifyH("LEFT") a:SetText(aide)
		end
		return t, a
	end
	local function Ligne (hauteur) y = y - (hauteur or 34) end

	-- ses préférences
	Section("Mes préférences")
	Libelle("Annonce des montées de niveau", "Dans ta discussion et en notification, jamais en /g ; le 60 aussi au milieu de l'écran.")
	cadre.niveaux = Opus.Menu(cadre, 220, NIVEAUX, function () return Opus.db.annonceNiveaux or "60" end, function (v) Commande("niveaux " .. v) end)
	cadre.niveaux:SetPoint("TOPLEFT", X_CONTROLE, y)
	Ligne(40)
	Libelle("Envies de donjon", "Notification quand un membre annonce une envie.")
	cadre.notifs = Opus.Menu(cadre, 220, NOTIFS, function () return Opus.db.notifEnvies or "toutes" end, function (v) Opus.db.notifEnvies = v end)
	cadre.notifs:SetPoint("TOPLEFT", X_CONTROLE, y)
	Ligne(40)
	Libelle("Durée des notifications", "Envies et montées de niveau ; le survol les retient.")
	cadre.dureeNotif = Opus.Menu(cadre, 220, DUREES, function () return Opus.db.dureeNotif or 10 end, function (v) Opus.db.dureeNotif = v end)
	cadre.dureeNotif:SetPoint("TOPLEFT", X_CONTROLE, y)
	Ligne(40)
	Libelle("Mes métiers", "Annoncer à la guilde les métiers de ce personnage, et envoyer ses recettes à qui les demande.")
	cadre.metiers = Opus.Menu(cadre, 220, { { true, "Partagés avec la guilde" }, { false, "Gardés pour moi" } },
		function () return Opus.PartageMetiers() end, function (v) Commande("metiers partage " .. (v and "oui" or "non")) end)
	cadre.metiers:SetPoint("TOPLEFT", X_CONTROLE, y)
	Ligne(40)
	Libelle("Teinte des boutons", "Le bouton du jeu, ou une teinte des planches d'Opus. Au prochain /reload.")
	local teintes = {}
	for _, t in ipairs(Opus.TEINTES) do teintes[#teintes + 1] = { t[1], t[2] } end
	teintes[#teintes + 1] = { "classique", "Classique du jeu" }
	cadre.styleBoutons = Opus.Menu(cadre, 220, teintes,
		function () return Opus.db.styleBoutons or "classique" end,
		function (v)
			if (Opus.db.styleBoutons or "classique") == v then return end
			Opus.db.styleBoutons = v
			Opus.Msg("teinte des boutons changée : fais /reload pour l'appliquer.")
		end)
	cadre.styleBoutons:SetPoint("TOPLEFT", X_CONTROLE, y)
	Ligne(40)
	local _, aide = Libelle("Mes rôles en groupe", " ")
	cadre.roleAide = aide
	cadre.roles = {}
	local function ChangerRoles ()
		local liste = {}
		for _, r in ipairs(ROLES) do if cadre.roles[r[1]]:GetChecked() then liste[#liste + 1] = r[1] end end
		Commande("role " .. (#liste > 0 and table.concat(liste, " ") or "auto"))
		Opus.Rafraichir()
	end
	for i, r in ipairs(ROLES) do
		local c = CreateFrame("CheckButton", nil, cadre, "UICheckButtonTemplate")
		c:SetSize(24, 24) c:SetPoint("TOPLEFT", X_CONTROLE - 4 + (i - 1) * 110, y)
		local t = c.Text or c.text
		if t then t:SetText(r[2]) t:SetFontObject("GameFontHighlightSmall") end
		c:SetScript("OnClick", ChangerRoles)
		cadre.roles[r[1]] = c
	end
	Ligne(40)
	Libelle("Bouton de la minimap")
	cadre.minimap = CreateFrame("CheckButton", nil, cadre, "UICheckButtonTemplate")
	cadre.minimap:SetSize(24, 24) cadre.minimap:SetPoint("TOPLEFT", X_CONTROLE - 4, y)
	cadre.minimap:SetScript("OnClick", function (self)
		if self:GetChecked() == (Opus.db.minimap.cache == true) then Commande("minimap") end
	end)
	Ligne(30)

	-- le partage
	Section("Données partagées")
	Libelle("Banque")
	cadre.banque = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.banque:SetPoint("TOPLEFT", 16, y - 22)
	local sync = Opus.Bouton(cadre, "Synchroniser", 130, function () Commande("sync") end)
	sync:SetPoint("TOPRIGHT", -8, y)
	Opus.Bulle(sync, "Synchroniser la banque", "Demande aux membres en ligne les opérations qui te manquent.")
	Ligne(46)
	Libelle("Liaisons Discord")
	cadre.discord = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.discord:SetPoint("TOPLEFT", 16, y - 22) cadre.discord:SetWidth(largeur - 170) cadre.discord:SetJustifyH("LEFT")
	cadre.import = Opus.Bouton(cadre, "Importer…", 130, function () Opus.OuvrirImport() end)
	cadre.import:SetPoint("TOPRIGHT", -8, y)
	Opus.Bulle(cadre.import, "Importer les liaisons Discord", "Coller le code de /persoadmin export (chef et officiers). L'addon le partage ensuite à la guilde.")
	Ligne(46)

	-- la durée des essais, pour toute la guilde (le chef seul la modifie, comme les grades en jeu)
	Section("Essais")
	local _, aideDurees = Libelle("Durée des essais (jours)", " ")
	cadre.dureesAide = aideDurees
	cadre.durees = {}
	for i = 1, 3 do
		local d = {}
		d.nom = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		d.nom:SetPoint("TOPLEFT", X_CONTROLE + (i - 1) * 130, y - 6)
		d.saisie = CreateFrame("EditBox", nil, cadre, "InputBoxTemplate")
		d.saisie:SetSize(36, 20) d.saisie:SetPoint("LEFT", d.nom, "RIGHT", 10, 0)
		d.saisie:SetAutoFocus(false) d.saisie:SetNumeric(true) d.saisie:SetMaxLetters(3)
		local function Valider (self)
			local n = tonumber(self:GetText())
			if d.grade and n and n ~= Opus.DureeEssai(d.grade) then Opus.ModifierDureeEssai(d.grade, n) end
			self:ClearFocus()
			Opus.Rafraichir()
		end
		d.saisie:SetScript("OnEnterPressed", Valider)
		d.saisie:SetScript("OnEditFocusLost", Valider)
		d.saisie:SetScript("OnEscapePressed", function (self) self:SetText(d.grade and Opus.DureeEssai(d.grade) or "") self:ClearFocus() end)
		cadre.durees[i] = d
	end
	Ligne(40)

	-- le chef et les officiers
	Section("Guilde (chef et officiers)")
	cadre.officiers = {}
	cadre.horsOfficiers = cadre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	cadre.horsOfficiers:SetPoint("TOPLEFT", 16, y - 4)
	cadre.horsOfficiers:SetText("Réservé au chef et aux officiers.")
	local function Outil (libelle, aide, bouton, commande)
		local t, a = Libelle(libelle, aide)
		local b = Opus.Bouton(cadre, bouton, 130, commande)
		b:SetPoint("TOPRIGHT", -8, y)
		table.insert(cadre.officiers, t) table.insert(cadre.officiers, b)
		if a then table.insert(cadre.officiers, a) end
		Ligne(40)
	end
	Outil("Restriction et cotisation", "Restriction temporaire (réparations, or) et barème de la cotisation.", "Ouvrir…", function () Opus.OuvrirReglages() end)
	Outil("Droits des grades", "Compare les droits réels à la grille (résultat dans la discussion).", "Contrôler", function () Commande("controle") end)
	Outil("Réglages à faire à la main", "Ce que le jeu ne laisse pas régler par l'addon, grade par grade.", "Afficher", function () Commande("fiche") end)

	-- les diagnostics
	Section("Diagnostics")
	Libelle("Relevés", "Résultats dans la discussion, pour signaler un problème.")
	local px = X_CONTROLE
	for _, d in ipairs { { "Banque", "diagbanque" }, { "Droits", "diag" }, { "Spé", "diagspe" }, { "Noms", "diagnoms" } } do
		local b = Opus.Bouton(cadre, d[1], 80, function () Commande(d[2]) end)
		b:SetPoint("TOPLEFT", px, y)
		px = px + 86
	end
	Ligne(40)
	cadre.hauteur = -y + 8
end

-- quatre vues dans le bandeau : les réglages, ceux du butin (ReglagesButin.lua : raids et donjons, pour ne pas charger
-- la vue de base), la grille des grades (PageGrades.lua) et « À propos » (PageAPropos.lua), qui ne sont plus des onglets
-- à part
local vue = "reglages"
local VUES = { { "reglages", "Réglages" }, { "butin", "Butin" }, { "grades", "Grades" }, { "apropos", "À propos" } }
-- la grille des grades avait son bandeau (état, boutons) : il passe en tête de sa vue
local BANDEAU_GRADES = 30

local function Rafraichir (cadre)
	cadre.vues:Maj()
	cadre.reglages:SetShown(vue == "reglages")
	cadre.butin:SetShown(vue == "butin")
	cadre.apropos:SetShown(vue == "apropos")
	cadre.grades:SetShown(vue == "grades")
	if vue == "grades" then return BANDEAU_GRADES + (Opus.Grades.rafraichir(cadre.grades.contenu) or 0) end
	if vue == "apropos" then return Opus.APropos.rafraichir(cadre.apropos) end
	if vue == "butin" then return Opus.ReglagesButin.rafraichir(cadre.butin) end
	return RafraichirReglages(cadre.reglages)
end

local function Construire (cadre, barre)
	cadre.vues = Opus.Onglets(barre, VUES, function () return vue end, function (v) vue = v Opus.Rafraichir() end)
	for _, k in ipairs({ "reglages", "butin", "grades", "apropos" }) do
		cadre[k] = CreateFrame("Frame", nil, cadre)
		cadre[k]:SetPoint("TOPLEFT") cadre[k]:SetPoint("TOPRIGHT") cadre[k]:SetHeight(1)
	end
	ConstruireReglages(cadre.reglages)
	Opus.ReglagesButin.construire(cadre.butin)
	Opus.APropos.construire(cadre.apropos)
	local g = cadre.grades
	g.bandeau = CreateFrame("Frame", nil, g)
	g.bandeau:SetPoint("TOPLEFT") g.bandeau:SetPoint("TOPRIGHT") g.bandeau:SetHeight(BANDEAU_GRADES - 6)
	g.contenu = CreateFrame("Frame", nil, g)
	g.contenu:SetPoint("TOPLEFT", 0, -BANDEAU_GRADES) g.contenu:SetPoint("TOPRIGHT", 0, -BANDEAU_GRADES) g.contenu:SetHeight(1)
	Opus.Grades.construire(g.contenu, g.bandeau)
end

Opus.Page("reglages", "Réglages", Construire, Rafraichir)

-- la vue « Butin » des réglages, ouverte d'ailleurs (le pupitre de la soirée)
function Opus.OuvrirReglagesButin ()
	vue = "butin"
	Opus.Fenetre(true)
	if Opus.Afficher then Opus.Afficher("reglages") end
end

-- /opus apropos : la vue « À propos » des réglages
Opus.Commande("apropos", "apropos", "à propos d'Opus : contact, Discord, commandes", function ()
	vue = "apropos"
	Opus.Fenetre(true)
	Opus.Afficher("reglages")
end)
