-- Pupitre.lua : le pupitre de la soirée de guilde, pour qui mène le butin. Un petit cadre déplaçable, repliable en une
-- ligne : l'état de la soirée, la part de la guilde, le maître du butin, le raid de la soirée et la fraîcheur de ses
-- listes, le tour en cours et son compte à rebours ; et les gestes de la soirée (l'ouvrir en choisissant son raid, la
-- fermer, le volet, l'instantané du bridge, le rapport, recharger quand le flux du site a vieilli). Il ne remplace pas
-- le volet : il dit ce qui est en cours et y renvoie.
-- S'ouvre par le menu du bouton de la minimap (clic droit) ou /opus pupitre ; de lui-même quand un raid de guilde se
-- forme sans soirée ouverte (la soirée reste à ouvrir d'un clic), et quand elle se ferme avec un rapport à rendre.
local _, Opus = ...
local Raid = Opus.Raid

local Pupitre = {}
Opus.Pupitre = Pupitre

-- HAUT : le pupitre déplié, sans les rôles ; il s'allonge d'une alerte (deux lignes) quand celui qui mène est dans
-- l'instance d'un autre raid que celui de la soirée, ou d'une ligne quand l'état du rapport ne tient pas sur une seule
local LARGEUR, HAUT, HAUT_REPLIE, HAUT_ROLES, HAUT_ALERTE, HAUT_LIGNE = 252, 164, 30, 92, 30, 14
local f
local haut = HAUT            -- la hauteur du pupitre déplié en ce moment (les gestes et les rôles se placent dessous)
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

-- « Ouvrir la soirée » : la soirée dit son raid, et le choix est toujours montré, même avec un seul raid sur le site ou
-- quand l'instance où l'on est en laisse pressentir un : elle s'ouvre souvent dehors, avant d'entrer, et un raid pris
-- sans rien demander a déjà fait tourner des soirées sur les listes d'un autre. Le pressenti passe en tête, marqué.
-- Sans raid dans le flux (pas de bridge sur ce poste) ou pendant un essai : la soirée s'ouvre sans raid, comme avant
-- (Raid.OuvrirSoiree le dit). Sans menu (client ancien, banc d'essai) : la commande, qui prend le seul raid ou le
-- pressenti, sinon liste les codes.
local function EnEssai ()
	local i = Raid.db.instantane
	return i ~= nil and tostring(i.id or ""):match("^essai") ~= nil
end
local function ChoisirRaid (bouton)
	local raids = Raid.RaidsDuFlux and Raid.RaidsDuFlux() or {}
	if #raids == 0 or EnEssai() then Raid.OuvrirSoiree() Pupitre.Rafraichir() return end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		if Raid.OuvrirCommande then Raid.OuvrirCommande("") else Raid.OuvrirSoiree() end
		Pupitre.Rafraichir()
		return
	end
	local pressenti = Raid.RaidPressenti and Raid.RaidPressenti()
	local ordre = {}
	for _, r in ipairs(raids) do if pressenti and r.code == pressenti then ordre[#ordre + 1] = r end end
	for _, r in ipairs(raids) do if not (pressenti and r.code == pressenti) then ordre[#ordre + 1] = r end end
	MenuUtil.CreateContextMenu(bouton, function (_, racine)
		racine:CreateTitle("Quel raid ce soir ?")
		for _, r in ipairs(ordre) do
			local listes = Raid.TexteListes(r)
			-- aucune liste validée : tout partirait en Suicide King, autant le voir avant de choisir
			if listes and r.validees == 0 then listes = "|cffff5555" .. listes .. "|r" end
			local texte = Raid.NomDuRaid(r.code, r.nom) .. (listes and (" · " .. listes) or "")
				.. (r.code == pressenti and " · |cff7fd17ftu y es|r" or "")
			racine:CreateButton(texte, function () Raid.OuvrirSoiree(nil, r.code) Pupitre.Rafraichir() end)
		end
	end)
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
	-- le raid de la soirée, puis ses listes : leur âge, ce que le site en dit, et si ce ne sont pas celles de ce raid
	f.instantane = Ligne(-70)
	f.listes = Ligne(-88)
	-- (sur deux lignes quand l'état du rapport est long, soirée fermée)
	f.tour = Ligne(-106)
	f.tour:SetJustifyV("TOP")
	-- l'alerte : la soirée est ouverte sur un raid, celui qui mène est dans un autre
	f.alerte = Ligne(-124, "Petit", { 1, 0.33, 0.33 })
	f.alerte:SetWordWrap(true) f.alerte:SetJustifyV("TOP") f.alerte:SetHeight(HAUT_ALERTE - 2)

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
	-- (placé à chaque rafraîchissement : le pupitre s'allonge d'une alerte)
	f.ouvrir = ch.BoutonPrincipal(f, "Ouvrir la soirée", function (self) ChoisirRaid(self) end)
	f.ouvrir:SetPoint("TOPLEFT", 14, -(HAUT - 42))
	f.ouvrir:SetScript("OnEnter", function (self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Ouvrir la soirée de guilde", 1, 1, 1)
		GameTooltip:AddLine(string.format("Le butin suit les règles d'Opus tant que %d %% du groupe est de la guilde.", Raid.Seuil() * 100), nil, nil, nil, true)
		-- le raid se choisit toujours : dire d'avance ce que le clic va montrer
		if EnEssai() then
			GameTooltip:AddLine("Un essai est en cours : la soirée s'ouvre sans raid, sur les listes de l'essai.", nil, nil, nil, true)
		elseif #(Raid.RaidsDuFlux and Raid.RaidsDuFlux() or {}) == 0 then
			GameTooltip:AddLine("Pas de flux du site sur ce poste (bridge absent) : la soirée s'ouvre sans raid, sur l'instantané déjà importé.", nil, nil, nil, true)
		elseif MenuUtil and MenuUtil.CreateContextMenu then
			GameTooltip:AddLine("Tu choisis d'abord le raid de la soirée (ses listes, son rapport) parmi ceux ouverts sur le site : le choix est toujours demandé, même dehors, même avec un seul raid. Celui de l'instance où tu es est en tête.", nil, nil, nil, true)
		else
			GameTooltip:AddLine("Menu indisponible sur ce client : le seul raid du site, ou celui de l'instance où tu es, est pris ; sinon /opus raid ouvrir <code>.", nil, nil, nil, true)
		end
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
	f.bridge = Icone("Interface\\Icons\\INV_Letter_15", "Importer l'instantané", "Les listes validées du raid de la soirée (sans soirée : du premier raid du site), apportées par le bridge.", function ()
		local texte = Raid.InstantaneDuFlux and Raid.InstantaneDuFlux()
		if texte and Raid.ImporterInstantane(texte) then Opus.Rafraichir() end
		Pupitre.Rafraichir()
	end)
	f.volet = Icone("Interface\\Icons\\INV_Misc_Book_09", "Le volet du butin", "Les objets, les tours en cours, ce qu'il reste à faire.", function ()
		if OpusDB and OpusDB.volet and OpusDB.volet.ancien then Raid.MontrerButin() else Opus.Volet.Ouvrir(true) end
	end)
	-- fermer la soirée : la croix rouge du jeu (l'appel « pas prêt »), sans rogner ses bords
	f.fermerSoiree = Icone("Interface\\RaidFrame\\ReadyCheck-NotReady", "Fermer la soirée", "Le butin ne suit plus les règles d'Opus ; le rapport part au site par le bridge au rechargement de l'interface (proposé à la fermeture) ou à la déconnexion.",
		function () Raid.DemanderFermeture() end)
	f.fermerSoiree.image:SetTexCoord(0, 1, 0, 1)
	-- recharger : montrée seulement quand le flux a vieilli et que recharger ne casse rien (Raid.RechargeUtile). À
	-- droite des deux lignes du raid et de ses listes, qu'elle concerne : la rangée des gestes est pleine, soirée fermée
	f.recharger = Icone("Interface\\Icons\\Spell_Nature_TimeStop", "Recharger l'interface", "Le flux du site a plus de 15 minutes : le bridge le rafraîchit toutes les 2 minutes, mais le jeu ne le relit qu'au rechargement de l'interface.",
		function () Raid.ProposerRechargement() end)
	f.recharger:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -72)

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

-- « 12 validées · 3 en attente » : ce que le site dit des listes d'un raid, en court (la place est comptée) ; en rouge
-- sans aucune liste validée (tout partirait en Suicide King) ; nil quand le flux ne le dit pas (bridge d'avant)
local function ListesCourtes (r)
	if not r or not r.compte then return nil end
	local texte = string.format("%d validée%s · %d en attente", r.validees, r.validees > 1 and "s" or "", r.attente)
	return r.validees == 0 and Opus.Rouge(texte) or texte
end

function Pupitre.Rafraichir ()
	if not f or not f:IsShown() then return end
	local cle, court, raison = Etat()
	local c = TEMOINS[cle]
	f.temoin:SetVertexColor(c[1], c[2], c[3], 1)
	local n, tour, chrono, trancher, remettre = EnCours()
	local replie = Db().replie
	-- celui qui mène est dans l'instance d'un autre raid que celui de la soirée : dit même replié
	local alerte = Raid.AlerteRaid and Raid.AlerteRaid() or nil

	-- replié : une ligne, l'état et le tour le plus pressé ; déplié, les rôles sous les gestes s'ils sont ouverts
	local roles = Db().roles and not replie
	for _, e in ipairs({ f.filetRoles, f.titreRoles, f.de, f.banque, f.regles, f.reglages }) do e:SetShown(roles) end
	f.roue:SetShown(not replie)
	f.titre:SetShown(not replie)
	f.court:SetShown(replie)
	f.court:SetText(court .. (alerte and Opus.Rouge(" · pas le bon raid !") or "") .. (tour and Gris(" · " .. tour .. " " .. chrono) or ""))
	for _, e in ipairs({ f.etat, f.groupe, f.instantane, f.listes, f.tour, f.alerte, f.ouvrir, f.fermerSoiree, f.volet, f.bridge, f.rapport, f.recharger }) do e:SetShown(not replie) end
	if replie then f:SetHeight(HAUT_REPLIE) return end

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

	-- Le raid de la soirée (à défaut celui de l'instantané importé), puis ses listes : quand elles ont été calculées,
	-- ce que le site en dit, et s'il en arrive de plus neuves par le bridge. En rouge quand les listes importées sont
	-- celles d'un autre raid que celui de la soirée : tout ce qui est en liste partirait en Suicide King.
	local i = Raid.db.instantane
	local texte = Raid.InstantaneDuFlux and Raid.InstantaneDuFlux()
	local neuf = texte ~= nil and not (i and texte:find(i.id, 1, true))
	local tier = i and (i.tier or "") ~= "" and i.tier or nil
	local codeSoiree = o and o.raid or nil
	local autre = tier ~= nil and codeSoiree ~= nil and tier:lower() ~= codeSoiree:lower()
	local raid = Raid.RaidDuFlux and Raid.RaidDuFlux(codeSoiree or tier) or nil
	if o then
		f.instantane:SetText(codeSoiree and ("Raid : " .. Raid.NomDuRaid(codeSoiree, o.nomRaid)) or Opus.Rouge("Soirée sans raid choisi"))
	elseif i then
		f.instantane:SetText("Instantané : " .. (tier and (Raid.NomDuRaid and Raid.NomDuRaid(tier) or tier) or "?"))
	else
		f.instantane:SetText(Opus.Rouge("Aucun instantané") .. (neuf and Opus.Vert(" · au bridge") or Gris(" · Suicide King")))
	end
	local listes = {}
	if i then
		local age = Raid.TexteAge and Raid.TexteAge(i.date or i.importe) or date("%d/%m", i.importe or i.date)
		if autre then listes[#listes + 1] = Opus.Rouge("listes de " .. tier .. " !") listes[#listes + 1] = Gris(age)
		elseif o and not codeSoiree then listes[#listes + 1] = "Listes de " .. (tier or "?") listes[#listes + 1] = Gris(age)
		else listes[#listes + 1] = Gris("Listes " .. age) end
	elseif o then
		listes[#listes + 1] = Opus.Rouge("Aucun instantané") .. Gris(" : Suicide King")
	end
	-- (les comptes du site sont ceux du raid de la soirée : à côté des listes d'un autre raid, ils tromperaient)
	if (i or o) and not autre and ListesCourtes(raid) then listes[#listes + 1] = ListesCourtes(raid) end
	if (i or o) and neuf then listes[#listes + 1] = Opus.Vert(i and "nouveau au bridge" or "au bridge") end
	f.listes:SetText(table.concat(listes, Gris(" · ")))
	-- recharger : à droite de ces deux lignes, qui lui laissent la place quand elle est là
	local recharge = Raid.RechargeUtile ~= nil and Raid.RechargeUtile() and true or false
	f.recharger:SetShown(recharge)
	for _, l in ipairs({ f.instantane, f.listes }) do l:SetPoint("RIGHT", f, "RIGHT", recharge and -44 or -14, 0) end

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
	-- soirée fermée : où en est le rapport de la dernière, d'après ce que le site dit avoir reçu ; à défaut (essai,
	-- soirée hors guilde, socle d'avant) le nombre d'événements à rendre
	local rapport, sensRapport
	-- (une soirée suivie en cours garde son compte : son rapport n'est pas encore à rendre)
	if not o and not Raid.db.suivi and Raid.EtatRapport then rapport, sensRapport = Raid.EtatRapport() end
	local long = false
	if #quoi > 0 then f.tour:SetText(table.concat(quoi, Gris(" · ")))
	elseif o then f.tour:SetText(Gris(durees))
	elseif rapport then
		rapport = "Rapport : " .. rapport
		f.tour:SetText(sensRapport == "fait" and Opus.Vert(rapport) or sensRapport == "afaire" and rapport or Gris(rapport))
		long = true
	else f.tour:SetText(evts > 0 and Gris(string.format("Rapport : %d événements à rendre", evts)) or "") end
	-- l'état du rapport est une phrase : elle passe à la ligne plutôt que d'être coupée, et le pupitre s'allonge
	f.tour:SetWordWrap(long)
	local deuxLignes = long and (f.tour:GetStringHeight() or 0) > HAUT_LIGNE + 4

	f.alerte:SetShown(alerte ~= nil)
	f.alerte:SetText(alerte and (alerte:sub(1, 1):upper() .. alerte:sub(2) .. ".") or "")
	haut = HAUT + (alerte and HAUT_ALERTE or 0) + (deuxLignes and HAUT_LIGNE or 0)
	f:SetHeight(haut + (roles and HAUT_ROLES or 0))
	if roles then
		local y0 = -haut + 6
		f.filetRoles:ClearAllPoints() f.filetRoles:SetPoint("TOPLEFT", 16, y0) f.filetRoles:SetPoint("RIGHT", f, "RIGHT", -16, 0)
		f.titreRoles:ClearAllPoints() f.titreRoles:SetPoint("TOPLEFT", 16, y0 - 8)
		for k, b in ipairs({ f.de, f.banque, f.regles, f.reglages }) do
			b:ClearAllPoints() b:SetPoint("TOPLEFT", 16, y0 - 22 - (k - 1) * 17) b:SetPoint("RIGHT", f, "RIGHT", -14, 0)
			b.maj(b)
		end
	end

	-- les gestes : ouvrir quand c'est possible ; les icônes à droite, fermer la soirée en premier quand elle est ouverte
	local mene = Raid.PeutMenerSoiree()
	local suivi = Raid.db.suivi
	f.ouvrir:ClearAllPoints() f.ouvrir:SetPoint("TOPLEFT", 14, -(haut - 42))
	f.ouvrir:SetShown(not o and not suivi)
	Activer(f.ouvrir, mene and IsInGroup() and not (Raid.AncienActif and Raid.AncienActif()))
	-- pas un raid de guilde (alliance) : la soirée ne s'ouvre pas, mais elle se suit
	local part = Raid.PartGuilde()
	f.suivre:SetShown(not o and not suivi and IsInGroup() and mene and part ~= nil and part < Raid.Seuil())
	f.fermerSoiree:SetShown(o ~= nil or suivi ~= nil)
	Activer(f.fermerSoiree, mene)
	f.fermerSoiree.raison = "Fermer la soirée : " .. Raid.QUI_MENE .. "."
	Activer(f.bridge, Raid.PeutGerer() and neuf)
	f.bridge.raison = neuf and ("L'import " .. Raid.QuiPeut() .. ".")
		or (codeSoiree and not texte) and ("Pas d'instantané au bridge pour " .. Raid.NomDuRaid(codeSoiree, o.nomRaid) .. ".") or "Rien de plus neuf au bridge."
	Activer(f.rapport, evts > 0)
	f.rapport.raison = "Rien à exporter : aucun événement noté ce soir."
	local precedent
	for _, b in ipairs({ f.rapport, f.bridge, f.volet, f.fermerSoiree }) do
		if b:IsShown() then
			b:ClearAllPoints()
			if precedent then b:SetPoint("RIGHT", precedent, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -(haut - 40)) end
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
