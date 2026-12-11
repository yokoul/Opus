-- PageHautsFaits.lua : l'onglet Hauts faits, mis en page comme les recueils du jeu : la barre des points en haut ; à
-- gauche, les catégories et leur compte (Métiers se déplie en un sous-menu par métier) ; à droite, les hauts faits de
-- la catégorie choisie, en cartes : en couleur avec la date et une coche si on l'a, grisés sinon, les points dans un
-- médaillon. La bulle dit qui l'a. Les données viennent du site par le bridge (HautsFaits.lua).
local _, Opus = ...

local MENU, H_MENU, LIGNES_MENU = 200, 22, 16      -- la colonne des catégories
local H_CARTE, CARTES = 70, 5                      -- les cartes de droite
local HAUT = LIGNES_MENU * H_MENU                  -- la hauteur du contenu
local BORD = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local OR, GRIS = { 1, 0.82, 0, 0.9 }, { 0.4, 0.4, 0.4, 0.8 }

local choix, ouverts = nil, {}                     -- choix = { cat =, sous = } ; ouverts[cat] = sous-menu déplié
local decalageMenu, decalage = 0, 0
local menu, cartes = {}, {}

local function Cadre (parent)
	local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	if c.SetBackdrop then c:SetBackdrop(BORD) end
	return c
end
local function Teinter (c, fond, bord)
	if c.SetBackdropColor then c:SetBackdropColor(unpack(fond)) c:SetBackdropBorderColor(unpack(bord)) end
end

-- les entrées du menu : chaque catégorie, puis ses métiers si elle est dépliée ; avec leurs comptes
local function Menu (obtenus)
	local entrees, parCat, ordre = {}, {}, {}
	for _, hf in ipairs(Opus.HautsFaits()) do
		local c = parCat[hf.cat]
		if not c then
			c = { cat = hf.cat, n = 0, total = 0, parSous = {}, ordreSous = {} }
			parCat[hf.cat] = c
			ordre[#ordre + 1] = c
		end
		c.total = c.total + 1
		if obtenus[hf.id] then c.n = c.n + 1 end
		if hf.sous then
			local s = c.parSous[hf.sous]
			if not s then
				s = { cat = hf.cat, sous = hf.sous, n = 0, total = 0 }
				c.parSous[hf.sous] = s
				c.ordreSous[#c.ordreSous + 1] = s
			end
			s.total = s.total + 1
			if obtenus[hf.id] then s.n = s.n + 1 end
		end
	end
	for _, c in ipairs(ordre) do
		c.depliable = #c.ordreSous > 0
		entrees[#entrees + 1] = c
		if c.depliable and ouverts[c.cat] then
			for _, s in ipairs(c.ordreSous) do entrees[#entrees + 1] = s end
		end
	end
	return entrees, ordre
end

local function Choisi (e) return choix ~= nil and e.cat == choix.cat and e.sous == choix.sous end

local function Cliquer (e)
	if e.sous == nil and e.depliable then
		-- une catégorie à sous-menu : la déplier (ou la replier si elle est déjà choisie et ouverte)
		if Choisi(e) and ouverts[e.cat] then ouverts[e.cat] = nil else ouverts[e.cat] = true end
	end
	choix, decalage = { cat = e.cat, sous = e.sous }, 0
	Opus.Rafraichir()
end

local function Rafraichir (cadre)
	local liste, points = Opus.HautsFaitsDe(Opus.MonNom())
	local obtenus, max, total = {}, 0, #Opus.HautsFaits()
	for _, o in ipairs(liste) do obtenus[o.hf.id] = o end
	-- une phrase secrète que je viens d'écrire : montrée obtenue, en attente du site (ni comptée ni dans les points)
	local attente = Opus.HautsFaitsEnAttente and Opus.HautsFaitsEnAttente() or {}
	for _, hf in ipairs(Opus.HautsFaits()) do
		max = max + hf.points
		if attente[hf.id] and not obtenus[hf.id] then obtenus[hf.id] = { hf = hf, le = attente[hf.id], attente = true } end
	end

	-- la barre des points
	cadre.barre:SetMinMaxValues(0, math.max(max, 1))
	cadre.barre:SetValue(points)
	cadre.barre.texte:SetText(("Points de guilde : %d / %d"):format(points, max))
	cadre.resume:SetText(total == 0 and "" or (Opus.Blanc(#liste) .. " sur " .. total))
	for _, w in ipairs { cadre.barre, cadre.cadreBarre, cadre.separation } do w:SetShown(total > 0) end
	cadre.vide:SetShown(total == 0)

	-- le menu ; sans choix (ou un choix disparu), la première catégorie
	local entrees, cats = Menu(obtenus)
	local existe = false
	for _, e in ipairs(entrees) do if Choisi(e) then existe = true end end
	if not existe then choix = cats[1] and { cat = cats[1].cat } or nil end
	decalageMenu = math.max(0, math.min(decalageMenu, #entrees - LIGNES_MENU))
	for i = 1, LIGNES_MENU do
		local b, e = menu[i], entrees[i + decalageMenu]
		b:SetShown(e ~= nil)
		if e then
			b.e = e
			local sous = e.sous ~= nil
			b.fond:SetShown(not sous)
			b.choisi:SetShown(Choisi(e))
			b.texte:ClearAllPoints() b.texte:SetPoint("LEFT", sous and 22 or 8, 0)
			b.texte:SetFontObject(sous and "GameFontHighlight" or "GameFontNormal")
			b.texte:SetText(sous and e.sous or e.cat)
			b.compte:SetText((e.n == e.total and e.total > 0) and Opus.Vert(e.n .. "/" .. e.total) or Opus.Gris(e.n .. "/" .. e.total))
			b.signe:SetShown(e.depliable == true)
			b.signe:SetText(ouverts[e.cat] and "–" or "+")
		end
	end
	cadre.ascMenu:SetHeight(HAUT)
	cadre.ascMenu:Recaler(decalageMenu, #entrees, LIGNES_MENU)

	-- les cartes de la catégorie choisie, dans l'ordre du site
	local montres = {}
	for _, hf in ipairs(Opus.HautsFaits()) do
		if choix and hf.cat == choix.cat and (choix.sous == nil or hf.sous == choix.sous) then montres[#montres + 1] = hf end
	end
	decalage = math.max(0, math.min(decalage, #montres - CARTES))
	for i = 1, CARTES do
		local c, hf = cartes[i], montres[i + decalage]
		c:SetShown(hf ~= nil)
		if hf then
			local o = obtenus[hf.id]
			c.hf, c.o = hf, o
			Teinter(c, o and { 0.17, 0.12, 0.05, 0.92 } or { 0.05, 0.05, 0.05, 0.85 }, o and OR or GRIS)
			Teinter(c.cadreIcone, { 0, 0, 0, 1 }, o and OR or GRIS)
			Teinter(c.medaillon, { 0, 0, 0, 0.6 }, o and OR or GRIS)
			c.icone:SetTexture(hf.icone)
			c.icone:SetDesaturated(not o)
			c.icone:SetAlpha(o and 1 or 0.6)
			c.titre:SetText(o and Opus.Normal(hf.titre) or Opus.Gris(hf.titre))
			c.desc:SetText(hf.desc ~= "" and (o and hf.desc or Opus.Gris(hf.desc)) or Opus.Gris(hf.secret and "Il se dévoile à qui l'obtient." or ""))
			c.points:SetText(o and Opus.Normal(hf.points) or Opus.Gris(hf.points))
			c.coche:SetShown(o ~= nil)
			c.etat:SetText(o and (o.attente and Opus.Normal("en attente du site") or Opus.Vert(o.le and date("%d/%m/%y", o.le) or ""))
				or Opus.Gris(#hf.porteurs == 0 and "personne encore" or (#hf.porteurs .. " joueur" .. (#hf.porteurs > 1 and "s" or ""))))
		end
	end
	cadre.ascenseur:SetHeight(HAUT)
	cadre.ascenseur:Recaler(decalage, #montres, CARTES)
	return HAUT
end

local function Construire (cadre, barre)
	local largeur = Opus.LARGEUR - 30
	local droite = largeur - MENU - 12          -- la largeur de la colonne des cartes, ascenseur compris

	-- la bande du haut : la barre des points au milieu, le compte à droite
	cadre.cadreBarre = Cadre(barre)
	cadre.cadreBarre:SetSize(320, 22) cadre.cadreBarre:SetPoint("CENTER", -20, 0)
	Teinter(cadre.cadreBarre, { 0, 0, 0, 0.8 }, OR)
	cadre.barre = CreateFrame("StatusBar", nil, cadre.cadreBarre)
	cadre.barre:SetPoint("TOPLEFT", 4, -4) cadre.barre:SetPoint("BOTTOMRIGHT", -4, 4)
	cadre.barre:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	cadre.barre:SetStatusBarColor(0.2, 0.65, 0.2)
	cadre.barre.texte = cadre.barre:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	cadre.barre.texte:SetPoint("CENTER", 0, 0)
	cadre.resume = barre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cadre.resume:SetPoint("RIGHT", 0, 0)

	cadre.vide = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	cadre.vide:SetPoint("TOPLEFT", 4, -10) cadre.vide:SetWidth(largeur - 8) cadre.vide:SetJustifyH("LEFT")
	cadre.vide:SetText("Les hauts faits de la guilde sont créés et accordés par les officiers sur le site (opus-guild.eu, Hauts faits). "
		.. "Ils arrivent ici par le client opus-bridge : sans lui, tu les trouves sur le site.")

	-- à gauche, le menu des catégories
	for i = 1, LIGNES_MENU do
		local b = CreateFrame("Button", nil, cadre)
		b:SetSize(MENU - 14, H_MENU - 2)
		b:SetPoint("TOPLEFT", 0, -(i - 1) * H_MENU)
		b.fond = b:CreateTexture(nil, "BACKGROUND")
		b.fond:SetAllPoints()
		b.fond:SetColorTexture(1, 1, 1, 1)
		if b.fond.SetGradient and CreateColor then
			b.fond:SetGradient("HORIZONTAL", CreateColor(0.5, 0.36, 0.08, 0.5), CreateColor(0.5, 0.36, 0.08, 0.1))
		else
			b.fond:SetColorTexture(0.5, 0.36, 0.08, 0.3)
		end
		b.choisi = b:CreateTexture(nil, "BORDER")
		b.choisi:SetAllPoints()
		b.choisi:SetColorTexture(1, 0.82, 0, 0.22)
		local survol = b:CreateTexture(nil, "HIGHLIGHT")
		survol:SetAllPoints() survol:SetColorTexture(1, 1, 1, 0.08)
		b.texte = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.texte:SetJustifyH("LEFT")
		b.signe = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		b.signe:SetPoint("RIGHT", -6, 0)
		b.compte = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.compte:SetPoint("RIGHT", -24, 0)
		b:SetScript("OnClick", function (self) if self.e then Cliquer(self.e) end end)
		menu[i] = b
	end
	cadre.ascMenu = Opus.Ascenseur(cadre, function (d) decalageMenu = d Opus.Rafraichir() end)
	cadre.ascMenu:SetPoint("TOPLEFT", MENU - 12, 0)

	-- le filet entre les deux colonnes
	cadre.separation = cadre:CreateTexture(nil, "ARTWORK")
	cadre.separation:SetColorTexture(1, 0.82, 0, 0.35)
	cadre.separation:SetPoint("TOPLEFT", MENU + 2, 0) cadre.separation:SetSize(1, HAUT)

	-- à droite, les cartes
	for i = 1, CARTES do
		local c = Cadre(cadre)
		c:SetSize(droite - 16, H_CARTE - 4)
		c:SetPoint("TOPLEFT", MENU + 10, -(i - 1) * H_CARTE)
		c:EnableMouse(true)
		local survol = c:CreateTexture(nil, "HIGHLIGHT")
		survol:SetPoint("TOPLEFT", 3, -3) survol:SetPoint("BOTTOMRIGHT", -3, 3) survol:SetColorTexture(1, 1, 1, 0.05)
		c.cadreIcone = Cadre(c)
		c.cadreIcone:SetSize(46, 46) c.cadreIcone:SetPoint("LEFT", 10, 0)
		c.icone = c.cadreIcone:CreateTexture(nil, "ARTWORK")
		c.icone:SetPoint("TOPLEFT", 3, -3) c.icone:SetPoint("BOTTOMRIGHT", -3, 3)
		c.icone:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		c.titre = c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		c.titre:SetPoint("TOPLEFT", 66, -10) c.titre:SetPoint("RIGHT", -110, 0) c.titre:SetJustifyH("LEFT") c.titre:SetWordWrap(false)
		c.desc = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		c.desc:SetPoint("TOPLEFT", 66, -32) c.desc:SetPoint("RIGHT", -62, 0) c.desc:SetHeight(26)
		c.desc:SetJustifyH("LEFT") c.desc:SetJustifyV("TOP")
		c.coche = c:CreateTexture(nil, "OVERLAY")
		c.coche:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
		c.coche:SetSize(14, 14) c.coche:SetPoint("TOPRIGHT", -10, -9)
		c.etat = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		c.etat:SetPoint("TOPRIGHT", -27, -10) c.etat:SetJustifyH("RIGHT")
		c.medaillon = Cadre(c)
		c.medaillon:SetSize(40, 28) c.medaillon:SetPoint("BOTTOMRIGHT", -10, 8)
		c.points = c.medaillon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		c.points:SetPoint("CENTER", 0, 0)
		c:SetScript("OnEnter", function (self) if self.hf then Opus.BulleHautFait(self, self.hf, self.o) end end)
		c:SetScript("OnLeave", GameTooltip_Hide)
		cartes[i] = c
	end
	cadre.ascenseur = Opus.Ascenseur(cadre, function (d) decalage = d Opus.Rafraichir() end)
	cadre.ascenseur:SetPoint("TOPRIGHT", -2, 0)
end

function Opus.OuvrirHautsFaits ()
	decalage = 0
	Opus.db.page = "hautsfaits"
	Opus.Fenetre(true)
	if Opus.Afficher then Opus.Afficher("hautsfaits") end
end

Opus.Commande("hf", "hf", "les hauts faits de la guilde", function () Opus.OuvrirHautsFaits() end)

-- la molette : au-dessus du menu, elle le fait défiler ; ailleurs, les cartes
Opus.Page("hautsfaits", "Hauts faits", Construire, Rafraichir, function (cadre, d)
	local x = GetCursorPosition and GetCursorPosition()
	local gauche, echelle = cadre:GetLeft(), cadre:GetEffectiveScale()
	if x and gauche and echelle and x / echelle < gauche + MENU then decalageMenu = decalageMenu - d else decalage = decalage - d end
end)
