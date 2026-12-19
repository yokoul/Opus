-- PageRaids.lua : l'onglet « Raids », en quatre vues.
--   Ce soir     la soirée de guilde (l'ouvrir, la fermer, son état), l'instantané du site, les annonces du soir et le
--               rapport à rendre au site ;
--   Ma liste    mes listes de souhaits (rangs, objets déjà reçus), mes compteurs et ma place au Suicide King ;
--   Historique  les soirées validées des paliers en cours et ce que chaque objet est devenu ;
--   Soirées menées  toutes les soirées gardées par l'addon de ce compte (Raid.Soirees), la plus récente en premier :
--               chaque objet, à qui, par quelle voie, sa remise ; et le rapport de n'importe laquelle, à exporter.
-- Ma liste et l'historique viennent du site, par le bridge (OpusBridgeFeed.raids, écrit à la connexion) ; à défaut,
-- ma liste est lue dans l'instantané importé. Les fenêtres du raid (butin, attributions, décision) restent à part :
-- elles surgissent en pleine soirée.
local _, Opus = ...
local Raid = Opus.Raid

local MAX_ANNONCES = 8              -- annonces montrées ici ; /opus raid soir pour toutes
local VUE_MAX = 480                 -- hauteur visible de Ma liste et de l'historique ; au-delà, la molette
local JOURS = { "dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam." }
local QUALITES = { poor = 0, common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5 }

local vue = "soir"
local VUES = { { "soir", "Ce soir" }, { "liste", "Ma liste" }, { "historique", "Historique" }, { "menees", "Soirées menées" } }
local defile = 0

local function Pluriel (n, mot) return n .. " " .. mot .. (n > 1 and "s" or "") end
local function Jour (t) local d = date("*t", t) return ("%s %d/%d"):format(JOURS[d.wday], d.day, d.month) end

------------------------------------------------------------------------
-- le flux du site (bridge)
------------------------------------------------------------------------

-- (Raid.Flux, le bloc raids écrit par le bridge, est dans Raid.lua avec le raid de la soirée)

-- le lien d'un objet du flux : celui du jeu s'il est en cache, sinon son nom à la couleur de sa qualité
local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function Lien (o)
	local _, lien = Info(o.id)
	if lien then return lien end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, o.id) end
	local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[QUALITES[o.qualite or ""] or 1]
	local nom = "[" .. ((o.nom and o.nom ~= "") and o.nom or ("objet " .. o.id)) .. "]"
	return q and (q.hex .. nom .. "|r") or nom
end

-- sans bloc raids : le bridge manque, ou il est d'une version qui ne l'écrit pas encore
local function SansFlux (quoi)
	if type(OpusBridgeFeed) == "table" then
		return Opus.Gris(quoi .. " arrive" .. (quoi:find(" et ") and "nt" or "") .. " avec la dernière version du bridge : il se met à jour tout seul, puis reconnecte-toi.")
	end
	return Opus.Gris(quoi .. " arrive" .. (quoi:find(" et ") and "nt" or "") .. " ici avec le bridge : installe-le depuis opus-guild.eu/bridge (une ligne à coller), puis reconnecte-toi.")
end

local function Moi (nom) return nom and Raid.MonNom() and nom:lower() == Raid.MonNom():lower() end

local function Dernier (n)
	n = tonumber(n) or -1
	if n < 0 then return "jamais servi" end
	if n == 0 then return "servi à sa dernière soirée" end
	return "servi il y a " .. Pluriel(n, "soirée")
end

------------------------------------------------------------------------
-- Ma liste
------------------------------------------------------------------------

-- Ma liste avec le bridge : un bloc par perso (le perso joué d'abord), comme sur la planche. Son nom, le statut et le
-- rôle de sa liste en pastilles, ce qu'il a reçu ; quatre tuiles (soirées, prios perdues, dernier loot, Suicide King) ;
-- ses objets, avec leur rang, leur icône et « reçu le … ». Sans bridge, le texte de l'instantané (plus bas).
local function DernierCourt (n)
	n = tonumber(n) or -1
	if n < 0 then return "jamais" end
	if n == 0 then return "dernière soirée" end
	return "il y a " .. n
end

local function BlocListe (cadre, k)
	cadre.blocs = cadre.blocs or {}
	if cadre.blocs[k] then return cadre.blocs[k] end
	local x, largeur = cadre.contenu, cadre.largeur - 24
	local b = CreateFrame("Frame", nil, x)
	b:SetWidth(largeur)
	b.palier = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	b.palier:SetPoint("TOPLEFT", 0, 0)
	b.nom = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.statut = Raid.Pastille(b)
	b.role = Raid.Pastille(b)
	b.recus = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	b.tuiles = {}
	local lt = math.floor((largeur - 18) / 4)
	for i = 1, 4 do b.tuiles[i] = Raid.Tuile(b, lt) end
	b.objets = {}
	cadre.blocs[k] = b
	return b
end

local function ObjetListe (b, i)
	if b.objets[i] then return b.objets[i] end
	local l = CreateFrame("Frame", nil, b)
	l:SetSize(b:GetWidth(), 20)
	l.rang = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	l.rang:SetPoint("LEFT", 0, 0) l.rang:SetWidth(18) l.rang:SetJustifyH("CENTER")
	l.icone = Raid.Icone(l, 16)
	l.icone:SetPoint("LEFT", 24, 0)
	l.lien = CreateFrame("Button", nil, l)
	l.lien:SetSize(360, 18) l.lien:SetPoint("LEFT", 46, 0)
	l.lien.texte = l.lien:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l.lien.texte:SetPoint("LEFT") l.lien.texte:SetJustifyH("LEFT") l.lien.texte:SetWordWrap(false)
	l.lien:SetScript("OnEnter", function (self) Raid.Infobulle(self, self.lienObjet, self.id) end)
	l.lien:SetScript("OnLeave", GameTooltip_Hide)
	l.etat = Raid.Pastille(l)
	l.etat:SetPoint("RIGHT", 0, 0)
	l.attente = l:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	l.attente:SetPoint("RIGHT", 0, 0)
	b.objets[i] = l
	return l
end

-- dessine les blocs ; rend la hauteur occupée, ou nil s'il n'y a rien à montrer
local function BlocsListe (cadre, flux)
	for _, b in ipairs(cadre.blocs or {}) do b:Hide() end
	local k, y = 0, -4
	for _, p in ipairs(flux.paliers) do
		local listes = {}
		for _, l in ipairs(type(p.listes) == "table" and p.listes or {}) do
			if Moi(l.perso) then table.insert(listes, 1, l) else listes[#listes + 1] = l end
		end
		for j, l in ipairs(listes) do
			k = k + 1
			local b = BlocListe(cadre, k)
			local h = 0
			b.palier:SetShown(j == 1)
			if j == 1 then b.palier:SetText(p.code .. " · " .. (p.nom or "")) h = 24 end
			b.nom:ClearAllPoints() b.nom:SetPoint("TOPLEFT", 0, -h)
			b.nom:SetText(l.perso)
			b.statut:ClearAllPoints() b.statut:SetPoint("LEFT", b.nom, "RIGHT", 8, 0)
			Raid.PoserPastille(b.statut, l.statut or "?", (l.statut or ""):find("valid") and "fait" or "neutre")
			b.role:ClearAllPoints() b.role:SetPoint("LEFT", b.statut, "RIGHT", 4, 0)
			Raid.PoserPastille(b.role, (l.role and l.role ~= "") and l.role or nil, "neutre")
			local recus = 0
			for _, o in ipairs(l.objets or {}) do if o.recu then recus = recus + 1 end end
			b.recus:ClearAllPoints() b.recus:SetPoint("TOPRIGHT", 0, -h - 2)
			b.recus:SetText(recus .. " sur " .. #(l.objets or {}) .. " reçu" .. (recus > 1 and "s" or ""))
			h = h + 22
			local sk = tonumber(l.sk) or 0
			local valeurs = {
				{ tostring(tonumber(l.presences) or 0), "soirées" }, { tostring(tonumber(l.perdues) or 0), "prios perdues" },
				{ DernierCourt(l.dernier), "dernier loot" }, { sk > 0 and (sk .. " / " .. (l.skTotal or "?")) or "—", "Suicide King" },
			}
			for i, t in ipairs(b.tuiles) do
				t:ClearAllPoints() t:SetPoint("TOPLEFT", (i - 1) * (t:GetWidth() + 6), -h)
				t:Poser(valeurs[i][1], valeurs[i][2])
			end
			h = h + 40
			for _, o in ipairs(b.objets) do o:Hide() end
			for i, o in ipairs(l.objets or {}) do
				local r = ObjetListe(b, i)
				r:ClearAllPoints() r:SetPoint("TOPLEFT", 0, -h)
				r.rang:SetText(o.rang)
				Raid.PoserIcone(r.icone, o.id, nil)
				local lien = Lien(o)
				r.lien.lienObjet, r.lien.id = lien, o.id
				r.lien.texte:SetText((lien:gsub("%[(.-)%]", "%1")))
				if o.recu then Raid.PoserPastille(r.etat, "reçu le " .. Jour(o.recu), "fait") r.attente:SetText("")
				else r.etat:Hide() r.attente:SetText("en attente") end
				r:Show()
				h = h + 20
			end
			b:ClearAllPoints() b:SetPoint("TOPLEFT", 8, y)
			b:SetHeight(h)
			b:Show()
			y = y - h - 16
		end
	end
	if k == 0 then return nil end
	return -y
end

-- le texte de la vue : mes listes, celle du perso joué d'abord
local function TexteListe ()
	local flux = Raid.Flux()
	local lignes = {}
	local function L (t) lignes[#lignes + 1] = t or " " end
	if flux then
		for _, p in ipairs(flux.paliers) do
			local listes = {}
			for _, l in ipairs(type(p.listes) == "table" and p.listes or {}) do
				if Moi(l.perso) then table.insert(listes, 1, l) else listes[#listes + 1] = l end
			end
			if #listes > 0 then
				L(Opus.Normal(p.code .. " · " .. (p.nom or "")))
				for _, l in ipairs(listes) do
					local recus = 0
					for _, o in ipairs(l.objets or {}) do if o.recu then recus = recus + 1 end end
					L(Opus.Blanc(l.perso) .. Opus.Gris(" · liste " .. (l.statut or "?") .. (l.role and l.role ~= "" and (", " .. l.role) or "")
						.. " · " .. #(l.objets or {}) .. " objets, " .. recus .. " reçu" .. (recus > 1 and "s" or "")))
					L(Opus.Gris(("%s · %s · %s · Suicide King : %s"):format(Pluriel(tonumber(l.presences) or 0, "soirée"),
						Pluriel(tonumber(l.perdues) or 0, "prio perdue"), Dernier(l.dernier),
						(tonumber(l.sk) or 0) > 0 and (l.sk .. (l.sk == 1 and "er" or "e") .. " sur " .. l.skTotal) or "pas encore dans la liste")))
					for _, o in ipairs(l.objets or {}) do
						L("   " .. Opus.Normal(o.rang .. ".") .. " " .. Lien(o) .. (o.recu and Opus.Vert("  reçu le " .. Jour(o.recu)) or ""))
					end
					L()
				end
			end
		end
		if #lignes == 0 then L(Opus.Gris("Pas de liste sur le site pour les raids en cours. Les listes se font sur opus-guild.eu, page Raids.")) end
		return table.concat(lignes, "\n")
	end
	-- sans bridge : ce que dit l'instantané importé (le maître du butin et son second)
	local i, moi = Raid.db.instantane, Raid.MonNom()
	if i and i.joueurs[moi] then
		local souhaits = {}
		for id, candidats in pairs(i.souhaits) do
			for _, c in ipairs(candidats) do if c.nom == moi then souhaits[#souhaits + 1] = { id = id, rang = c.rang } end end
		end
		table.sort(souhaits, function (a, b) return a.rang < b.rang end)
		L(Opus.Normal(i.tier ~= "" and i.tier or "Raid") .. Opus.Gris(" · d'après l'instantané importé"))
		for _, s in ipairs(souhaits) do L("   " .. Opus.Normal(s.rang .. ".") .. " " .. Raid.LienDe(s.id)) end
		local sk = (Raid.db.soiree and Raid.db.soiree.sk) or i.sk or {}
		for k, nom in ipairs(sk) do if nom == moi then L(Opus.Gris("Suicide King : rang " .. k .. " sur " .. #sk)) end end
		L()
	end
	L(SansFlux("Ta liste, tes soirées et l'historique des attributions"))
	return table.concat(lignes, "\n")
end

------------------------------------------------------------------------
-- pour les onglets du volet (Volet.lua) : ma liste et le butin du soir, en lignes courtes
------------------------------------------------------------------------

-- ce soir : chaque objet attribué ou en cours, d'après les annonces reçues et, chez le maître du butin, ses attributions
-- { id, lien, qui, etat }, dans l'ordre des annonces ; un objet vu des deux côtés ne compte qu'une fois
function Raid.ButinDuSoir ()
	local liste, vus = {}, {}
	local function Ajouter (a)
		local cle = (a.ml or "") .. ":" .. (a.n or "") .. ":" .. (a.id or "")
		if not a.id or vus[cle] then return end
		vus[cle] = true
		liste[#liste + 1] = { n = a.n, id = a.id, lien = a.lien or Raid.LienDe(a.id), qui = a.attributaire, etat = a.etat, a = a.a, recue = a.recue }
	end
	-- a : sa propre attribution (maître du butin, tout le détail) ; recue : l'annonce reçue d'un autre
	local moi = Raid.MonNom()
	for _, a in ipairs(Raid.attributions or {}) do Ajouter({ ml = moi, n = a.n, id = a.id, lien = a.lien, attributaire = a.attributaire, etat = a.etat, a = a }) end
	for _, a in ipairs(Raid.annonces or {}) do Ajouter({ ml = a.ml, n = a.n, id = a.id, lien = a.lien, attributaire = a.attributaire, etat = a.etat, recue = a }) end
	return liste
end

-- à qui un objet est allé ce soir, ou nil
local function TombeCeSoir (id)
	for _, a in ipairs(Raid.ButinDuSoir()) do
		if a.id == id and (a.etat == "attribue" or a.etat == "de" or a.etat == "banque") then return a.qui or "la guilde", a.etat end
	end
end

-- ma liste : celle du perso joué (le site, par le bridge ; à défaut l'instantané importé). Rend le titre, les objets
-- { id, lien, rang, recu (date), tombe (à qui ce soir) }, et une note quand il n'y a rien à montrer
function Raid.MaListeDuSoir ()
	local flux = Raid.Flux()
	if flux then
		local trouvee, autre
		for _, p in ipairs(flux.paliers) do
			for _, l in ipairs(type(p.listes) == "table" and p.listes or {}) do
				if Moi(l.perso) then trouvee = trouvee or { p = p, l = l } else autre = autre or { p = p, l = l } end
			end
		end
		local x = trouvee or autre
		if not x then return nil, {}, "Pas de liste sur le site pour les raids en cours. Les listes se font sur opus-guild.eu, page Raids." end
		local objets = {}
		for _, o in ipairs(x.l.objets or {}) do
			objets[#objets + 1] = { id = o.id, lien = Lien(o), rang = o.rang, recu = o.recu, tombe = TombeCeSoir(o.id) }
		end
		local titre = (x.p.nom or x.p.code or "Raid") .. " · " .. (x.l.perso or "?")
		local note = not trouvee and ("Liste de " .. (x.l.perso or "?") .. " : aucune pour le perso joué.") or nil
		return titre, objets, note
	end
	local i, moi = Raid.db.instantane, Raid.MonNom()
	if i and i.souhaits then
		local objets = {}
		for id, candidats in pairs(i.souhaits) do
			for _, c in ipairs(candidats) do
				if c.nom == moi then objets[#objets + 1] = { id = id, lien = Raid.LienDe(id), rang = c.rang, tombe = TombeCeSoir(id) } end
			end
		end
		table.sort(objets, function (a, b) return a.rang < b.rang end)
		if #objets > 0 then return ((i.tier ~= "" and i.tier) or "Raid") .. " · d'après l'instantané", objets end
	end
	return nil, {}, "Ta liste arrive ici avec le bridge (opus-guild.eu/bridge) : installe-le, puis reconnecte-toi."
end

------------------------------------------------------------------------
-- Historique
------------------------------------------------------------------------

local function TexteHistorique ()
	local flux = Raid.Flux()
	if not flux then return SansFlux("L'historique des soirées") end
	local lignes = {}
	local function L (t) lignes[#lignes + 1] = t or " " end
	local moi = Raid.MonNom()
	for _, p in ipairs(flux.paliers) do
		local soirees = type(p.soirees) == "table" and p.soirees or {}
		if #soirees > 0 then
			L(Opus.Normal(p.code .. " · " .. (p.nom or "")) .. Opus.Gris(" · " .. Pluriel(#soirees, "soirée") .. " validée" .. (#soirees > 1 and "s" or "")))
			for _, s in ipairs(soirees) do
				local present = false
				for _, n in ipairs(s.presents or {}) do if Moi(n) then present = true end end
				L(Opus.Blanc(Jour(s.debut) .. date(" à %H:%M", s.debut)) .. Opus.Gris(" · " .. (s.ml or "?") .. " · " .. #(s.presents or {}) .. " présents")
					.. (present and Opus.Vert(" · tu y étais") or ""))
				local attributions = s.attributions or {}
				if #attributions == 0 then L(Opus.Gris("   aucun objet attribué")) end
				for _, a in ipairs(attributions) do
					local pour = (a.pour and a.pour ~= "") and (Moi(a.pour) and Opus.Vert(a.pour) or Opus.Blanc(a.pour)) or Opus.Gris("la guilde")
					L("   " .. Lien(a) .. "  " .. pour .. Opus.Gris(" · " .. (a.comment or "") .. (a.motif and (" : « " .. a.motif .. " »") or "")))
				end
				L()
			end
		end
	end
	if #lignes == 0 then return Opus.Gris("Aucune soirée validée pour les raids en cours.") end
	return table.concat(lignes, "\n")
end

------------------------------------------------------------------------
-- Ce soir
------------------------------------------------------------------------

-- l'état de la soirée de guilde, en une ligne (le bandeau de « Ce soir »)
local function EtatSoiree ()
	local o = Raid.db.ouverte
	local part, guilde, taille = Raid.PartGuilde()
	local compo = part and string.format(" · %d sur %d de la guilde", guilde, taille) or ""
	if not o and Raid.db.suivi then
		return Opus.Vert("Soirée suivie depuis " .. date("%H:%M", Raid.db.suivi.debut)) .. Opus.Gris(" · Opus ne mène pas le butin, il note ce que la guilde reçoit")
	end
	if not o then
		if not IsInGroup() then return "Soirée fermée" .. Opus.Gris(string.format(" · s'ouvre en raid, %d %% de la guilde", Raid.Seuil() * 100)) end
		if part and part < Raid.Seuil() then
			return Opus.Rouge("Pas un raid de guilde") .. Opus.Gris(compo .. string.format(" · il en faut %d %%", Raid.Seuil() * 100))
		end
		return "Raid de guilde" .. Opus.Gris(compo .. " · soirée pas encore ouverte, le butin ne bouge pas")
	end
	local actif, raison = Raid.Actif()
	if not actif then return Opus.Rouge("Soirée suspendue") .. Opus.Gris(" · " .. ((raison or ""):gsub("^soirée suspendue : ", ""))) end
	return Opus.Vert("Soirée ouverte à " .. date("%H:%M", o.debut)) .. Opus.Gris(" par " .. (o.par or "?") .. compo)
end

-- l'instantané que le bridge a apporté pour le raid de la soirée ouverte (Raid.lua) ; à défaut le premier du flux
local InstantaneDuFlux = Raid.InstantaneDuFlux

local function Chrono (a)
	local reste = math.max(0, math.floor((a.fin or 0) - GetTime()))
	return string.format("%d:%02d", math.floor(reste / 60), reste % 60)
end

-- Une annonce du soir : sa pastille (texte, sens, comme dans la fenêtre du butin), à qui, et par quelle voie.
local function EtatDuSoir (a)
	local dest = a.attributaire and a.attributaire ~= "" and a.attributaire or nil
	-- (hors butin : donné directement par le maître du butin, Raid.DonnerDirect ; avant « décision », qu'il porte aussi)
	local voie = a.divers and "hors butin" or a.decision and "décision des officiers" or a.interesses and "Suicide King" or (a.objecteurs and #a.objecteurs > 0) and "vote"
		or a.etat == "de" and "désenchantement" or a.etat == "banque" and "personne" or "liste"
	if a.etat == "delai" then return "objections " .. Chrono(a), "cours", a.propose and ("proposé : " .. a.propose) or "", "liste" end
	if a.etat == "vote" then return "vote " .. Chrono(a), "cours", a.propose and ("proposé : " .. a.propose) or "", "vote" end
	if a.etat == "sk" then return "Suicide King " .. Chrono(a), "cours", "", "Suicide King" end
	if a.etat == "trancher" then return "à trancher", "afaire", "", "vote" end
	if a.etat == "banque" then return "banque", "neutre", Opus.Gris("banque"), voie end
	if a.remis then return "remis", "fait", dest or "?", voie end
	return "à remettre", "afaire", dest or "?", voie
end

local function LigneSoir (cadre, k)
	if cadre.lignesSoir[k] then return cadre.lignesSoir[k] end
	local l = CreateFrame("Frame", nil, cadre)
	l:SetSize(cadre.largeur - 20, 20)
	l.num = l:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	l.num:SetPoint("LEFT", 0, 0) l.num:SetWidth(22) l.num:SetJustifyH("RIGHT")
	l.icone = Raid.Icone(l, 16)
	l.icone:SetPoint("LEFT", 28, 0)
	l.objet = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l.objet:SetPoint("LEFT", 50, 0) l.objet:SetWidth(200) l.objet:SetJustifyH("LEFT") l.objet:SetWordWrap(false)
	l.a = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l.a:SetPoint("LEFT", 256, 0) l.a:SetWidth(150) l.a:SetJustifyH("LEFT") l.a:SetWordWrap(false)
	l.voie = l:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	l.voie:SetPoint("LEFT", 412, 0) l.voie:SetWidth(130) l.voie:SetJustifyH("LEFT") l.voie:SetWordWrap(false)
	l.etat = Raid.Pastille(l)
	l.etat:SetPoint("LEFT", 548, 0)
	l.filet = l:CreateTexture(nil, "BACKGROUND")
	l.filet:SetHeight(1) l.filet:SetPoint("TOPLEFT") l.filet:SetPoint("TOPRIGHT") l.filet:SetColorTexture(1, 1, 1, 0.04)
	cadre.lignesSoir[k] = l
	return l
end

local function RafraichirSoir (cadre)
	local i, gere = Raid.db.instantane, Raid.PeutGerer()
	local o = Raid.db.ouverte

	-- le bandeau : la soirée, d'un coup d'œil
	local actif = o and Raid.Actif()
	cadre.temoin:SetColorTexture(o and (actif and 0.25 or 1) or 0.35, o and (actif and 1 or 0.35) or 0.33, o and (actif and 0.25 or 0.35) or 0.29)
	cadre.soiree:SetText(EtatSoiree())
	-- les gestes de la soirée (ouvrir, fermer, suivre, les rôles) sont au pupitre ; ici on lit
	local mene = Raid.PeutMenerSoiree() or gere
	cadre.pupitre:SetEnabled(mene and Opus.Pupitre ~= nil)
	cadre.pupitre.raison = "Le pupitre : " .. Raid.QUI_MENE .. "."
	cadre.pupitre:SetGenre(mene and "prim" or "sec")
	local aRemettre = #Raid.ARemettre()
	cadre.butin:SetText(aRemettre > 0 and ("Volet · " .. aRemettre .. " à remettre") or "Volet du butin")

	-- L'instantané, sur deux lignes : le raid de la soirée (à défaut celui de l'instantané) et ce qui est importé ;
	-- puis ses listes : quand elles ont été calculées (i.date, pas l'heure de l'import), ce que le site en dit, et en
	-- rouge quand ce sont celles d'un autre raid que celui de la soirée (tout ce qui est en liste partirait en
	-- Suicide King). Qui l'a importé : au survol de « Détail ».
	local tier = i and (i.tier or "") ~= "" and i.tier or nil
	local codeSoiree = o and o.raid or nil
	local autre = tier ~= nil and codeSoiree ~= nil and tier:lower() ~= codeSoiree:lower()
	local raid = Raid.RaidDuFlux(codeSoiree or tier)
	local nomRaid = codeSoiree and Raid.NomDuRaid(codeSoiree, o.nomRaid) or tier and Raid.NomDuRaid(tier) or nil
	local comptes = Raid.TexteListes(raid)
	if comptes then comptes = raid.validees == 0 and Opus.Rouge(comptes) or Opus.Gris(comptes) end
	local vieux = Raid.FluxVieux()
	local lignes = {}
	if i then
		cadre.instantane:SetText(Opus.Blanc(nomRaid or "?") .. "  " .. Opus.Gris(string.format("%s · %s · %s",
			i.id, Pluriel(i.nJoueurs, "joueur"), Pluriel(i.nObjets, "objet"))))
		if autre then
			lignes[1] = Opus.Rouge("listes de " .. Raid.NomDuRaid(tier) .. ", pas du raid de la soirée : importe son instantané")
		else
			lignes[1] = Opus.Gris("listes calculées " .. Raid.TexteAge(i.date or i.importe) .. date(" (%d/%m %H:%M)", i.date or i.importe))
			if comptes then lignes[2] = comptes end
		end
	else
		cadre.instantane:SetText((codeSoiree and (Opus.Blanc(nomRaid) .. "  ") or "") .. Opus.Gris("Aucun instantané : importe-le du bridge, ou colle celui du site."))
		if comptes then lignes[1] = comptes end
	end
	-- (ouverte sans bridge, ou par une commande d'avant : les listes restent celles de l'instantané déjà importé)
	if o and not codeSoiree then table.insert(lignes, 1, Opus.Rouge("soirée ouverte sans raid choisi")) end
	if vieux then lignes[#lignes + 1] = "|cffff8800flux du site de plus de 15 min|r" end
	cadre.listes:SetText(table.concat(lignes, Opus.Gris(" · ")))
	-- recharger : montré quand le flux a vieilli, cliquable quand recharger ne casse rien (ni combat ni tour en cours) ;
	-- les deux lignes lui laissent la place
	cadre.recharger:SetShown(vieux)
	cadre.recharger:SetEnabled(Raid.RechargeUtile())
	cadre.recharger.raison = "Pas maintenant : en combat, ou un tour est en cours."
	for _, t in ipairs({ cadre.instantane, cadre.listes }) do t:SetWidth(cadre.largeur - (vieux and 392 or 300)) end
	cadre.importer:SetEnabled(gere)
	cadre.importer.raison = "L'import " .. Raid.QuiPeut() .. "."
	local texte = InstantaneDuFlux()
	local nouveau = gere and texte ~= nil and not (i and texte:find(i.id, 1, true))
	cadre.duBridge:SetEnabled(nouveau)
	cadre.duBridge:SetGenre(nouveau and "prim" or "sec")
	cadre.duBridge.raison = not texte and (codeSoiree and ("Le bridge n'a pas apporté d'instantané pour " .. nomRaid .. " (pas officier du butin, ou aucune liste validée pour ce raid).")
			or "Le bridge n'a pas apporté d'instantané (pas officier du butin, ou pas de raid ouvert).")
		or (i and texte:find(i.id, 1, true)) and "L'instantané du bridge est déjà importé." or ("L'import " .. Raid.QuiPeut() .. ".")
	cadre.detail:SetEnabled(i ~= nil)
	cadre.detail.raison = "Aucun instantané importé."

	-- le soir : un tableau, et son résumé dans le titre. Une seule liste pour tout le monde (Raid.ButinDuSoir, la même
	-- que l'onglet « Ce soir » du volet) : chez le maître du butin ses attributions, chez les autres ses annonces.
	local soir = Raid.ButinDuSoir()
	local total = #soir
	local debut = math.max(1, total - MAX_ANNONCES + 1)
	local remis, banque, enCours, aFaire, attribues = 0, 0, 0, 0, 0
	for _, l in ipairs(cadre.lignesSoir) do l:Hide() end
	local k = 0
	for n = 1, total do
		local e = soir[n]
		local etat, sens, qui, voie
		if e.a then
			etat, sens, qui, voie = EtatDuSoir(e.a)
		else
			-- une annonce reçue : ce que le maître du butin en a dit
			local a = e.recue
			etat, sens = "en cours", "cours"
			if a.etat == "attribue" then etat, sens = "attribué", "fait"
			elseif a.etat == "de" then etat, sens = "désenchanté", "neutre"
			elseif a.etat == "banque" then etat, sens = "banque", "neutre"
			elseif a.etat == "trancher" then etat, sens = "aux officiers", "afaire"
			elseif a.etat == "vote" then etat = "vote" elseif a.etat == "sk" then etat = "Suicide King" elseif a.etat == "delai" then etat = "délai d'objection" end
			qui = e.qui and e.qui ~= "" and e.qui or (a.propose and a.propose ~= "" and sens == "cours" and ("proposé : " .. a.propose)) or ""
			voie = a.avant == "vote" and "vote" or a.avant == "sk" and "Suicide King" or a.avant == "delai" and "liste" or ""
		end
		if e.a and sens == "fait" then remis = remis + 1 elseif not e.a and sens == "fait" then attribues = attribues + 1
		elseif e.etat == "banque" then banque = banque + 1
		elseif sens == "cours" then enCours = enCours + 1 elseif sens == "afaire" then aFaire = aFaire + 1 end
		if n >= debut then
			k = k + 1
			local l = LigneSoir(cadre, k)
			l.num:SetText(e.n or "")
			Raid.PoserIcone(l.icone, e.id, e.lien)
			l.objet:SetText(((Raid.LienAJour(e.lien, e.id) or ""):gsub("%[(.-)%]", "%1")))
			l.a:SetText(qui)
			l.voie:SetText(voie)
			Raid.PoserPastille(l.etat, etat, sens)
			l:ClearAllPoints() l:SetPoint("TOPLEFT", 12, cadre.yAnnonces - (k - 1) * 20)
			l:Show()
		end
	end
	local resume = {}
	if total > 0 then resume[1] = Pluriel(total, "objet") end
	if enCours > 0 then resume[#resume + 1] = enCours .. " en cours" end
	if aFaire > 0 then resume[#resume + 1] = "|cffffcc33" .. aFaire .. " à faire|r" end
	if attribues > 0 then resume[#resume + 1] = attribues .. " attribué" .. (attribues > 1 and "s" or "") end
	if remis > 0 then resume[#resume + 1] = remis .. " remis" end
	if banque > 0 then resume[#resume + 1] = banque .. " à la banque" end
	cadre.resumeSoir:SetText(#resume > 0 and table.concat(resume, " · ") or "")
	cadre.vide:SetShown(k == 0)
	cadre.plusTot:SetShown(total > MAX_ANNONCES)
	cadre.plusTot:SetText(Opus.Gris(string.format("… et %d plus tôt (/opus raid soir)", total - MAX_ANNONCES)))
	local y = cadre.yAnnonces - math.max(1, k) * 20 - (total > MAX_ANNONCES and 16 or 0) - 14
	cadre.plusTot:SetPoint("TOPLEFT", 16, cadre.yAnnonces - k * 20 - 2)

	-- le rapport, en une ligne
	local s = Raid.db.soiree
	local n = s and #s.evenements or 0
	-- où il en est, d'après ce que le site dit avoir reçu (Raid.EtatRapport) ; un essai et une soirée hors guilde ne
	-- partent pas tout seuls
	local etatRapport, sensRapport = Raid.EtatRapport()
	if etatRapport then
		etatRapport = sensRapport == "fait" and Opus.Vert(etatRapport) or sensRapport == "afaire" and ("|cffffcc33" .. etatRapport .. "|r") or Opus.Gris(etatRapport)
	elseif n > 0 then
		etatRapport = Opus.Gris(tostring(s.instantane or ""):match("^essai") and "essai : ne part pas au site"
			or "soirée hors guilde : ne part pas toute seule au site (« Exporter » pour le coller)")
	end
	cadre.rapport:SetText(n > 0 and (Opus.Blanc(Pluriel(n, "événement")) .. Opus.Gris(" · soirée du " .. date("%d/%m %H:%M", s.debut) .. " · ") .. etatRapport)
		or Opus.Gris("Rien à rendre au site pour l'instant."))
	cadre.exporter:SetEnabled(n > 0)
	cadre.exporter.raison = "Rien à exporter : aucun événement noté ce soir."
	cadre.titreRapport:SetPoint("TOPLEFT", 4, y)
	cadre.rapport:SetPoint("TOPLEFT", 16, y - 26)
	cadre.exporter:SetPoint("TOPRIGHT", -8, y - 20)
	return -y + 60
end

local function ConstruireSoir (cadre, largeur)
	cadre.largeur = largeur
	local function Section (texte, y)
		local s = cadre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		s:SetPoint("TOPLEFT", 4, y) s:SetText(texte)
		return s
	end
	local function Texte (y, l)
		local t = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t:SetPoint("TOPLEFT", 16, y) t:SetWidth(l or (largeur - 170)) t:SetJustifyH("LEFT") t:SetWordWrap(false)
		return t
	end
	local function Bulle (b, titre, texte)
		b.bulle = function (self)
			Raid.Ancrer(self)
			GameTooltip:AddLine(titre, 1, 1, 1)
			if not self:IsEnabled() and self.raison then GameTooltip:AddLine(self.raison, 1, 0.82, 0, true) end
			GameTooltip:AddLine(type(texte) == "function" and texte() or texte, nil, nil, nil, true)
			GameTooltip:Show()
		end
	end

	-- le bandeau de la soirée : un témoin, l'état, les actions
	cadre.bandeau = CreateFrame("Frame", nil, cadre, "BackdropTemplate")
	cadre.bandeau:SetPoint("TOPLEFT", 4, -4) cadre.bandeau:SetPoint("TOPRIGHT", -4, -4) cadre.bandeau:SetHeight(36)
	cadre.bandeau:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	cadre.bandeau:SetBackdropBorderColor(1, 1, 1, 0.08)
	cadre.temoin = cadre.bandeau:CreateTexture(nil, "ARTWORK")
	cadre.temoin:SetSize(8, 8) cadre.temoin:SetPoint("LEFT", 12, 0)
	cadre.soiree = cadre.bandeau:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.soiree:SetPoint("LEFT", 28, 0) cadre.soiree:SetWidth(largeur - 360) cadre.soiree:SetJustifyH("LEFT") cadre.soiree:SetWordWrap(false)
	cadre.pupitre = Raid.Bouton(cadre.bandeau, "Pupitre de la soirée", 150, function () if Opus.Pupitre then Opus.Pupitre.Ouvrir() end end, "prim")
	cadre.pupitre:SetPoint("RIGHT", cadre.bandeau, "RIGHT", -8, 0)
	Bulle(cadre.pupitre, "Le pupitre de la soirée", "Pour qui mène le butin : ouvrir et fermer la soirée de guilde, suivre un raid d'alliance, les rôles (désenchanteur, banque), le rapport. Un petit cadre qui reste à l'écran pendant le raid.")
	cadre.butin = Raid.Bouton(cadre.bandeau, "Volet du butin", 170, function () if Opus.Volet then Opus.Volet.Ouvrir(true) end end, "sec")
	cadre.butin:SetPoint("RIGHT", cadre.pupitre, "LEFT", -6, 0)
	Bulle(cadre.butin, "Le volet du butin", "Les objets en cours, ta liste, ce qui est parti ce soir. Il s'ouvre aussi par sa languette, au bord gauche de l'écran.")

	Section("Instantané", -54)
	cadre.instantane = Texte(-76, largeur - 300)
	cadre.listes = Texte(-92, largeur - 300)
	cadre.importer = Raid.Bouton(cadre, "Coller…", 76, function () Raid.OuvrirImport() end, "sec")
	cadre.importer:SetPoint("TOPRIGHT", -8, -72)
	Bulle(cadre.importer, "Coller l'instantané", "La chaîne « OLS1:I: » de la page Raids du site, avant la soirée.")
	cadre.duBridge = Raid.Bouton(cadre, "Du bridge", 86, function ()
		local texte = InstantaneDuFlux()
		if texte and Raid.ImporterInstantane(texte) then Opus.Rafraichir() end
	end, "sec")
	cadre.duBridge:SetPoint("RIGHT", cadre.importer, "LEFT", -6, 0)
	Bulle(cadre.duBridge, "Importer depuis le bridge", "L'instantané du raid de la soirée (ou, sans soirée, du premier raid du site), apporté par le bridge au chargement de l'interface (un rapport validé ou une liste validée depuis demande un rechargement, le bridge allumé).")
	cadre.detail = Raid.Bouton(cadre, "Détail", 66, function () Raid.Executer("etat") end, "sec")
	cadre.detail:SetPoint("RIGHT", cadre.duBridge, "LEFT", -6, 0)
	-- recharger l'interface, confirmé : le seul moyen de relire le flux du bridge (montré quand il a vieilli)
	cadre.recharger = Raid.Bouton(cadre, "Recharger", 86, function () Raid.ProposerRechargement() end, "prim")
	cadre.recharger:SetPoint("RIGHT", cadre.detail, "LEFT", -6, 0)
	Bulle(cadre.recharger, "Recharger l'interface", "Le flux du site a plus de 15 minutes : le bridge le rafraîchit toutes les 2 minutes, mais le jeu ne le relit qu'au rechargement de l'interface.")
	cadre.recharger:Hide()
	Bulle(cadre.detail, "Détail de l'instantané", function ()
		local i = Raid.db.instantane
		return i and string.format("%s, raid %s : %s, %s. Importé le %s par %s. Le détail complet part dans la discussion.", i.id, i.tier ~= "" and i.tier or "?",
			Pluriel(i.nJoueurs, "joueur"), Pluriel(i.nObjets, "objet"), date("%d/%m à %H:%M", i.importe or i.date), i.par or "?") or ""
	end)

	Section("Ce soir", -112)
	cadre.resumeSoir = cadre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	cadre.resumeSoir:SetPoint("TOPLEFT", 70, -114)
	-- les en-têtes du tableau
	for _, t in ipairs({ { "#", 12, 22, "RIGHT" }, { "objet", 62 }, { "à", 268 }, { "par", 424 }, { "état", 560 } }) do
		local e = cadre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		e:SetPoint("TOPLEFT", t[2], -134) e:SetText(t[1])
		if t[3] then e:SetWidth(t[3]) e:SetJustifyH(t[4]) end
	end
	cadre.yAnnonces = -150
	cadre.lignesSoir = {}
	cadre.vide = Texte(cadre.yAnnonces - 2, largeur - 20)
	cadre.vide:SetText(Opus.Gris("Aucune annonce ce soir. Les soirées passées : « Historique » pour celles validées sur le site, « Soirées menées » pour toutes celles de ce compte."))
	cadre.plusTot = Texte(0, largeur - 20)

	cadre.titreRapport = Section("Rapport", -260)
	cadre.rapport = Texte(-286, largeur - 140)
	cadre.exporter = Raid.Bouton(cadre, "Exporter…", 90, function () Raid.Exporter() end, "sec")
	cadre.exporter:SetPoint("TOPRIGHT", -8, -280)
	Bulle(cadre.exporter, "Exporter le rapport", "Avec le bridge, le rapport part tout seul au site au rechargement de l'interface (proposé à la fermeture de la soirée) ou à la déconnexion. Sans lui, à coller sur le site, page Raids, « Rapports » du raid. Rien ne compte en double.")
end

------------------------------------------------------------------------
-- la page
------------------------------------------------------------------------

-- Ma liste et l'historique : un texte qui défile, aux liens d'objets survolables
local function ConstruireTexte (cadre, largeur)
	cadre.largeur = largeur
	cadre.defile = CreateFrame("ScrollFrame", nil, cadre)
	cadre.defile:SetPoint("TOPLEFT") cadre.defile:SetWidth(largeur - 14) cadre.defile:SetHeight(VUE_MAX)
	local x = CreateFrame("Frame", nil, cadre.defile)
	x:SetWidth(largeur - 14) x:SetHeight(1)
	cadre.defile:SetScrollChild(x)
	x:SetHyperlinksEnabled(true)
	x:SetScript("OnHyperlinkEnter", function (self, lien)
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
		if pcall(GameTooltip.SetHyperlink, GameTooltip, lien) then GameTooltip:Show() else GameTooltip:Hide() end
	end)
	x:SetScript("OnHyperlinkLeave", function () GameTooltip:Hide() end)
	x:SetScript("OnHyperlinkClick", function (_, lien, texte, bouton) SetItemRef(lien, texte, bouton) end)
	cadre.texte = x:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.texte:SetPoint("TOPLEFT", 4, -4) cadre.texte:SetWidth(largeur - 30) cadre.texte:SetJustifyH("LEFT") cadre.texte:SetSpacing(4)
	cadre.contenu = x
	cadre.ascenseur = Opus.Ascenseur(cadre, function (d) defile = d Opus.Rafraichir() end)
	cadre.ascenseur:SetPoint("TOPRIGHT", cadre.defile, "TOPRIGHT", 14, 0)
	cadre.ascenseur:SetPoint("BOTTOMRIGHT", cadre.defile, "BOTTOMRIGHT", 14, 0)
	cadre.ascenseur:Hide()
end

local function RafraichirTexte (cadre, texte, max)
	cadre.texte:SetText(texte)
	local total = cadre.texte:GetStringHeight() + 12
	local visible = math.min(total, max or VUE_MAX)
	cadre.contenu:SetHeight(total)
	cadre.defile:SetHeight(visible)
	cadre:SetHeight(visible)
	defile = math.max(0, math.min(defile, total - visible))
	cadre.defile:SetVerticalScroll(defile)
	cadre.ascenseur:Recaler(defile, total, visible)
	return visible + 8
end

------------------------------------------------------------------------
-- Soirées menées : l'historique que l'addon garde (Raid.Soirees), une liste à gauche, la soirée choisie à droite
------------------------------------------------------------------------

local choisie                   -- la soirée montrée (sa table) ; à défaut, la plus récente
local hautListe = 0             -- la première soirée visible dans la liste
local H_LIGNE, N_LIGNES, LARGEUR_LISTE, H_ENTETE = 34, 14, 220, 86
-- (divers : hors butin, donné directement par le maître du butin ; ni prio perdue ni Suicide King sur le site)
local VOIE_NOM = { wish = "liste de souhaits", sk = "Suicide King", de = "désenchantement", partage = "partage du butin", suivi = "reçu, soirée suivie",
	divers = "hors butin" }
local MODE_NOM = { ramasse = "ramassé", echange = "par échange", banque = "à la banque", courrier = "par courrier" }
local function Orange (t) return "|cffff8800" .. t .. "|r" end

local function Genre (s)
	if tostring(s.instantane or ""):match("^essai") then return Opus.Gris("essai") end
	if s.suivi then return Opus.Normal("suivie") end
	if s.guilde then return Opus.Vert("de guilde") end
	return Opus.Gris("hors guilde")
end
-- le raid de la soirée : son code, noté au journal depuis la 0.39 ; avant, d'après l'instantané
-- (« P1-10-20261217T1930 » : P1-10)
local function RaidDe (s)
	if s.raid and s.raid ~= "" then return tostring(s.raid) end
	local i = tostring(s.instantane or "")
	if i == "" then return "sans instantané" end
	return i:match("^(.-)%-%d%d%d%d%d%d%d%dT%d%d%d%d$") or i
end
-- parmi les soirées validées que le site renvoie par le bridge (les plus récentes de chaque raid) : le code du raid
local function ValideeSurLeSite (s)
	local flux = Raid.Flux()
	for _, p in ipairs(flux and flux.paliers or {}) do
		for _, v in ipairs(type(p.soirees) == "table" and p.soirees or {}) do
			if tonumber(v.debut) == s.debut and v.ml == s.ml then return p.code end
		end
	end
end

-- La soirée, objet par objet dans l'ordre où ils sont tombés, sous leur boss ; et son bilan en une ligne.
local function TexteSoiree (s)
	local A, M, K, D, O = {}, {}, {}, {}, {}
	for _, e in ipairs(s.evenements) do
		if e.lettre == "A" and e.tombe then A[e.tombe] = e
		elseif e.lettre == "M" and e.attribution then M[e.attribution] = e
		elseif e.lettre == "K" and e.attribution then K[e.attribution] = K[e.attribution] or {} table.insert(K[e.attribution], e)
		elseif e.lettre == "O" and e.tombe then O[e.id] = e.tombe
		elseif e.lettre == "D" and e.proposition and O[e.proposition] then D[O[e.proposition]] = e end
	end
	local lignes, boss = {}, nil
	local n = { objets = 0, sk = 0, wish = 0, divers = 0, banque = 0, de = 0, pasRemis = 0, ecarts = 0 }
	local function L (t) lignes[#lignes + 1] = t or " " end
	for _, t in ipairs(s.evenements) do
		if t.lettre == "T" then
			n.objets = n.objets + 1
			local b = (t.boss and t.boss ~= "") and t.boss or "hors boss"
			if b ~= boss then
				if boss then L() end
				boss = b
				L(Opus.Normal(b) .. Opus.Gris(" · " .. date("%H:%M", t.t) .. " · " .. Pluriel(#(t.presents or {}), "présent")))
			end
			local a = A[t.id]
			local qui, voie, remise = Opus.Gris("pas attribué"), "", ""
			if a then
				if n[a.voie] then n[a.voie] = n[a.voie] + 1 end
				local q = (a.attributaire and a.attributaire ~= "") and a.attributaire or nil
				if a.voie == "banque" then qui = Opus.Gris("banque de guilde")
				else
					qui = q and Opus.Blanc(q) or Opus.Gris("la guilde")
					voie = VOIE_NOM[a.voie] or a.voie or ""
				end
				local d = D[t.id]
				if d and d.motif and d.motif ~= "" then voie = voie .. ", décision des officiers : « " .. d.motif .. " »" end
				local m = M[a.id]
				if m then
					local autre = m.destinataire and m.destinataire ~= "" and m.destinataire ~= a.attributaire
					remise = Opus.Vert("remis") .. Opus.Gris((autre and (" à " .. m.destinataire) or "") .. (MODE_NOM[m.mode] and (" " .. MODE_NOM[m.mode]) or ""))
				end
				for _, k in ipairs(K[a.id] or {}) do
					if k.nature == "pas_remis" and not m then
						remise = Orange("pas remis") n.pasRemis = n.pasRemis + 1
					elseif k.nature == "autre_destinataire" then
						remise = remise .. Orange(" (écart : parti chez " .. (k.detail or "?") .. ")") n.ecarts = n.ecarts + 1
					end
				end
			end
			L("   " .. Lien({ id = t.item }) .. "  " .. qui .. Opus.Gris(voie ~= "" and (" · " .. voie) or "") .. (remise ~= "" and (Opus.Gris(" · ") .. remise) or ""))
		end
	end
	if #lignes == 0 then L(Opus.Gris("Aucun objet annoncé dans cette soirée.")) end
	local bilan = { Pluriel(n.objets, "objet") }
	if n.sk > 0 then bilan[#bilan + 1] = n.sk .. " au Suicide King" end
	if n.wish > 0 then bilan[#bilan + 1] = n.wish .. " sur liste" end
	if n.divers > 0 then bilan[#bilan + 1] = n.divers .. " hors butin" end
	if n.de > 0 then bilan[#bilan + 1] = n.de .. " désenchanté" .. (n.de > 1 and "s" or "") end
	if n.banque > 0 then bilan[#bilan + 1] = n.banque .. " à la banque" end
	if n.pasRemis > 0 then bilan[#bilan + 1] = Orange(n.pasRemis .. " pas remis") end
	if n.ecarts > 0 then bilan[#bilan + 1] = Orange(Pluriel(n.ecarts, "écart")) end
	return table.concat(lignes, "\n"), table.concat(bilan, Opus.Gris(" · "))
end

local function LigneMenee (cadre, k)
	if cadre.lignes[k] then return cadre.lignes[k] end
	local l = CreateFrame("Button", nil, cadre.liste)
	l:SetSize(LARGEUR_LISTE, H_LIGNE - 2)
	l:SetPoint("TOPLEFT", 0, -(k - 1) * H_LIGNE)
	l.choix = l:CreateTexture(nil, "BACKGROUND")
	l.choix:SetAllPoints() l.choix:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 0.12)
	Opus.Survol(l)
	l.haut = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l.haut:SetPoint("TOPLEFT", 8, -4) l.haut:SetPoint("TOPRIGHT", -6, -4) l.haut:SetJustifyH("LEFT") l.haut:SetWordWrap(false)
	l.bas = l:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	l.bas:SetPoint("BOTTOMLEFT", 8, 4) l.bas:SetPoint("BOTTOMRIGHT", -6, 4) l.bas:SetJustifyH("LEFT") l.bas:SetWordWrap(false)
	l:SetScript("OnClick", function (self) choisie = self.soiree defile = 0 Opus.Rafraichir() end)
	cadre.lignes[k] = l
	return l
end

local function ConstruireMenees (cadre, largeur)
	cadre.largeur = largeur
	cadre.lignes = {}
	cadre.liste = CreateFrame("Frame", nil, cadre)
	cadre.liste:SetPoint("TOPLEFT", 4, -4) cadre.liste:SetSize(LARGEUR_LISTE, N_LIGNES * H_LIGNE)
	cadre.liste:EnableMouseWheel(true)
	cadre.liste:SetScript("OnMouseWheel", function (_, d) hautListe = math.max(0, hautListe - d) Opus.Rafraichir() end)
	cadre.ascListe = Opus.Ascenseur(cadre, function (d) hautListe = math.floor(d / H_LIGNE + 0.5) Opus.Rafraichir() end)
	cadre.ascListe:SetPoint("TOPLEFT", cadre.liste, "TOPRIGHT", 2, 0)
	cadre.ascListe:SetPoint("BOTTOMLEFT", cadre.liste, "BOTTOMRIGHT", 2, 0)
	cadre.ascListe:Hide()
	cadre.filet = cadre:CreateTexture(nil, "BACKGROUND")
	cadre.filet:SetWidth(1) cadre.filet:SetPoint("TOPLEFT", cadre.liste, "TOPRIGHT", 14, 0) cadre.filet:SetPoint("BOTTOMLEFT", cadre.liste, "BOTTOMRIGHT", 14, 0)
	cadre.filet:SetColorTexture(1, 1, 1, 0.08)

	local x = LARGEUR_LISTE + 26
	cadre.titre = cadre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cadre.titre:SetPoint("TOPLEFT", x, -6) cadre.titre:SetJustifyH("LEFT")
	cadre.sousTitre = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.sousTitre:SetPoint("TOPLEFT", x, -28) cadre.sousTitre:SetWidth(largeur - x - 110) cadre.sousTitre:SetJustifyH("LEFT") cadre.sousTitre:SetWordWrap(false)
	cadre.bilan = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	-- où en est le rapport de cette soirée (validé, reçu, déposé…)
	cadre.etatRapport = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.etatRapport:SetPoint("TOPLEFT", x, -45) cadre.etatRapport:SetWidth(largeur - x) cadre.etatRapport:SetJustifyH("LEFT") cadre.etatRapport:SetWordWrap(false)
	cadre.bilan:SetPoint("TOPLEFT", x, -62) cadre.bilan:SetWidth(largeur - x) cadre.bilan:SetJustifyH("LEFT") cadre.bilan:SetWordWrap(false)
	cadre.exporter = Raid.Bouton(cadre, "Exporter…", 90, function () if choisie then Raid.Exporter(choisie) end end, "sec")
	cadre.exporter:SetPoint("TOPRIGHT", -8, -4)
	cadre.exporter.bulle = function (self)
		Raid.Ancrer(self)
		GameTooltip:AddLine("Exporter le rapport de cette soirée", 1, 1, 1)
		GameTooltip:AddLine("À coller sur le site, page Raids, « Rapports » du raid. Le bridge envoie déjà les soirées de guilde tout seul (au rechargement de l'interface ou à la déconnexion) ; coller de nouveau ne compte rien en double.", nil, nil, nil, true)
		GameTooltip:Show()
	end
	cadre.vide = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cadre.vide:SetPoint("TOPLEFT", 8, -8) cadre.vide:SetWidth(largeur - 20) cadre.vide:SetJustifyH("LEFT")
	cadre.vide:SetText(Opus.Gris("Aucune soirée menée sur ce compte. Le maître du butin retrouve ici toutes les soirées qu'il a menées ou suivies, objet par objet, et le rapport de chacune."))

	cadre.detail = CreateFrame("Frame", nil, cadre)
	cadre.detail:SetPoint("TOPLEFT", x, -H_ENTETE)
	cadre.detail:SetWidth(largeur - x)
	ConstruireTexte(cadre.detail, largeur - x)
end

local function RafraichirMenees (cadre)
	local soirees = Raid.Soirees()
	local rien = #soirees == 0
	cadre.vide:SetShown(rien)
	for _, f in ipairs({ cadre.liste, cadre.filet, cadre.titre, cadre.sousTitre, cadre.etatRapport, cadre.bilan, cadre.exporter, cadre.detail }) do f:SetShown(not rien) end
	if rien then cadre.ascListe:Hide() cadre:SetHeight(40) return 48 end

	-- la soirée choisie existe toujours (une soirée finie garde sa table en passant à l'historique)
	local trouvee = false
	for _, s in ipairs(soirees) do if s == choisie then trouvee = true end end
	if not trouvee then choisie = soirees[1] end

	hautListe = math.max(0, math.min(hautListe, #soirees - N_LIGNES))
	for _, l in ipairs(cadre.lignes) do l:Hide() end
	for k = 1, math.min(N_LIGNES, #soirees - hautListe) do
		local s = soirees[hautListe + k]
		local l = LigneMenee(cadre, k)
		local objets = 0
		for _, e in ipairs(s.evenements) do if e.lettre == "T" then objets = objets + 1 end end
		l.soiree = s
		l.haut:SetText(Jour(s.debut) .. date(" %H:%M", s.debut) .. "  " .. Genre(s))
		l.bas:SetText(RaidDe(s) .. " · " .. Pluriel(objets, "objet") .. " · " .. (s.ml or "?"))
		l.choix:SetShown(s == choisie)
		l:Show()
	end
	cadre.ascListe:Recaler(hautListe * H_LIGNE, #soirees * H_LIGNE, N_LIGNES * H_LIGNE)

	local s = choisie
	local fin = s.derniere and s.derniere ~= s.debut and date(" – %H:%M", s.derniere) or ""
	cadre.titre:SetText("Soirée du " .. Jour(s.debut) .. date(" %H:%M", s.debut) .. fin)
	-- le rapport, sur sa ligne : validé sur le site (le flux le dit, raid par raid) d'abord ; sinon où il en est
	-- (Raid.EtatRapport : reçu, en partie, déposé, pas encore parti) ; à défaut s'il est déposé pour le bridge
	local etat
	local code = ValideeSurLeSite(s)
	local texteEtat, sensEtat = Raid.EtatRapport(s)
	if code then etat = Opus.Vert("validé sur le site (" .. code .. ")")
	elseif texteEtat then
		etat = sensEtat == "fait" and Opus.Vert(texteEtat) or sensEtat == "afaire" and ("|cffffcc33" .. texteEtat .. "|r") or Opus.Gris(texteEtat)
	elseif Raid.db.rapports and Raid.db.rapports[s.ml .. "/" .. s.debut] then etat = "déposé pour le bridge"
	else etat = Opus.Gris("rien pour le site (essai, soirée hors guilde, ou aucun événement)") end
	cadre.sousTitre:SetText(Opus.Blanc(s.ml or "?") .. Opus.Gris(" · ") .. Genre(s) .. Opus.Gris(" · " .. (s.raid and s.raid ~= "" and ("raid " .. Raid.NomDuRaid(s.raid) .. " · ") or "")
		.. "instantané " .. (s.instantane or "aucun")))
	cadre.etatRapport:SetText(Opus.Gris("Rapport : ") .. etat)
	local texte, bilan = TexteSoiree(s)
	cadre.bilan:SetText(bilan)
	local haut = RafraichirTexte(cadre.detail, texte, VUE_MAX - H_ENTETE)
	local h = math.max(N_LIGNES * H_LIGNE + 8, H_ENTETE + haut)
	cadre:SetHeight(h)
	return h + 8
end

local function Rafraichir (cadre)
	cadre.vues:Maj()
	local _, maj = Raid.Flux()
	cadre.fraicheur:SetText(maj and ("site : " .. Jour(maj) .. date(" %H:%M", maj)) or "")
	for _, k in ipairs({ "soir", "liste", "historique", "menees" }) do cadre[k]:SetShown(vue == k) end
	if vue == "liste" then
		local flux = Raid.Flux()
		local hauteur = flux and BlocsListe(cadre.liste, flux)
		if hauteur then
			-- les blocs, dans le même défilement que le texte (vidé)
			cadre.liste.texte:SetText("")
			local c = cadre.liste
			local visible = math.min(hauteur, VUE_MAX)
			c.contenu:SetHeight(hauteur) c.defile:SetHeight(visible) c:SetHeight(visible)
			defile = math.max(0, math.min(defile, hauteur - visible))
			c.defile:SetVerticalScroll(defile)
			c.ascenseur:Recaler(defile, hauteur, visible)
			return visible + 8
		end
		for _, b in ipairs(cadre.liste.blocs or {}) do b:Hide() end
		return RafraichirTexte(cadre.liste, TexteListe())
	end
	if vue == "historique" then return RafraichirTexte(cadre.historique, TexteHistorique()) end
	if vue == "menees" then return RafraichirMenees(cadre.menees) end
	return RafraichirSoir(cadre.soir)
end

local function Construire (cadre, barre)
	local largeur = Opus.LARGEUR - 30
	cadre.vues = Opus.Onglets(barre, VUES, function () return vue end, function (v) vue = v defile = 0 Opus.Rafraichir() end)
	cadre.fraicheur = barre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	cadre.fraicheur:SetPoint("RIGHT", 0, 0)
	for _, k in ipairs({ "soir", "liste", "historique", "menees" }) do
		cadre[k] = CreateFrame("Frame", nil, cadre)
		cadre[k]:SetPoint("TOPLEFT") cadre[k]:SetPoint("TOPRIGHT") cadre[k]:SetHeight(1)
	end
	ConstruireSoir(cadre.soir, largeur)
	ConstruireTexte(cadre.liste, largeur)
	ConstruireTexte(cadre.historique, largeur)
	ConstruireMenees(cadre.menees, largeur)
end

Opus.Page("raids", "Raids", Construire, Rafraichir, function (_, d) defile = math.max(0, defile - d * 60) end)

-- un objet arrivé dans le cache du jeu : son vrai lien remplace le nom
local attente
Raid.Ecoute("GET_ITEM_INFO_RECEIVED", function ()
	if attente or not Opus.db or Opus.db.page ~= "raids" or vue == "soir" then return end
	attente = C_Timer.NewTimer(0.5, function () attente = nil Opus.Rafraichir() end)
end)

-- les comptes à rebours, tant que l'onglet est ouvert et qu'une annonce court
C_Timer.NewTicker(1, function ()
	if not Opus.db or Opus.db.page ~= "raids" or vue ~= "soir" or not OpusFenetre or not OpusFenetre:IsShown() then return end
	for _, a in ipairs(Raid.attributions) do
		if a.etat == "delai" or a.etat == "vote" or a.etat == "sk" then Opus.Rafraichir() return end
	end
end)
