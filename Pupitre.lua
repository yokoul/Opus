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

local LARGEUR, HAUT, HAUT_REPLIE = 252, 146, 30
local f
local propose = false        -- la soirée a déjà été proposée pour ce groupe
local etaitOuverte = nil     -- la soirée au dernier passage (pour voir qu'elle vient de se fermer)

local function Charte () return Opus.Volet and Opus.Volet.charte end

-- fermer la soirée se confirme : un clic de travers ne doit pas l'arrêter en plein raid
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs.OPUS_FERMER_SOIREE = {
	text = "Fermer la soirée de guilde ?\nLe butin ne suivra plus les règles d'Opus.",
	button1 = YES or "Oui", button2 = NO or "Non",
	OnAccept = function () Opus.Raid.FermerSoiree() if Opus.Pupitre then Opus.Pupitre.Rafraichir() end end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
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
	return n, pres, reste and string.format("%d:%02d", math.max(0, math.floor(reste / 60)), math.max(0, math.floor(reste % 60))), trancher, remettre
end

-- l'état de la soirée : la couleur du témoin, le texte court (replié) et sa raison
local function Etat ()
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
	if not IsInGroup() then return "fermee", "Fermée", "hors groupe" end
	if part and part >= Raid.Seuil() then return "proposee", "Raid de guilde : à ouvrir", string.format("%d sur %d de la guilde", guilde, taille) end
	return "fermee", "Fermée", part and string.format("pas un raid de guilde : %d sur %d (il en faut %d %%)", guilde, taille, Raid.Seuil() * 100) or nil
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

	local function Ligne (y, police, couleur)
		local t = ch.Texte(f, police or "Petit", couleur or ch.C.pale)
		t:SetPoint("TOPLEFT", 16, y) t:SetPoint("RIGHT", f, "RIGHT", -14, 0)
		return t
	end
	f.etat = Ligne(-32, "Texte", ch.C.parchemin)
	f.groupe = Ligne(-52)
	f.instantane = Ligne(-70)
	f.tour = Ligne(-88)

	-- les gestes : une seule action en toutes lettres (ouvrir la soirée), les autres en icônes cerclées de fer, à droite
	f.ouvrir = ch.BoutonPrincipal(f, "Ouvrir la soirée", function () Raid.OuvrirSoiree() Pupitre.Rafraichir() end)
	f.ouvrir:SetPoint("BOTTOMLEFT", 14, 12)
	f.ouvrir:SetScript("OnEnter", function (self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Ouvrir la soirée de guilde", 1, 1, 1)
		GameTooltip:AddLine(string.format("Le butin suit les règles d'Opus tant que %d %% du groupe est de la guilde.", Raid.Seuil() * 100), nil, nil, nil, true)
		if not self:IsEnabled() then GameTooltip:AddLine(Raid.PeutMenerSoiree() and "Une soirée s'ouvre en groupe ou en raid." or ("Ouvrir la soirée : " .. Raid.QUI_MENE .. "."), 1, 0.82, 0, true) end
		GameTooltip:Show()
	end)
	f.ouvrir:SetScript("OnLeave", GameTooltip_Hide)
	f.ouvrir:SetMotionScriptsWhileDisabled(true)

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
		function () StaticPopup_Show("OPUS_FERMER_SOIREE") end)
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

	-- replié : une ligne, l'état et le tour le plus pressé
	f:SetHeight(replie and HAUT_REPLIE or HAUT)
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
	local vide = o and "Aucun objet en cours" or (evts > 0 and string.format("Rapport : %d événements à rendre", evts)) or nil
	f.tour:SetText(#quoi > 0 and table.concat(quoi, Gris(" · ")) or (vide and Gris(vide) or ""))

	-- les gestes : ouvrir quand c'est possible ; les icônes à droite, fermer la soirée en premier quand elle est ouverte
	local mene = Raid.PeutMenerSoiree()
	f.ouvrir:SetShown(not o)
	Activer(f.ouvrir, mene and IsInGroup())
	f.fermerSoiree:SetShown(o ~= nil)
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
			if precedent then b:SetPoint("RIGHT", precedent, "LEFT", -4, 0) else b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 14) end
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
