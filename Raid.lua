-- Raid.lua : socle du butin de raid (WishVote) : ses données, la soirée de guilde, ses droits et ses commandes
-- Venu de l'addon Opus Raid, fusionné dans Opus en 0.30.0. Les fichiers Raid*.lua partagent la table Opus.Raid ; les
-- noms, les membres et les événements sont ceux d'Opus. Les données vivent dans OpusDB.raid (celles d'Opus Raid,
-- OpusRaidDB, y sont reprises une fois).
--
-- Garde-fou : l'addon ne s'engage que dans une soirée de guilde. Le maître du butin (ou un officier) l'ouvre de lui-même,
-- et seulement si assez du raid est de la guilde (80 % par défaut) ; si le raid change en cours de soirée et passe
-- sous ce seuil, tout est suspendu (pas d'annonce, pas de fenêtre du butin) jusqu'à ce qu'il redevienne un raid de
-- guilde. Hors groupe, pour essayer, rien n'est envoyé : l'essai reste possible sans soirée.
local ADDON, Opus = ...
local Raid = {}
Opus.Raid = Raid
Raid.version = Opus.version

local DEFAUTS = {
	instantane = nil,           -- le dernier instantané importé du site (RaidInstantane.lua)
	reglages = {                -- echangeAuto (RaidRemise.lua) ; duree_objection, duree_vote, duree_sk (Raid.Duree)
		seuilGuilde = 0.8,      -- part du raid qui doit être de la guilde pour ouvrir une soirée
	},
	ouverte = nil,              -- la soirée de guilde ouverte : { debut, par }
	droits = {                  -- qui gère le butin sur ce client (/opus raid droits) : un garde-fou, pas une sécurité
		officiers = true,       -- le chef et les officiers de la guilde, même hors raid (pour préparer la soirée)
		chef = true,            -- le chef du raid
		ml = true,              -- le maître du butin
		assistants = true,      -- les assistants du raid (promus)
		tous = false,           -- tout le monde : pour les essais
	},
}

function Raid.Msg (s)
	DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Opus|r raid : " .. s)
end

local function Defauts (db, ref)
	for k, v in pairs(ref) do
		if db[k] == nil then
			if type(v) == "table" then db[k] = {} Defauts(db[k], v) else db[k] = v end
		elseif type(v) == "table" and type(db[k]) == "table" then
			Defauts(db[k], v)
		end
	end
end

-- les noms, les membres et les événements : ceux d'Opus
Raid.Court, Raid.Membres, Raid.MonNom, Raid.Identifier = Opus.Court, Opus.Membres, Opus.MonNom, Opus.Identifier
Raid.Ecoute = Opus.Ecoute
-- avant tout autre abonné : la liste gardée des membres du raid (RaidInstantane.lua) s'oublie quand le groupe change
Raid.Ecoute("GROUP_ROSTER_UPDATE", function () if Raid.OublierRaid then Raid.OublierRaid() end end)
Raid.Ecoute("GUILD_ROSTER_UPDATE", function () if Raid.OublierRaid then Raid.OublierRaid() end end)

-- Les fenêtres du butin : un cadre sombre à liseré doré (comme les notifications d'Opus), un titre et une croix. Pas le
-- modèle des fenêtres du jeu : sans portrait, il laisse une bande grise sous le titre et des bords qui dépassent.
-- f.Inset reçoit le contenu (le même nom qu'avec le modèle) ; f:SetTitle(texte).
function Raid.Cadre (nom)
	local f = CreateFrame("Frame", nom, UIParent, "BackdropTemplate")
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0.05, 0.05, 0.08, 0.95)
		f:SetBackdropBorderColor(0.83, 0.69, 0.22)
	end
	f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.titre:SetPoint("TOPLEFT", 12, -9) f.titre:SetPoint("TOPRIGHT", -30, -9) f.titre:SetJustifyH("LEFT")
	f.SetTitle = function (self, texte) self.titre:SetText(texte) end
	f.filet = f:CreateTexture(nil, "ARTWORK")
	f.filet:SetHeight(1) f.filet:SetPoint("TOPLEFT", 8, -26) f.filet:SetPoint("TOPRIGHT", -8, -26)
	f.filet:SetColorTexture(0.83, 0.69, 0.22, 0.35)
	f.fermer = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	f.fermer:SetSize(24, 24) f.fermer:SetPoint("TOPRIGHT", -3, -3)
	f.Inset = CreateFrame("Frame", nil, f)
	f.Inset:SetPoint("TOPLEFT", 4, -26) f.Inset:SetPoint("BOTTOMRIGHT", -4, 4)
	f:SetFrameStrata("DIALOG") f:SetToplevel(true) f:SetClampedToScreen(true)
	f:EnableMouse(true) f:SetMovable(true) f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving) f:SetScript("OnDragStop", f.StopMovingOrSizing)
	return f
end

------------------------------------------------------------------------
-- le kit des fenêtres du butin : boutons, pastilles d'état, tuiles, barre de temps
------------------------------------------------------------------------

-- Une seule règle pour tous les boutons : « prim » (l'action principale de la vue, une à la fois), « sec » (les
-- autres) ; désactivé, n'importe lequel s'estompe, et b.raison dit pourquoi au survol.
local BLANC8 = "Interface\\Buttons\\WHITE8X8"
local GENRES = {
	prim = { fond = { 0.42, 0.31, 0.07, 1 }, survol = { 0.55, 0.41, 0.10, 1 }, bord = { 0.83, 0.69, 0.22, 1 }, texte = { 1, 0.95, 0.77 } },
	sec = { fond = { 0, 0, 0, 0.25 }, survol = { 1, 1, 1, 0.08 }, bord = { 0.36, 0.29, 0.17, 1 }, texte = { 0.91, 0.89, 0.83 } },
}
local function Habiller (b)
	local g = GENRES[b.genre] or GENRES.sec
	local actif = b:IsEnabled()
	local fond = (actif and b.dessus) and g.survol or g.fond
	b:SetBackdropColor(fond[1], fond[2], fond[3], actif and fond[4] or 0.15)
	b:SetBackdropBorderColor(g.bord[1], g.bord[2], g.bord[3], actif and 1 or 0.35)
	local t = b.texte
	if actif then t:SetTextColor(g.texte[1], g.texte[2], g.texte[3]) else t:SetTextColor(0.42, 0.40, 0.36) end
end
function Raid.Bouton (parent, texte, largeur, clic, genre)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(largeur, 22)
	b:SetBackdrop({ bgFile = BLANC8, edgeFile = BLANC8, edgeSize = 1 })
	b.texte = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.texte:SetPoint("CENTER") b.texte:SetText(texte)
	b.genre = genre or "sec"
	b.SetText = function (self, t) self.texte:SetText(t) end
	b.SetGenre = function (self, g) self.genre = g Habiller(self) end
	if clic then b:SetScript("OnClick", clic) end
	b:SetScript("OnEnable", Habiller) b:SetScript("OnDisable", Habiller)
	b:SetScript("OnEnter", function (self)
		self.dessus = true Habiller(self)
		if self.bulle then self:bulle() return end
		if not self:IsEnabled() and self.raison then
			Raid.Ancrer(self) GameTooltip:AddLine(self.raison, 1, 1, 1, true) GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function (self) self.dessus = false Habiller(self) GameTooltip_Hide() end)
	b:SetMotionScriptsWhileDisabled(true)
	Habiller(b)
	return b
end

-- La pastille d'état : la même couleur pour le même sens, dans toutes les fenêtres.
--   fait (remis, reçu) vert ; à faire par le maître du butin (à donner, à remettre, à trancher) jaune ;
--   en cours (objections, vote, Suicide King) bleu ; désenchantement violet ; banque, hors liste, fermé gris.
local ETATS = {
	fait = { 0.25, 1, 0.25 }, afaire = { 1, 0.8, 0.2 }, cours = { 0.56, 0.83, 1 }, de = { 0.75, 0.5, 1 }, neutre = { 0.72, 0.70, 0.65 },
}
function Raid.Pastille (parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetHeight(16)
	p.fond = p:CreateTexture(nil, "BACKGROUND") p.fond:SetAllPoints()
	p.texte = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.texte:SetPoint("LEFT", 5, 0)
	return p
end
function Raid.PoserPastille (p, texte, sens)
	if not texte then p:Hide() return end
	local c = ETATS[sens] or ETATS.neutre
	p.texte:SetText(texte) p.texte:SetTextColor(c[1], c[2], c[3])
	p.fond:SetColorTexture(c[1], c[2], c[3], sens == "neutre" and 0.07 or 0.12)
	p:SetWidth(p.texte:GetStringWidth() + 10)
	p:Show()
end

-- La tuile chiffrée : une valeur en blanc, son libellé dessous.
function Raid.Tuile (parent, largeur)
	local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	t:SetSize(largeur, 34)
	t:SetBackdrop({ edgeFile = BLANC8, edgeSize = 1 })
	t:SetBackdropBorderColor(1, 1, 1, 0.08)
	t.valeur = t:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	t.valeur:SetPoint("TOPLEFT", 7, -4)
	t.libelle = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	t.libelle:SetPoint("BOTTOMLEFT", 7, 4)
	t.Poser = function (self, v, l) self.valeur:SetText(v) self.libelle:SetText(l) end
	return t
end

-- La barre de temps d'un tour (objections, vote, Suicide King) : ce qui reste, en jaune.
function Raid.Compte (parent, largeur)
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(largeur, 3)
	c.fond = c:CreateTexture(nil, "BACKGROUND") c.fond:SetAllPoints() c.fond:SetColorTexture(1, 1, 1, 0.08)
	c.reste = c:CreateTexture(nil, "ARTWORK") c.reste:SetPoint("TOPLEFT") c.reste:SetPoint("BOTTOMLEFT")
	c.reste:SetColorTexture(1, 0.8, 0.2, 0.9)
	c.largeur = largeur
	return c
end
function Raid.PoserCompte (c, a)
	local duree = a and a.duree
	if not duree or not a.fin or duree <= 0 then c:Hide() return end
	local part = math.max(0, math.min(1, (a.fin - GetTime()) / duree))
	if part <= 0 then c:Hide() return end
	c.reste:SetWidth(math.max(1, c.largeur * part))
	c:Show()
end

-- Où s'ouvrent les infobulles des fenêtres du butin : au-dessus de l'élément survolé, calées à sa gauche. À droite
-- (« ANCHOR_RIGHT »), une ligne large les renvoyait au bout de la fenêtre, et les comparaisons du jeu plus loin encore.
function Raid.Ancrer (proprio)
	GameTooltip:SetOwner(proprio, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("BOTTOMLEFT", proprio, "TOPLEFT", 0, 4)
end

-- L'infobulle d'un objet : par son lien, ou par son itemID quand le jeu ne l'a pas encore (elle le charge au passage).
function Raid.Infobulle (proprio, lien, id)
	Raid.Ancrer(proprio)
	if lien and (lien:find("|H", 1, true) or lien:find("^item:")) then GameTooltip:SetHyperlink(lien)
	elseif tonumber(id) and GameTooltip.SetItemByID then GameTooltip:SetItemByID(tonumber(id))
	elseif tonumber(id) then GameTooltip:SetHyperlink("item:" .. tonumber(id))
	else GameTooltip:Hide() return end
	GameTooltip:Show()
end

-- Un lien encore provisoire (« objet 19876 ») : le vrai, si le jeu l'a reçu entre-temps.
function Raid.LienAJour (lien, id)
	if (lien and lien:find("|H", 1, true)) or not Raid.LienDe or not tonumber(id) then return lien end
	return Raid.LienDe(tonumber(id))
end

-- L'icône d'un objet, qui se survole comme son lien : un bouton carré ; b.lien et b.id posés par Raid.PoserIcone.
local IconeDe = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
function Raid.Icone (parent, taille)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(taille, taille)
	b.image = b:CreateTexture(nil, "ARTWORK") b.image:SetAllPoints()
	b.image:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetScript("OnEnter", function (self) Raid.Infobulle(self, self.lien, self.id) end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	-- Maj+clic : le lien dans la discussion, comme ailleurs dans le jeu
	b:SetScript("OnClick", function (self) if IsModifiedClick("CHATLINK") and self.lien and self.lien:find("|H", 1, true) then ChatEdit_InsertLink(self.lien) end end)
	return b
end
function Raid.PoserIcone (b, id, lien)
	id = tonumber(id)
	b.id, b.lien = id, lien
	b.image:SetTexture((id and IconeDe and IconeDe(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
end

-- le chef et les grades « officier » en jeu
function Raid.EstOfficier () return Opus.PeutConfigurer() end

-- le mode de butin et le maître du butin : C_PartyInfo sur les clients récents, GetLootMethod sur les anciens ;
-- rend vrai si le joueur est maître du butin
local MASTER = Enum and Enum.LootMethod and (Enum.LootMethod.Masterlooter or Enum.LootMethod.MasterLooter)
function Raid.EstMaitreButin ()
	local lire = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
	if not lire then return false end
	local ok, methode, groupe, raid = pcall(lire)
	if not ok or not (methode == "master" or (MASTER and methode == MASTER)) then return false end
	if raid then return UnitIsUnit("raid" .. raid, "player") and true or false end
	return groupe == 0
end

-- le nom du maître du butin (comme la guilde l'écrit), ou nil hors du mode « maître du butin »
function Raid.MaitreButin ()
	local lire = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
	if not lire then return nil end
	local ok, methode, groupe, raid = pcall(lire)
	if not ok or not (methode == "master" or (MASTER and methode == MASTER)) then return nil end
	local nom
	if raid then nom = GetRaidRosterInfo(raid)
	elseif groupe == 0 then return Raid.MonNom()
	elseif groupe then
		local prenom, famille = UnitName("party" .. groupe)
		nom = prenom and (famille and famille ~= "" and (prenom .. "-" .. famille) or prenom)
	end
	if not nom then return nil end
	local m = Raid.Identifier(nom, true)
	return m and m.nom or Raid.Court(nom)
end

-- Le nom d'un joueur tel que la guilde l'écrit, d'après ce que le jeu en donne (souvent le prénom seul, parfois suivi
-- du royaume) ; à défaut, le nom tel quel.
function Raid.Nomme (brut)
	if not brut then return nil end
	local m = Raid.Identifier(brut, true)
	return m and m.nom or Raid.Court(brut)
end

-- « de Rad », « d'Illustre » : la préposition devant un nom
function Raid.De (nom)
	nom = tostring(nom or "")
	local initiale = nom:match("^[AEIOUYaeiouy]") or nom:match("^\195[\128-\134\136-\143]")   -- À à Ï, sans Ç
	return (initiale and "d'" or "de ") .. nom
end

-- La soirée telle que le maître du butin la diffuse (RaidComm.lua, message G) : c'est la sienne qui mène le butin, avec
-- ses durées et son seuil. { ml, ouverte, debut, par, objection, vote, sk, seuil } ; nil chez lui, ou sans maître du
-- butin qui ait Opus.
Raid.ref = nil
-- un autre que moi mène le butin : ses réglages comptent, et ouvrir ou fermer la soirée passe par lui
function Raid.ParLeMaitre ()
	local ml = Raid.MaitreButin()
	return ml and ml ~= Raid.MonNom() and ml or nil
end

-- Qui gère le butin : le chef et les officiers de la guilde, le chef du raid, le maître du butin, les assistants,
-- selon les réglages. Rend vrai et le titre retenu, ou faux.
local TITRES = {
	{ "officiers", "officier de la guilde", function () return Raid.EstOfficier() end },
	{ "ml", "maître du butin", function () return Raid.EstMaitreButin() end },
	{ "chef", "chef du raid", function () return IsInRaid() and UnitIsGroupLeader("player") end },
	{ "assistants", "assistant du raid", function () return IsInRaid() and UnitIsGroupAssistant("player") end },
	{ "tous", "tout le monde (essais)", function () return true end },
}
Raid.titres = TITRES

function Raid.PeutGerer ()
	local d = Raid.db and Raid.db.droits or {}
	for _, t in ipairs(TITRES) do
		if d[t[1]] then
			local ok, oui = pcall(t[3])
			if ok and oui then return true, t[2] end
		end
	end
	return false
end

-- Ouvrir et fermer la soirée : un officier de la guilde, le chef du raid, ou le maître du butin qu'il a désigné (la
-- soirée vit sur chaque poste, et c'est la sienne qui mène le butin). Pas les assistants : bien des raids font tout le
-- monde assistant. « tous » (/opus raid droits tous on) pour les essais.
function Raid.PeutMenerSoiree ()
	local d = Raid.db and Raid.db.droits or {}
	if d.tous then return true end
	if Raid.EstOfficier() or Raid.EstMaitreButin() then return true end
	return IsInGroup() and UnitIsGroupLeader("player") and true or false
end
Raid.QUI_MENE = "réservé aux officiers de la guilde, au chef du raid et au maître du butin"

-- le message de refus : qui peut, d'après les réglages
function Raid.QuiPeut ()
	local d, qui = Raid.db and Raid.db.droits or {}, {}
	for _, t in ipairs(TITRES) do if d[t[1]] then qui[#qui + 1] = t[2] end end
	if #qui == 0 then return "impossible : personne n'en a le droit sur ce client (/opus raid droits)" end
	return "réservé à : " .. table.concat(qui, ", ") .. " (/opus raid droits)"
end

------------------------------------------------------------------------
-- la soirée de guilde
------------------------------------------------------------------------

-- La part du raid (ou du groupe) qui est de la guilde : rend la part (0 à 1), le nombre de membres de la guilde et la
-- taille du raid. Hors groupe : nil.
function Raid.PartGuilde ()
	if not IsInRaid() and not IsInGroup() then return nil end
	local liste = Raid.MembresDuRaid()
	if #liste == 0 then return nil end
	local guilde = 0
	for _, m in ipairs(liste) do if m.sur then guilde = guilde + 1 end end
	return guilde / #liste, guilde, #liste
end

-- le seuil et les durées : ceux du maître du butin quand un autre mène la soirée (les tours se comptent chez lui ;
-- ici, c'est pour les afficher pareil partout)
local function Ref () return Raid.ref and Raid.ParLeMaitre() == Raid.ref.ml and Raid.ref or nil end
local function Seuil () local r = Ref() return (r and r.seuil) or (Raid.db and Raid.db.reglages.seuilGuilde) or 0.8 end
Raid.Seuil = Seuil

-- Les durées des tours, en secondes : réglables (Réglages, vue « Butin »), elles comptent chez le maître du butin.
local DUREES = { objection = 180, vote = 120, sk = 60 }
-- celles de ce poste (ce que règle le menu des réglages), quel que soit le maître du butin
function Raid.DureeLocale (quoi)
	local r = Raid.db and Raid.db.reglages
	return (r and tonumber(r["duree_" .. quoi])) or DUREES[quoi]
end
function Raid.Duree (quoi)
	local ref = Ref()
	if ref and ref[quoi] then return ref[quoi] end
	return Raid.DureeLocale(quoi)
end
-- « 3 min », « 1 min 30 », « 45 s »
function Raid.TexteDuree (s)
	s = math.floor(s or 0)
	if s < 60 then return s .. " s" end
	local m, r = math.floor(s / 60), s % 60
	return r == 0 and (m .. " min") or string.format("%d min %02d", m, r)
end

-- Hors groupe : essai, rien ne part. En raid (ou en groupe, pour essayer à quelques-uns) : seulement dans la soirée de
-- guilde ouverte, et tant que le raid est assez de la guilde. Rend vrai, ou faux et la raison.
function Raid.Actif ()
	if not IsInRaid() and not IsInGroup() then return true end
	if not Raid.db or not Raid.db.ouverte then return false, "aucune soirée de guilde ouverte (onglet Raids, ou /opus raid ouvrir)" end
	local part, guilde, taille = Raid.PartGuilde()
	if part and part < Seuil() then
		return false, string.format("soirée suspendue : %d membres de la guilde sur %d dans le raid (%d %% demandés)", guilde, taille, Seuil() * 100)
	end
	return true
end

------------------------------------------------------------------------
-- La soirée suivie : un raid où Opus ne mène pas le butin (à 40 en alliance, sur un autre système). Rien ne s'annonce,
-- rien ne part aux autres addons, aucune fenêtre ne s'ouvre chez personne : le poste de qui suit note seulement ce que
-- les membres de la guilde reçoivent (RaidRemise.lua, d'après le chat de butin), pour l'historique du site et les
-- listes de souhaits. Un seul membre suit la soirée : deux suivis feraient deux rapports.
------------------------------------------------------------------------

-- Le bridge n'envoie qu'un rapport à la fois, quand le jeu écrit ses sauvegardes (/reload, déconnexion) : celui d'une
-- soirée finie dans cette session attend encore, et la soirée suivante prendrait sa place.
function Raid.AvertirRapport ()
	local s = Raid.db.soiree
	if Raid.rapportEnAttente and s and s.guilde and Raid.rapportEnAttente == s.ml .. "/" .. s.debut then
		Raid.Msg("|cffff8800le rapport de la soirée précédente n'est pas encore parti au site|r : fais /reload maintenant (avant le premier objet), sinon celui de cette soirée prendra sa place.")
	end
end

function Raid.Suivre ()
	if not Raid.PeutMenerSoiree() and not Raid.PeutGerer() then Raid.Msg("suivre une soirée : " .. Raid.QUI_MENE .. ".") return false end
	if not IsInRaid() and not IsInGroup() then Raid.Msg("une soirée se suit en raid.") return false end
	if Raid.db.ouverte then Raid.Msg("une soirée de guilde est ouverte : Opus y mène déjà le butin et note tout.") return false end
	if Raid.db.suivi then Raid.Msg("la soirée est déjà suivie.") return false end
	-- un seul suivi par soirée : un autre membre du raid la suit déjà (il l'a dit aux addons de la guilde, message F)
	local autre = Raid.suiviPar
	local presents = Raid.Presents and Raid.Presents()
	if autre and GetTime() - autre.vu < 4 * 3600 and (not presents or presents[autre.par]) then
		Raid.Msg(autre.par .. " suit déjà cette soirée : un seul suivi suffit (deux feraient deux rapports).")
		return false
	end
	Raid.db.suivi = { debut = time(), par = Raid.MonNom() }
	if Raid.DireSuivi then Raid.DireSuivi() end
	Raid.AvertirRapport()
	Raid.Msg("soirée suivie : Opus note ce que les membres de la guilde reçoivent (objets épiques, et ceux des listes), sans rien annoncer ni mener. Un seul membre suit la soirée. Pour finir : /opus raid fermer.")
	if Opus.Rafraichir then Opus.Rafraichir() end
	if Opus.Pupitre then Opus.Pupitre.Rafraichir() end
	return true
end

function Raid.ArreterSuivi (pourquoi)
	if not Raid.db.suivi then return false end
	Raid.db.suivi = nil
	if Raid.DireSuivi then Raid.DireSuivi() end
	if Raid.Deposer then Raid.Deposer() end
	local s = Raid.db.soiree
	local n = 0
	for _, e in ipairs(s and s.suivi and s.evenements or {}) do if e.lettre == "A" then n = n + 1 end end
	Raid.Msg(string.format("%ssuivi terminé : %d objet%s noté%s. Le rapport part au site par le bridge à la déconnexion ; sans bridge, exporte-le (onglet Raids).",
		pourquoi and (pourquoi .. " : ") or "", n, n > 1 and "s" or "", n > 1 and "s" or ""))
	if Opus.Rafraichir then Opus.Rafraichir() end
	if Opus.Pupitre then Opus.Pupitre.Rafraichir() end
	return true
end

local suspendue = false
local function Verifier ()
	-- la soirée suivie se termine avec le raid
	if Raid.db and Raid.db.suivi and not IsInRaid() and not IsInGroup() then
		C_Timer.After(5, function ()
			if Raid.db.suivi and not IsInRaid() and not IsInGroup() then Raid.ArreterSuivi("plus de raid") end
		end)
	end
	if not Raid.db or not Raid.db.ouverte then suspendue = false return end
	if not IsInRaid() and not IsInGroup() then
		-- juste après un rechargement, le jeu annonce le groupe avant de l'avoir relu : on revérifie dans un moment
		-- avant de fermer quoi que ce soit
		C_Timer.After(5, function ()
			if not Raid.db.ouverte or IsInRaid() or IsInGroup() then return end
			Raid.db.ouverte = nil
			suspendue = false
			if Raid.Deposer then Raid.Deposer() end
			Raid.Msg("plus de raid : la soirée de guilde est fermée. Le rapport part au site par le bridge à la déconnexion.")
			if Opus.Rafraichir then Opus.Rafraichir() end
		end)
		return
	end
	local actif, raison = Raid.Actif()
	if not actif and not suspendue then
		suspendue = true
		Raid.Msg("|cffff5555" .. raison .. "|r. Le butin attend que le raid redevienne un raid de guilde.")
	elseif actif and suspendue then
		suspendue = false
		Raid.Msg("le raid est de nouveau un raid de guilde : la soirée reprend.")
	end
	if Opus.Rafraichir then Opus.Rafraichir() end
end
Raid.VerifierSoiree = Verifier

-- Ouvre la soirée de guilde : en raid (ou en groupe, pour essayer), avec le droit de gérer le butin, et un raid assez
-- de la guilde.
function Raid.OuvrirSoiree (pour)
	if not pour and not Raid.PeutMenerSoiree() then Raid.Msg("ouvrir la soirée : " .. Raid.QUI_MENE .. ".") return false end
	-- les deux addons mèneraient le butin ensemble (deux fenêtres, deux Suicide King, deux jeux de durées)
	if Raid.AncienActif and Raid.AncienActif() then Raid.Msg(Raid.AVERTI_ANCIEN) return false, "OpusRaid encore activé chez le maître du butin" end
	if not IsInRaid() and not IsInGroup() then Raid.Msg("une soirée de guilde s'ouvre en raid.") return false end
	if Raid.db.suivi then Raid.Msg("la soirée est suivie (Opus ne mène pas le butin) : termine le suivi d'abord, /opus raid fermer.") return false, "soirée suivie" end
	-- un autre est maître du butin : c'est sa soirée qui mène le butin, la demande passe par lui
	local part, guilde, taille = Raid.PartGuilde()
	-- un autre est maître du butin : la demande passe par lui, sauf si le raid n'est manifestement pas de la guilde
	-- (en alliance, on ne sollicite pas le maître du butin des autres)
	local ml = not pour and Raid.ParLeMaitre()
	if ml and not (part and part < Seuil()) then return Raid.DemanderAuMaitre and Raid.DemanderAuMaitre("ouvrir", ml) or false end
	if not part or part < Seuil() then
		local raison = string.format("pas un raid de guilde : %d membres de la guilde sur %d (il en faut %d %%)", guilde or 0, taille or 0, Seuil() * 100)
		Raid.Msg("|cffff5555" .. raison .. "|r. Rien n'est ouvert.")
		return false, raison
	end
	Raid.db.ouverte = { debut = time(), par = pour or Raid.MonNom() }
	Raid.AvertirRapport()
	suspendue = false
	Raid.Annoncer(string.format("Soirée de guilde ouverte : le butin suit les règles d'Opus (%d sur %d de la guilde).", guilde, taille))
	if Raid.DiffuserSoiree then Raid.DiffuserSoiree() end
	if Raid.VerifierRoles then Raid.VerifierRoles(true) end
	-- sans maître du butin, les objets partent aux dés du jeu : Opus ne voit pas le corps
	if not Raid.MaitreButin() then Raid.Msg("|cffff8800le butin du groupe n'est pas en « maître du butin »|r : Opus ne mène l'attribution que dans ce mode.") end
	if Opus.Rafraichir then Opus.Rafraichir() end
	return true
end

function Raid.FermerSoiree (pour)
	if not Raid.db.ouverte and Raid.db.suivi and not pour then return Raid.ArreterSuivi() end
	if not Raid.db.ouverte then Raid.Msg("aucune soirée ouverte.") return false, "aucune soirée ouverte" end
	if not pour and not Raid.PeutMenerSoiree() then Raid.Msg("fermer la soirée : " .. Raid.QUI_MENE .. ".") return end
	local ml = not pour and Raid.ParLeMaitre()
	if ml then return Raid.DemanderAuMaitre and Raid.DemanderAuMaitre("fermer", ml) or false end
	-- un tour encore ouvert finirait après la fermeture (attribution annoncée, objet donné) : on attend sa fin
	local tours = Raid.ToursEnCours and Raid.ToursEnCours() or 0
	local aTrancher = 0
	for _, a in ipairs(Raid.attributions or {}) do if a.etat == "trancher" then aTrancher = aTrancher + 1 end end
	if tours == 0 and aTrancher > 0 then
		local raison = string.format("%d objet%s attend%s la décision des officiers (« Trancher… » dans le volet ou la fenêtre du butin)", aTrancher, aTrancher > 1 and "s" or "", aTrancher > 1 and "ent" or "")
		Raid.Msg("|cffff5555la soirée reste ouverte|r : " .. raison .. ".")
		return false, raison
	end
	if tours > 0 then
		local raison = string.format("%d tour%s encore en cours : attends la fin, ou clos-le%s (fenêtre du butin)", tours, tours > 1 and "s" or "", tours > 1 and "s" or "")
		Raid.Msg("|cffff5555la soirée reste ouverte|r : " .. raison .. ".")
		return false, raison
	end
	Raid.db.ouverte = nil
	if Raid.Deposer then Raid.Deposer() end
	Raid.Msg("soirée de guilde fermée" .. (pour and (" à la demande " .. Raid.De(pour)) or "") .. ". Le rapport part au site par le bridge à la déconnexion ; sans bridge, exporte-le (onglet Raids).")
	if Raid.DiffuserSoiree then Raid.DiffuserSoiree() end
	if Opus.Rafraichir then Opus.Rafraichir() end
	return true
end

-- fermer la soirée se confirme, d'où qu'on la ferme (pupitre, onglet Raids) : un clic de travers ne doit pas l'arrêter
-- en plein raid. /opus raid fermer, tapé exprès, ferme sans demander.
-- (on ajoute une entrée à la table du jeu ; jamais « StaticPopupDialogs = … » : réécrire la variable du jeu la
-- contamine, et Échap se fait alors bloquer SpellStopCasting en refermant les fenêtres)
StaticPopupDialogs.OPUS_FERMER_SOIREE = {
	text = "Fermer la soirée de guilde ?\nLe butin ne suivra plus les règles d'Opus.%s",
	button1 = YES or "Oui", button2 = NO or "Non",
	OnAccept = function ()
		Raid.FermerSoiree()
		if Opus.Pupitre then Opus.Pupitre.Rafraichir() end
	end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function Raid.DemanderFermeture ()
	if not Raid.db.ouverte and Raid.db.suivi then Raid.ArreterSuivi() return end
	if not Raid.db.ouverte then Raid.Msg("aucune soirée ouverte.") return end
	if not Raid.PeutMenerSoiree() then Raid.Msg("fermer la soirée : " .. Raid.QUI_MENE .. ".") return end
	-- ce qui reste en plan : des objets attribués pas encore remis
	-- (avec un autre maître du butin, les tours et les remises sont chez lui : c'est lui qui répondra)
	local tours = not Raid.ParLeMaitre() and Raid.ToursEnCours and Raid.ToursEnCours() or 0
	local aTrancher = false
	if not Raid.ParLeMaitre() then for _, a in ipairs(Raid.attributions or {}) do if a.etat == "trancher" then aTrancher = true end end end
	if tours > 0 or aTrancher then Raid.FermerSoiree() return end      -- refusé, avec la raison
	local reste = Raid.ARemettre and #Raid.ARemettre() or 0
	local avertir = reste > 0 and string.format("\n\n|cffff8800%d objet%s encore à remettre.|r", reste, reste > 1 and "s" or "") or ""
	StaticPopup_Show("OPUS_FERMER_SOIREE", avertir)
end

Opus.Ecoute("GROUP_ROSTER_UPDATE", Verifier)

-- L'ancien addon OpusRaid, s'il est encore activé : il mène le butin à sa façon (ses fenêtres, « [Opus Raid] », ses
-- durées) en même temps qu'Opus, et les deux se répondent. Dit à la connexion (plus bas) et au diagnostic.
function Raid.AncienActif ()
	local charge = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return charge and charge("OpusRaid") and true or false
end
Raid.AVERTI_ANCIEN = "|cffff5555l'ancien addon OpusRaid est encore activé sur ce personnage : il mène le butin à la place d'Opus (fenêtre « Opus Raid : butin », annonces « [Opus Raid] », durées fixes). Désactive-le dans la liste des addons, ou supprime son dossier AddOns/OpusRaid, puis relance le jeu.|r"

-- Les annonces au raid : courtes par défaut (l'objet, le proposé ou le gagnant, la commande à taper), les infos sont
-- dans les fenêtres ; détaillées sur demande (scores, candidats suivants, quorum, déroulé du vote). Réglages, « Butin ».
function Raid.Detaillees () return Raid.db and Raid.db.reglages.annonces == "detaillees" or false end

------------------------------------------------------------------------
-- données
------------------------------------------------------------------------

Opus.Ecoute("ADDON_LOADED", function (nom)
	if nom ~= ADDON then return end
	-- Opus.lua a déjà préparé OpusDB (il est chargé avant)
	OpusDB.raid = OpusDB.raid or {}
	Defauts(OpusDB.raid, DEFAUTS)
	Raid.db = OpusDB.raid
end)

-- L'ancien addon encore activé : ses données (OpusRaidDB, dans son propre fichier, que seul lui charge) sont reprises
-- si Opus n'a encore ni instantané ni soirée ; puis on demande de le désactiver, sans quoi les deux réagiraient aux
-- mêmes messages.
Opus.Ecoute("PLAYER_LOGIN", function ()
	local charge = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)
	if not (charge and charge("OpusRaid")) then return end
	local ancien = type(OpusRaidDB) == "table" and OpusRaidDB or nil
	if ancien and not Raid.db.instantane and not Raid.db.soiree then
		Raid.db.instantane, Raid.db.soiree = ancien.instantane, ancien.soiree
		if type(ancien.droits) == "table" then Raid.db.droits = ancien.droits end
		if type(ancien.reglages) == "table" then
			for k, v in pairs(ancien.reglages) do if Raid.db.reglages[k] == nil then Raid.db.reglages[k] = v end end
		end
		Raid.Msg("données d'Opus Raid reprises (instantané, soirée, droits).")
	end
	Raid.Msg(Raid.AVERTI_ANCIEN)
end)

------------------------------------------------------------------------
-- commandes : /opus raid … (et /opusraid, /oraid)
------------------------------------------------------------------------

Raid.commandes = {}

local function Aide ()
	Raid.Msg("commandes du raid :")
	for _, c in ipairs(Raid.commandes) do
		DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/opus raid " .. c.usage .. "|r — " .. c.aide)
	end
end

function Raid.Commande (mot, usage, aide, f)
	table.insert(Raid.commandes, { mot = mot, usage = usage, aide = aide, f = f })
end

local function Executer (texte)
	local mot, reste = (texte or ""):match("^%s*(%S*)%s*(.-)%s*$")
	mot = (mot or ""):lower()
	if mot == "" and Opus.Fenetre then Opus.Fenetre(true) if Opus.Afficher then Opus.Afficher("raids") end return end
	if mot == "objections" then mot = "soir" end       -- l'ancien nom
	for _, c in ipairs(Raid.commandes) do
		if c.mot == mot then c.f(reste) return end
	end
	Aide()
end
Raid.Executer = Executer

Opus.Commande("raid", "raid [commande]", "le butin de raid : l'onglet Raids, ou une commande (/opus raid aide)", Executer)
SLASH_OPUSRAID1 = "/opusraid"
SLASH_OPUSRAID2 = "/oraid"
SlashCmdList["OPUSRAID"] = Executer

Raid.Commande("aide", "aide", "cette liste", Aide)
Raid.Commande("suivre", "suivre", "suivre une soirée où Opus ne mène pas le butin (alliance) : note ce que la guilde reçoit, sans rien annoncer", function () Raid.Suivre() end)
Raid.Commande("ouvrir", "ouvrir", "ouvrir la soirée de guilde (en raid, si assez du raid est de la guilde)", function () Raid.OuvrirSoiree() end)
Raid.Commande("fermer", "fermer", "fermer la soirée de guilde", function () Raid.FermerSoiree() end)

-- /opus raid seuil <pourcentage> : la part du raid qui doit être de la guilde
Raid.Commande("seuil", "seuil [pourcentage]", "la part du raid qui doit être de la guilde pour ouvrir une soirée (80 par défaut)", function (texte)
	local n = tonumber(texte)
	if n then
		if not Raid.EstOfficier() then Raid.Msg("le seuil se règle par le chef et les officiers.") return end
		if n < 50 or n > 100 then Raid.Msg("entre 50 et 100.") return end
		Raid.db.reglages.seuilGuilde = n / 100
		Verifier()
	end
	Raid.Msg(string.format("une soirée de guilde demande %d %% du raid dans la guilde.", Seuil() * 100))
end)

-- /opus raid droits : la liste ; /opus raid droits <qui> on|off : un réglage. Réglé sur ce client seulement.
local function Droits (texte)
	local qui, valeur = (texte or ""):lower():match("^(%S*)%s*(%S*)$")
	local d = Raid.db.droits
	if qui ~= "" then
		local t
		for _, x in ipairs(Raid.titres) do if x[1] == qui then t = x end end
		if not t or (valeur ~= "on" and valeur ~= "off") then
			Raid.Msg("usage : /opus raid droits <officiers|ml|chef|assistants|tous> <on|off>")
			return
		end
		d[qui] = valeur == "on"
	end
	Raid.Msg("qui gère le butin sur ce client (vert = toi, maintenant) :")
	for _, t in ipairs(Raid.titres) do
		local ok, oui = pcall(t[3])
		local etat = d[t[1]] and "|cff40ff40on|r" or "|cff808080off|r"
		local moi = d[t[1]] and ok and oui and " |cff40ff40← toi|r" or ""
		DEFAULT_CHAT_FRAME:AddMessage(string.format("  %s %s — %s%s", t[1], etat, t[2], moi))
	end
end
Raid.Commande("droits", "droits [qui on|off]", "qui peut importer et gérer le butin : officiers, ml, chef, assistants, tous", Droits)
