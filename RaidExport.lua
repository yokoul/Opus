-- RaidExport.lua : le rapport de la soirée pour le site (/opus raid export), au format OLS1:R: de docs/contrat-butin.md
-- Un en-tête E (id du rapport, instantané utilisé, maître du butin, début, fin, puis depuis la 0.39 le code du raid de
-- la soirée et l'instanceID du jeu, vides s'ils manquent), puis chaque événement du journal dans
-- l'ordre : lettre, identifiant, date, puis ses champs propres. Exporter plusieurs fois ne compte rien en double : le
-- site garde chaque événement par son identifiant, et un rapport exporté en cours de soirée se complète au suivant.
-- À l'export, une attribution pas encore remise est notée « pas_remis » (K) ; une remise venue plus tard la résout.
local _, Opus = ...
local Raid = Opus.Raid
local Msg = Raid.Msg

-- un texte libre (motif, boss) ne doit pas contenir les séparateurs du contrat
local function Champ (v)
	if v == nil then return "" end
	return (tostring(v):gsub("[;~]", " "))
end
local function Liste (t)
	local r = {}
	for k, v in ipairs(t or {}) do r[k] = (Champ(v):gsub(",", " ")) end
	return table.concat(r, ",")
end

-- les champs propres de chaque lettre, dans l'ordre du contrat
local CHAMPS = {
	T = function (e) return { Champ(e.boss), e.item, Liste(e.presents) } end,
	O = function (e) return { e.tombe, Champ(e.candidat), Liste(e.scores) } end,
	X = function (e) return { e.proposition, Champ(e.auteur) } end,
	V = function (e)
		local abstentions = math.max(0, (e.electeurs or 0) - (e.pour or 0) - (e.contre or 0))
		-- puis le gagnant (vide : égalité ou quorum non atteint) et les voix de chaque candidat, « nom:voix,… »
		local detail = {}
		for k, v in ipairs(e.detail or {}) do detail[k] = (Champ(v):gsub(",", " ")) end
		return { e.objection, e.pour or 0, e.contre or 0, abstentions, e.quorum or 0, Champ(e.gagnant), table.concat(detail, ",") }
	end,
	D = function (e) return { e.proposition or "", Champ(e.attributaire), Champ(e.officier), Champ(e.motif) } end,
	A = function (e) return { e.tombe, Champ(e.attributaire), e.voie } end,
	M = function (e) return { e.attribution, Champ(e.destinataire), e.mode } end,
	K = function (e) return { e.attribution, e.nature, Champ(e.detail) } end,
}

-- Les attributions sans remise : un écart « pas_remis », noté une fois.
local function PasRemis (s)
	local remis, signales, attributions = {}, {}, {}
	for _, e in ipairs(s.evenements) do
		if e.lettre == "M" then remis[e.attribution] = true end
		if e.lettre == "K" and e.nature == "pas_remis" then signales[e.attribution] = true end
		-- (une soirée suivie note ce qui est déjà reçu : rien à remettre)
		if e.lettre == "A" and e.attributaire ~= "" and e.voie ~= "banque" and e.voie ~= "suivi" then attributions[#attributions + 1] = e end
	end
	local n = 0
	for _, a in ipairs(attributions) do
		if not remis[a.id] and not signales[a.id] then
			-- dans la soirée exportée : Raid.Noter en ouvrirait une neuve si celle-ci a plus de six heures
			Raid.NoterDans(s, "K", { attribution = a.id, nature = "pas_remis", detail = a.attributaire })
			n = n + 1
		end
	end
	return n
end

-- L'en-tête E d'une soirée, et la ligne d'un événement (nil pour une lettre hors contrat) : le rapport les assemble, et
-- la réplication (RaidReplique.lua) les diffuse une à une aux autres addons du raid. fin : l'heure de fin à écrire.
function Raid.EnTeteRapport (s, fin)
	return table.concat({ "E", s.ml .. "/" .. s.debut, Champ(s.instantane), Champ(s.ml), s.debut, fin or s.derniere or time(),
		Champ(s.raid), tonumber(s.instance) or "" }, ";")
end
function Raid.LigneRapport (e)
	local f = CHAMPS[e.lettre]
	if not f then return nil end
	local champs = { e.lettre, e.id, e.t }
	for _, v in ipairs(f(e)) do champs[#champs + 1] = v end
	return table.concat(champs, ";")
end

-- Le rapport d'une soirée (par défaut celle en cours, ou la dernière) ; nil s'il n'y en a pas. sansEcarts : sans
-- noter les attributions pas encore remises (la soirée continue peut-être).
function Raid.Rapport (sansEcarts, s)
	s = s or Raid.db.soiree
	if not s or #s.evenements == 0 then return nil end
	local nonRemis = sansEcarts and 0 or PasRemis(s)
	local lignes = { Raid.EnTeteRapport(s) }
	local compte = {}
	for _, e in ipairs(s.evenements) do
		local ligne = Raid.LigneRapport(e)
		if ligne then
			lignes[#lignes + 1] = ligne
			compte[e.lettre] = (compte[e.lettre] or 0) + 1
		end
	end
	return Raid.Signer("OLS1:R:" .. table.concat(lignes, "~")), compte, nonRemis
end

-- Les rapports déposés pour le bridge (OpusDB.raid.rapports, par id de soirée), qu'il envoie au site quand WoW écrit
-- ses SavedVariables : au rechargement de l'interface (/reload, proposé à la fermeture de la soirée) ou à la
-- déconnexion. Un dépôt du maître du butin remplace toujours la copie reçue d'un autre (RaidReplique.lua, copie = true). Seulement les soirées de guilde, et seulement si elles ont changé
-- depuis le dernier dépôt. Aucun dépôt ne s'efface (c'est léger) : une soirée suivante ne prend plus la place de la
-- précédente, et un bridge éteint ce soir-là rattrape tout au lancement suivant (le site ne compte rien en double).
-- OpusDB.raid.rapport garde le dernier dépôt de la soirée en cours, pour les bridges d'avant la v0.8.
function Raid.Deposer (sansEcarts, s)
	s = s or Raid.db.soiree
	-- une soirée d'essai (instantané « essai-… ») reste en jeu
	if not s or not s.guilde or tostring(s.instantane or ""):match("^essai") then return end
	local id = s.ml .. "/" .. s.debut
	Raid.db.rapports = Raid.db.rapports or {}
	local d = Raid.db.rapports[id]
	if d and not d.copie and d.n == #s.evenements and (sansEcarts or d.complet) then return end
	local chaine = Raid.Rapport(sansEcarts, s)
	if not chaine then return end
	-- compté après coup : les écarts « pas_remis » viennent de s'ajouter au journal
	d = { id = id, n = #s.evenements, complet = not sansEcarts or nil, chaine = chaine, t = time() }
	Raid.db.rapports[id] = d
	if s == Raid.db.soiree then Raid.db.rapport = d end
end

-- Une soirée finie, que la suivante remplace : son rapport complet est déposé, puis elle rejoint l'historique
-- (OpusDB.raid.historique), qui garde toutes les soirées, la plus ancienne en premier. Rien ne se perd :
-- /opus raid soirees les liste, /opus raid export N ressort le rapport de n'importe laquelle.
function Raid.Archiver (s)
	if not s or #(s.evenements or {}) == 0 then return end
	s.attributionsGardees = nil
	Raid.Deposer(false, s)
	Raid.db.historique = Raid.db.historique or {}
	table.insert(Raid.db.historique, s)
end

-- Les soirées connues, la plus récente en premier : la soirée en cours (ou la dernière), puis l'historique.
function Raid.Soirees ()
	local t = {}
	local s = Raid.db.soiree
	if s and #s.evenements > 0 then t[1] = s end
	local h = Raid.db.historique or {}
	for k = #h, 1, -1 do t[#t + 1] = h[k] end
	return t
end

-- à la déconnexion (ou au /reload) : la soirée en cours part telle quelle, les écarts attendent sa fermeture
Opus.Ecoute("PLAYER_LOGOUT", function () if Raid.db then Raid.Deposer(Raid.db.ouverte ~= nil) end end)

-- Où en est le rapport d'une soirée (par défaut la dernière), d'après ce que le site dit avoir reçu (raids.rapports du
-- flux, relu au rechargement) : rend le texte et son sens (« fait », « afaire », « cours », « neutre »), ou nil s'il n'y
-- a rien à dire (pas de journal, essai, soirée hors guilde).
function Raid.EtatRapport (s)
	s = s or Raid.db.soiree
	if not s or #s.evenements == 0 or not s.guilde or tostring(s.instantane or ""):match("^essai") then return nil end
	local id = s.ml .. "/" .. s.debut
	local d = Raid.db.rapports and Raid.db.rapports[id]
	local flux = Raid.Flux()
	local recu
	for _, r in ipairs(flux and type(flux.rapports) == "table" and flux.rapports or {}) do
		if type(r) == "table" and r.id == id then recu = r end
	end
	if recu then
		local n = tonumber(recu.n) or 0
		if recu.etat == "validated" then return "validé sur le site", "fait" end
		if recu.etat == "a_rattacher" then return "reçu, à ranger dans un raid par un officier", "afaire" end
		-- le journal a pu grandir depuis (remises par échange après la fermeture) : la suite part au prochain envoi
		if n >= #s.evenements then return string.format("reçu par le site (%d événement%s)", n, n > 1 and "s" or ""), "fait" end
		return string.format("reçu en partie (%d événement%s sur %d) : la suite part au rechargement ou à la déconnexion", n, n > 1 and "s" or "", #s.evenements), "cours"
	end
	if Raid.db.ouverte and s == Raid.db.soiree then return "en cours : part au site au rechargement de l'interface ou à la déconnexion", "neutre" end
	if d then return "déposé, pas encore parti (part au rechargement ou à la déconnexion)", "afaire" end
	return "pas encore déposé (part au rechargement ou à la déconnexion)", "afaire"
end
-- les copies gardées des rapports menés par d'autres (réplication) : leur nombre, et combien sont complètes
function Raid.CopiesGardees ()
	local n, completes = 0, 0
	for _, d in pairs(Raid.db.rapports or {}) do
		if d.copie then n = n + 1 if d.complet then completes = completes + 1 end end
	end
	return n, completes
end

------------------------------------------------------------------------
-- la fenêtre : la chaîne sélectionnée, à copier (Ctrl+C) et coller sur le site
------------------------------------------------------------------------

local f

local function Construire ()
	f = Raid.Cadre("OpusRaidExport")
	f:SetSize(460, 170) f:SetPoint("CENTER") f:SetFrameStrata("DIALOG") f:SetToplevel(true)
	f:EnableMouse(true) f:SetMovable(true) f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving) f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetTitle("Rapport de la soirée pour le site")
	tinsert(UISpecialFrames, "OpusRaidExport")
	local z = f.Inset
	local aide = z:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	aide:SetPoint("TOPLEFT", 12, -12) aide:SetPoint("TOPRIGHT", -12, -12)
	aide:SetJustifyH("LEFT") aide:SetSpacing(3)
	aide:SetText("Avec le bridge, le rapport part tout seul au site au rechargement de l'interface (/reload) ou à la déconnexion. Sans lui : copie la chaîne "
		.. "(Ctrl+C, elle est déjà sélectionnée) et colle-la sur le site Opus, page « Rapports » du raid. Rien ne compte en double.")
	f.texte = CreateFrame("EditBox", nil, z, "InputBoxTemplate")
	f.texte:SetSize(410, 20) f.texte:SetPoint("TOPLEFT", 18, -56) f.texte:SetAutoFocus(true)
	f.texte:SetMaxLetters(0)
	if f.texte.SetMaxBytes then f.texte:SetMaxBytes(0) end
	-- la chaîne ne se modifie pas : toute frappe la remet en place
	f.texte:SetScript("OnTextChanged", function (self, parUtilisateur)
		if parUtilisateur and self:GetText() ~= f.chaine then self:SetText(f.chaine) self:HighlightText() end
	end)
	f.texte:SetScript("OnEditFocusGained", function (self) self:HighlightText() end)
	f.texte:SetScript("OnEscapePressed", function () f:Hide() end)
	f.etat = z:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.etat:SetPoint("TOPLEFT", 12, -84) f.etat:SetPoint("TOPRIGHT", -12, -84) f.etat:SetJustifyH("LEFT")
	local fermer = CreateFrame("Button", nil, z, "SharedButtonSmallTemplate")
	fermer:SetSize(100, 24) fermer:SetText("Fermer") fermer:SetPoint("BOTTOMRIGHT", -12, 12)
	fermer:SetScript("OnClick", function () f:Hide() end)
	f:Hide()
end

local NOMS = { T = "objet", A = "attribution", M = "remise", K = "écart", X = "objection", D = "décision" }

-- reste : rien (la soirée en cours), le numéro d'une soirée de /opus raid soirees, ou la soirée elle-même (sa table)
local function Exporter (reste)
	local n = type(reste) ~= "table" and tonumber(reste or "")
	local s = type(reste) == "table" and reste or Raid.db.soiree
	if n then
		s = Raid.Soirees()[n]
		if not s then Msg(string.format("pas de soirée n° %d : /opus raid soirees les liste.", n)) return end
	end
	local chaine, compte, nonRemis = Raid.Rapport(false, s)
	if not chaine then Msg("rien à exporter : aucune annonce dans la soirée.") return end
	Raid.Deposer(false, s)
	if not f then Construire() end
	f.chaine = chaine
	f.texte:SetText(chaine)
	local parties = {}
	for _, l in ipairs({ "T", "A", "M", "K", "X", "D" }) do
		local n = compte[l] or 0
		if n > 0 then parties[#parties + 1] = n .. " " .. NOMS[l] .. (n > 1 and "s" or "") end
	end
	f.etat:SetText(string.format("Soirée du %s, %s. %d caractères.", date("%d/%m à %H:%M", s.debut), table.concat(parties, ", "), #chaine))
	if nonRemis > 0 then
		Msg(string.format("|cffffd100%d attribution%s pas encore remise%s|r : noté%s pour la revue (/opus raid remises).",
			nonRemis, nonRemis > 1 and "s" or "", nonRemis > 1 and "s" or "", nonRemis > 1 and "es" or "e"))
	end
	f:Show()
	f.texte:SetFocus()
	f.texte:HighlightText()
end

Raid.Exporter = Exporter
Raid.Commande("export", "export [n]", "le rapport de la soirée (ou de la n-ième de /opus raid soirees), à coller sur le site", Exporter)

local function Lister ()
	local t = Raid.Soirees()
	local copies, completes = Raid.CopiesGardees()
	if copies > 0 then
		Msg(string.format("%d copie%s gardée%s de rapports menés par d'autres (dont %d complète%s) : le bridge de ce poste les envoie aussi au site, qui ne compte rien en double.",
			copies, copies > 1 and "s" or "", copies > 1 and "s" or "", completes, completes > 1 and "s" or ""))
	end
	if #t == 0 then Msg("aucune soirée gardée.") return end
	Msg(string.format("%d soirée%s gardée%s, la plus récente en premier (/opus raid export n pour son rapport) :", #t, #t > 1 and "s" or "", #t > 1 and "s" or ""))
	for k, s in ipairs(t) do
		local objets = 0
		for _, e in ipairs(s.evenements) do if e.lettre == "A" then objets = objets + 1 end end
		local genre = tostring(s.instantane or ""):match("^essai") and "essai" or s.suivi and "suivie" or s.guilde and "de guilde" or "hors guilde"
		DEFAULT_CHAT_FRAME:AddMessage(string.format("  |cffffd100%d|r — %s, %s, %s : %d objet%s attribué%s, instantané %s",
			k, date("%d/%m/%y %H:%M", s.debut), s.ml or "?", genre, objets, objets > 1 and "s" or "", objets > 1 and "s" or "", s.instantane or "aucun"))
	end
end
Raid.Commande("soirees", "soirees", "les soirées gardées (toutes), pour en exporter une", Lister)
