-- plusieurs clients, les vrais Raid*.lua : le rapport de la soirée répliqué du maître du butin vers les autres addons
-- (RaidReplique.lua). Un client « 0.38 » (sans RaidReplique.lua) écoute tout, pour vérifier qu'il ignore les lettres
-- Y, J, Z et U sans erreur. lua tools/banc/replique.lua "$PWD" ; VERB=1 pour voir les messages.
local dossier = arg[1]
local temps, horloge = 1000, 1800000000
GetTime = function () return temps end
time = function () return math.floor(horloge) end
date = os.date
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
unpack = table.unpack
tinsert = table.insert
math.randomseed(7)
local ML, CHEF, A, B, VIEUX = "Illustre Inconnu", "Rad Chef", "Séliane Dor", "Brannok Fer", "Vieux Client"
local ETRANGER = "Étranger Loin"                -- dans le raid, pas dans la guilde
ROSTER = { { ML, 1 }, { CHEF, 2 }, { A, 0 }, { B, 0 }, { VIEUX, 0 }, { "Mira Lune", 0 }, { "Tobin Gris", 0 } }
local actif
local clients, file, minuteries, envoyes = {}, {}, {}, {}
local groupe, mlJeu = true, 1
local VERB = os.getenv("VERB")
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
	if actif.bloque then return 11 end              -- messages d'addon bloqués (instance)
	file[#file + 1] = { de = actif.nom, p = p, m = m }
	envoyes[#envoyes + 1] = { de = actif.nom, m = m, t = temps }
	if VERB then print(("  %8.1f [%s] %s"):format(temps, actif.nom, m)) end
	return true end }
StaticPopupDialogs = {} SlashCmdList = {} DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) if VERB then print("  " .. s) end end }
StaticPopup_Show = function () end
C_Timer = { After = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f, c = actif } end,
	NewTicker = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f, c = actif, tous = s } end }
SendChatMessage = function () end
GetItemInfoInstant = function (id) return id, "Armure", "Tissu", "INVTYPE_HAND", "icone", 4, 1 end
GetItemInfo = function (id) return "Objet " .. id, nil, 4, 60 end
GetInventoryItemLink = function () return nil end
GetNumSubgroupMembers = function () return 0 end
UnitIsConnected = function () return false end
InspectFrame = nil

-- ancien : sans RaidReplique.lua (ni RaidExport.lua), comme un addon 0.38
local function Client (nom, ancien)
	local Opus = { commandes = {}, recepteurs = {} }
	local ecoutes = {}
	function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
	function Opus.Commande () end
	function Opus.Msg (s) if VERB then print("  [" .. nom .. "] " .. s) end end
	function Opus.Court (n) return (n:gsub("%-", " ")) end
	function Opus.MonNom () return nom end
	function Opus.Identifier (n) if Opus.Court(n) == ETRANGER then return nil end return { nom = Opus.Court(n), grade = (Opus.Court(n) == CHEF) and 2 or 5 } end
	function Opus.Membres () return {} end
	function Opus.PeutConfigurer (rang) if rang == nil then rang = nom == CHEF and 2 or 5 end return rang == 2 end
	function Opus.Rafraichir () end
	local c = { nom = nom, Opus = Opus, ecoutes = ecoutes, erreurs = {}, recu = {} }
	actif = c
	c.db = { raid = { reglages = {} } }
	OpusDB = c.db
	local function Charger (fichier) assert(loadfile(dossier .. "/" .. fichier))("Opus", Opus) end
	Charger("Raid.lua")
	local Raid = Opus.Raid
	for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
	Raid.db = OpusDB.raid
	Raid.db.droits = { ml = true, officier = true, tous = true }
	Raid.MembresDuRaid = function () local l = {} for _, r in ipairs(ROSTER) do l[#l + 1] = { nom = r[1], sur = true } end return l end
	function Raid.Annoncer () end
	Raid.AncienActif = function () return false end
	Raid.Figurant = function () return false end
	Raid.LienDe = function (id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[Objet " .. id .. "]|h|r" end
	Raid.LienAJour = function (l) return l end
	Raid.TexteAnnonce = function (lien, r, fin) return lien .. (fin or "") end
	for _, fch in ipairs({ "RaidContrat.lua", "RaidScore.lua", "RaidEquipement.lua", "RaidAttribution.lua", "RaidSuicideKing.lua", "RaidComm.lua", "RaidVote.lua" }) do Charger(fch) end
	if not ancien then Charger("RaidExport.lua") Charger("RaidReplique.lua") end
	Raid.RafraichirVote = function () end
	Raid.OuvrirDecision = function () end
	c.Raid = Raid
	return c
end
for _, r in ipairs(ROSTER) do clients[r[1]] = Client(r[1], r[1] == VIEUX) end

local function Avec (nom, f) actif = clients[nom] OpusDB = actif.db return f(actif.Raid) end
-- en vol : perdre(m, destinataire) rend vrai pour un message qui n'arrive pas ; alterer(m, destinataire) rend un autre texte
local perdre, alterer
local function Livrer ()
	while #file > 0 do
		local m = table.remove(file, 1)
		for _, r in ipairs(ROSTER) do
			local c = clients[r[1]]
			if not (perdre and perdre(m, c.nom)) then
				local texte = alterer and alterer(m, c.nom) or m.m
				actif = c OpusDB = c.db
				if c.nom ~= m.de then c.recu[m.m:sub(1, 1)] = (c.recu[m.m:sub(1, 1)] or 0) + 1 end
				for _, f in ipairs(c.ecoutes.CHAT_MSG_ADDON or {}) do
					local ok, err = pcall(f, m.p, texte, "RAID", m.de)
					if not ok then c.erreurs[#c.erreurs + 1] = err print("  ÉCHEC erreur chez " .. c.nom .. " sur « " .. m.m:sub(1, 40) .. " » : " .. tostring(err)) end
				end
			end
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
-- les heures passent sans que rien ne se dise (l'horloge seule : les minuteries d'une seconde n'ont rien à y faire)
local function Sauter (s) Avancer(30) horloge = horloge + s Avancer(30) end
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function Evenement (nom, e, ...) actif = clients[nom] OpusDB = actif.db for _, f in ipairs(actif.ecoutes[e] or {}) do f(...) end end
local M, RA, RB = clients[ML].Raid, clients[A].Raid, clients[B].Raid

-- les messages de réplication partis depuis « depuis » (un rang dans envoyes), par lettre
local function Partis (depuis, lettre, de)
	local t = {}
	for k = (depuis or 0) + 1, #envoyes do
		local e = envoyes[k]
		if e.m:sub(1, 2) == lettre .. ";" and (not de or e.de == de) then t[#t + 1] = e end
	end
	return t
end
local function Replication (depuis)
	local n = 0
	for _, l in ipairs({ "Y", "J", "Z", "U" }) do n = n + #Partis(depuis, l) end
	return n
end
local function Instantane (id)
	local i = { id = id, taille = 5, poids = { perso = 50, perdues = 25, dernier = 15, gain = 10 }, joueurs = {}, souhaits = {}, sk = {}, de = {} }
	for k, r in ipairs(ROSTER) do i.joueurs[r[1]] = { perdues = 0, dernier = 0, gain = 0 } i.sk[k] = r[1] end
	return i
end
-- quarante présents aux noms accentués : la ligne T dépasse 255 octets
local presents = {}
for k = 1, 40 do presents[k] = ({ "Séliane", "Éowÿn", "Brânnok", "Çaelith", "Thérèse", "Maëlys", "Zoé", "Noël" })[(k - 1) % 8 + 1] .. " Dûr" .. k end
-- un objet tombé, attribué, remis (ou non) : rend les identifiants
local function Objet (item, a, remis)
	return Avec(ML, function (R)
		local t = R.Noter("T", { boss = "Kathris l'Écorchée", item = item, presents = presents })
		local at = R.Noter("A", { tombe = t, attributaire = a, voie = "wish" })
		if remis then R.Noter("M", { attribution = at, destinataire = a, mode = "corps" }) end
		return t, at
	end)
end
local function Lignes (chaine, R) local t = {} for k, e in ipairs(assert(R.Ouvrir(chaine, "R"))) do t[k] = e[2] end return t end
local function Ouvrir () Avec(ML, function (R) R.OuvrirSoiree() end) Livrer() Avancer(5) end
local function Fermer () local ok = Avec(ML, function (R) return R.FermerSoiree() end) Livrer() return ok end

print("1. une soirée de guilde : en-tête, lignes découpées, débit, pause pendant un boss")
M.db.instantane = Instantane("raid-7")
Ouvrir()
Verifie("soirée ouverte chez le récepteur, menée par le maître du butin", RA.db.ouverte and RA.db.ouverte.ml == ML)
local t1, a1 = Objet(19019, A, true)
local s1 = M.db.soiree
local id1 = ML .. "/" .. s1.debut
Verifie("journal de guilde tenu par le maître du butin", s1.guilde and s1.ml == ML and #s1.evenements == 3)
Verifie("la ligne T fait " .. #M.LigneRapport(s1.evenements[1]) .. " octets (plus qu'un message)", #M.LigneRapport(s1.evenements[1]) > 255)
Verifie("rien n'est parti dans l'instant (un minuteur, pas un envoi)", Replication(0) == 0)
Avancer(30)
local c1 = RA.db.copies and RA.db.copies[id1]
Verifie("en-tête reçu : instantané raid-7", c1 and c1.entete and c1.instantane == "raid-7")
Verifie("trois lignes reconstruites, identiques à celles du journal", c1 and c1.c == 3 and c1.lignes[1] == M.LigneRapport(s1.evenements[1])
	and c1.lignes[2] == M.LigneRapport(s1.evenements[2]) and c1.lignes[3] == M.LigneRapport(s1.evenements[3]))
do
	local js, coupes, max, utf = Partis(0, "J", ML), 0, 0, true
	for _, e in ipairs(js) do
		local k, p, q, texte = e.m:match("^J;%d+;(%d+);(%d+);(%d+);(.*)$")
		if tonumber(q) > 1 then coupes = coupes + 1 end
		max = math.max(max, #e.m)
		if not utf8.len(texte) then utf = false end
	end
	Verifie("la ligne T est partie en plusieurs morceaux (" .. coupes .. " messages), au plus 250 octets (" .. max .. ")", coupes >= 2 and max <= 250)
	Verifie("aucun caractère accentué coupé en deux", utf)
end
Verifie("l'indice de la dernière ligne diffusée est gardé dans la soirée (/reload)", s1.replique and s1.replique.n == 3 and s1.replique.entete)
Verifie("pas de fin : rien de rangé chez le récepteur", not (RA.db.rapports and RA.db.rapports[id1]))
-- pendant un boss : rien ne part
local avant = #envoyes
Evenement(ML, "ENCOUNTER_START", 1, "Kathris")
local t2, a2 = Objet(19020, B, false)
Avancer(40)
Verifie("combat de boss : aucune ligne ne part", Replication(avant) == 0)
Evenement(ML, "ENCOUNTER_END", 1, "Kathris", 0, 0, 1)
Avancer(20)
Verifie("combat fini : les lignes reprennent (" .. tostring(c1.c) .. " chez le récepteur)", c1.c == 5)
-- messages d'addon bloqués : on n'avance pas, on réessaie sans boucle serrée
clients[ML].bloque = true
Avec(ML, function (R) R.Noter("X", { proposition = a2, auteur = "Mira Lune" }) end)
Avancer(40)
Verifie("messages bloqués : la ligne n'est pas comptée comme partie", s1.replique.n == 5 and c1.c == 5)
clients[ML].bloque = nil
Avancer(20)
Verifie("messages rétablis : elle part", s1.replique.n == 6 and c1.c == 6)

print("2. des messages venus d'un autre que le maître du butin : ignorés")
file[#file + 1] = { de = B, p = "OpusRaid", m = "Y;" .. s1.debut .. ";raid-9;;" }
file[#file + 1] = { de = B, p = "OpusRaid", m = "J;" .. s1.debut .. ";7;1;1;A;faux/1/1;1;x;Brannok Fer;wish" }
file[#file + 1] = { de = ETRANGER, p = "OpusRaid", m = "J;" .. s1.debut .. ";7;1;1;A;faux/1/1;1;x;Étranger Loin;wish" }
file[#file + 1] = { de = ETRANGER, p = "OpusRaid", m = "U;" .. s1.debut .. ";1" }
file[#file + 1] = { de = ML, p = "OpusRaid", m = "J;" .. (s1.debut + 90 * 86400) .. ";1;1;1;A;x/1/1;1;x;y;wish" }
avant = #envoyes
Livrer() Avancer(15)
Verifie("un membre qui n'est pas maître du butin n'ouvre aucune copie", not RA.db.copies[B .. "/" .. s1.debut] and not RA.db.copies[ETRANGER .. "/" .. s1.debut])
Verifie("la copie du maître du butin n'a pas bougé", c1.c == 6 and not c1.lignes[7] and c1.instantane == "raid-7")
Verifie("une redemande d'un joueur hors guilde n'est pas servie", Replication(avant) == 0)
do local n = 0 for _ in pairs(RA.db.copies) do n = n + 1 end Verifie("un début invraisemblable n'ouvre pas de copie", n == 1) end

print("3. la fermeture : les écarts partent, puis la fin ; la copie est vérifiée et rangée")
-- le second récepteur tient déjà un dépôt qui n'est pas une copie sous cet id : il ne doit pas être remplacé
RB.db.rapports = { [id1] = { id = id1, n = 1, chaine = "le mien", t = 1 } }
Verifie("soirée fermée", Fermer() == true)
Avancer(30)
local attendu = M.Rapport(true)
local d = RA.db.rapports and RA.db.rapports[id1]
Verifie("le dépôt du maître du butin a noté l'écart « pas_remis »", M.db.rapports[id1] and M.db.rapports[id1].chaine:find("pas_remis", 1, true) ~= nil)
Verifie("une fin est partie", #Partis(0, "Z", ML) == 1)
Verifie("copie rangée chez le récepteur : copie, complète, du maître du butin", d and d.copie == true and d.complet == true and d.de == ML and d.id == id1)
Verifie("chaîne identique à celle du maître du butin (" .. (d and #d.chaine or 0) .. " caractères)", d and d.chaine == attendu and d.chaine == M.db.rapports[id1].chaine)
Verifie("relisible et signée (" .. (d and #Lignes(d.chaine, RA) or 0) .. " enregistrements)", d and RA.Ouvrir(d.chaine, "R") ~= nil and #Lignes(d.chaine, RA) == 8)
Verifie("un dépôt qui n'est pas une copie n'est pas remplacé", RB.db.rapports[id1].chaine == "le mien" and not RB.db.rapports[id1].copie)
-- une remise par échange après la fermeture : la ligne part, puis une nouvelle fin
Avancer(60)
Avec(ML, function (R) R.Noter("M", { attribution = a2, destinataire = B, mode = "echange" }) end)
Avancer(30)
attendu = M.Rapport(true)
d = RA.db.rapports[id1]
Verifie("remise après la fermeture : nouvelle fin, copie remise à jour et identique", #Partis(0, "Z", ML) == 2 and d.chaine == attendu and d.n == 8 and d.complet)
-- le récepteur recharge : sa copie complète ne redevient pas partielle
Evenement(A, "PLAYER_LOGOUT")
Verifie("au rechargement du récepteur, la copie complète reste", RA.db.rapports[id1].complet and RA.db.rapports[id1].chaine == attendu)

print("4. une ligne perdue en vol, un en-tête qui change, une ligne abîmée : redemandes")
Sauter(7 * 3600)
M.db.instantane = nil
Ouvrir()
avant = #envoyes
Objet(19021, A, true)
local s2 = M.db.soiree
local id2 = ML .. "/" .. s2.debut
Verifie("nouvelle soirée, sans instantané", s2 ~= s1 and s2.debut ~= s1.debut and not s2.instantane)
-- la ligne 3 se perd pour tout le monde
perdre = function (m) return m.m:match("^J;%d+;3;") ~= nil end
Avancer(20)
perdre = nil
local c2, c2b = RA.db.copies[id2], RB.db.copies[id2]
Verifie("deux lignes sur trois chez les récepteurs, pas encore de redemande", c2 and c2.c == 2 and c2b and c2b.c == 2 and #Partis(avant, "U") == 0)
-- l'instantané est pris en route (comme au premier objet annoncé après l'import)
s2.instantane = "raid-8"
Objet(19022, B, true)
Avancer(60)
local us = Partis(avant, "U")
Verifie("le trou est vu à la ligne suivante : une seule redemande pour deux récepteurs (" .. #us .. "), depuis la ligne 3",
	#us == 1 and us[1].m == "U;" .. s2.debut .. ";3")
Verifie("servie : les six lignes sont chez les deux récepteurs", c2.c == 6 and c2b.c == 6)
Verifie("l'en-tête changé est arrivé (instantané raid-8)", c2.instantane == "raid-8" and #Partis(avant, "Y", ML) >= 2)
-- la ligne 7 arrive abîmée chez un récepteur : la somme de la fin le dit, il vide tout et redemande depuis 1
alterer = function (m, dest) if dest == A and m.m:match("^J;%d+;7;1;") then return (m.m:gsub("wish", "wich")) end end
Avec(ML, function (R) R.Noter("A", { tombe = "x", attributaire = "Mira Lune", voie = "wish" }) end)
Avancer(10)
alterer = nil
Verifie("la ligne abîmée est en place chez le récepteur", c2.c == 7 and c2.lignes[7] ~= c2b.lignes[7])
avant = #envoyes
Fermer()
-- jusqu'à la fin (les écarts partent d'abord), et pas plus loin : la redemande suit de près
for _ = 1, 30 do if #Partis(avant, "Z", ML) > 0 then break end Avancer(1) end
Verifie("l'autre récepteur a sa copie complète tout de suite", RB.db.rapports[id2] and RB.db.rapports[id2].complet and RB.db.rapports[id2].chaine == M.Rapport(true))
Verifie("somme fausse : rien n'est rangé chez le premier, tout est vidé", not RA.db.rapports[id2] and c2.c == 0)
Avancer(120)
us = Partis(avant, "U")
Verifie("il redemande depuis la ligne 1 (" .. #us .. " redemande)", #us >= 1 and us[1].m == "U;" .. s2.debut .. ";1" and us[1].de == A)
d = RA.db.rapports[id2]
Verifie("resservi : copie complète, identique à celle du maître du butin", d and d.complet and d.copie and d.chaine == M.Rapport(true))
do
	local ok = true
	local parQui = {}
	for _, e in ipairs(Partis(0, "U")) do
		if parQui[e.de] and e.t - parQui[e.de] < 15 then ok = false end
		parQui[e.de] = e.t
	end
	Verifie("jamais deux redemandes du même client en moins de quinze secondes", ok)
end

print("5. le jeu du maître du butin plante : pas de fin, la copie partielle est déposée à la déconnexion")
Sauter(7 * 3600)
M.db.instantane = Instantane("raid-9")
Ouvrir()
Objet(19023, A, true)
Objet(19024, B, false)
local s3 = M.db.soiree
local id3 = ML .. "/" .. s3.debut
Avancer(40)
-- une ligne de plus, dont le dernier morceau n'arrive jamais : elle ne compte pas
perdre = function (m) return m.m:match("^J;%d+;6;") ~= nil end
Objet(19025, A, false)
Avancer(40)
perdre = nil
local c3 = RA.db.copies[id3]
Verifie("cinq lignes contiguës chez le récepteur, pas de fin", c3 and c3.c == 5 and not c3.n)
-- le second récepteur tient déjà une copie plus complète (venue d'ailleurs)
RB.db.rapports[id3] = { id = id3, n = 99, complet = true, chaine = "plus complète", t = 1, copie = true, de = ML }
Evenement(A, "PLAYER_LOGOUT")
Evenement(B, "PLAYER_LOGOUT")
d = RA.db.rapports[id3]
Verifie("dépôt partiel : une copie, du maître du butin, sans « complet »", d and d.copie and d.de == ML and not d.complet and d.n == 5)
do
	local lus, err = RA.Ouvrir(d and d.chaine, "R")
	Verifie("signé et relisible (" .. tostring(err or (lus and #lus)) .. ")", lus ~= nil and #lus == 6)
	local memes = lus ~= nil
	for k = 1, 5 do if not lus or lus[k + 1][2] ~= s3.evenements[k].id then memes = false end end
	Verifie("mêmes identifiants d'événements que le journal du maître du butin", memes)
	Verifie("l'en-tête porte l'id du rapport, et pour fin l'heure du dernier événement copié",
		lus and lus[1][1] == "E" and lus[1][2] == id3 and lus[1][3] == "raid-9" and tonumber(lus[1][6]) == s3.evenements[5].t)
end
Verifie("une copie plus complète n'est pas remplacée", RB.db.rapports[id3].chaine == "plus complète")
-- le maître du butin revient et ferme : la copie complète remplace la partielle
Fermer()
Avancer(180)
d = RA.db.rapports[id3]
Verifie("le maître du butin revenu, la copie complète remplace la partielle", d and d.complet and d.chaine == M.Rapport(true))

print("6. un essai, une soirée hors guilde, hors groupe : rien ne part")
Sauter(7 * 3600)
M.db.instantane = Instantane("essai-1")
Ouvrir()
avant = #envoyes
Objet(19026, A, true)
Verifie("journal d'essai en soirée ouverte", M.db.soiree ~= s3 and M.db.soiree.instantane == "essai-1" and M.db.soiree.guilde)
Avancer(30) Fermer() Avancer(30)
Verifie("essai : aucun message de réplication", Replication(avant) == 0)
Sauter(7 * 3600)
M.db.instantane = Instantane("raid-10")
avant = #envoyes
Objet(19027, A, true)
Verifie("journal hors soirée de guilde", M.db.soiree.instantane == "raid-10" and not M.db.soiree.guilde)
Avancer(30) Avec(ML, function (R) R.FinirReplique() end) Avancer(30)
Verifie("hors guilde : aucun message de réplication", Replication(avant) == 0)
do local n = 0 for _ in pairs(RA.db.copies) do n = n + 1 end Verifie("aucune copie de plus chez le récepteur (" .. n .. " en cours, la première déjà oubliée)", n == 2) end

print("7. le débit, le client 0.38, le ménage")
do
	local dernier, ecart, n = nil, math.huge, 0
	for _, e in ipairs(envoyes) do
		if e.de == ML and (e.m:match("^[YJZ];")) then
			n = n + 1
			if dernier then ecart = math.min(ecart, e.t - dernier) end
			dernier = e.t
		end
	end
	Verifie(("%d messages de réplication du maître du butin, jamais moins d'une seconde entre deux (%.2f s)"):format(n, ecart), ecart >= 1)
end
local v = clients[VIEUX]
Verifie(("le client 0.38 a reçu Y, J, Z et U (%d, %d, %d, %d) sans erreur"):format(v.recu.Y or 0, v.recu.J or 0, v.recu.Z or 0, v.recu.U or 0),
	(v.recu.Y or 0) > 0 and (v.recu.J or 0) > 0 and (v.recu.Z or 0) > 0 and (v.recu.U or 0) > 0 and #v.erreurs == 0)
Verifie("il n'en a tiré aucune annonce", #v.Raid.annonces == 0)
do local n = 0 for _, c in pairs(clients) do n = n + #c.erreurs end Verifie("aucune erreur chez aucun client", n == 0) end
Verifie("copies gardées chez le récepteur : 3, toutes complètes", select(1, RA.CopiesGardees()) == 3 and select(2, RA.CopiesGardees()) == 3)
Avec(A, function (R) R.Executer("replique") end)
Avec(ML, function (R) R.Executer("replique") end)
Sauter(8 * 86400)
Evenement(A, "PLAYER_LOGOUT")
do local n = 0 for _ in pairs(RA.db.copies) do n = n + 1 end Verifie("après une semaine, les copies de travail sont oubliées, les rapports gardés", n == 0 and RA.db.rapports[id1] and RA.db.rapports[id3]) end
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
