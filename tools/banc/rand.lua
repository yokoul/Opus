-- « au rand » : un invité est intéressé, l'objet part au /rand du jeu ; le maître du butin confirme le gagnant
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

-- deux invités dans le raid : hors de la guilde (Identifier ne les connaît pas)
ROSTER[#ROSTER + 1] = { "Pug Premier", 0 }
ROSTER[#ROSTER + 1] = { "Pug Second", 0 }
for _, r in ipairs(ROSTER) do
	local c = clients[r[1]]
	if c then
		local connu = c.Raid.Identifier
		c.Raid.Identifier = function (n, ...) if tostring(n):match("^Pug") then return nil end return connu(n, ...) end
		c.Raid.Nomme = function (n) for _, x in ipairs(ROSTER) do if x[1] == n or x[1]:match("^(%S+)") == n then return x[1] end end return nil end
	end
end
RANDOM_ROLL_RESULT = "%s obtient un %d (%d-%d)"
local function Jet (qui, n, mini, maxi) Evenement(ML, "CHAT_MSG_SYSTEM", string.format(RANDOM_ROLL_RESULT, qui, n, mini or 1, maxi or 100)) end
local function Dernier () return clients[ML].dit[#clients[ML].dit] end
local function Journal () local t = {} for _, e in ipairs(M.db.soiree.evenements) do t[#t + 1] = e.lettre .. (e.voie and (":" .. e.voie) or "") end return table.concat(t, " ") end
Avec(ML, function (R) R.OuvrirSoiree() end) Livrer() Avancer(5)
Verifie("la soirée s'ouvre avec deux invités sur neuf (seuil de guilde à 50 %)", M.db.ouverte ~= nil)

print("1. un invité gagne")
local o1 = { id = 100, lien = M.LienDe(100) }
local a1 = Avec(ML, function (R) return R.LancerRand(o1) end)
Verifie("au rand, annoncé au raid : " .. tostring(Dernier()), a1 and a1.etat == "rand" and o1.attribution == a1 and Dernier():find("/rand", 1, true))
Verifie("un joueur ne peut pas lancer un rand", (function () clients["Mira Lune"].Raid.db.droits = { ml = true } return Avec("Mira Lune", function (R) return R.LancerRand({ id = 300, lien = "x" }) end) end)() == nil)
Jet("Seliane", 40) Jet("Pug Premier", 87) Jet("Brannok Fer", 87) Jet("Seliane", 99) Jet("Mira Lune", 55, 1, 1000) Jet("Tobin Gris", 12, 50, 100)
local c = Avec(ML, function (R) return R.ClassementRand(a1) end)
Verifie("jets lus : le premier de chacun, de 1 à 100 seulement, prénom reconnu", #c == 3 and a1.jets["Seliane Dor"] == 40)
Verifie("à jet égal, le premier lancé devant ; l'invité est dit invité", c[1].nom == "Pug Premier" and c[1].invite and c[2].nom == "Brannok Fer" and not c[2].invite)
Avancer(40)
Verifie("rien ne part tout seul à la fin du temps", a1.etat == "rand")
Verifie("la soirée ne se ferme pas pendant un rand", Avec(ML, function (R) return R.ToursEnCours() end) == 1)
local sk = table.concat(M.db.soiree.sk, ",")
Verifie("donné au meilleur jet", Avec(ML, function (R) return R.DonnerRand(a1) end) == true and a1.etat == "attribue" and a1.attributaire == "Pug Premier")
Verifie("voie « invite », le Suicide King n'a pas bougé : " .. Journal(), Journal():match("T A:invite$") and table.concat(M.db.soiree.sk, ",") == sk)
Verifie("annoncé : " .. tostring(Dernier()), Dernier():find("invité, au rand : 87", 1, true))

print("2. l'invité déjà servi gagne encore : le maître du butin donne au suivant, un membre qui l'a en liste")
local o2 = { id = 200, lien = M.LienDe(200) }
local a2 = Avec(ML, function (R) return R.LancerRand(o2) end)
Jet("Pug Premier", 95) Jet("Vorthas Nuit", 60) Jet("Pug Second", 20)
c = Avec(ML, function (R) return R.ClassementRand(a2) end)
Verifie("le classement dit ce que l'invité a déjà reçu ce soir", c[1].nom == "Pug Premier" and c[1].recus == 1 and c[2].recus == 0)
Verifie("donné à Vorthas, qui l'a en liste : objet de liste (O, D « au rand », A wish)", Avec(ML, function (R) return R.DonnerRand(a2, "Vorthas Nuit") end) == true
	and Journal():match("T O D A:wish$") and table.concat(M.db.soiree.sk, ",") == sk)
local ev = M.db.soiree.evenements
Verifie("les jets sont au rapport, et le motif", ev[#ev - 2].scores[1] == "Pug Premier:95.0" and ev[#ev - 1].motif == "au rand (60)")
Verifie("annoncé avec le meilleur jet écarté : " .. tostring(Dernier()), Dernier():find("le meilleur jet était Pug Premier, 95", 1, true))
Verifie("Vorthas n'est plus candidat pour cet objet", (function () local r = Avec(ML, function (R) return R.Proposer(200, R.Presents()) end) for _, x in ipairs(r.candidats) do if x.nom == "Vorthas Nuit" then return false end end return true end)())

print("3. un membre gagne un objet hors de sa liste : compté comme un Suicide King")
local o3 = { id = 300, lien = M.LienDe(300) }
local a3 = Avec(ML, function (R) return R.LancerRand(o3) end)
Jet("Pug Second", 10) Jet("Brannok Fer", 70)
Verifie("donné à Brannok", Avec(ML, function (R) return R.DonnerRand(a3) end) == true and Journal():match("T A:sk$"))
Verifie("Brannok est descendu derrière les présents", M.db.soiree.sk[#M.db.soiree.sk] == "Brannok Fer")

print("4. personne ne lance : annuler, l'objet redevient à annoncer")
local o4 = { id = 300, lien = M.LienDe(300) }
local a4 = Avec(ML, function (R) return R.LancerRand(o4) end)
Verifie("sans jet, rien à donner", Avec(ML, function (R) return R.DonnerRand(a4) end) == false and a4.etat == "rand")
Verifie("donner à quelqu'un qui n'a pas lancé : refusé", (function () Jet("Pug Second", 5) return Avec(ML, function (R) return R.DonnerRand(a4, "Mira Lune") end) end)() == false)
Verifie("annulé", Avec(ML, function (R) return R.AnnulerRand(a4, o4) end) == true and o4.attribution == nil and Avec(ML, function (R) return R.ToursEnCours() end) == 0)
Jet("Pug Premier", 100)
Verifie("un jet après coup ne compte plus", a4.jets["Pug Premier"] == nil)
local rapport = Avec(ML, function (R) return R.Rapport(true) end)
Verifie("le rapport porte la voie invite", rapport and rapport:find(";Pug Premier;invite", 1, true))

print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
