-- « déjà reçu » : un objet reçu n'est plus proposé au même joueur ; le maître du butin note un objet reçu ailleurs
-- (le montage à plusieurs clients est celui de tours.lua)
local dossier = arg[1]
local temps, horloge = 1000, 1800000000
GetTime = function () return temps end
time = function (t) if t then return os.time(t) end return horloge end
date = os.date
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
unpack = table.unpack
tinsert = table.insert
local ML, CHEF = "Illustre Inconnu", "Rad Chef"
ROSTER = { { ML, 1 }, { CHEF, 2 }, { "Seliane Dor", 0 }, { "Brannok Fer", 0 }, { "Vorthas Nuit", 0 }, { "Mira Lune", 0 }, { "Tobin Gris", 0 } }
local actif
local clients, file, minuteries = {}, {}, {}
local groupe, mlJeu = true, 1
IsInRaid = function () return groupe end
IsInGroup = function () return groupe end
GetNumGroupMembers = function () return #ROSTER end
GetRaidRosterInfo = function (n) local r = ROSTER[n] if r then return r[1], r[2] end end
GetLootMethod = function () return "master", nil, mlJeu end
UnitIsGroupLeader = function (u) return u == "player" and actif.nom == CHEF end
UnitIsUnit = function (a, b) return b == "player" and actif.nom == ROSTER[mlJeu][1] end
UnitExists = function () return true end
UnitName = function () return actif.nom end
UnitGUID = function () return actif.nom end
InCombatLockdown = function () return false end
IsGuildLeader = function () return false end
GetGuildInfo = function () return "Opus", "Officier", actif.nom == CHEF and 1 or 3 end
C_GuildInfo = { GuildControlGetRankFlags = function (r) return { [22] = r == 2 } end }
C_ChatInfo = { RegisterAddonMessagePrefix = function () end, SendAddonMessage = function (p, m, c)
	assert(#m <= 255, "message trop long : " .. #m)
	file[#file + 1] = { de = actif.nom, p = p, m = m } return true end }
StaticPopupDialogs = {} SlashCmdList = {} DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) print("  " .. s) end }
StaticPopup_Show = function (n, t) print("  [confirmation " .. n .. "]" .. tostring(t or "")) end
C_Timer = { After = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f, c = actif } end,
	NewTicker = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f, c = actif, tous = s } end }
SendChatMessage = function (m) print("  [chat " .. actif.nom .. "] " .. m) end
GetItemInfoInstant = function (id) return id, "Armure", "Tissu", "INVTYPE_HAND", "icone", 4, 1 end
GetItemInfo = function (id) return "Objet " .. id, nil, 4, 60 end
GetInventoryItemLink = function (u, case) return "|Hitem:" .. (5000 + #actif.nom) .. ":0:0:0:0:0:0|h[Gants]|h" end
GetNumSubgroupMembers = function () return 0 end
UnitIsConnected = function () return false end
InspectFrame = nil
local VERB = os.getenv("VERB")
local function Client (nom, reglages)
	local Opus = { commandes = {}, recepteurs = {} }
	local ecoutes = {}
	function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
	function Opus.Commande () end
	function Opus.Msg (s) if VERB then print("  [" .. nom .. "] " .. s) end end
	function Opus.Court (n) return (n:gsub("%-", " ")) end
	function Opus.MonNom () return nom end
	function Opus.Identifier (n) return { nom = Opus.Court(n), grade = (Opus.Court(n) == CHEF) and 2 or 5 } end
	function Opus.Membres () return {} end
	function Opus.PeutConfigurer (rang) if rang == nil then rang = nom == CHEF and 2 or 5 end return rang == 2 end
	function Opus.Rafraichir () end
	local c = { nom = nom, Opus = Opus, ecoutes = ecoutes, dit = {} }
	actif = c
	c.db = { raid = { reglages = reglages or {} } }
	OpusDB = c.db
	Opus.Raid = nil
	local function Charger (fichier) assert(loadfile(dossier .. "/" .. fichier))("Opus", Opus) end
	Charger("Raid.lua")
	local Raid = Opus.Raid
	Raid.Commande = Raid.Commande or function () end
	for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
	Raid.db = OpusDB.raid
	Raid.db.droits = { ml = true, officier = true, tous = true }
	Raid.MembresDuRaid = function () local l = {} for _, r in ipairs(ROSTER) do l[#l + 1] = { nom = r[1], sur = true } end return l end
	function Raid.Annoncer (t) c.dit[#c.dit + 1] = t if VERB then print("  [" .. nom .. " /raid] " .. t) end end
	Raid.AncienActif = function () return false end
	Raid.Figurant = function () return false end
	Raid.LienDe = function (id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[Objet " .. id .. "]|h|r" end
	Raid.LienAJour = function (l) return l end
	Raid.TexteAnnonce = function (lien, r, fin) return lien .. (fin or "") end
	Raid.Liste = function (s) local t = {} for n in tostring(s or ""):gmatch("[^,]+") do t[#t + 1] = n end return t end
	for _, fch in ipairs({ "RaidContrat.lua", "RaidScore.lua", "RaidEquipement.lua", "RaidAttribution.lua", "RaidExport.lua", "RaidSuicideKing.lua", "RaidComm.lua", "RaidVote.lua" }) do Charger(fch) end
	Raid.RafraichirVote = function () end
	Raid.OuvrirDecision = function () end
	c.Raid = Raid
	return c
end
local function Instantane ()
	local i = { id = "raid-1", taille = 5, poids = { perso = 50, perdues = 25, dernier = 15, gain = 10 }, joueurs = {}, souhaits = {}, sk = {}, de = {} }
	for k, r in ipairs(ROSTER) do i.joueurs[r[1]] = { perdues = 0, dernier = 0, gain = 0 } i.sk[k] = r[1] end
	i.souhaits[100] = { { nom = "Seliane Dor", rang = 1 }, { nom = "Brannok Fer", rang = 2 }, { nom = "Vorthas Nuit", rang = 3 } }
	i.souhaits[200] = { { nom = "Seliane Dor", rang = 1 }, { nom = "Brannok Fer", rang = 2 }, { nom = "Vorthas Nuit", rang = 3 }, { nom = "Mira Lune", rang = 4 }, { nom = "Tobin Gris", rang = 5 }, { nom = "Absente Loin", rang = 1 } }
	i.souhaits[300] = { { nom = "Seliane Dor", rang = 1 } }
	i.joueurs["Absente Loin"] = { perdues = 0, dernier = 0, gain = 0 }
	return i
end
for _, r in ipairs(ROSTER) do clients[r[1]] = Client(r[1], r[1] == ML and { duree_objection = 120 } or {}) end
clients[ML].Raid.db.instantane = Instantane()
local function Avec (nom, f) actif = clients[nom] OpusDB = actif.db return f(actif.Raid) end
local function Livrer ()
	while #file > 0 do
		local m = table.remove(file, 1)
		for _, r in ipairs(ROSTER) do
			local c = clients[r[1]]
			if c and not c.sourd then actif = c OpusDB = c.db for _, f in ipairs(c.ecoutes.CHAT_MSG_ADDON or {}) do f(m.p, m.m, "RAID", m.de) end end
		end
	end
end
local function Avancer (s)
	local fin = temps + s
	while true do
		table.sort(minuteries, function (a, b) return a.t < b.t end)
		local m = minuteries[1]
		if not m or m.t > fin then break end
		table.remove(minuteries, 1)
		horloge = horloge + (m.t - temps) temps = m.t
		actif = m.c OpusDB = m.c.db
		m.f()
		if m.tous then m.t = temps + m.tous minuteries[#minuteries + 1] = m end
		Livrer()
	end
	horloge = horloge + (fin - temps) temps = fin
end
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function Evenement (nom, e, ...) actif = clients[nom] OpusDB = actif.db for _, f in ipairs(actif.ecoutes[e] or {}) do f(...) end end
local M = clients[ML].Raid

local function Candidats (id)
	local r = Avec(ML, function (R) return R.Proposer(id, R.Presents()) end)
	local t = {}
	for _, c in ipairs(r.candidats) do t[#t + 1] = c.nom:match("^%S+") end
	return table.concat(t, ","), table.concat(r.servis, ","), r
end
Avec(ML, function (R) R.OuvrirSoiree() end) Livrer() Avancer(5)

print("1. deux fois le même objet sur un boss (les deux jetons du 23/12) : le servi n'est plus proposé")
Verifie("au départ : Seliane, Brannok, Vorthas", Candidats(100) == "Seliane,Brannok,Vorthas")
local a1 = Avec(ML, function (R) return R.Lancer({ id = 100, lien = R.LienDe(100) }) end) Livrer()
Verifie("premier jeton proposé à Seliane", a1.propose == "Seliane Dor")
Avancer(130) Livrer()
Verifie("attribué à Seliane", a1.etat == "attribue" and a1.attributaire == "Seliane Dor")
local c, servis = Candidats(100)
Verifie("second jeton : Seliane n'est plus candidate (" .. c .. " ; déjà reçu : " .. servis .. ")", c == "Brannok,Vorthas" and servis == "Seliane Dor")
local a2 = Avec(ML, function (R) return R.Lancer({ id = 100, lien = R.LienDe(100) }) end) Livrer()
Verifie("proposé à Brannok", a2.propose == "Brannok Fer")
Verifie("Seliane, servie, n'est plus comptée candidate : elle pourra voter", not a2.candidats["Seliane Dor"] and a2.candidats["Vorthas Nuit"])
Verifie("les autres objets de sa liste ne bougent pas", Candidats(300) == "Seliane")

print("2. « déjà reçu ailleurs », noté par le maître du butin")
local avant = #M.db.soiree.evenements
Verifie("refusé pendant le tour de cet objet", Avec(ML, function (R) return R.NoterDejaRecu(100, "Vorthas Nuit") end) == false and #M.db.soiree.evenements == avant)
Avancer(130) Livrer()
Verifie("second jeton attribué à Brannok", a2.attributaire == "Brannok Fer")
clients["Mira Lune"].Raid.db.droits = { ml = true }
Verifie("un joueur ne peut pas le noter", Avec("Mira Lune", function (R) return R.NoterDejaRecu(200, "Seliane Dor") end) == false)
local dits = #clients[ML].dit
Verifie("noté par le maître du butin", Avec(ML, function (R) return R.NoterDejaRecu(200, "Seliane Dor") end) == true)
local ev = M.db.soiree.evenements
Verifie("au rapport : un objet reçu hors Opus (T sans présents, A voie suivi)", ev[#ev].lettre == "A" and ev[#ev].voie == "suivi" and ev[#ev].attributaire == "Seliane Dor"
	and ev[#ev - 1].lettre == "T" and ev[#ev - 1].item == 200 and #ev[#ev - 1].presents == 0 and ev[#ev].tombe == ev[#ev - 1].id)
Verifie("annoncé au raid : " .. tostring(clients[ML].dit[#clients[ML].dit]), #clients[ML].dit == dits + 1 and clients[ML].dit[#clients[ML].dit]:find("a déjà", 1, true))
c, servis = Candidats(200)
Verifie("Seliane n'est plus candidate pour cet objet (" .. c .. ")", c == "Brannok,Vorthas,Mira,Tobin" and servis == "Seliane Dor")
local n = #ev
Verifie("le noter deux fois n'écrit rien de plus", Avec(ML, function (R) return R.NoterDejaRecu(200, "Seliane Dor") end) == true and #M.db.soiree.evenements == n)
local rapport = Avec(ML, function (R) return R.Rapport(true) end)
Verifie("le rapport le porte", rapport and rapport:find(";déjà reçu ailleurs;200;~", 1, true) and rapport:find(";Seliane Dor;suivi", 1, true))

print("3. erreur de clic : le remettre candidat")
Verifie("remis candidat", Avec(ML, function (R) return R.NoterDejaRecu(200, "Seliane Dor", true) end) == true and (Candidats(200)) == "Seliane,Brannok,Vorthas,Mira,Tobin")
Verifie("rien de plus au journal", #M.db.soiree.evenements == n)
Verifie("noté de nouveau : plus candidate, sans doublon au journal", Avec(ML, function (R) return R.NoterDejaRecu(200, "Seliane Dor") end) == true
	and (Candidats(200)) == "Brannok,Vorthas,Mira,Tobin" and #M.db.soiree.evenements == n)

print("4. tous les candidats présents l'ont déjà : l'objet part au Suicide King")
Avec(ML, function (R) R.NoterDejaRecu(300, "Seliane Dor") end)
local _, _, r3 = Candidats(300)
Verifie("plus aucun candidat", #r3.candidats == 0 and #r3.servis == 1)
local a3 = Avec(ML, function (R) return R.Lancer({ id = 300, lien = R.LienDe(300) }) end) Livrer()
Verifie("Suicide King", a3.etat == "sk")
Avancer(200) Livrer()

print("4 bis. la date où il l'a reçu : c'est elle qui part au rapport")
do
	local jour = 86400
	horloge = math.floor(horloge)        -- en jeu, time() est un entier
	local function Dite (texte) return Avec(ML, function (R) return R.DateDite(texte) end) end
	local il_y_a_10j = horloge - 10 * jour
	local t = Dite(os.date("%d/%m/%Y", il_y_a_10j))
	Verifie("jj/mm/aaaa : ce jour-là à midi", t and os.date("%Y%m%d %H", t) == os.date("%Y%m%d", il_y_a_10j) .. " 12")
	Verifie("jj/mm sans année : pareil", Dite(os.date("%d/%m", il_y_a_10j)) == t)
	Verifie("jj/mm/aa", Dite(os.date("%d/%m/%y", il_y_a_10j)) == t)
	Verifie("vide ou aujourd'hui : maintenant", Dite("") == horloge and Dite(os.date("%d/%m/%Y", horloge)) == horloge)
	Verifie("sans année, un jour pas encore passé cette année : l'an dernier", os.date("%Y", Dite(os.date("%d/%m", horloge + 30 * jour))) + 1 == tonumber(os.date("%Y", horloge + 30 * jour)) or os.date("%Y", horloge + 30 * jour) ~= os.date("%Y", horloge))
	Verifie("une date à venir est refusée", Dite(os.date("%d/%m/%Y", horloge + 3 * jour)) == nil)
	Verifie("une date illisible, un jour qui n'existe pas", Dite("hier") == nil and Dite("31/02/2026") == nil and Dite("12/13") == nil)
	Verifie("noté avec sa date", Avec(ML, function (R) return R.NoterDejaRecu(200, "Tobin Gris", false, t) end) == true)
	local ev = M.db.soiree.evenements
	Verifie("T et A portent la date de réception, pas celle de la note", ev[#ev].t == t and ev[#ev - 1].t == t and ev[#ev].attributaire == "Tobin Gris")
	Verifie("annoncé avec le jour : " .. tostring(clients[ML].dit[#clients[ML].dit]), clients[ML].dit[#clients[ML].dit]:find(" le " .. os.date("%d/%m", t), 1, true))
	local rapport = Avec(ML, function (R) return R.Rapport(true) end)
	Verifie("le rapport porte cette date", rapport:find(";" .. t .. ";" .. ev[#ev].tombe .. ";Tobin Gris;suivi", 1, true))
	Verifie("Tobin n'est plus candidat, bien que reçu il y a dix jours", (Candidats(200)) == "Brannok,Vorthas,Mira")
end

print("5. la mémoire du poste : les soirées des dix derniers jours ; au-delà, l'instantané du site fait foi")
Avec(ML, function (R) R.FermerSoiree() end) Livrer() Avancer(5)
horloge = horloge + 2 * 86400
Verifie("deux jours après, autre soirée : Seliane toujours hors des candidats du jeton", Candidats(100) == "Vorthas")
horloge = horloge + 11 * 86400
Verifie("treize jours après : le poste ne s'en souvient plus (le site l'a retirée de l'instantané)", Candidats(100) == "Seliane,Brannok,Vorthas")

print("6. en essai, rien n'est retiré (on rejoue le même objet)")
horloge = horloge - 11 * 86400
M.db.instantane.essai = true
M.CandidatsEssai = function (i, id) return i.souhaits[id] or {} end
Verifie("essai : tous candidats", Candidats(100) == "Seliane,Brannok,Vorthas")

print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
