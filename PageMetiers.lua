-- PageMetiers.lua : l'onglet Métiers. Le menu du bandeau choisit la vue : « Mes personnages » (les métiers de ce
-- compte) ou un métier (ses artisans dans la guilde, en ligne d'abord). À gauche les couples personnage et métier, à
-- droite les recettes de celui qu'on a choisi. La recherche du bandeau répond à « qui sait faire X » : elle cherche
-- dans toutes les recettes connues, les nôtres et celles reçues de la guilde.
-- Les données viennent de Metiers.lua : lecture silencieuse de nos personnages, annonces et recettes des autres.
local _, Opus = ...

local GAUCHE, HAUTEUR_METIER, METIERS, HAUTEUR, LIGNES = 240, 36, 9, 20, 16
local ICONE_ENCHANTEMENT = 136244
local vue, choisi, recherche, decalage, decalageGauche = "miens", nil, "", 0, 0
local boutons, lignes, VUES = {}, {}, { { "miens", "Mes personnages" } }
for _, ligne in ipairs(Opus.METIERS) do VUES[#VUES + 1] = { ligne, Opus.NomMetier(ligne) } end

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

-- les couples (personnage, métier) de la vue : nos personnages et tous leurs métiers, ou les artisans d'un métier
local function Couples ()
	local liste, moi = {}, Opus.MonNom()
	for _, a in ipairs(Opus.Artisans()) do
		if (vue == "miens") == (not a.distant) or vue ~= "miens" then
			for _, m in ipairs((Opus.MetiersDe(a.nom))) do
				if vue == "miens" or m.ligne == vue then liste[#liste + 1] = { a = a, m = m, cle = a.nom .. "|" .. m.ligne } end
			end
		end
	end
	if vue == "miens" then
		-- le personnage connecté d'abord, ses métiers principaux en tête (l'ordre de MetiersDe)
		local rang = {}
		for i, c in ipairs(liste) do rang[c] = i end
		table.sort(liste, function (x, y)
			if (x.a.nom == moi) ~= (y.a.nom == moi) then return x.a.nom == moi end
			return rang[x] < rang[y]
		end)
	else
		table.sort(liste, function (x, y)
			if x.a.enLigne ~= y.a.enLigne then return x.a.enLigne end
			if x.m.niveau ~= y.m.niveau then return x.m.niveau > y.m.niveau end
			return x.a.nom < y.a.nom
		end)
	end
	return liste
end

-- « qui sait faire X » : toutes les recettes connues dont le nom contient le mot, les artisans en ligne d'abord
local function Chercher ()
	local liste, mot = {}, recherche:lower()
	for _, a in ipairs(Opus.Artisans()) do
		for _, m in ipairs((Opus.MetiersDe(a.nom))) do
			for _, r in ipairs(m.recettes) do
				if r[2] and r[2]:lower():find(mot, 1, true) then liste[#liste + 1] = { r = r, a = a, metier = m.nom } end
			end
		end
	end
	table.sort(liste, function (x, y)
		if x.r[2] ~= y.r[2] then return x.r[2] < y.r[2] end
		if x.a.enLigne ~= y.a.enLigne then return x.a.enLigne end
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

-- l'état d'un métier, en petit sous son nom
local function Etat (c)
	local m = c.m
	if not c.a.distant then
		return m.lu and (Pluriel(#m.recettes, "recette") .. " · lu le " .. Date(m.lu)) or "recettes pas encore lues"
	end
	if not m.lu then return "recettes pas encore lues chez lui" end
	return Pluriel(m.n, "recette") .. (m.aJour and "" or (c.a.enLigne and " · à demander" or " · hors ligne"))
end

local function Rafraichir (cadre)
	local couples = Couples()
	-- le couple choisi : gardé s'il est dans la vue, sinon le premier qui a des recettes lues
	local courant
	for _, c in ipairs(couples) do if c.cle == choisi then courant = c end end
	if not courant then
		courant = couples[1]
		for _, c in ipairs(couples) do if c.m.lu then courant = c break end end
		choisi, decalage = courant and courant.cle, 0
	end

	-- le résumé du bandeau
	local artisans, total = {}, 0
	for _, c in ipairs(couples) do
		artisans[c.a.nom] = true
		total = total + (c.a.distant and c.m.n or #c.m.recettes)
	end
	local n = 0
	for _ in pairs(artisans) do n = n + 1 end
	cadre.resume:SetText(vue == "miens" and (Opus.Blanc(total) .. " recette" .. (total > 1 and "s" or "") .. (n > 1 and (" sur " .. n .. " personnages") or ""))
		or (Opus.Blanc(n) .. " artisan" .. (n > 1 and "s" or "") .. " dans la guilde"))
	if cadre.menu.vue ~= vue and cadre.menu.GenerateMenu then cadre.menu.vue = vue cadre.menu:GenerateMenu() end

	decalageGauche = math.max(0, math.min(decalageGauche, #couples - METIERS))
	for i, b in ipairs(boutons) do
		local c = couples[i + decalageGauche]
		b:SetShown(c ~= nil)
		if c then
			b.c = c
			b.icone:SetTexture(Opus.IconeMetier(c.m.ligne))
			if vue == "miens" then
				b.nom:SetText(c.m.nom)
				b.etat:SetText(NomColore(c.a) .. Opus.Gris(" · " .. Etat(c)))
			else
				b.nom:SetText(NomColore(c.a))
				b.etat:SetText(Etat(c))
			end
			b.niveau:SetText(Opus.Blanc(c.m.niveau) .. Opus.Gris(" / " .. c.m.max))
			b.choisi:SetShown(recherche == "" and c.cle == choisi)
		end
	end
	cadre.ascenseurGauche:Recaler(decalageGauche, #couples, METIERS)

	-- à droite : la recherche, ou les recettes du couple choisi (demandées à l'artisan s'il le faut)
	local liste, vide, titre = {}, nil, ""
	if recherche ~= "" then
		liste = Chercher()
		titre = Pluriel(#liste, "recette") .. " pour « " .. recherche .. " »"
		if #liste == 0 then
			vide = "Aucune recette connue ne contient « " .. recherche .. " ».\nSeules les recettes déjà lues ou reçues sont cherchées : "
				.. "celles d'un artisan arrivent quand on ouvre son métier ici."
		end
	elseif not courant then
		vide = vue == "miens" and "Aucun métier lu pour l'instant.\nIls se lisent tout seuls à la connexion de chaque personnage."
			or ("Personne dans la guilde n'a encore annoncé ce métier.\nOn ne voit que les membres dont l'addon partage les métiers.")
	else
		local m, a = courant.m, courant.a
		for _, r in ipairs(m.recettes) do liste[#liste + 1] = { r = r, a = a } end
		table.sort(liste, function (x, y) return NomRecette(x.r) < NomRecette(y.r) end)
		titre = (vue == "miens" and m.nom or (a.nom .. " · " .. m.nom)) .. Opus.Gris(" · " .. Pluriel(#liste, "recette"))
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
			l.qui:SetText(recherche ~= "" and (NomColore(e.a) .. Opus.Gris(" · " .. e.metier)) or "")
		end
	end
	cadre.vide:SetShown(vide ~= nil)
	cadre.vide:SetText(vide or "")
	cadre.titre:SetText(titre)
	cadre.ascenseur:Recaler(decalage, #liste, LIGNES)
	return 22 + METIERS * HAUTEUR_METIER
end

local function Construire (cadre, barre)
	local droite = Opus.LARGEUR - 30 - GAUCHE - 14
	cadre.menu = Opus.Menu(barre, 170, VUES, function () return vue end, function (v)
		vue, choisi, decalage, decalageGauche = v, nil, 0, 0
		Opus.Rafraichir()
	end)
	cadre.menu:SetPoint("LEFT", 0, 0)
	cadre.resume = barre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cadre.resume:SetPoint("LEFT", cadre.menu, "RIGHT", 10, 0)

	local s = CreateFrame("EditBox", nil, barre, "SearchBoxTemplate")
	s:SetSize(170, 20)
	s:SetPoint("RIGHT", -2, 0)
	s:SetAutoFocus(false)
	s:HookScript("OnTextChanged", function (self)
		local texte = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if texte == recherche then return end
		recherche, decalage = texte, 0
		Opus.Rafraichir()
	end)
	s:SetScript("OnEnterPressed", EditBox_ClearFocus)
	cadre.recherche = s
	Opus.Bulle(s, "Qui sait faire…", "Cherche une recette chez tous les artisans connus : tes personnages et ceux de la guilde dont les recettes sont arrivées.")

	-- à gauche : les couples personnage et métier
	cadre.gauche = CreateFrame("Frame", nil, cadre)
	cadre.gauche:SetPoint("TOPLEFT", 0, 0)
	cadre.gauche:SetSize(GAUCHE, 22 + METIERS * HAUTEUR_METIER)
	for i = 1, METIERS do
		local b = CreateFrame("Button", nil, cadre.gauche)
		b:SetSize(GAUCHE - 14, HAUTEUR_METIER - 2)
		b:SetPoint("TOPLEFT", 0, -22 - (i - 1) * HAUTEUR_METIER)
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
			choisi, decalage = self.c.cle, 0
			-- choisir un métier sort de la recherche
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
	cadre.sousTitre = Opus.Section(cadre)
	cadre.sousTitre:SetPoint("TOPLEFT", 2, -2)
	cadre.sousTitre:SetText("Artisans")
	cadre.ascenseurGauche = Opus.Ascenseur(cadre.gauche, function (d) decalageGauche = d Opus.Rafraichir() end)
	cadre.ascenseurGauche:SetPoint("TOPRIGHT", -2, -22)
	cadre.ascenseurGauche:SetHeight(METIERS * HAUTEUR_METIER)

	-- à droite : les recettes
	cadre.titre = Opus.Section(cadre)
	cadre.titre:SetPoint("TOPLEFT", GAUCHE + 14, -2)
	for i = 1, LIGNES do
		local l = CreateFrame("Button", nil, cadre)
		l:SetSize(droite - 16, HAUTEUR)
		l:SetPoint("TOPLEFT", GAUCHE + 14, -22 - (i - 1) * HAUTEUR)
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
	cadre.vide = cadre:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	cadre.vide:SetPoint("TOPLEFT", GAUCHE + 20, -60)
	cadre.vide:SetWidth(droite - 40) cadre.vide:SetJustifyH("LEFT") cadre.vide:SetSpacing(4)
	cadre.ascenseur = Opus.Ascenseur(cadre, function (d) decalage = d Opus.Rafraichir() end)
	cadre.ascenseur:SetPoint("TOPRIGHT", -2, -22)
	cadre.ascenseur:SetHeight(LIGNES * HAUTEUR)
end

-- la vue et la recherche, posées de l'extérieur : « /opus metiers Alchimie » plus tard, et le banc d'essai aujourd'hui
function Opus.VoirMetiers (v, mot)
	vue, choisi, recherche, decalage, decalageGauche = v or "miens", nil, mot or "", 0, 0
	if Opus.Rafraichir then Opus.Rafraichir() end
end

-- la molette fait défiler le côté que la souris survole
Opus.Page("metiers", "Métiers", Construire, Rafraichir, function (cadre, d)
	if cadre.gauche and cadre.gauche:IsMouseOver() then decalageGauche = decalageGauche - d else decalage = decalage - d end
end)
