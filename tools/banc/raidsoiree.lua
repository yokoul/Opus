-- le raid de la soirée (0.39) : le choix du raid à l'ouverture, l'instantané de ce raid pris dans le flux du bridge, les
-- avertissements, l'alerte d'instance, la demande relayée (H) et la soirée diffusée (G), l'en-tête E du rapport, le hors
-- butin (voie « divers ») et l'état du rapport. Un seul client (Illustre Inconnu, officier), les vrais fichiers du
-- socle ; les messages d'addon des autres sont remis à la main au récepteur CHAT_MSG_ADDON.
-- lua tools/banc/raidsoiree.lua "$PWD"
local dossier = arg[1]
local temps, horloge = 1000, 1800000000
GetTime = function () return temps end
time = function () return horloge end
date = os.date
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
unpack = table.unpack
tinsert = table.insert

local MOI, CHEF = "Illustre Inconnu", "Rad Chef"
local ROSTER = { { MOI, 1 }, { CHEF, 2 }, { "Seliane Dor", 0 }, { "Brannok Fer", 0 }, { "Vorthas Nuit", 0 } }
local mlJeu = 1                 -- qui est maître du butin dans le jeu (rang dans le raid) : 1 moi, 2 le chef
IsInRaid = function () return true end
IsInGroup = function () return true end
GetNumGroupMembers = function () return #ROSTER end
GetRaidRosterInfo = function (n) local r = ROSTER[n] if r then return r[1], r[2] end end
GetLootMethod = function () return "master", nil, mlJeu end
UnitIsGroupLeader = function () return false end
UnitIsGroupAssistant = function () return false end
UnitIsUnit = function (a, b) return a == "raid1" and b == "player" end
UnitExists = function () return true end
UnitName = function () return MOI end
UnitGUID = function () return nil end
InCombatLockdown = function () return false end
IsGuildLeader = function () return false end
GetGuildInfo = function () return "Opus", "Officier", 1 end

-- l'instance où se trouve le joueur : nil dehors ; { nom, genre, instanceID }
local instance
GetInstanceInfo = function ()
	if not instance then return "Kalimdor", "none", 0, "", 0, 0, false, 1 end
	return instance[1], instance[2], 1, "Normal", 10, 0, false, instance[3]
end
local function Dans (nom, id, genre) instance = nom and { nom, genre or "raid", id } or nil end

-- les objets du jeu : { classe, qualité } ; 12 = objet de quête ; qualité nil : le jeu ne la connaît pas encore
local OBJETS = {
	[1001] = { 4, 4 },          -- épique, en liste (Barrow Deeps)
	[2001] = { 12, 4 },         -- objet de quête
	[2002] = { 4, 1 },          -- commun
	[2003] = { 15, 0 },         -- gris
	[2004] = { 4, 4 },          -- épique, hors liste
	[2005] = { 4, 3 },          -- rare, hors liste
	[2006] = { 4, nil },        -- pas encore connu du jeu
}
C_Item = {
	GetItemInfoInstant = function (id) local o = OBJETS[id] if o then return id, "Armure", "Tissu", "INVTYPE_HAND", "icone", o[1], 1 end end,
	GetItemInfo = function (id) local o = OBJETS[id] if o and o[2] then return "Objet " .. id, "[" .. id .. "]", o[2], 60 end end,
}

local messages, annonces, envois, fenetres, minuteries = {}, {}, {}, {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) messages[#messages + 1] = s end }
StaticPopupDialogs = {} SlashCmdList = {}
StaticPopup_Show = function (nom) fenetres[#fenetres + 1] = nom end
C_ChatInfo = { RegisterAddonMessagePrefix = function () end,
	SendAddonMessage = function (p, m) assert(#m <= 255, "message trop long : " .. #m) envois[#envois + 1] = m return true end }
C_Timer = { After = function (s, f) minuteries[#minuteries + 1] = f end, NewTicker = function () end }
SendChatMessage = function () end

local ecoutes = {}
local Opus = { version = "0.39.0" }
function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
function Opus.Commande () end
function Opus.Msg (s) messages[#messages + 1] = s end
function Opus.Court (n) return (n:gsub("%-", " ")) end
function Opus.MonNom () return MOI end
function Opus.Identifier (n) return { nom = Opus.Court(n), grade = (Opus.Court(n) == CHEF) and 2 or 5 } end
function Opus.Membres () return {} end
function Opus.PeutConfigurer (rang) if rang == nil then return true end return rang == 2 end     -- moi : officier
function Opus.Rafraichir () end
OpusDB = { raid = {} }
local function Charger (f) assert(loadfile(dossier .. "/" .. f))("Opus", Opus) end
Charger("Raid.lua")
local Raid = Opus.Raid
for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
Raid.Annoncer = function (t) annonces[#annonces + 1] = t end
Raid.LienDe = function (id) return "|cffa335ee|Hitem:" .. id .. "::::|h[Objet " .. id .. "]|h|r" end
for _, f in ipairs({ "RaidContrat.lua", "RaidInstantane.lua", "RaidScore.lua", "RaidAttribution.lua", "RaidSuicideKing.lua", "RaidComm.lua", "RaidExport.lua" }) do Charger(f) end

local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function Vider () messages, annonces, envois, fenetres = {}, {}, {}, {} end
-- un texte (tel quel, pas un motif) dans les messages au joueur, les annonces au raid, les messages d'addon partis
local function Parmi (liste, texte) for _, m in ipairs(liste) do if m:find(texte, 1, true) then return m end end return nil end
local function Dit (texte) return Parmi(messages, texte) end
local function Annonce (texte) return Parmi(annonces, texte) end
local function Envoye (texte) return Parmi(envois, texte) end
local function Avancer (s) temps, horloge = temps + s, horloge + s end
local function Minuteries () local t = minuteries minuteries = {} for _, f in ipairs(t) do f() end end
local function Addon (texte, de) for _, f in ipairs(ecoutes.CHAT_MSG_ADDON or {}) do f("OpusRaid", texte, "RAID", de) end end
local function Evenement (e, ...) for _, f in ipairs(ecoutes[e] or {}) do f(...) end end
-- tout oublier : ni soirée, ni journal, ni instantané ; moi maître du butin, dehors
local function Neuf ()
	local db = Raid.db
	db.ouverte, db.soiree, db.instantane, db.historique, db.rapports, db.rapport, db.suivi = nil, nil, nil, nil, nil, nil, nil
	wipe(Raid.attributions)
	Raid.ref = nil
	mlJeu = 1
	Dans(nil)
	minuteries = {}
	Avancer(60)
	Vider()
end

------------------------------------------------------------------------
-- le flux du bridge : trois raids, de VRAIES chaînes d'instantané signées
------------------------------------------------------------------------

local function Instantane (id, tier, jour, souhaits)
	local r = { "E;" .. id .. ";" .. tier .. ";" .. jour .. ";3;12", "P;50;25;15;10" }
	for k = 2, #ROSTER do r[#r + 1] = "J;" .. ROSTER[k][1] .. ";dps;0.5;" .. (k % 2) .. ";0;main" end
	r[#r + 1] = "J;" .. MOI .. ";tank;0;0.2;0;main"
	for _, w in ipairs(souhaits) do r[#r + 1] = "W;" .. w end
	r[#r + 1] = "S;Seliane Dor,Brannok Fer,Vorthas Nuit," .. MOI
	r[#r + 1] = "Z;Vorthas Nuit"
	return Raid.Signer("OLS1:I:" .. table.concat(r, "~"))
end
local I_20 = Instantane("i-p1-20-a", "P1-20", horloge - 3 * 3600, { "3001;Seliane Dor:1", "3002;Brannok Fer:2,Vorthas Nuit:4" })
local I_10 = Instantane("i-p1-10-b", "P1-10", horloge - 1500, { "1001;Seliane Dor:1,Brannok Fer:3" })
local function Flux ()
	OpusBridgeFeed = { raids = {
		maj = horloge - 120,
		officier = true,
		paliers = {
			-- le premier du flux n'a pas d'instantané (aucune liste validée) ; le raid de la soirée est le troisième
			{ code = "P1-5", nom = "Sépulcre Oublié", instances = { "Forgotten Sepulcher" }, instancesId = {}, table = 2,
				compte = { validees = 0, soumises = 3, brouillons = 1 } },
			{ code = "P1-20", nom = "Cœur du Magma", instances = { "Molten Core" }, instancesId = { 409 }, table = 5,
				compte = { validees = 12, soumises = 2, brouillons = 1 } },
			{ code = "P1-10", nom = "Barrow Deeps", instances = { "Barrow Deeps" }, instancesId = { 2791 }, table = 3,
				compte = { validees = 8, soumises = 1, brouillons = 0 } },
		},
		instantanes = { ["P1-20"] = I_20, ["P1-10"] = I_10 },
		rapports = {},
	} }
	return OpusBridgeFeed.raids
end
Flux()

print("0. les chaînes du banc sont de vrais instantanés")
do
	local i, erreur = Raid.DecoderInstantane(I_10)
	Verifie("l'instantané signé de P1-10 se décode (" .. tostring(erreur or "sans erreur") .. ")", i and i.id == "i-p1-10-b" and i.tier == "P1-10" and i.nJoueurs == 5 and i.souhaits[1001] and #i.sk == 4)
	Verifie("une chaîne abîmée est refusée", Raid.DecoderInstantane((I_10:gsub("Seliane", "Selyane", 1))) == nil)
	local raids = Raid.RaidsDuFlux()
	Verifie("trois raids dans le flux, avec l'état de leurs listes", #raids == 3 and raids[3].code == "P1-10" and raids[3].validees == 8 and raids[3].attente == 1 and raids[1].instantane == false and raids[3].instantane == true)
	Verifie("« 8 listes validées · 1 en attente »", Raid.TexteListes(Raid.RaidDuFlux("p1-10")) == "8 listes validées · 1 en attente")
end

print("1. sans soirée : l'ancien comportement, le premier raid du flux qui a un instantané")
Neuf()
do
	local texte, code = Raid.InstantaneDuFlux()
	Verifie("sans code ni soirée : P1-20 (P1-5, premier du flux, n'a pas d'instantané)", texte == I_20 and code == "P1-20")
	local t10, c10 = Raid.InstantaneDuFlux("P1-10")
	Verifie("avec un code : celui de ce raid", t10 == I_10 and c10 == "P1-10")
	Verifie("un raid sans instantané : rien, pas celui d'un autre", Raid.InstantaneDuFlux("P1-5") == nil)
end

print("2. la soirée s'ouvre sur un raid : son instantané est importé, pas le premier du flux")
Neuf()
do
	local ok = Raid.OuvrirSoiree(nil, "P1-10")
	local o, i = Raid.db.ouverte, Raid.db.instantane
	Verifie("soirée ouverte", ok == true and o ~= nil)
	Verifie("Raid.db.ouverte.raid = P1-10, nomRaid = Barrow Deeps", o and o.raid == "P1-10" and o.nomRaid == "Barrow Deeps")
	Verifie("l'instantané importé est celui de P1-10 (" .. tostring(i and i.tier) .. ", " .. tostring(i and i.id) .. ")", i and i.tier == "P1-10" and i.id == "i-p1-10-b")
	Verifie("l'annonce au raid nomme le raid", Annonce("Soirée de guilde ouverte, raid Barrow Deeps (P1-10)") ~= nil)
	local age = "il y a " .. math.floor((horloge - i.date) / 60) .. " min"
	Verifie("le maître du butin dit le raid, l'âge des listes (" .. age .. ") et leur état", Dit("raid de la soirée : Barrow Deeps (P1-10)") and Dit("(" .. age .. ")") and Dit("8 listes validées · 1 en attente")
		and Raid.TexteAge(horloge - 3 * 3600) == "il y a 3 h" and Raid.TexteAge(horloge - 3 * 86400) == "il y a 3 j")
	Verifie("aucun avertissement quand tout va bien", not Dit("aucune liste validée") and not Dit("plus de 15 minutes") and not Dit("ff5555"))
	local g = Envoye("G;1;")
	local c = g and { strsplit(";", g) } or {}
	Verifie("le message G porte le raid en 9e champ (" .. tostring(g) .. ")", #c == 9 and c[9] == "P1-10" and tonumber(c[3]) == o.debut and c[4] == MOI)
	local texte, code = Raid.InstantaneDuFlux()
	Verifie("Raid.InstantaneDuFlux() sans code suit le raid de la soirée", texte == I_10 and code == "P1-10")
	-- rouverte sans changer de listes : pas de second import du même instantané
	local importe = i.importe
	Avancer(30) Vider()
	Raid.db.ouverte = nil
	Raid.OuvrirSoiree(nil, "p1-10")
	Verifie("le code se donne sans casse, et s'écrit comme le flux", Raid.db.ouverte and Raid.db.ouverte.raid == "P1-10")
	Verifie("le même instantané n'est pas réimporté", Raid.db.instantane == i and i.importe == importe and not Dit("instantané i-p1-10-b"))
end

print("3. le raid pressenti d'après l'instance (GetInstanceInfo)")
Neuf()
do
	Verifie("dehors : nil", Raid.RaidPressenti() == nil)
	Dans("N'importe", 2791)
	local code, nom, id = Raid.RaidPressenti()
	Verifie("par l'instanceID (instancesId du flux)", code == "P1-10" and nom == "Barrow Deeps" and id == 2791)
	Dans("MOLTEN CORE", 9999)
	Verifie("par le nom d'instance en anglais, sans casse", Raid.RaidPressenti() == "P1-20")
	Dans("  cœur du magma ", 9999)
	Verifie("par le nom du raid, sans casse", Raid.RaidPressenti() == "P1-20")
	Dans("SEPULCRE OUBLIE", 9998)
	Verifie("sans accents (« SEPULCRE OUBLIE » pour « Sépulcre Oublié »)", Raid.RaidPressenti() == "P1-5")
	Dans("SÉPULCRE OUBLIÉ", 9998)
	Verifie("majuscules accentuées", Raid.RaidPressenti() == "P1-5")
	Dans("Molten Core", 2791)
	Verifie("l'instanceID passe avant le nom", Raid.RaidPressenti() == "P1-10")
	Dans("Deadmines", 36, "party")
	Verifie("une instance inconnue du flux : nil", Raid.RaidPressenti() == nil)
	Dans("Barrow Deeps", 2791, "pvp")
	Verifie("ni raid ni donjon (champ de bataille) : nil", Raid.RaidPressenti() == nil)
end

print("4. /opus raid ouvrir [code]")
Neuf()
do
	local ok = Raid.OuvrirCommande("")
	Verifie("sans code, plusieurs raids, dehors : rien ne s'ouvre", ok == false and Raid.db.ouverte == nil and #annonces == 0)
	Verifie("et les raids sont listés", Dit("quel raid ?") and Dit("/opus raid ouvrir P1-10") and Dit("/opus raid ouvrir P1-20") and Dit("/opus raid ouvrir P1-5"))
	Vider()
	ok = Raid.OuvrirCommande("ZZ-9")
	Verifie("code inconnu : rien ne s'ouvre, les raids sont listés", ok == false and Raid.db.ouverte == nil and Dit("pas de raid « ZZ-9 »") and Dit("/opus raid ouvrir P1-10"))
	Vider()
	ok = Raid.OuvrirCommande("p1-20")
	Verifie("avec un code : ouvre sur ce raid", ok == true and Raid.db.ouverte and Raid.db.ouverte.raid == "P1-20" and Raid.db.instantane and Raid.db.instantane.tier == "P1-20")
	Neuf()
	Dans("Barrow Deeps", 2791)
	ok = Raid.OuvrirCommande("")
	Verifie("sans code, dans l'instance d'un raid : ouvre sur lui, en le disant", ok == true and Raid.db.ouverte and Raid.db.ouverte.raid == "P1-10" and Dit("d'après l'instance où tu es"))
	Neuf()
	local flux = Flux()
	flux.paliers = { flux.paliers[3] }
	ok = Raid.OuvrirCommande("")
	Verifie("sans code, un seul raid sur le site : ouvre sur lui, en le disant", ok == true and Raid.db.ouverte and Raid.db.ouverte.raid == "P1-10" and Dit("le seul ouvert sur le site"))
	Neuf()
	OpusBridgeFeed = nil
	ok = Raid.OuvrirCommande("")
	Verifie("sans flux (pas de bridge) : ouvre sans raid", ok == true and Raid.db.ouverte and Raid.db.ouverte.raid == nil)
	Verifie("avec un avertissement", Dit("soirée ouverte sans raid") and Dit("tout part en Suicide King"))
	Verifie("l'annonce ne nomme aucun raid", Annonce("Soirée de guilde ouverte :") ~= nil)
	local g = Envoye("G;1;")
	local c = g and { strsplit(";", g) } or {}
	Verifie("G : 9e champ vide", #c == 9 and c[9] == "")
	Flux()
end

print("5. les avertissements à l'ouverture")
Neuf()
do
	Raid.OuvrirSoiree(nil, "P1-10")           -- les listes de Barrow Deeps sont sur le poste
	Raid.db.ouverte = nil
	Avancer(30) Vider()
	Raid.OuvrirSoiree(nil, "P1-5")
	Verifie("aucune liste validée, dit en rouge avec les listes en attente", Dit("|cffff5555aucune liste validée pour Sépulcre Oublié (P1-5)|r (4 en attente de validation sur le site)"))
	Verifie("pas d'instantané pour ce raid dans le flux", Dit("pas d'instantané pour Sépulcre Oublié (P1-5) dans le flux du bridge"))
	Verifie("les listes d'un autre raid, dit en rouge", Dit("|cffff5555les listes importées sont celles de Barrow Deeps (P1-10), pas de Sépulcre Oublié (P1-5)|r"))
	Verifie("l'instantané de l'autre raid n'est pas remplacé en silence", Raid.db.instantane and Raid.db.instantane.tier == "P1-10")

	Neuf()
	local flux = Flux()
	flux.maj = horloge - 16 * 60
	Raid.OuvrirSoiree(nil, "P1-10")
	local vieux, age = Raid.FluxVieux()
	Verifie("flux de plus de 15 minutes : dit", vieux == true and age == 16 * 60 and Dit("le flux du site a plus de 15 minutes"))
	Verifie("recharger devient utile", Raid.RechargeUtile() == true)
	Neuf()
	flux = Flux()
	flux.maj = horloge - 14 * 60
	Raid.OuvrirSoiree(nil, "P1-10")
	Verifie("flux de 14 minutes : rien", Raid.FluxVieux() == false and not Dit("plus de 15 minutes") and Raid.RechargeUtile() == false)
	Neuf()
	flux = Flux()
	flux.maj = nil
	Raid.OuvrirSoiree(nil, "P1-10")
	Verifie("flux sans « maj » (bridge d'avant) : rien", Raid.FluxVieux() == false and not Dit("plus de 15 minutes"))

	Neuf()
	flux = Flux()
	flux.officier, flux.instantanes = false, nil
	local ok = Raid.OuvrirSoiree(nil, "P1-10")
	Verifie("pas officier du butin du site : la soirée s'ouvre, sans listes, et c'est dit", ok == true and Raid.db.instantane == nil and Dit("les listes ne viennent qu'aux officiers du butin du site"))
	Verifie("et que tout part en Suicide King", Dit("aucun instantané") and Dit("tout part en Suicide King"))
	Verifie("Raid.InstantaneDuFlux() : rien", Raid.InstantaneDuFlux() == nil and Raid.InstantaneDuFlux("P1-10") == nil)

	Neuf()
	Flux()
	local essai = { id = "essai-1", tier = "", date = horloge, joueurs = {}, souhaits = {}, sk = {}, de = {}, poids = { perso = 50, perdues = 25, dernier = 15, gain = 10 }, essai = true }
	Raid.db.instantane = essai
	ok = Raid.OuvrirSoiree(nil, "P1-10")
	Verifie("un essai en cours garde son instantané d'essai", ok == true and Raid.db.instantane == essai and not Dit("instantané i-p1-10-b"))
end

print("6. l'alerte : dans l'instance d'un autre raid que celui de la soirée")
Neuf()
Flux()
do
	Verifie("sans soirée : rien", Raid.AlerteRaid() == nil)
	Raid.OuvrirSoiree(nil, "P1-10")
	Verifie("dehors : rien", Raid.AlerteRaid() == nil)
	Dans("Barrow Deeps", 2791)
	Verifie("dans l'instance du raid de la soirée : rien", Raid.AlerteRaid() == nil)
	Dans("Deadmines", 36, "party")
	Verifie("dans une instance inconnue du flux : nil", Raid.AlerteRaid() == nil)
	Dans("Molten Core", 409)
	local alerte, code, nom = Raid.AlerteRaid()
	Verifie("dans l'instance d'un autre raid : " .. tostring(alerte), alerte == "tu es dans Cœur du Magma (P1-20), la soirée est ouverte sur Barrow Deeps (P1-10)" and code == "P1-20" and nom == "Cœur du Magma")
	Vider() minuteries = {}
	Evenement("PLAYER_ENTERING_WORLD") Minuteries()
	Verifie("dite en rouge à l'entrée dans l'instance", Dit("|cffff5555tu es dans Cœur du Magma (P1-20)") and Dit("rouvre-la sur Cœur du Magma (P1-20)"))
	Vider()
	Evenement("ZONE_CHANGED_NEW_AREA") Minuteries()
	Verifie("une seule fois par entrée", #messages == 0)
	Dans(nil) Evenement("ZONE_CHANGED_NEW_AREA") Minuteries()
	Dans("Molten Core", 409) Evenement("PLAYER_ENTERING_WORLD") Minuteries()
	Verifie("redite quand on y rentre", Dit("tu es dans Cœur du Magma (P1-20)") ~= nil)
end

print("7. la demande relayée (H) et la soirée diffusée (G)")
Neuf()
do
	-- un autre est maître du butin : la demande part chez lui, avec le raid
	mlJeu = 2
	local ok = Raid.DemanderAuMaitre("ouvrir", CHEF, "P1-10")
	Verifie("Raid.DemanderAuMaitre(\"ouvrir\", ml, code) envoie H;ouvrir;P1-10", ok and envois[#envois] == "H;ouvrir;P1-10")
	Vider()
	Raid.OuvrirSoiree(nil, "P1-20")
	Verifie("ouvrir quand un autre est maître du butin : H;ouvrir;P1-20, rien d'ouvert ici", envois[#envois] == "H;ouvrir;P1-20" and Raid.db.ouverte == nil)
	Vider()
	Raid.DemanderAuMaitre("ouvrir", CHEF)
	Verifie("sans raid : H;ouvrir", envois[#envois] == "H;ouvrir")
	Raid.DemanderAuMaitre("fermer", CHEF, "P1-10")
	Verifie("fermer ne porte pas de raid : H;fermer", envois[#envois] == "H;fermer")

	-- le maître du butin (0.39) répond par G à 9 champs
	Vider() minuteries = {}
	local debut = horloge - 10
	local bien, erreur = pcall(Addon, "G;1;" .. debut .. ";" .. MOI .. ";120;90;45;60;P1-10", CHEF)
	local o = Raid.db.ouverte
	Verifie("G à 9 champs : la soirée s'ouvre ici sur ce raid (" .. tostring(erreur or "sans erreur") .. ")", bien and o and o.raid == "P1-10" and o.nomRaid == "Barrow Deeps" and o.ml == CHEF and o.debut == debut and o.par == MOI)
	Verifie("le message le dit", Dit("soirée de guilde ouverte par " .. MOI) and Dit("raid Barrow Deeps (P1-10)"))
	Verifie("Raid.ref porte le raid et les réglages du maître du butin", Raid.ref and Raid.ref.raid == "P1-10" and Raid.ref.objection == 120 and Raid.ref.seuil == 0.6)
	Verifie("un second qui gère le butin tient les mêmes listes prêtes", Raid.db.instantane and Raid.db.instantane.tier == "P1-10")
	-- la même soirée redite sur un autre raid : celle du maître du butin fait foi
	Addon("G;1;" .. debut .. ";" .. MOI .. ";120;90;45;60;P1-20", CHEF)
	Verifie("la même soirée redite avec un autre raid : suivie", Raid.db.ouverte and Raid.db.ouverte.raid == "P1-20" and Raid.db.ouverte.nomRaid == "Cœur du Magma" and Raid.db.ouverte.debut == debut)
	Addon("G;0;0;;120;90;45;60;", CHEF)
	Verifie("G fermée : la soirée se ferme ici", Raid.db.ouverte == nil)

	-- un maître du butin en 0.38 : G à 8 champs
	Neuf() mlJeu = 2
	bien, erreur = pcall(Addon, "G;1;" .. (horloge - 5) .. ";" .. CHEF .. ";180;120;60;80", CHEF)
	o = Raid.db.ouverte
	Verifie("G à 8 champs (0.38) : lu sans erreur, soirée sans raid (" .. tostring(erreur or "sans erreur") .. ")", bien and o and o.raid == nil and o.nomRaid == nil and o.ml == CHEF and Raid.ref.raid == nil)
	Verifie("aucun instantané importé pour une soirée sans raid", Raid.db.instantane == nil)
	Addon("G;1;" .. (horloge - 5) .. ";" .. CHEF .. ";180;120;60;80;P1-10", "Seliane Dor")
	Verifie("un G qui ne vient pas du maître du butin est ignoré", Raid.db.ouverte and Raid.db.ouverte.raid == nil)

	-- je suis maître du butin : le chef (officier) me demande d'ouvrir
	Neuf()
	bien, erreur = pcall(Addon, "H;ouvrir;P1-10", CHEF)
	o = Raid.db.ouverte
	Verifie("H;ouvrir;P1-10 reçu : j'ouvre sur ce raid, à son nom (" .. tostring(erreur or "sans erreur") .. ")", bien and o and o.raid == "P1-10" and o.par == CHEF and Raid.db.instantane and Raid.db.instantane.tier == "P1-10")
	Verifie("et je diffuse G avec le raid", envois[#envois] and envois[#envois]:match("^G;1;%d+;Rad Chef;%d+;%d+;%d+;%d+;P1%-10$") ~= nil)
	Neuf()
	bien, erreur = pcall(Addon, "H;ouvrir", CHEF)
	o = Raid.db.ouverte
	Verifie("H;ouvrir sans code (0.38) : j'ouvre sans raid (" .. tostring(erreur or "sans erreur") .. ")", bien and o and o.raid == nil and o.par == CHEF)
	Verifie("avec l'avertissement « sans raid choisi »", Dit("soirée ouverte sans raid choisi") ~= nil)
	Verifie("et G part avec un 9e champ vide", envois[#envois] and envois[#envois]:match("^G;1;%d+;Rad Chef;%d+;%d+;%d+;%d+;$") ~= nil)
	Neuf()
	Addon("H;ouvrir;", CHEF)
	Verifie("H;ouvrir; (code vide) : sans raid aussi", Raid.db.ouverte and Raid.db.ouverte.raid == nil)
	Neuf()
	Addon("H;ouvrir;P9-99", CHEF)
	Verifie("un code que ce poste ne connaît pas est gardé tel quel", Raid.db.ouverte and Raid.db.ouverte.raid == "P9-99" and Raid.db.ouverte.nomRaid == nil)
	Neuf()
	Addon("H;ouvrir;P1-10", "Seliane Dor")
	Verifie("une demande d'un joueur ni officier ni chef : refusée (N)", Raid.db.ouverte == nil and Envoye("N;Seliane Dor;") ~= nil)
end

print("8. l'en-tête E du rapport porte le raid et l'instance")
Neuf()
local function Entete (s)
	local r, erreur = Raid.Ouvrir(Raid.Rapport(true, s), "R")
	return r and r[1] or {}, r, erreur
end
local debut1
do
	Raid.OuvrirSoiree(nil, "P1-10")
	Dans("Barrow Deeps", 2791)
	Avancer(120)
	local refus = Raid.DonnerDirect({ id = 1001, lien = Raid.LienDe(1001) }, "Vorthas Nuit")
	Verifie("un objet en liste chez un présent ne se donne pas directement", refus == nil and Raid.db.soiree == nil and Dit("est en liste chez Seliane Dor"))
	Vider()
	local a = Raid.DonnerDirect({ id = 2004, lien = Raid.LienDe(2004) }, "Vorthas Nuit")
	local s = Raid.db.soiree
	Verifie("un objet donné directement : le journal commence, de guilde", a and s and s.guilde and #s.evenements == 2)
	Verifie("le journal note le raid et l'instance", s and s.raid == "P1-10" and s.instance == 2791)
	Avancer(60)
	Dans("Molten Core", 409)
	Raid.DonnerDirect({ id = 2005, lien = Raid.LienDe(2005) }, "Brannok Fer")
	Verifie("l'instance reste la première où un événement s'est noté", s.instance == 2791 and #s.evenements == 4)
	local e, r, erreur = Entete()
	debut1 = s.debut
	Verifie("le rapport se relit (" .. tostring(erreur or "sans erreur") .. ") : un E et quatre événements", r and #r == 5)
	Verifie("E;ML/debut;instantane;ML;debut;fin;P1-10;2791 (" .. table.concat(e, ";") .. ")", #e == 8 and e[1] == "E" and e[2] == MOI .. "/" .. s.debut and e[3] == "i-p1-10-b"
		and e[4] == MOI and tonumber(e[5]) == s.debut and tonumber(e[6]) == s.derniere and e[7] == "P1-10" and e[8] == "2791")
	Verifie("Raid.EnTeteRapport(s, fin) écrit la fin donnée", Raid.EnTeteRapport(s, 42) == table.concat({ "E", MOI .. "/" .. s.debut, "i-p1-10-b", MOI, s.debut, 42, "P1-10", 2791 }, ";"))
	Verifie("les événements gardent leurs champs : T puis A", r[2][1] == "T" and r[2][5] == "2004" and r[3][1] == "A" and r[3][4] == r[2][2])
end

print("9. une soirée rouverte sur un autre raid : un nouveau journal, deux rapports")
do
	local s1 = Raid.db.soiree
	Vider()
	local ok = Raid.FermerSoiree()
	Verifie("soirée fermée, rapport déposé", ok == true and Raid.db.rapports and Raid.db.rapports[MOI .. "/" .. debut1] ~= nil)
	Verifie("la fermeture propose d'envoyer le rapport tout de suite (rechargement)", fenetres[#fenetres] == "OPUS_ENVOYER_RAPPORT" and StaticPopupDialogs.OPUS_ENVOYER_RAPPORT ~= nil)
	Verifie("et dit quand il part", Dit("au prochain rechargement de l'interface (/reload) ou à la déconnexion") ~= nil)
	Avancer(600)
	Raid.OuvrirSoiree(nil, "P1-20")
	Verifie("rouverte sur P1-20 : ses listes sont importées", Raid.db.instantane and Raid.db.instantane.tier == "P1-20")
	Avancer(60)
	Raid.DonnerDirect({ id = 2004, lien = Raid.LienDe(2004) }, "Seliane Dor")
	local s2 = Raid.db.soiree
	Verifie("un nouveau journal, sur le nouveau raid", s2 ~= s1 and s2.raid == "P1-20" and s2.debut ~= s1.debut and #s2.evenements == 2)
	Verifie("l'ancien est archivé dans Raid.db.historique", Raid.db.historique and #Raid.db.historique == 1 and Raid.db.historique[1] == s1 and s1.raid == "P1-10")
	local e1, e2 = Entete(s1), Entete(s2)
	Verifie("deux rapports, chacun dans son raid (" .. tostring(e1[7]) .. ";" .. tostring(e1[8]) .. " et " .. tostring(e2[7]) .. ";" .. tostring(e2[8]) .. ")",
		e1[2] ~= e2[2] and e1[7] == "P1-10" and e1[8] == "2791" and e2[7] == "P1-20" and e2[8] == "409" and e2[3] == "i-p1-20-a")
	local n = 0 for _ in pairs(Raid.db.rapports) do n = n + 1 end
	Raid.Deposer(true)
	local n2 = 0 for _ in pairs(Raid.db.rapports) do n2 = n2 + 1 end
	Verifie("deux dépôts pour le bridge, un par soirée", n == 1 and n2 == 2 and Raid.db.rapports[e2[2]] and Raid.db.rapports[e2[2]].chaine:find("OLS1:R:E;", 1, true) == 1)
	Verifie("Raid.Soirees() : les deux, la plus récente en premier", #Raid.Soirees() == 2 and Raid.Soirees()[1] == s2)
	-- la même soirée, même raid, un objet de plus : pas de troisième journal
	Avancer(60)
	Raid.DonnerDirect({ id = 2005, lien = Raid.LienDe(2005) }, "Brannok Fer")
	Verifie("un objet de plus dans le même raid : le même journal", Raid.db.soiree == s2 and #s2.evenements == 4 and #Raid.db.historique == 1)
end

print("10. sans raid ni instance : les deux champs de l'en-tête sont vides")
Neuf()
do
	OpusBridgeFeed = nil
	Raid.OuvrirSoiree()
	Avancer(60)
	Raid.DonnerDirect({ id = 2004, lien = Raid.LienDe(2004) }, "Seliane Dor")
	local s = Raid.db.soiree
	local e = Entete()
	Verifie("E;…;;  (" .. table.concat(e, ";") .. ")", s and s.raid == nil and s.instance == nil and #e == 8 and e[3] == "" and e[7] == "" and e[8] == "")
	Verifie("la chaîne finit bien par « ;; » avant le premier événement", Raid.Rapport(true):find(";" .. s.derniere .. ";;~T;", 1, true) ~= nil)
	-- un journal commencé sans raid prend celui de la soirée quand elle le dit
	Flux()
	Raid.db.ouverte.raid = "P1-10"
	Dans("Barrow Deeps", 2791)
	Avancer(60)
	Raid.DonnerDirect({ id = 2005, lien = Raid.LienDe(2005) }, "Brannok Fer")
	e = Entete()
	Verifie("un journal commencé sans raid prend le raid de la soirée, et l'instance du premier événement noté dedans", Raid.db.soiree == s and e[7] == "P1-10" and e[8] == "2791")
end

print("11. hors butin")
Neuf()
Flux()
do
	Verifie("objet de quête (classe 12) : hors butin", select(2, Raid.HorsButin(2001)) == "quete" and Raid.HorsButin(2001) == true)
	Verifie("objet commun (qualité 1) : hors butin", select(2, Raid.HorsButin(2002)) == "commun" and Raid.HorsButin(2002) == true)
	Verifie("objet gris (qualité 0) : hors butin", select(2, Raid.HorsButin(2003)) == "commun")
	Verifie("objet épique non marqué : non", Raid.HorsButin(2004) == false)
	Verifie("objet rare non marqué : non", Raid.HorsButin(2005) == false)
	Verifie("qualité pas encore connue du jeu : non", Raid.HorsButin(2006) == false)
	Verifie("un lien ou un id en texte se lit, n'importe quoi : non", Raid.HorsButin("2002") == true and Raid.HorsButin(nil) == false and Raid.HorsButin("x") == false)
	Raid.MarquerHorsButin(2004, true)
	Verifie("marqué par le maître du butin : hors butin", select(2, Raid.HorsButin(2004)) == "marque" and Raid.HorsButin(2004) == true)
	Verifie("la marque est gardée dans Raid.db.reglages.horsButin", OpusDB.raid.reglages.horsButin and OpusDB.raid.reglages.horsButin[2004] == true)
	Raid.MarquerHorsButin(2004, false)
	Verifie("démarqué : il ne l'est plus, et rien ne reste", Raid.HorsButin(2004) == false and OpusDB.raid.reglages.horsButin[2004] == nil)
	Vider()
	Raid.Executer("horsbutin |cffa335ee|Hitem:2005::::|h[Objet 2005]|h|r")
	Verifie("/opus raid horsbutin <lien> marque", Raid.HorsButin(2005) == true and Dit("est hors butin") ~= nil)
	Vider()
	Raid.Executer("horsbutin")
	Verifie("/opus raid horsbutin liste les objets marqués", Dit("1 objet marqué hors butin") and Dit("  2005 — "))
	Raid.Executer("horsbutin 2005 non")
	Verifie("/opus raid horsbutin <id> non démarque", Raid.HorsButin(2005) == false and Dit("n'est plus marqué hors butin") ~= nil)
	Vider()
	Raid.Executer("horsbutin")
	Verifie("plus rien de marqué", Dit("aucun objet marqué hors butin") ~= nil)
end

print("12. « Donner à… » : un événement A de voie « divers »")
local sDivers
do
	Raid.OuvrirSoiree(nil, "P1-10")
	Dans("Barrow Deeps", 2791)
	Avancer(60) Vider()
	local o = { id = 2001, lien = Raid.LienDe(2001) }
	local a = Raid.DonnerDirect(o, "Vorthas Nuit")
	local s = Raid.db.soiree
	sDivers = s
	local t, e = s and s.evenements[1], s and s.evenements[2]
	Verifie("T puis A", t and e and t.lettre == "T" and t.item == 2001 and #t.presents == 5 and e.lettre == "A" and e.tombe == t.id)
	Verifie("A de voie « divers », à l'attributaire (" .. tostring(e and e.voie) .. ")", e and e.voie == "divers" and e.attributaire == "Vorthas Nuit")
	Verifie("l'attribution est marquée « divers », attribuée", a and a.divers == true and a.etat == "attribue" and o.attribution == a)
	Verifie("l'annonce dit « hors butin »", Annonce("attribué à Vorthas Nuit (hors butin, donné par le maître du butin)") ~= nil)
	Verifie("le résultat part aux addons du raid (R)", Envoye("R;1;attribue;Vorthas Nuit;2001") ~= nil)
	local _, r = Entete()
	Verifie("dans le rapport : A;id;date;tombe;attributaire;divers", r and r[3] and r[3][1] == "A" and r[3][5] == "Vorthas Nuit" and r[3][6] == "divers" and #r[3] == 6)
	Verifie("le Suicide King de la soirée n'a pas bougé", table.concat(s.sk, ",") == "Seliane Dor,Brannok Fer,Vorthas Nuit," .. MOI and not s.skBouge)
	Verifie("donné deux fois : la même attribution, rien de plus au journal", Raid.DonnerDirect(o, "Seliane Dor") == a and #s.evenements == 2)
	-- sans instantané ce soir : l'annonce le dit
	Raid.db.instantane = nil
	Vider()
	Raid.DonnerDirect({ id = 2004, lien = Raid.LienDe(2004) }, "Seliane Dor")
	Verifie("sans instantané : « hors butin … sans liste ce soir », voie « divers » aussi", Annonce("(hors butin, donné par le maître du butin, sans liste ce soir)") and s.evenements[#s.evenements].voie == "divers")
end

print("13. après /reload : la voie « divers » se relit dans le journal comme « attribue »")
do
	local s = Raid.db.soiree
	-- une remise notée pour le premier, rien pour le second
	Raid.NoterDans(s, "M", { attribution = s.evenements[2].id, destinataire = "Vorthas Nuit", mode = "maitre" })
	wipe(Raid.attributions)
	s.attributionsGardees = nil
	Vider()
	local bien, erreur = pcall(Evenement, "PLAYER_LOGIN")
	local a1, a2 = Raid.attributions[1], Raid.attributions[2]
	Verifie("le journal est relu sans erreur (" .. tostring(erreur or "sans erreur") .. ") : deux attributions", bien and #Raid.attributions == 2 and Dit("2 annonces relues dans le journal") ~= nil)
	Verifie("état « attribue », pas « divers »", a1 and a1.etat == "attribue" and a2 and a2.etat == "attribue")
	Verifie("marquées « divers », avec leur attributaire", a1 and a1.divers == true and a1.attributaire == "Vorthas Nuit" and a2.divers == true and a2.attributaire == "Seliane Dor")
	Verifie("la remise du premier est retrouvée, le second reste à remettre", a1 and a1.remis == "Vorthas Nuit" and a2.remis == nil)
	Verifie("rien à trancher", not Dit("interrompues par le rechargement") and Raid.ToursEnCours() == 0)
end

print("14. l'état du rapport, d'après ce que le site dit avoir reçu")
do
	local flux = Flux()
	local s = Raid.db.soiree
	local id = s.ml .. "/" .. s.debut
	local texte, sens = Raid.EtatRapport()
	Verifie("soirée ouverte, rien reçu : « en cours » (" .. tostring(texte) .. ")", texte and texte:find("^en cours") and sens == "neutre")
	Raid.db.instantane = nil
	Vider()
	Verifie("soirée fermée", Raid.FermerSoiree() == true)
	local n = #s.evenements
	texte, sens = Raid.EtatRapport()
	Verifie("déposé, pas encore parti (" .. tostring(texte) .. ")", texte and texte:find("^déposé, pas encore parti") and sens == "afaire" and Raid.db.rapports[id] ~= nil)
	local depot = Raid.db.rapports[id]
	Raid.db.rapports[id] = nil
	texte, sens = Raid.EtatRapport()
	Verifie("pas encore déposé (" .. tostring(texte) .. ")", texte and texte:find("^pas encore déposé") and sens == "afaire")
	Raid.db.rapports[id] = depot
	flux.rapports = { { id = "Un Autre/1", raid = "P1-10", etat = "validated", n = 99 }, { id = id, raid = "P1-10", etat = "imported", n = n } }
	texte, sens = Raid.EtatRapport()
	Verifie("reçu par le site, n ≥ le journal (" .. tostring(texte) .. ")", texte == "reçu par le site (" .. n .. " événements)" and sens == "fait")
	flux.rapports[2].n = n + 3
	Verifie("reçu, n plus grand que le journal : reçu aussi", Raid.EtatRapport() == "reçu par le site (" .. (n + 3) .. " événements)")
	flux.rapports[2].n = 2
	texte, sens = Raid.EtatRapport()
	Verifie("reçu en partie (" .. tostring(texte) .. ")", texte and texte:find("reçu en partie (2 événements sur " .. n .. ")", 1, true) == 1 and sens == "cours")
	flux.rapports[2].etat = "review"
	flux.rapports[2].n = n
	Verifie("en revue sur le site : reçu", select(2, Raid.EtatRapport()) == "fait" and Raid.EtatRapport():find("^reçu par le site"))
	flux.rapports[2].etat, flux.rapports[2].raid = "a_rattacher", ""
	texte, sens = Raid.EtatRapport()
	Verifie("a_rattacher (" .. tostring(texte) .. ")", texte == "reçu, à ranger dans un raid par un officier" and sens == "afaire")
	flux.rapports[2].etat = "validated"
	texte, sens = Raid.EtatRapport()
	Verifie("validated (" .. tostring(texte) .. ")", texte == "validé sur le site" and sens == "fait")
	Verifie("une soirée de l'historique se demande aussi", Raid.EtatRapport({ ml = "Un Autre", debut = 1, guilde = true, evenements = { {} } }) == "validé sur le site")
	OpusBridgeFeed = nil
	Verifie("sans flux : déposé, pas encore parti", Raid.EtatRapport():find("^déposé, pas encore parti") ~= nil)
	Verifie("rien à dire : pas de journal, essai, soirée hors guilde", Raid.EtatRapport({ ml = MOI, debut = 1, guilde = true, evenements = {} }) == nil
		and Raid.EtatRapport({ ml = MOI, debut = 1, guilde = true, instantane = "essai-1", evenements = { {} } }) == nil
		and Raid.EtatRapport({ ml = MOI, debut = 1, evenements = { {} } }) == nil)
	local copies, completes = Raid.CopiesGardees()
	Verifie("aucune copie gardée d'un autre maître du butin", copies == 0 and completes == 0)
	Raid.db.rapports["Rad Chef/5"] = { id = "Rad Chef/5", copie = true, de = CHEF, complet = true, n = 3, chaine = "x" }
	Raid.db.rapports["Rad Chef/9"] = { id = "Rad Chef/9", copie = true, de = CHEF, n = 1, chaine = "x" }
	copies, completes = Raid.CopiesGardees()
	Verifie("Raid.CopiesGardees() : deux copies, dont une complète", copies == 2 and completes == 1)
end

print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
