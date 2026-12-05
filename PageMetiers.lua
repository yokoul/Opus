-- PageMetiers.lua : l'onglet Métiers. À gauche les métiers du personnage choisi (menu du bandeau) et leur niveau, à
-- droite les recettes du métier choisi. La recherche du bandeau cherche une recette chez tous nos personnages.
-- Les données viennent de Metiers.lua (lecture silencieuse) ; pour l'instant, nos propres personnages seulement.
local _, Opus = ...

local GAUCHE, HAUTEUR_METIER, HAUTEUR, LIGNES = 226, 34, 20, 16
local ICONE_ENCHANTEMENT = 136244
local perso, ligne, recherche, decalage = nil, nil, "", 0
local boutons, lignes, choixPersos = {}, {}, {}

local function Icone (objet)
	if not objet then return ICONE_ENCHANTEMENT end
	return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(objet)) or (GetItemIcon and GetItemIcon(objet)) or 134400
end

local function NomObjet (id)
	local nom = (C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)) or (GetItemInfo and GetItemInfo(id))
	return nom or ("objet " .. id)
end

local function Date (t) return t and date("%d.%m à %H:%M", t) or "jamais" end

-- le personnage affiché : celui qu'on a choisi s'il a encore des métiers, sinon le premier (celui qui est connecté)
local function Courant ()
	local noms = Opus.ArtisansConnus()
	for _, n in ipairs(noms) do if n == perso then return perso, noms end end
	perso = noms[1]
	return perso, noms
end

-- les recettes à montrer : celles du métier choisi, ou, pendant une recherche, celles de tous nos personnages
local function Recettes (metiers)
	local liste = {}
	if recherche ~= "" then
		local mot = recherche:lower()
		for _, nom in ipairs(Opus.ArtisansConnus()) do
			local ms, classe = Opus.MetiersDe(nom)
			for _, m in ipairs(ms) do
				for _, r in ipairs(m.recettes) do
					if r[2]:lower():find(mot, 1, true) then liste[#liste + 1] = { r = r, qui = nom, classe = classe, metier = m.nom } end
				end
			end
		end
		table.sort(liste, function (a, b)
			if a.r[2] ~= b.r[2] then return a.r[2] < b.r[2] end
			return a.qui < b.qui
		end)
		return liste
	end
	for _, m in ipairs(metiers) do
		if m.ligne == ligne then
			for _, r in ipairs(m.recettes) do liste[#liste + 1] = { r = r } end
			return liste, m
		end
	end
	return liste
end

local function Bulle (self)
	local r = self.e and self.e.r
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, r[3] and ("item:" .. r[3]) or ("enchant:" .. r[1]))
	if not ok or GameTooltip:NumLines() == 0 then GameTooltip:SetText(r[2]) end
	local composants = Opus.ComposantsDe(r)
	if #composants > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Composants", NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
		for _, c in ipairs(composants) do GameTooltip:AddLine(c[2] .. " × " .. NomObjet(c[1]), 1, 1, 1) end
	end
	if r[3] then GameTooltip:AddLine("Maj-clic : mettre le lien dans la discussion", 0.5, 0.5, 0.5) end
	GameTooltip:Show()
end

local function Clic (self)
	local r = self.e and self.e.r
	if not r or not r[3] or not IsModifiedClick("CHATLINK") then return end
	local _, lien = GetItemInfo(r[3])
	if lien and ChatEdit_InsertLink then ChatEdit_InsertLink(lien) end
end

local function Rafraichir (cadre)
	local nom, noms = Courant()
	-- le menu des personnages : la même table, remplie à chaque passage
	wipe(choixPersos)
	for _, n in ipairs(noms) do choixPersos[#choixPersos + 1] = { n, n } end
	cadre.menu:SetShown(#noms > 1)
	-- le bouton du menu ne se redessine que si la liste ou le choix a changé (le refaire fermerait un menu ouvert)
	local etat = table.concat(noms, "|") .. ">" .. tostring(nom)
	if etat ~= cadre.menu.etat and cadre.menu.GenerateMenu then
		cadre.menu.etat = etat
		cadre.menu:GenerateMenu()
	end

	local metiers, classe = {}, nil
	if nom then metiers, classe = Opus.MetiersDe(nom) end
	-- le métier choisi : gardé s'il existe chez ce personnage, sinon le premier qui a des recettes lues
	local trouve = false
	for _, m in ipairs(metiers) do if m.ligne == ligne then trouve = true end end
	if not trouve then
		ligne = metiers[1] and metiers[1].ligne
		for _, m in ipairs(metiers) do if m.lu then ligne = m.ligne break end end
		decalage = 0
	end

	local total = 0
	for _, n in ipairs(noms) do
		for _, m in ipairs((Opus.MetiersDe(n))) do total = total + #m.recettes end
	end
	cadre.resume:SetText(nom and ((#noms > 1 and "" or (Opus.Couleur(classe) .. nom .. "|r · "))
		.. Opus.Blanc(total) .. " recette" .. (total > 1 and "s" or "") .. " lue" .. (total > 1 and "s" or "")
		.. (#noms > 1 and (" sur " .. #noms .. " personnages") or "")) or "")
	if #noms > 1 then cadre.resume:SetPoint("LEFT", cadre.menu, "RIGHT", 10, 0) else cadre.resume:SetPoint("LEFT", cadre.menu, "LEFT", 0, 0) end

	for i, b in ipairs(boutons) do
		local m = metiers[i]
		b:SetShown(m ~= nil)
		if m then
			b.ligne = m.ligne
			b.nom:SetText(m.nom)
			b.niveau:SetText(Opus.Blanc(m.niveau) .. Opus.Gris(" / " .. m.max))
			b.etat:SetText(m.lu and (#m.recettes .. " recette" .. (#m.recettes > 1 and "s" or "") .. " · lu le " .. Date(m.lu))
				or "recettes pas encore lues")
			b.choisi:SetShown(recherche == "" and m.ligne == ligne)
		end
	end

	local liste, metier = Recettes(metiers)
	decalage = math.max(0, math.min(decalage, #liste - LIGNES))
	for i = 1, LIGNES do
		local l, e = lignes[i], liste[i + decalage]
		l:SetShown(e ~= nil)
		if e then
			l.e = e
			l.icone:SetTexture(Icone(e.r[3]))
			l.nom:SetText(e.r[2])
			l.qui:SetText(e.qui and (Opus.Couleur(e.classe) .. e.qui .. "|r" .. Opus.Gris(" · " .. e.metier)) or "")
		end
	end
	-- pas de liste : dire pourquoi
	local vide
	if not nom then
		vide = "Aucun métier lu pour l'instant.\nIls se lisent tout seuls à la connexion de chaque personnage."
	elseif recherche ~= "" then
		vide = #liste == 0 and ("Aucune recette lue ne contient « " .. recherche .. " ».") or nil
	elseif metier and not metier.lu then
		vide = "Les recettes de ce métier ne sont pas encore lues.\nOuvre sa fenêtre une fois avec " .. nom .. " : elles seront lues en silence."
	elseif #liste == 0 then
		vide = "Aucune recette apprise dans ce métier."
	end
	cadre.vide:SetShown(vide ~= nil)
	cadre.vide:SetText(vide or "")
	cadre.titre:SetText(recherche ~= "" and (#liste .. " recette" .. (#liste > 1 and "s" or "") .. " trouvée" .. (#liste > 1 and "s" or ""))
		or (metier and (metier.nom .. Opus.Gris(" · " .. #liste .. " recette" .. (#liste > 1 and "s" or ""))) or ""))
	cadre.ascenseur:Recaler(decalage, #liste, LIGNES)
	return 22 + LIGNES * HAUTEUR
end

local function Construire (cadre, barre)
	local droite = Opus.LARGEUR - 30 - GAUCHE - 14
	cadre.menu = Opus.Menu(barre, 170, choixPersos, function () return perso end, function (v)
		perso, ligne, decalage = v, nil, 0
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
	Opus.Bulle(s, "Chercher une recette", "Cherche dans les recettes lues de tous tes personnages.")

	-- à gauche : les métiers du personnage
	for i = 1, 6 do
		local b = CreateFrame("Button", nil, cadre)
		b:SetSize(GAUCHE, HAUTEUR_METIER)
		b:SetPoint("TOPLEFT", 0, -22 - (i - 1) * (HAUTEUR_METIER + 2))
		Opus.Survol(b)
		b.choisi = b:CreateTexture(nil, "BACKGROUND")
		b.choisi:SetAllPoints()
		b.choisi:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 0.12)
		b.nom = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.nom:SetPoint("TOPLEFT", 6, -4) b.nom:SetJustifyH("LEFT")
		b.niveau = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.niveau:SetPoint("TOPRIGHT", -6, -5)
		b.etat = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		b.etat:SetPoint("BOTTOMLEFT", 6, 4) b.etat:SetJustifyH("LEFT")
		b:SetScript("OnClick", function (self)
			ligne, decalage = self.ligne, 0
			-- choisir un métier sort de la recherche
			if recherche ~= "" then cadre.recherche:SetText("") end
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			Opus.Rafraichir()
		end)
		boutons[i] = b
	end
	cadre.sousTitre = Opus.Section(cadre)
	cadre.sousTitre:SetPoint("TOPLEFT", 2, -2)
	cadre.sousTitre:SetText("Métiers")

	-- à droite : les recettes
	cadre.titre = Opus.Section(cadre)
	cadre.titre:SetPoint("TOPLEFT", GAUCHE + 14, -2)
	for i = 1, LIGNES do
		local l = CreateFrame("Button", nil, cadre)
		l:SetSize(droite - 16, HAUTEUR)
		l:SetPoint("TOPLEFT", GAUCHE + 14, -22 - (i - 1) * HAUTEUR)
		Opus.Survol(l)
		l.icone = l:CreateTexture(nil, "ARTWORK")
		l.icone:SetSize(16, 16)
		l.icone:SetPoint("LEFT", 2, 0)
		l.icone:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		l.nom = l:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		l.nom:SetPoint("LEFT", 24, 0) l.nom:SetWidth(250) l.nom:SetJustifyH("LEFT") l.nom:SetWordWrap(false)
		l.qui = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.qui:SetPoint("LEFT", 280, 0) l.qui:SetPoint("RIGHT", -4, 0) l.qui:SetJustifyH("LEFT") l.qui:SetWordWrap(false)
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

Opus.Page("metiers", "Métiers", Construire, Rafraichir, function (_, d) decalage = decalage - d end)
