-- PageMetiers.lua : l'onglet Métiers, mis en page comme la banque : les vues en onglets dans le bandeau, puis une ligne
-- de filtres (la recherche, et les icônes des métiers), des en-têtes de colonnes dorés, les lignes, une note en pied.
-- Vue d'ensemble : un tableau, qui a quel niveau dans quel métier. Par métier : ses artisans à gauche, en ligne
-- d'abord, les recettes de celui qu'on choisit à droite. La recherche répond à « qui sait faire X » : elle cherche
-- dans toutes les recettes connues, les nôtres et celles reçues de la guilde.
-- Les données viennent de Metiers.lua : lecture silencieuse de nos personnages, annonces et recettes des autres.
local _, Opus = ...
-- (Forever n'a plus GetItemInfo en global : il vit dans C_Item)
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local FILTRES, ENTETE = 30, 50                       -- la ligne de filtres ; le haut de la première ligne (sous les en-têtes)
local GAUCHE, HAUTEUR_METIER, METIERS, HAUTEUR, LIGNES = 240, 35, 8, 20, 14
local NOM_TABLEAU, COLONNE, RANGS = 160, 42, 14      -- le tableau : largeur du nom, d'une colonne de métier, lignes
local ICONE_ENCHANTEMENT = 136244
local VUES = { { "ensemble", "Vue d'ensemble" }, { "metier", "Par métier" } }
local vue, metier, choisi, recherche, decalage, decalageGauche, decalageTableau = "ensemble", Opus.METIERS[1], nil, "", 0, 0, 0
local boutons, lignes, rangs, onglets = {}, {}, {}, {}

local function Icone (objet)
	if not objet then return ICONE_ENCHANTEMENT end
	return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(objet)) or (GetItemIcon and GetItemIcon(objet)) or 134400
end

local function NomObjet (id)
	local nom = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or (GetItemInfo and GetItemInfo(id))
	return nom or ("objet " .. id)
end

local function Date (t) return t and date("%d.%m à %H:%M", t) or "jamais" end
local function Pluriel (n, mot) return n .. " " .. mot .. (n > 1 and "s" or "") end
local function NomRecette (r) return r[2] or ("recette n° " .. r[1]) end
local function NomColore (a) return a.enLigne and (Opus.Couleur(a.classe) .. a.nom .. "|r") or Opus.Gris(a.nom) end

-- ouvre un métier (vue « Par métier »), sur un de ses artisans si on le donne
local function Voir (ligne, cle)
	vue, metier, choisi, decalage, decalageGauche = "metier", ligne, cle, 0, 0
	Opus.Rafraichir()
end

-- « qui sait faire X » : toutes les recettes connues dont le nom contient le mot, les artisans en ligne d'abord
local function Chercher ()
	local liste, mot = {}, recherche:lower()
	for _, a in ipairs(Opus.Artisans()) do
		for _, m in ipairs((Opus.MetiersDe(a.nom))) do
			for _, r in ipairs(m.recettes) do
				if r[2] and r[2]:lower():find(mot, 1, true) then liste[#liste + 1] = { r = r, a = a, m = m, metier = m.nom } end
			end
		end
	end
	table.sort(liste, function (x, y)
		if x.r[2] ~= y.r[2] then return x.r[2] < y.r[2] end
		if (x.a.enLigne and true or false) ~= (y.a.enLigne and true or false) then return x.a.enLigne and true or false end
		return x.a.nom < y.a.nom
	end)
	return liste
end

-- les artisans d'abord en ligne, puis au meilleur niveau, puis par nom
local function ParNiveau (x, y)
	if (x.a.enLigne and true or false) ~= (y.a.enLigne and true or false) then return x.a.enLigne and true or false end
	if x.m.niveau ~= y.m.niveau then return x.m.niveau > y.m.niveau end
	if x.a.nom ~= y.a.nom then return x.a.nom < y.a.nom end
	return x.m.ligne < y.m.ligne
end

-- les couples (personnage, métier) de la liste de gauche : les artisans du métier choisi ; pendant une recherche, ceux
-- qui ont au moins une recette trouvée
local function Couples (trouvees)
	local liste = {}
	if trouvees then
		local vus = {}
		for _, e in ipairs(trouvees) do
			local cle = e.a.nom .. "|" .. e.m.ligne
			if not vus[cle] then
				vus[cle] = { a = e.a, m = e.m, cle = cle, trouvees = 0 }
				liste[#liste + 1] = vus[cle]
			end
			vus[cle].trouvees = vus[cle].trouvees + 1
		end
	else
		for _, a in ipairs(Opus.Artisans()) do
			for _, m in ipairs((Opus.MetiersDe(a.nom))) do
				if m.ligne == metier then liste[#liste + 1] = { a = a, m = m, cle = a.nom .. "|" .. m.ligne } end
			end
		end
	end
	table.sort(liste, ParNiveau)
	return liste
end

-- le tableau d'ensemble : un personnage par ligne, ses métiers par ligne de métier ; le nôtre d'abord, puis en ligne
local function Tableau ()
	local liste, moi = {}, Opus.MonNom()
	for _, a in ipairs(Opus.Artisans()) do
		local parLigne = {}
		for _, m in ipairs((Opus.MetiersDe(a.nom))) do parLigne[m.ligne] = m end
		liste[#liste + 1] = { a = a, metiers = parLigne }
	end
	table.sort(liste, function (x, y)
		if (x.a.nom == moi) ~= (y.a.nom == moi) then return x.a.nom == moi end
		if (x.a.enLigne and true or false) ~= (y.a.enLigne and true or false) then return x.a.enLigne and true or false end
		return x.a.nom < y.a.nom
	end)
	return liste
end

local function Chuchoter (nom)
	local m = Opus.TrouverMembre(nom)
	if ChatFrame_SendTell then ChatFrame_SendTell(m and m.complet or nom) end
end

local function Bulle (self)
	local r = self.e and self.e.r
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, r[3] and ("item:" .. r[3]) or ("enchant:" .. r[1]))
	if not ok or GameTooltip:NumLines() == 0 then GameTooltip:SetText(NomRecette(r)) end
	local composants = Opus.ComposantsDe(r)
	if #composants > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Composants", NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
		for _, c in ipairs(composants) do GameTooltip:AddLine(c[2] .. " × " .. NomObjet(c[1]), 1, 1, 1) end
	end
	if r[3] then GameTooltip:AddLine("Maj-clic : mettre le lien dans la discussion", 0.5, 0.5, 0.5) end
	if self.e.a and self.e.a.distant then GameTooltip:AddLine("Clic droit : chuchoter à " .. self.e.a.nom, 0.5, 0.5, 0.5) end
	GameTooltip:Show()
end

local function Clic (self, bouton)
	local e = self.e
	if not e then return end
	if bouton == "RightButton" then
		if e.a and e.a.distant then Chuchoter(e.a.nom) end
		return
	end
	if not e.r[3] or not IsModifiedClick("CHATLINK") then return end
	local _, lien = GetItemInfo(e.r[3])
	if lien and ChatEdit_InsertLink then ChatEdit_InsertLink(lien) end
end

-- l'état des recettes d'un métier, en petit
local function Etat (a, m)
	if not a.distant then
		return m.lu and (Pluriel(#m.recettes, "recette") .. " · lu le " .. Date(m.lu)) or "recettes pas encore lues"
	end
	if not m.lu then return "recettes pas encore lues chez lui" end
	return Pluriel(m.n, "recette") .. (m.aJour and "" or (a.enLigne and " · à demander" or " · hors ligne"))
end

local function RafraichirTableau (cadre)
	local t = cadre.tableau
	local liste = Tableau()
	decalageTableau = math.max(0, math.min(decalageTableau, #liste - RANGS))
	for i = 1, RANGS do
		local l, e = rangs[i], liste[i + decalageTableau]
		l:SetShown(e ~= nil)
		if e then
			l.e = e
			l.nom:SetText(NomColore(e.a))
			for k, ligne in ipairs(Opus.METIERS) do
				local m, c = e.metiers[ligne], l.cases[k]
				c.m = m
				c:SetShown(m ~= nil)
				if m then
					-- au plafond du jeu : en or
					c.texte:SetText(m.niveau >= 300 and Opus.Normal(m.niveau) or (e.a.enLigne and Opus.Blanc(m.niveau) or Opus.Gris(m.niveau)))
				end
			end
		end
	end
	local n = math.min(#liste, RANGS)
	t.vide:SetShown(#liste == 0)
	t.ascenseur:SetHeight(math.max(n, 1) * HAUTEUR)
	t.ascenseur:Recaler(decalageTableau, #liste, RANGS)
	-- les filets des colonnes s'arrêtent à la dernière ligne
	for _, f in ipairs(t.filets) do f:SetHeight(ENTETE - 28 + math.max(n, 1) * HAUTEUR) f:SetShown(#liste > 0) end
	return cadre.Pied(ENTETE + math.max(n, 1) * HAUTEUR + 10, Pluriel(#liste, "artisan") .. " · un clic sur un niveau ouvre ses recettes.")
end

local function RafraichirDetail (cadre)
	local d = cadre.detail
	local trouvees = recherche ~= "" and Chercher() or nil
	local couples = Couples(trouvees)
	-- le couple choisi : gardé s'il est dans la liste, sinon le premier qui a des recettes lues
	local courant
	for _, c in ipairs(couples) do if c.cle == choisi then courant = c end end
	if not courant and not trouvees then
		courant = couples[1]
		for _, c in ipairs(couples) do if c.m.lu then courant = c break end end
		choisi, decalage = courant and courant.cle, 0
	end

	d.entetes[1]:SetText(trouvees and "Artisan" or Opus.NomMetier(metier))
	decalageGauche = math.max(0, math.min(decalageGauche, #couples - METIERS))
	for i, b in ipairs(boutons) do
		local c = couples[i + decalageGauche]
		b:SetShown(c ~= nil)
		if c then
			b.c = c
			b.icone:SetTexture(Opus.IconeMetier(c.m.ligne))
			b.nom:SetText(NomColore(c.a))
			b.etat:SetText(c.trouvees and (c.m.nom .. " · " .. Pluriel(c.trouvees, "recette") .. " trouvée" .. (c.trouvees > 1 and "s" or "")) or Etat(c.a, c.m))
			b.niveau:SetText(Opus.Blanc(c.m.niveau) .. Opus.Gris(" / " .. c.m.max))
			b.choisi:SetShown(not trouvees and c.cle == choisi)
		end
	end
	d.ascenseurGauche:Recaler(decalageGauche, #couples, METIERS)

	-- à droite : la recherche, ou les recettes du couple choisi (demandées à l'artisan s'il le faut)
	local liste, vide, titre = {}, nil, ""
	if trouvees then
		liste = trouvees
		titre = Pluriel(#liste, "recette") .. " pour « " .. recherche .. " »"
		if #liste == 0 then
			vide = "Aucune recette connue ne contient « " .. recherche .. " ».\nSeules les recettes déjà lues ou reçues sont cherchées : "
				.. "celles d'un artisan arrivent quand on l'ouvre dans son métier."
		end
	elseif not courant then
		vide = "Personne dans la guilde n'a encore annoncé ce métier.\nOn ne voit que les membres dont l'addon partage les métiers."
	else
		local m, a = courant.m, courant.a
		for _, r in ipairs(m.recettes) do liste[#liste + 1] = { r = r, a = a } end
		table.sort(liste, function (x, y)
			local nx, ny = NomRecette(x.r), NomRecette(y.r)
			if nx ~= ny then return nx < ny end
			return x.r[1] < y.r[1]
		end)
		titre = a.nom .. Opus.Gris(" · " .. Pluriel(#liste, "recette"))
		if a.distant and m.lu and not m.aJour then
			local etat = Opus.DemanderRecettes(a.nom, m.ligne)
			local mot = etat == "absent" and (a.nom .. " est hors ligne : ses recettes seront demandées quand il sera là.")
				or ("Recettes demandées à " .. a.nom .. " : elles arrivent en quelques secondes (plus tard s'il est en combat ou en instance).")
			if #liste == 0 then vide = mot else titre = titre .. Opus.Gris(" · " .. (etat == "absent" and "liste ancienne, il est hors ligne" or "mise à jour demandée")) end
		elseif not m.lu then
			vide = a.distant and (a.nom .. " n'a pas encore ouvert la fenêtre de ce métier : ses recettes ne sont pas lues.")
				or ("Les recettes de ce métier ne sont pas encore lues.\nOuvre sa fenêtre une fois avec " .. a.nom .. " : elles seront lues en silence.")
		elseif #liste == 0 then
			vide = "Aucune recette apprise dans ce métier."
		end
	end
	decalage = math.max(0, math.min(decalage, #liste - LIGNES))
	for i = 1, LIGNES do
		local l, e = lignes[i], liste[i + decalage]
		l:SetShown(e ~= nil)
		if e then
			l.e = e
			l.icone:SetTexture(Icone(e.r[3]))
			l.nom:SetText(NomRecette(e.r))
			l.qui:SetText(trouvees and (NomColore(e.a) .. Opus.Gris(" · " .. e.metier)) or "")
		end
	end
	d.vide:SetShown(vide ~= nil)
	d.vide:SetText(vide or "")
	d.entetes[3]:SetText(trouvees and "Recette" or "Recettes")
	d.entetes[4]:SetShown(trouvees ~= nil)
	d.ascenseur:Recaler(decalage, #liste, LIGNES)
	return cadre.Pied(ENTETE + METIERS * HAUTEUR_METIER + 10, titre)
end

local function Rafraichir (cadre)
	cadre.vues:Maj()
	-- les icônes des métiers : le filtre de la vue « Par métier »
	for _, o in ipairs(onglets) do
		o:SetShown(vue == "metier")
		o.choisi:SetShown(recherche == "" and o.vue == metier)
	end
	-- le tableau d'ensemble, sauf pendant une recherche (ses résultats se lisent dans la vue en deux colonnes)
	local ensemble = vue == "ensemble" and recherche == ""
	cadre.tableau:SetShown(ensemble)
	cadre.detail:SetShown(not ensemble)
	if ensemble then return RafraichirTableau(cadre) end
	return RafraichirDetail(cadre)
end

-- une icône de la ligne de filtres : un métier
local function Onglet (barre, v, icone, titre, texte)
	local o = CreateFrame("Button", nil, barre)
	o.vue = v
	o:SetSize(24, 24)
	o.icone = o:CreateTexture(nil, "ARTWORK")
	o.icone:SetAllPoints()
	o.icone:SetTexture(icone)
	if type(icone) == "number" then o.icone:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	-- la vue en cours : un trait doré sous l'icône
	o.choisi = o:CreateTexture(nil, "OVERLAY")
	o.choisi:SetPoint("TOPLEFT", o, "BOTTOMLEFT", 0, -1) o.choisi:SetPoint("TOPRIGHT", o, "BOTTOMRIGHT", 0, -1)
	o.choisi:SetHeight(2)
	o.choisi:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 1)
	local survol = o:CreateTexture(nil, "HIGHLIGHT")
	survol:SetAllPoints()
	survol:SetColorTexture(1, 1, 1, 0.18)
	Opus.Bulle(o, titre, texte)
	return o
end

-- un filet discret : horizontal sous les en-têtes, vertical entre les colonnes
local function Filet (parent, alpha)
	local f = parent:CreateTexture(nil, "BORDER")
	f:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, alpha or 0.25)
	return f
end

local function ConstruireTableau (cadre, t)
	local largeur = Opus.LARGEUR - 30
	local h = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h:SetPoint("TOPLEFT", 4, -FILTRES - 4) h:SetText("Artisan")
	t.filets = {}
	for k, ligne in ipairs(Opus.METIERS) do
		local b = CreateFrame("Button", nil, t)
		b:SetSize(18, 18)
		b:SetPoint("TOP", t, "TOPLEFT", NOM_TABLEAU + (k - 1) * COLONNE + COLONNE / 2, -FILTRES + 1)
		local i = b:CreateTexture(nil, "ARTWORK")
		i:SetAllPoints() i:SetTexture(Opus.IconeMetier(ligne)) i:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		Opus.Bulle(b, Opus.NomMetier(ligne), "Clic : les artisans de ce métier.")
		b:SetScript("OnClick", function () PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) Voir(ligne) end)
		-- le filet à gauche de la colonne
		local f = Filet(t, 0.12)
		f:SetWidth(1)
		f:SetPoint("TOPLEFT", NOM_TABLEAU + (k - 1) * COLONNE, -FILTRES + 2)
		t.filets[k] = f
	end
	local sous = Filet(t)
	sous:SetHeight(1)
	sous:SetPoint("TOPLEFT", 0, -ENTETE + 2) sous:SetPoint("TOPRIGHT", -16, -ENTETE + 2)
	for i = 1, RANGS do
		local l = CreateFrame("Frame", nil, t)
		l:SetSize(largeur - 16, HAUTEUR)
		l:SetPoint("TOPLEFT", 0, -ENTETE - (i - 1) * HAUTEUR)
		-- une ligne sur deux légèrement teintée : on suit le personnage jusqu'à la dernière colonne
		if i % 2 == 0 then
			local fond = l:CreateTexture(nil, "BACKGROUND")
			fond:SetAllPoints() fond:SetColorTexture(1, 1, 1, 0.04)
		end
		l.nom = l:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		l.nom:SetPoint("LEFT", 4, 0) l.nom:SetWidth(NOM_TABLEAU - 8) l.nom:SetJustifyH("LEFT") l.nom:SetWordWrap(false)
		l.cases = {}
		for k, ligne in ipairs(Opus.METIERS) do
			local c = CreateFrame("Button", nil, l)
			c:SetSize(COLONNE - 2, HAUTEUR)
			c:SetPoint("LEFT", NOM_TABLEAU + (k - 1) * COLONNE + 1, 0)
			c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			Opus.Survol(c)
			c.texte = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			c.texte:SetAllPoints() c.texte:SetJustifyH("CENTER")
			c:SetScript("OnEnter", function (self)
				local a = l.e.a
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(a.nom)
				GameTooltip:AddLine(("%s %d / %d"):format(self.m.nom, self.m.niveau, self.m.max), 1, 1, 1)
				GameTooltip:AddLine(Etat(a, self.m), 0.7, 0.7, 0.7)
				if a.distant and a.recu then GameTooltip:AddLine("Niveaux reçus le " .. date("%d.%m à %H:%M", a.recu), 0.7, 0.7, 0.7) end
				GameTooltip:AddLine("Clic : ses recettes" .. (a.distant and " · clic droit : chuchoter" or ""), 0.5, 0.5, 0.5)
				GameTooltip:Show()
			end)
			c:SetScript("OnLeave", GameTooltip_Hide)
			c:SetScript("OnClick", function (_, bouton)
				local a = l.e.a
				if bouton == "RightButton" then
					if a.distant then Chuchoter(a.nom) end
					return
				end
				PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
				Voir(ligne, a.nom .. "|" .. ligne)
			end)
			l.cases[k] = c
		end
		rangs[i] = l
	end
	t.vide = t:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	t.vide:SetPoint("TOPLEFT", 4, -ENTETE - 3)
	t.vide:SetWidth(largeur - 60) t.vide:SetJustifyH("LEFT") t.vide:SetSpacing(4)
	t.vide:SetText("Aucun métier connu pour l'instant.\nLes tiens se lisent à la connexion ; ceux de la guilde arrivent quand les membres se connectent avec l'addon.")
	t.ascenseur = Opus.Ascenseur(t, function (d) decalageTableau = d Opus.Rafraichir() end)
	t.ascenseur:SetPoint("TOPRIGHT", -2, -ENTETE)
	t.ascenseur:SetHeight(RANGS * HAUTEUR)
end

local function ConstruireDetail (cadre, d)
	local droite = Opus.LARGEUR - 30 - GAUCHE - 14
	-- à gauche : les artisans
	d.gauche = CreateFrame("Frame", nil, d)
	d.gauche:SetPoint("TOPLEFT", 0, -ENTETE)
	d.gauche:SetSize(GAUCHE, METIERS * HAUTEUR_METIER)
	-- les en-têtes : l'artisan et son niveau à gauche, les recettes (et qui les fait, en recherche) à droite
	d.entetes = {}
	for k, e in ipairs { { 4, "Artisan" }, { GAUCHE - 70, "Niveau" }, { GAUCHE + 14, "Recettes" }, { GAUCHE + 14 + 264, "Artisan" } } do
		local h = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		h:SetPoint("TOPLEFT", e[1], -FILTRES - 4) h:SetText(e[2])
		d.entetes[k] = h
	end
	local sous = Filet(d)
	sous:SetHeight(1)
	sous:SetPoint("TOPLEFT", 0, -ENTETE + 2) sous:SetPoint("TOPRIGHT", -16, -ENTETE + 2)
	local entre = Filet(d, 0.12)
	entre:SetWidth(1)
	entre:SetPoint("TOPLEFT", GAUCHE + 6, -FILTRES + 2) entre:SetHeight(ENTETE - FILTRES + METIERS * HAUTEUR_METIER)
	for i = 1, METIERS do
		local b = CreateFrame("Button", nil, d.gauche)
		b:SetSize(GAUCHE - 14, HAUTEUR_METIER - 2)
		b:SetPoint("TOPLEFT", 0, -(i - 1) * HAUTEUR_METIER)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		Opus.Survol(b)
		b.choisi = b:CreateTexture(nil, "BACKGROUND")
		b.choisi:SetAllPoints()
		b.choisi:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 0.12)
		b.icone = b:CreateTexture(nil, "ARTWORK")
		b.icone:SetSize(26, 26)
		b.icone:SetPoint("LEFT", 4, 0)
		b.icone:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.nom = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.nom:SetPoint("TOPLEFT", 36, -4) b.nom:SetJustifyH("LEFT")
		b.niveau = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.niveau:SetPoint("TOPRIGHT", -6, -5)
		b.etat = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		b.etat:SetPoint("BOTTOMLEFT", 36, 4) b.etat:SetPoint("RIGHT", -4, 0) b.etat:SetJustifyH("LEFT") b.etat:SetWordWrap(false)
		b:SetScript("OnClick", function (self, bouton)
			if bouton == "RightButton" then
				if self.c.a.distant then Chuchoter(self.c.a.nom) end
				return
			end
			-- choisir un artisan sort de la recherche, dans son métier
			vue, metier, choisi, decalage = "metier", self.c.m.ligne, self.c.cle, 0
			if recherche ~= "" then cadre.recherche:SetText("") end
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			Opus.Rafraichir()
		end)
		b:SetScript("OnEnter", function (self)
			if not self.c.a.distant then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.c.a.nom)
			GameTooltip:AddLine(self.c.a.enLigne and "En ligne" or "Hors ligne", 1, 1, 1)
			GameTooltip:AddLine("Clic droit : chuchoter", 0.5, 0.5, 0.5)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		boutons[i] = b
	end
	d.ascenseurGauche = Opus.Ascenseur(d.gauche, function (v) decalageGauche = v Opus.Rafraichir() end)
	d.ascenseurGauche:SetPoint("TOPRIGHT", -2, 0)
	d.ascenseurGauche:SetHeight(METIERS * HAUTEUR_METIER)

	-- à droite : les recettes
	for i = 1, LIGNES do
		local l = CreateFrame("Button", nil, d)
		l:SetSize(droite - 16, HAUTEUR)
		l:SetPoint("TOPLEFT", GAUCHE + 14, -ENTETE - (i - 1) * HAUTEUR)
		l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		Opus.Survol(l)
		l.icone = l:CreateTexture(nil, "ARTWORK")
		l.icone:SetSize(16, 16)
		l.icone:SetPoint("LEFT", 2, 0)
		l.icone:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		l.nom = l:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		l.nom:SetPoint("LEFT", 24, 0) l.nom:SetWidth(236) l.nom:SetJustifyH("LEFT") l.nom:SetWordWrap(false)
		l.qui = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.qui:SetPoint("LEFT", 264, 0) l.qui:SetPoint("RIGHT", -4, 0) l.qui:SetJustifyH("LEFT") l.qui:SetWordWrap(false)
		l:SetScript("OnEnter", Bulle)
		l:SetScript("OnLeave", GameTooltip_Hide)
		l:SetScript("OnClick", Clic)
		lignes[i] = l
	end
	d.vide = d:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	d.vide:SetPoint("TOPLEFT", GAUCHE + 18, -ENTETE - 3)
	d.vide:SetWidth(droite - 40) d.vide:SetJustifyH("LEFT") d.vide:SetSpacing(4)
	d.ascenseur = Opus.Ascenseur(d, function (v) decalage = v Opus.Rafraichir() end)
	d.ascenseur:SetPoint("TOPRIGHT", -2, -ENTETE)
	d.ascenseur:SetHeight(LIGNES * HAUTEUR)
end

local function Construire (cadre, barre)
	-- les vues, en onglets dans le bandeau (comme la banque)
	cadre.vues = Opus.Onglets(barre, VUES, function () return vue end, function (v)
		vue, decalage, decalageGauche, decalageTableau = v, 0, 0, 0
		-- changer de vue sort de la recherche
		if recherche ~= "" then cadre.recherche:SetText("") end
		Opus.Rafraichir()
	end)

	-- la ligne de filtres : la recherche, puis les icônes des métiers (vue « Par métier »)
	local s = CreateFrame("EditBox", nil, cadre, "SearchBoxTemplate")
	s:SetSize(200, 20)
	s:SetPoint("TOPLEFT", 8, -2)
	s:SetAutoFocus(false)
	s:HookScript("OnTextChanged", function (self)
		local texte = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if texte == recherche then return end
		recherche, decalage, decalageGauche = texte, 0, 0
		Opus.Rafraichir()
	end)
	s:SetScript("OnEnterPressed", EditBox_ClearFocus)
	cadre.recherche = s
	Opus.Bulle(s, "Qui sait faire…", "Cherche une recette chez tous les artisans connus : tes personnages et ceux de la guilde dont les recettes sont arrivées.")
	local precedent
	for _, ligne in ipairs(Opus.METIERS) do
		local o = Onglet(cadre, ligne, Opus.IconeMetier(ligne), Opus.NomMetier(ligne), "Les artisans de ce métier et leurs recettes.")
		o:SetSize(22, 22)
		if precedent then o:SetPoint("LEFT", precedent, "RIGHT", 8, 0) else o:SetPoint("LEFT", s, "RIGHT", 18, 0) end
		o:SetScript("OnClick", function (self)
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			if recherche ~= "" then cadre.recherche:SetText("") end
			Voir(self.vue)
		end)
		onglets[#onglets + 1] = o
		precedent = o
	end

	for _, k in ipairs { "tableau", "detail" } do
		cadre[k] = CreateFrame("Frame", nil, cadre)
		cadre[k]:SetPoint("TOPLEFT") cadre[k]:SetPoint("TOPRIGHT") cadre[k]:SetHeight(ENTETE + METIERS * HAUTEUR_METIER)
	end
	ConstruireTableau(cadre, cadre.tableau)
	ConstruireDetail(cadre, cadre.detail)

	-- le pied, comme à la banque : ce qu'on regarde, puis d'où viennent les données
	cadre.total = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.total:SetJustifyH("LEFT")
	cadre.aide = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.aide:SetWidth(Opus.LARGEUR - 34) cadre.aide:SetJustifyH("LEFT")
	-- pose le pied à cette hauteur ; rend la hauteur utile de la page
	function cadre.Pied (y, texte)
		cadre.total:SetPoint("TOPLEFT", 2, -y)
		cadre.total:SetText(texte or "")
		-- où en est le partage de tes propres métiers : l'annonce à la guilde, puis le site
		local guilde, site = Opus.EtatPartageMetiers()
		cadre.aide:SetText(guilde .. "\n" .. site .. "\n" .. Opus.Gris("On ne voit que les membres qui ont l'addon (0.35 ou plus) ; leurs recettes arrivent quand on les ouvre, ou par le site."))
		cadre.aide:SetPoint("TOPLEFT", 2, -y - 16)
		local h = cadre.aide:GetStringHeight()
		return y + 16 + math.ceil(type(h) == "number" and h or 24) + 6
	end
end

-- la vue et la recherche, posées de l'extérieur (le banc d'essai)
function Opus.VoirMetiers (v, mot)
	vue, metier = (v == nil or v == "tous") and "ensemble" or "metier", tonumber(v) or metier
	choisi, recherche, decalage, decalageGauche, decalageTableau = nil, mot or "", 0, 0, 0
	if Opus.Rafraichir then Opus.Rafraichir() end
end

-- la molette fait défiler le tableau, ou le côté de la vue en deux colonnes que la souris survole
Opus.Page("metiers", "Métiers", Construire, Rafraichir, function (cadre, d)
	if cadre.tableau:IsShown() then decalageTableau = decalageTableau - d
	elseif cadre.detail.gauche:IsMouseOver() then decalageGauche = decalageGauche - d
	else decalage = decalage - d end
end)
