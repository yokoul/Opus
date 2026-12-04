-- Pupitre.lua : le pupitre de la soirée de guilde, pour qui mène le butin. Un petit cadre déplaçable, repliable en une
-- ligne : l'état de la soirée, la part de la guilde, le maître du butin, l'instantané, le tour en cours et son compte à
-- rebours ; et les gestes de la soirée (l'ouvrir, la fermer, le volet, l'instantané du bridge, le rapport). Il ne
-- remplace pas le volet : il dit ce qui est en cours et y renvoie.
-- S'ouvre par le menu du bouton de la minimap (clic droit) ou /opus pupitre ; de lui-même quand un raid de guilde se
-- forme sans soirée ouverte (la soirée reste à ouvrir d'un clic), et quand elle se ferme avec un rapport à rendre.
local _, Opus = ...
local Raid = Opus.Raid

local Pupitre = {}
Opus.Pupitre = Pupitre

local LARGEUR, HAUT, HAUT_REPLIE, HAUT_ROLES = 252, 146, 30, 92
local f
local propose = false        -- la soirée a déjà été proposée pour ce groupe
local etaitOuverte = nil     -- la soirée au dernier passage (pour voir qu'elle vient de se fermer)

local function Charte () return Opus.Volet and Opus.Volet.charte end

local function Db () Opus.db.pupitre = Opus.db.pupitre or {} return Opus.db.pupitre end
local function Gris (s) return Opus.Gris(s) end

-- « 1 h 12 », « 25 min »
local function Duree (s)
	s = math.max(0, math.floor(s))
	local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
	return h > 0 and string.format("%d h %02d", h, m) or string.format("%d min", m)
end

-- le maître du butin du groupe, par son nom ; nil s'il n'y en a pas
local function MaitreButin ()
	local lire = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
	if not lire then return nil end
	local ok, methode, groupe, raid = pcall(lire)
	if not ok then return nil end
	local master = Enum and Enum.LootMethod and (Enum.LootMethod.Masterlooter or Enum.LootMethod.MasterLooter)
	if not (methode == "master" or (master and methode == master)) then return nil end
	if raid then return UnitName("raid" .. raid) end
	if groupe == 0 then return UnitName("player") end
	return groupe and UnitName("party" .. groupe) or nil
end

-- le tour le plus pressé : son nom et son compte à rebours ; et combien d'objets sont en cours, à remettre
local TOURS = { delai = "objection", vote = "vote", sk = "Suicide King" }
local function EnCours ()
	local n, pres, reste = 0, nil, nil
	for _, a in ipairs(Raid.attributions or {}) do
		if TOURS[a.etat] then
			n = n + 1
			local r = (a.fin or 0) - GetTime()
			if not reste or r < reste then pres, reste = TOURS[a.etat], r end
		end
	end
	local trancher = 0
	for _, a in ipairs(Raid.attributions or {}) do if a.etat == "trancher" then trancher = trancher + 1 end end
	local remettre = Raid.ARemettre and #Raid.ARemettre() or 0
	if reste then reste = math.max(0, reste) end
	return n, pres, reste and string.format("%d:%02d", math.floor(reste / 60), math.floor(reste % 60)), trancher, remettre
end

-- l'état de la soirée : la couleur du témoin, le texte court (replié) et sa raison
local function Etat ()
	-- l'ancien addon mène le butin à sa façon : tant qu'il est là, pas de soirée Opus
	if Raid.AncienActif and Raid.AncienActif() and not Raid.db.ouverte then
		return "suspendue", "OpusRaid encore activé", "désactive-le dans la liste des addons, puis relance le jeu"
	end
	local o = Raid.db.ouverte
	local part, guilde, taille = Raid.PartGuilde()
	if o then
		local actif, raison = Raid.Actif()
		if not actif then
			if part then return "suspendue", "Suspendue", string.format("%d/%d de la guilde, il en faut %d %%", guilde, taille, Raid.Seuil() * 100) end
			return "suspendue", "Suspendue", raison
		end
		return "ouverte", "Ouverte · " .. Duree(time() - o.debut), nil
	end
	if Raid.db.suivi then
		local s, n = Raid.db.soiree, 0
		for _, e in ipairs(s and s.suivi and s.evenements or {}) do if e.lettre == "A" then n = n + 1 end end
		return "proposee", "Suivie · " .. Duree(time() - Raid.db.suivi.debut), string.format("Opus ne mène pas le butin · %d objet%s noté%s pour la guilde", n, n > 1 and "s" or "", n > 1 and "s" or "")
	end
	if not IsInGroup() then return "fermee", "Fermée", "hors groupe" end
	if part and part >= Raid.Seuil() then return "proposee", "Raid de guilde : à ouvrir", string.format("%d sur %d de la guilde", guilde, taille) end
	return "fermee", "Fermée", part and string.format("pas un raid de guilde : %d sur %d (il en faut %d %%)", guilde, taille, Raid.Seuil() * 100) or nil
end

-- le choix suivant parmi « auto » (nil) et les présents, dans l'ordre alphabétique
local function Suivant (actuel)
	local noms = { "" }
	for nom in pairs(Raid.Presents() or {}) do noms[#noms + 1] = nom end
	table.sort(noms)
	local k = 1
	for i, n in ipairs(noms) do if n == (actuel or "") then k = i end end
	local s = noms[k % #noms + 1]
	return s ~= "" and s or nil
end

local TEMOINS = { ouverte = { 0.62, 0.84, 0.50 }, suspendue = { 0.91, 0.38, 0.23 }, proposee = { 0.85, 0.64, 0.30 }, fermee = { 0.35, 0.33, 0.28 } }

------------------------------------------------------------------------
-- le cadre
------------------------------------------------------------------------

local function Placer ()
	local p = Db()
	f:ClearAllPoints()
	if p.x and p.y then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x, p.y)
	else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
end

local function Construire ()
	local ch = Charte()
	f = CreateFrame("Frame", "OpusPupitre", UIParent)
	f:SetSize(LARGEUR, HAUT)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true) f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function (self) self:StartMoving() end)
	f:SetScript("OnDragStop", function (self)
		self:StopMovingOrSizing()
		local p = Db()
		p.x, p.y = self:GetLeft(), self:GetTop()
		-- le jeu vient de l'ancrer au coin d'écran le plus proche : on le rattache par le haut, pour qu'il se replie
		-- et se déplie sans sauter
		self:SetUserPlaced(false)
		Placer()
	end)
	-- le panneau du volet, en neuf parts (rien derrière : ses bords sont transparents)
	ch.NeufParts(f, "Panneau.tga", 512, 256, 42, 39, 14)

	f.temoin = ch.Aplat(f, TEMOINS.fermee) f.temoin:SetSize(8, 8) f.temoin:SetPoint("TOPLEFT", 14, -15)
	f.titre = ch.Texte(f, "Etiquette", ch.C["or"]) f.titre:SetPoint("LEFT", f.temoin, "RIGHT", 7, 0) f.titre:SetText("SOIRÉE DE GUILDE")
	-- replié : l'état prend la place du titre
	f.court = ch.Texte(f, "Petit", ch.C.parchemin) f.court:SetPoint("LEFT", f.temoin, "RIGHT", 7, 0) f.court:SetPoint("RIGHT", f, "RIGHT", -46, 0)

	local function Petit (texte, x, clic, bulle)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(18, 18) b:SetPoint("TOPRIGHT", x, -9)
		b.t = ch.Texte(b, "Texte", ch.C.poussiere) b.t:SetPoint("CENTER", 0, 0) b.t:SetText(texte)
		b:SetScript("OnEnter", function (self)
			self.t:SetTextColor(ch.C.orVif[1], ch.C.orVif[2], ch.C.orVif[3])
			GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:SetText(bulle, 1, 1, 1) GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function (self) self.t:SetTextColor(ch.C.poussiere[1], ch.C.poussiere[2], ch.C.poussiere[3]) GameTooltip:Hide() end)
		b:SetScript("OnClick", clic)
		return b
	end
	f.fermer = Petit("×", -10, function () Pupitre.Fermer() end, "Fermer le pupitre (menu de la minimap pour le rouvrir)")
	f.replier = Petit("–", -28, function () Db().replie = not Db().replie Pupitre.Rafraichir() end, "Replier ou déplier")
	-- les rôles de la soirée (désenchanteur, banquier, règles fixes) se déplient sous le pupitre
	f.roue = CreateFrame("Button", nil, f)
	f.roue:SetSize(16, 16) f.roue:SetPoint("TOPRIGHT", -48, -10)
	f.roue.t = f.roue:CreateTexture(nil, "ARTWORK") f.roue.t:SetAllPoints()
	f.roue.t:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	f.roue:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
	f.roue:SetScript("OnEnter", function (self) GameTooltip:SetOwner(self, "ANCHOR_TOP") GameTooltip:SetText("Rôles de la soirée", 1, 1, 1)
		GameTooltip:AddLine("Le désenchanteur, le banquier, les règles fixes ; et les réglages du butin.", nil, nil, nil, true) GameTooltip:Show() end)
	f.roue:SetScript("OnLeave", GameTooltip_Hide)
	f.roue:SetScript("OnClick", function () Db().roles = not Db().roles Pupitre.Rafraichir() end)

	local function Ligne (y, police, couleur)
		local t = ch.Texte(f, police or "Petit", couleur or ch.C.pale)
		t:SetPoint("TOPLEFT", 16, y) t:SetPoint("RIGHT", f, "RIGHT", -14, 0)
		return t
	end
	f.etat = Ligne(-32, "Texte", ch.C.parchemin)
	f.groupe = Ligne(-52)
	f.instantane = Ligne(-70)
	f.tour = Ligne(-88)

	-- les rôles : chaque ligne se change d'un clic (au suivant parmi les présents), comme le désenchanteur du volet
	local function Choix (y, rafraichir, clic, bulle)
		local b = CreateFrame("Button", nil, f)
		b:SetHeight(18) b:SetPoint("TOPLEFT", 16, y) b:SetPoint("RIGHT", f, "RIGHT", -14, 0)
		b.t = ch.Texte(b, "Petit", ch.C.pale) b.t:SetPoint("LEFT") b.t:SetPoint("RIGHT")
		b:SetScript("OnClick", function () clic() Pupitre.Rafraichir() end)
		b:SetScript("OnEnter", function (self) self.t:SetTextColor(ch.C.orVif[1], ch.C.orVif[2], ch.C.orVif[3])
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(bulle, 1, 1, 1, 1, true) GameTooltip:Show() end)
		b:SetScript("OnLeave", function (self) self.t:SetTextColor(ch.C.pale[1], ch.C.pale[2], ch.C.pale[3]) GameTooltip:Hide() end)
		b.maj = rafraichir
		return b
	end
	f.filetRoles = ch.Aplat(f, ch.C.orSombre, 0.8) f.filetRoles:SetHeight(1)
	f.titreRoles = ch.Texte(f, "Etiquette", ch.C["or"]) f.titreRoles:SetText("RÔLES DE LA SOIRÉE")
	f.de = Choix(0, function (b)
		local choisi = Raid.db.reglages.desenchanteur
		local qui = Raid.Desenchanteur and Raid.Desenchanteur()
		b.t:SetText("Désenchanteur : " .. (choisi and choisi or ("auto" .. (qui and (" (" .. qui .. ")") or " · personne")))
			.. Gris("  clic : changer"))
	end, function () Raid.db.reglages.desenchanteur = Suivant(Raid.db.reglages.desenchanteur) end,
	"Le désenchanteur : auto prend le premier présent de la liste du site ; sinon un présent choisi ici. Sans désenchanteur, l'objet part à la banque.")
	f.banque = Choix(0, function (b)
		local choisi = Raid.db.reglages.banquier
		local qui = choisi and Raid.Banquier() == choisi and choisi or nil
		b.t:SetText("Banque : " .. (not qui and "le maître du butin" or qui == Raid.MonNom() and "toi" or qui) .. Gris("  clic : changer"))
	end, function () Raid.db.reglages.banquier = Suivant(Raid.db.reglages.banquier) end,
	"Qui reçoit ce qui part à la banque de guilde : le maître du butin par défaut, ou un présent choisi ici (l'objet lui est donné ou remis par échange).")
	f.regles = Choix(0, function (b)
		local n = #(Raid.db.reglages.regles or {})
		b.t:SetText("Règles fixes : " .. (n == 0 and "aucune" or n) .. Gris("  clic : les voir"))
	end, function () if Raid.Executer then Raid.Executer("regle") end end,
	"Les objets qui partent d'office (un nom ou un objet, vers un joueur, le désenchanteur ou la banque) : /opus raid regle pour les ajouter ou les retirer.")
	f.reglages = Choix(0, function (b) b.t:SetText("Réglages du butin…") end,
		function () if Opus.OuvrirReglagesButin then Opus.OuvrirReglagesButin() end end,
		"Les durées des tours (objection, vote, Suicide King), la part de la guilde pour une soirée, l'échange automatique.")

	-- les gestes : une seule action en toutes lettres (ouvrir la soirée), les autres en icônes cerclées de fer, à droite
	f.ouvrir = ch.BoutonPrincipal(f, "Ouvrir la soirée", function () Raid.OuvrirSoiree() Pupitre.Rafraichir() end)
	f.ouvrir:SetPoint("TOPLEFT", 14, -(HAUT - 42))
	f.ouvrir:SetScript("OnEnter", function (self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Ouvrir la soirée de guilde", 1, 1, 1)
		GameTooltip:AddLine(string.format("Le butin suit les règles d'Opus tant que %d %% du groupe est de la guilde.", Raid.Seuil() * 100), nil, nil, nil, true)
		if not self:IsEnabled() then
			local pourquoi = (Raid.AncienActif and Raid.AncienActif()) and "L'ancien addon OpusRaid est encore activé : il mènerait le butin en même temps qu'Opus. Désactive-le dans la liste des addons, puis relance le jeu."
				or Raid.PeutMenerSoiree() and "Une soirée s'ouvre en groupe ou en raid." or ("Ouvrir la soirée : " .. Raid.QUI_MENE .. ".")
			GameTooltip:AddLine(pourquoi, 1, 0.82, 0, true)
		end
		GameTooltip:Show()
	end)
	f.ouvrir:SetScript("OnLeave", GameTooltip_Hide)
	f.ouvrir:SetMotionScriptsWhileDisabled(true)
	-- en raid d'alliance (pas assez de la guilde pour une soirée) : suivre, à côté d'« Ouvrir » grisé de fait
	f.suivre = ch.BoutonSecond(f, "Suivre", function () Raid.Suivre() Pupitre.Rafraichir() end)
	f.suivre:SetPoint("LEFT", f.ouvrir, "RIGHT", 8, 0)
	f.suivre:SetScript("OnEnter", function (self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Suivre la soirée", 1, 1, 1)
		GameTooltip:AddLine("Pour un raid où Opus ne mène pas le butin (alliance, autre système) : ce que les membres de la guilde reçoivent est noté pour le site, sans annonce ni fenêtre chez personne. Un seul membre suit la soirée.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	f.suivre:SetScript("OnLeave", GameTooltip_Hide)

	local function Icone (icone, titre, texte, clic)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(26, 26)
		b.image = b:CreateTexture(nil, "ARTWORK")
		b.image:SetPoint("TOPLEFT", 4, -4) b.image:SetPoint("BOTTOMRIGHT", -4, 4)
		b.image:SetTexture(icone) b.image:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.cadre = ch.Image(b, "CadreFer.tga", 26, 26, "OVERLAY") b.cadre:SetPoint("CENTER")
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:GetHighlightTexture():SetPoint("TOPLEFT", 4, -4) b:GetHighlightTexture():SetPoint("BOTTOMRIGHT", -4, 4)
		b:SetMotionScriptsWhileDisabled(true)
		b:SetScript("OnEnter", function (self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(titre, 1, 1, 1)
			GameTooltip:AddLine(texte, nil, nil, nil, true)
			if not self:IsEnabled() and self.raison then GameTooltip:AddLine(self.raison, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b:SetScript("OnClick", clic)
		return b
	end
	f.rapport = Icone("Interface\\Icons\\INV_Scroll_03", "Exporter le rapport", "Le rapport de la soirée, à coller sur le site quand le bridge ne tourne pas.",
		function () Raid.Exporter() end)
	f.bridge = Icone("Interface\\Icons\\INV_Letter_15", "Importer l'instantané", "Les listes validées du site, apportées par le bridge.", function ()
		local texte = Raid.InstantaneDuFlux and Raid.InstantaneDuFlux()
		if texte and Raid.ImporterInstantane(texte) then Opus.Rafraichir() end
		Pupitre.Rafraichir()
	end)
	f.volet = Icone("Interface\\Icons\\INV_Misc_Book_09", "Le volet du butin", "Les objets, les tours en cours, ce qu'il reste à faire.", function ()
		if OpusDB and OpusDB.volet and OpusDB.volet.ancien then Raid.MontrerButin() else Opus.Volet.Ouvrir(true) end
	end)
	-- fermer la soirée : la croix rouge du jeu (l'appel « pas prêt »), sans rogner ses bords
	f.fermerSoiree = Icone("Interface\\RaidFrame\\ReadyCheck-NotReady", "Fermer la soirée", "Le butin ne suit plus les règles d'Opus ; le rapport part au site par le bridge à la déconnexion.",
		function () Raid.DemanderFermeture() end)
	f.fermerSoiree.image:SetTexCoord(0, 1, 0, 1)

	Placer()
	Pupitre.cadre = f
	f:Hide()
	-- une seconde : le compte à rebours et la durée de la soirée
	local cumul = 0
	f:SetScript("OnUpdate", function (_, dt)
		cumul = cumul + dt
		if cumul >= 1 then cumul = 0 Pupitre.Rafraichir() end
	end)
end

local function Activer (b, oui)
	b:SetEnabled(oui)
	b:SetAlpha(oui and 1 or 0.35)
end

function Pupitre.Rafraichir ()
	if not f or not f:IsShown() then return end
	local cle, court, raison = Etat()
	local c = TEMOINS[cle]
	f.temoin:SetVertexColor(c[1], c[2], c[3], 1)
	local n, tour, chrono, trancher, remettre = EnCours()
	local replie = Db().replie

	-- replié : une ligne, l'état et le tour le plus pressé ; déplié, les rôles sous les gestes s'ils sont ouverts
	local roles = Db().roles and not replie
	f:SetHeight(replie and HAUT_REPLIE or (HAUT + (roles and HAUT_ROLES or 0)))
	for _, e in ipairs({ f.filetRoles, f.titreRoles, f.de, f.banque, f.regles, f.reglages }) do e:SetShown(roles) end
	f.roue:SetShown(not replie)
	if roles then
		local y0 = -HAUT + 6
		f.filetRoles:ClearAllPoints() f.filetRoles:SetPoint("TOPLEFT", 16, y0) f.filetRoles:SetPoint("RIGHT", f, "RIGHT", -16, 0)
		f.titreRoles:ClearAllPoints() f.titreRoles:SetPoint("TOPLEFT", 16, y0 - 8)
		for k, b in ipairs({ f.de, f.banque, f.regles, f.reglages }) do
			b:ClearAllPoints() b:SetPoint("TOPLEFT", 16, y0 - 22 - (k - 1) * 17) b:SetPoint("RIGHT", f, "RIGHT", -14, 0)
			b.maj(b)
		end
	end
	f.titre:SetShown(not replie)
	f.court:SetShown(replie)
	f.court:SetText(court .. (tour and Gris(" · " .. tour .. " " .. chrono) or ""))
	for _, e in ipairs({ f.etat, f.groupe, f.instantane, f.tour, f.ouvrir, f.fermerSoiree, f.volet, f.bridge, f.rapport }) do e:SetShown(not replie) end
	if replie then return end

	local o = Raid.db.ouverte
	f.etat:SetText(court .. (raison and Gris(" · " .. raison) or ""))

	-- le groupe : la guilde et le maître du butin
	local part, guilde, taille = Raid.PartGuilde()
	local ml = MaitreButin()
	if not IsInGroup() then f.groupe:SetText(Gris("Pas en groupe"))
	else
		f.groupe:SetText(string.format("Guilde %d/%d", guilde or 0, taille or 0) .. Gris(" · Maître : ")
			.. (ml and (ml == UnitName("player") and Opus.Vert("toi") or ml) or Opus.Rouge("aucun")))
	end

	-- l'instantané, et s'il en arrive un plus neuf par le bridge
	local i = Raid.db.instantane
	local texte = Raid.InstantaneDuFlux and Raid.InstantaneDuFlux()
	local neuf = texte ~= nil and not (i and texte:find(i.id, 1, true))
	if i then
		f.instantane:SetText("Instantané : " .. (i.tier ~= "" and i.tier or "?") .. Gris(" · " .. date("%d/%m", i.importe or i.date))
			.. (neuf and Opus.Vert(" · nouveau au bridge") or ""))
	else
		f.instantane:SetText(Opus.Rouge("Aucun instantané") .. (neuf and Opus.Vert(" · au bridge") or Gris(" · Suicide King")))
	end

	-- ce qui est en cours
	local quoi = {}
	if n > 0 then quoi[#quoi + 1] = string.format("%d en cours · %s %s", n, tour, chrono) end
	if trancher > 0 then quoi[#quoi + 1] = Opus.Rouge(trancher .. " à trancher") end
	if remettre > 0 then quoi[#quoi + 1] = remettre .. " à remettre" end
	local s = Raid.db.soiree
	local evts = s and #s.evenements or 0
	-- rien en cours, soirée ouverte : les durées qui comptent, celles du maître du butin
	local ref = Raid.ParLeMaitre and Raid.ParLeMaitre()
	local durees = string.format("Objection %s · vote %s · SK %s", Raid.TexteDuree(Raid.Duree("objection")), Raid.TexteDuree(Raid.Duree("vote")),
		Raid.TexteDuree(Raid.Duree("sk"))) .. (ref and (Raid.ref and Raid.ref.ml == ref and (" · réglages " .. Raid.De(ref)) or (" · " .. ref .. " sans Opus ?")) or "")
	local vide = o and durees or (evts > 0 and string.format("Rapport : %d événements à rendre", evts)) or nil
	f.tour:SetText(#quoi > 0 and table.concat(quoi, Gris(" · ")) or (vide and Gris(vide) or ""))

	-- les gestes : ouvrir quand c'est possible ; les icônes à droite, fermer la soirée en premier quand elle est ouverte
	local mene = Raid.PeutMenerSoiree()
	local suivi = Raid.db.suivi
	f.ouvrir:SetShown(not o and not suivi)
	Activer(f.ouvrir, mene and IsInGroup() and not (Raid.AncienActif and Raid.AncienActif()))
	-- pas un raid de guilde (alliance) : la soirée ne s'ouvre pas, mais elle se suit
	local part = Raid.PartGuilde()
	f.suivre:SetShown(not o and not suivi and IsInGroup() and mene and part ~= nil and part < Raid.Seuil())
	f.fermerSoiree:SetShown(o ~= nil or suivi ~= nil)
	Activer(f.fermerSoiree, mene)
	f.fermerSoiree.raison = "Fermer la soirée : " .. Raid.QUI_MENE .. "."
	Activer(f.bridge, Raid.PeutGerer() and neuf)
	f.bridge.raison = neuf and ("L'import " .. Raid.QuiPeut() .. ".") or "Rien de plus neuf au bridge."
	Activer(f.rapport, evts > 0)
	f.rapport.raison = "Rien à exporter : aucun événement noté ce soir."
	local precedent
	for _, b in ipairs({ f.rapport, f.bridge, f.volet, f.fermerSoiree }) do
		if b:IsShown() then
			b:ClearAllPoints()
			if precedent then b:SetPoint("RIGHT", precedent, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -(HAUT - 40)) end
			precedent = b
		end
	end
end

function Pupitre.Ouvrir ()
	if not Charte() then Opus.Msg("le pupitre attend le volet du butin (Volet.lua) : relance le jeu.") return end
	if not f then Construire() end
	f:Show()
	Pupitre.Rafraichir()
end

function Pupitre.Fermer () if f then f:Hide() end end
function Pupitre.Basculer () if f and f:IsShown() then Pupitre.Fermer() else Pupitre.Ouvrir() end end

------------------------------------------------------------------------
-- de lui-même : un raid de guilde se forme, la soirée se ferme
------------------------------------------------------------------------

local function Surveiller ()
	if not Raid.db or not Raid.PeutGerer then return end
	local o = Raid.db.ouverte
	-- un raid (pas un groupe de donjon) assez de la guilde, sans soirée : on la propose, une fois par groupe
	if not o and not propose and IsInRaid() and Raid.PeutMenerSoiree() then
		local part = Raid.PartGuilde()
		if part and part >= Raid.Seuil() then
			propose = true
			Pupitre.Ouvrir()
			Db().replie = false
			Pupitre.Rafraichir()
		end
	end
	-- la soirée vient de se fermer avec un rapport : le pupitre le rappelle
	if etaitOuverte and not o then
		local s = Raid.db.soiree
		if s and #s.evenements > 0 and Raid.PeutGerer() then Pupitre.Ouvrir() end
	end
	etaitOuverte = o
	Pupitre.Rafraichir()
end

Opus.Ecoute("GROUP_ROSTER_UPDATE", function () C_Timer.After(1, Surveiller) end)
-- la soirée s'ouvre et se ferme aussi par l'onglet Raids ou une commande : on la suit de près
C_Timer.NewTicker(2, Surveiller)
Opus.Ecoute("PLAYER_ENTERING_WORLD", function () etaitOuverte = Raid.db and Raid.db.ouverte C_Timer.After(3, Surveiller) end)
Opus.Ecoute("GROUP_LEFT", function () propose = false C_Timer.After(6, Surveiller) end)

Opus.Commande("pupitre", "pupitre", "le pupitre de la soirée de guilde : son état, l'ouvrir, la fermer, le rapport", function () Pupitre.Basculer() end)
