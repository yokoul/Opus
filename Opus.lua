-- Opus.lua : socle de l'addon (base de données, liste de guilde, commandes)
local ADDON, Opus = ...
_G.Opus = Opus
Opus.version = "0.35.4"
Opus.build = "0.35.4-7"   -- la version du code en cours de route, entre deux sorties (/opus raid diag)

local DEFAUTS = {
	dureeEssai = { Apprenti = 14, Aspirant = 14 },
	arrivees = {},              -- [nom] = time() de l'arrivée vue en jeu
	montees = {},               -- [nom] = { depuis = grade d'essai, cible = grade visé } : promotions en cours
	-- banque et journal sont ceux de la guilde du personnage connecté (champ « guilde ») ; ceux des autres guildes du
	-- compte attendent dans parGuilde (Opus.ActiverGuilde)
	parGuilde = {},             -- [guilde] = { banque, journal } : les autres guildes du compte
	banque = { evenements = {}, releve = 0, pairs = {} },   -- pairs : [membre] = dernier partage reçu de lui   -- opérations relevées dans les journaux de la banque (Banque.lua)
	page = "essais",            -- dernier onglet ouvert de la fenêtre
	configs = {},               -- [guilde] = grille de la guilde (Config.lua)
	vus = {},                   -- [membre] = première fois que l'addon l'a vu dans la guilde
	classes = {},               -- [membre] = sa classe, gardée après son départ (blasons du calendrier)
	alts = {},                  -- [personnage] = son joueur (le premier de ses personnages) : Cotisation.lua
	discord = {},               -- [guilde] = qui joue quels personnages, importé du bot Discord (Lien.lua)
	notes = {},                 -- [guilde] = { pub, off } : notes publiques et d'officier de l'addon (Notes.lua)
	niveaux = {},               -- [guilde] = { suivi, dings } : montées de niveau des membres (Niveaux.lua)
	envies = {},                -- [guilde] = { [id] = envie } : envies de donjon de la guilde (Envies.lua)
	contenu = {},               -- [guilde] = { [onglet] = photo de son contenu } (Contenu.lua)
	objets = {},                -- [id] = nom d'un objet vu à la banque, tant que le jeu ne le connaît pas
	registre = {},              -- [guilde] = { [id] = prêt, remboursement ou remise } (Registre.lua)
	mesPersos = {},             -- [guilde] = { [personnage] = true } : nos personnages, vus sur ce compte
	recettes = {},              -- [id de recette] = son nom : le catalogue des métiers ouverts sur ce compte (Metiers.lua)
	metiers = {},               -- [personnage] = { classe, vu, metiers = { [ligne] = métier et recettes } } (Metiers.lua)
	spes = {},                  -- [membre] = { arbre, icone, points, t } : sa spé, annoncée par son addon (Specs.lua)
	journal = { evenements = {}, releve = 0 },  -- journal de guilde : arrivées, départs, grades (Journal.lua)
	minimap = { angle = 200, cache = false },   -- bouton de la minimap (Minimap.lua)
	fenetre = {},               -- position de la fenêtre (coin haut gauche)
	pupitre = {},               -- le pupitre de la soirée : position, replié (Pupitre.lua)
}

function Opus.Msg (s)
	DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Opus|r : " .. s)
end

function Opus.Safe (f, ...)
	if type(f) ~= "function" then return nil end
	local ok, a, b, c, d = pcall(f, ...)
	if ok then return a, b, c, d end
	return nil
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

-- Un nom tel qu'Opus le range : « Prénom Nom », comme le roster. Sur Forever, il n'y a pas de royaume mais un nom de
-- famille, que le jeu écrit parfois après un tiret (« Basara-Nore ») ; un libellé de serveur collé à la fin est retiré.
-- Les prénoms ne sont pas uniques (Basara Auberdine, Basara Nore…) : ne jamais réduire un nom à son prénom.
local function SansEspaces (s) return (s:gsub("[%s%-]", "")):lower() end
function Opus.Court (nom)
	if type(nom) ~= "string" then return nil end
	nom = strtrim(nom)
	local avant, fin = nom:match("^(.+)%-([^%-]+)$")
	local serveur = GetRealmName and GetRealmName()
	if avant and serveur and serveur ~= "" and SansEspaces(fin) == SansEspaces(serveur) then nom = avant end
	return (nom:gsub("%-", " "))
end

------------------------------------------------------------------------
-- liste de guilde
------------------------------------------------------------------------

function Opus.DemanderListe ()
	if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
	elseif GuildRoster then GuildRoster() end
end

-- membres : { index, nom, complet, grade (1 = chef), nomGrade, niveau, classe, zone, note, noteOff, enLigne, guid,
-- absent (heures depuis la dernière connexion), vu (première fois que l'addon l'a vu dans la guilde) }
function Opus.Membres ()
	local liste = {}
	local n = GetNumGuildMembers() or 0
	for i = 1, n do
		local complet, nomGrade, rangIndex, niveau, _, zone, note, noteOff, enLigne, _, classe, _, _, _, _, _, guid = GetGuildRosterInfo(i)
		if complet then
			liste[#liste + 1] = {
				index = i, complet = complet, nom = Opus.Court(complet),
				grade = rangIndex + 1, nomGrade = nomGrade, niveau = niveau,
				classe = classe, zone = zone, note = note or "", noteOff = noteOff or "", enLigne = enLigne, guid = guid,
			}
			local m = liste[#liste]
			if not enLigne and GetGuildRosterLastOnline then
				local a, mo, j, h = GetGuildRosterLastOnline(i)
				if a then m.absent = ((a * 365 + mo * 30 + j) * 24) + h end
			end
			if Opus.db then
				Opus.db.vus[m.nom] = Opus.db.vus[m.nom] or time()
				if classe then Opus.db.classes[m.nom] = classe end
				m.vu = Opus.db.vus[m.nom]
			end
		end
	end
	return liste
end

-- La même liste, gardée pour les recherches par nom (Identifier, MonNom, TrouverMembre), appelées des dizaines de
-- fois par seconde en raid : relue quand le jeu annonce un roster changé, et au plus tard après quelques secondes.
-- À ne pas modifier : qui veut y écrire (Essais, PageGroupe) prend Opus.Membres(), une liste à lui.
local connus, connusA
local function Connus ()
	local maintenant = GetTime()
	if not connus or maintenant - connusA > 5 then
		connus, connusA = Opus.Membres(), maintenant
		-- roster pas encore chargé : on ne garde pas une liste vide
		if #connus == 0 then local vide = connus connus = nil return vide end
	end
	return connus
end
function Opus.OublierMembres () connus = nil end
-- Le membre qui porte ce GUID ; le second retour dit si le roster donne des GUID (sinon on ne peut rien en conclure).
function Opus.MembreParGuid (guid)
	local donnes = false
	for _, m in ipairs(Connus()) do
		if m.guid then
			donnes = true
			if m.guid == guid then return m, true end
		end
	end
	return nil, donnes
end

function Opus.TrouverMembre (nom)
	for _, m in ipairs(Connus()) do
		if m.nom == nom or m.complet == nom then return m end
	end
	return nil
end

-- Son propre nom tel que le roster l'écrit (« Prénom Nom » sur Forever) : UnitName ne donne pas toujours le nom de
-- famille, alors on se retrouve par le GUID du personnage, le même dans le roster.
local monNom
function Opus.MonNom ()
	if monNom then return monNom end
	local guid = UnitGUID("player")
	for _, m in ipairs(Connus()) do
		-- trouvé dans le roster : il ne changera plus de la session
		if guid and m.guid == guid then monNom = m.nom return m.nom end
	end
	local prenom, famille = UnitName("player")
	return Opus.Court(famille and famille ~= "" and (prenom .. "-" .. famille) or prenom)
end

-- un expéditeur de message d'addon est-il ce membre ? (le jeu peut n'y mettre que le prénom) — pour vérifier un nom
-- annoncé dans le message ; pour trouver qui a écrit, Opus.Identifier, qui ne devine pas entre deux mêmes prénoms
function Opus.EstMembre (nom, expediteur)
	local court = Opus.Court(expediteur)
	if not nom or not court then return false end
	if nom == court then return true end
	local m = Opus.Identifier(expediteur, true)
	if m then return m.nom == nom end
	-- pas tranché (deux mêmes prénoms en ligne) : le prénom suffit pour vérifier un nom annoncé
	local prenom = court:match("^(%S+)")
	return nom:sub(1, #prenom + 1) == prenom .. " "
end

-- Le membre que désigne un nom (expéditeur, partenaire d'échange, saisie) : le nom complet d'abord ; un prénom seul
-- seulement s'il ne désigne qu'un membre, ou qu'un membre en ligne (souvent les personnages d'un même joueur).
-- Pour un expéditeur de message de guilde, forcément membre, le prénom compte aussi quand le jeu le fait suivre d'autre
-- chose qu'un nom de la guilde (un serveur qu'on ne reconnaît pas, par exemple).
-- Sinon nil : mieux vaut ignorer que mettre au compte d'un autre.
function Opus.Identifier (nom, expediteur)
	local court = Opus.Court(nom)
	if not court or court == "" then return nil end
	local bas = court:lower()
	local membres, tous, enLigne = Connus(), {}, {}
	for _, m in ipairs(membres) do
		if m.nom == court or m.nom:lower() == bas then return m end
	end
	if bas:find(" ", 1, true) then
		if not expediteur then return nil end
		bas = bas:match("^(%S+)")
	end
	for _, m in ipairs(membres) do
		if m.nom:lower():sub(1, #bas + 1) == bas .. " " then
			tous[#tous + 1] = m
			if m.enLigne then enLigne[#enLigne + 1] = m end
		end
	end
	if #tous == 1 then return tous[1] end
	if #enLigne == 1 then return enLigne[1] end
	return nil
end

-- le membre qui a envoyé un message d'addon
function Opus.TrouverExpediteur (expediteur)
	return Opus.Identifier(expediteur, true)
end

------------------------------------------------------------------------
-- événements
------------------------------------------------------------------------

Opus.banqueOuverte = false
local abonnes = {}               -- [événement] = { fonctions }
function Opus.Ecoute (evenement, f)
	abonnes[evenement] = abonnes[evenement] or {}
	table.insert(abonnes[evenement], f)
	-- un événement inconnu de ce client (Forever n'a pas tout) est ignoré au lieu de lever une erreur
	pcall(Opus.cadre.RegisterEvent, Opus.cadre, evenement)
end

Opus.cadre = CreateFrame("Frame")
-- chaque abonné à part : l'erreur de l'un (dite par le jeu comme d'habitude) ne prive pas les suivants de l'événement
Opus.cadre:SetScript("OnEvent", function (_, evenement, ...)
	for _, f in ipairs(abonnes[evenement] or {}) do
		local ok, err = pcall(f, ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end)
-- les premiers abonnés : le roster gardé s'oublie avant que les autres ne le relisent
Opus.Ecoute("GUILD_ROSTER_UPDATE", function () connus = nil end)
Opus.Ecoute("PLAYER_GUILD_UPDATE", function () connus, monNom = nil, nil end)

-- La banque et le journal de guilde appartiennent à une guilde : un personnage d'une autre guilde du même compte ne
-- doit ni les lire, ni les compléter, ni les envoyer à sa guilde à lui. Quand la guilde du personnage est connue, on
-- sort les données de l'autre guilde et on reprend (ou on commence) celles de celle-ci. Rend vrai quand c'est fait ;
-- faux tant que le jeu ne connaît pas encore la guilde (les premières secondes) : rien ne se lit ni ne s'envoie alors.
local guildeActive
function Opus.ActiverGuilde ()
	local db = Opus.db
	if not db then return false end
	local g = IsInGuild() and GetGuildInfo("player") or nil
	if not g or g == "" then return false end
	if guildeActive == g then return true end
	local actuelle = db.banque.guilde
	if actuelle == nil then
		-- les données d'avant cette version : elles sont à la guilde où on les retrouve
		db.banque.guilde, db.journal.guilde = g, g
	elseif actuelle ~= g then
		db.parGuilde[actuelle] = { banque = db.banque, journal = db.journal }
		local autre = db.parGuilde[g]
		db.parGuilde[g] = nil
		db.banque = autre and autre.banque or { evenements = {}, releve = 0, pairs = {} }
		db.journal = autre and autre.journal or { evenements = {}, releve = 0 }
		db.banque.pairs = db.banque.pairs or {}
		db.banque.guilde, db.journal.guilde = g, g
	end
	guildeActive = g
	return true
end
Opus.Ecoute("PLAYER_GUILD_UPDATE", function () guildeActive = nil Opus.ActiverGuilde() end)
Opus.Ecoute("GUILD_ROSTER_UPDATE", function () if not guildeActive then Opus.ActiverGuilde() end end)

-- une action refusée par le jeu (le message « Opus a été bloqué… ») : le jeu ne dit pas laquelle. On la note, avec ce
-- qui était ouvert, dans OpusDB.diagBloque (les 10 dernières), et on la dit une fois dans la discussion : /opus diagbloque
local function Bloque (evenement, addon, fonction)
	if addon ~= "Opus" then return end
	local db = OpusDB
	if not db then return end
	db.diagBloque = db.diagBloque or {}
	local ouvert = {}
	for _, nom in ipairs({ "OpusFenetre", "OpusVolet", "OpusPupitre", "OpusRaidFiche" }) do
		local f = _G[nom]
		if f and f.IsShown and f:IsShown() then ouvert[#ouvert + 1] = nom end
	end
	table.insert(db.diagBloque, 1, { quand = time(), evenement = evenement, fonction = tostring(fonction), combat = InCombatLockdown() and true or nil,
		ouvert = table.concat(ouvert, ","), version = Opus.build or Opus.version })
	while #db.diagBloque > 10 do table.remove(db.diagBloque) end
	if Opus.Msg then Opus.Msg("|cffff8800action refusée par le jeu : " .. tostring(fonction) .. "|r (notée pour le diagnostic, /opus diagbloque)") end
end
Opus.Ecoute("ADDON_ACTION_BLOCKED", function (...) Bloque("bloquée", ...) end)
Opus.Ecoute("ADDON_ACTION_FORBIDDEN", function (...) Bloque("interdite", ...) end)

Opus.Ecoute("ADDON_LOADED", function (nom)
	if nom ~= ADDON then return end
	-- Le flux du site. Le client opus-bridge le dépose à deux endroits : dans nos données sauvegardées (OpusBridgeFeed),
	-- que le jeu réécrit depuis sa mémoire à chaque /reload, donc figées à la dernière vraie connexion ; et, depuis le
	-- client 0.6.0, dans l'addon compagnon OpusBridgeData, un fichier que le jeu relit à chaque /reload sans jamais
	-- l'écrire. On prend le plus récent des deux : tout le reste de l'addon lit OpusBridgeFeed.
	if type(OpusBridgeData) == "table" and (tonumber(OpusBridgeData.recu) or 0) > (type(OpusBridgeFeed) == "table" and tonumber(OpusBridgeFeed.recu) or 0) then
		OpusBridgeFeed = OpusBridgeData
	end
	OpusDB = OpusDB or {}
	Defauts(OpusDB, DEFAUTS)
	Opus.db = OpusDB
	-- 0.25.1 comptait deux fois l'achat d'un onglet : on oublie ces relevés, relus au prochain passage à la banque
	if not OpusDB.ongletsRelus then
		local garde = {}
		for _, e in ipairs(OpusDB.banque.evenements) do if e.q ~= "ong" then garde[#garde + 1] = e end end
		OpusDB.banque.evenements, OpusDB.ongletsRelus = garde, true
	end
end)

-- banque de guilde ouverte ou fermée (les droits des onglets ne se lisent qu'avec la banque ouverte)
local GUILDBANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
Opus.Ecoute("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function (t)
	if t == GUILDBANKER then Opus.banqueOuverte = true end
end)
Opus.Ecoute("GUILDBANKFRAME_OPENED", function () Opus.banqueOuverte = true end)
Opus.Ecoute("GUILDBANKFRAME_CLOSED", function () Opus.banqueOuverte = false end)
Opus.Ecoute("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function (t)
	if t == GUILDBANKER then Opus.banqueOuverte = false end
end)

------------------------------------------------------------------------
-- commandes : /opus
------------------------------------------------------------------------

Opus.commandes = {}

local function Aide ()
	Opus.Msg("version " .. Opus.version .. " — commandes :")
	for _, c in ipairs(Opus.commandes) do
		DEFAULT_CHAT_FRAME:AddMessage("  |cffffd100/opus " .. c.usage .. "|r — " .. c.aide)
	end
end

function Opus.Commande (mot, usage, aide, f)
	table.insert(Opus.commandes, { mot = mot, usage = usage, aide = aide, f = f })
end

SLASH_OPUS1 = "/opus"
SlashCmdList["OPUS"] = function (texte)
	local mot, reste = (texte or ""):match("^%s*(%S*)%s*(.-)%s*$")
	mot = (mot or ""):lower()
	if mot == "" then
		if Opus.Fenetre then Opus.Fenetre() else Aide() end
		return
	end
	for _, c in ipairs(Opus.commandes) do
		if c.mot == mot then c.f(reste) return end
	end
	Aide()
end
Opus.Commande("aide", "aide", "cette liste", Aide)

Opus.Commande("diagbloque", "diagbloque", "les dernières actions d'Opus refusées par le jeu (le message « Opus a été bloqué… »)", function ()
	local liste = OpusDB and OpusDB.diagBloque or {}
	if #liste == 0 then Opus.Msg("aucune action refusée notée.") return end
	for _, b in ipairs(liste) do
		Opus.Msg(("%s · %s · %s%s · ouvert : %s · %s"):format(date("%d/%m %H:%M", b.quand), b.evenement, b.fonction,
			b.combat and " (en combat)" or "", b.ouvert ~= "" and b.ouvert or "rien", b.version or "?"))
	end
end)
