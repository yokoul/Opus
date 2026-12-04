-- plusieurs clients, les vrais Raid.lua, RaidScore, RaidAttribution, RaidSuicideKing, RaidComm, RaidVote : le déroulement des tours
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
	for _, fch in ipairs({ "RaidScore.lua", "RaidEquipement.lua", "RaidAttribution.lua", "RaidSuicideKing.lua", "RaidComm.lua", "RaidVote.lua" }) do Charger(fch) end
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

print("1. essai hors groupe avant le raid, puis soirée de guilde : le journal repart")
groupe = false
Avec(ML, function (R) R.Lancer({ id = 100, lien = R.LienDe(100) }) end) Avancer(200)
Verifie("l'essai est noté, pas de guilde", M.db.soiree and #M.db.soiree.evenements > 0 and not M.db.soiree.guilde)
groupe = true
Avec(ML, function (R) R.OuvrirSoiree() end) Livrer() Avancer(5)
Verifie("soirée ouverte chez un joueur", clients["Seliane Dor"].Raid.db.ouverte ~= nil)
local a1 = Avec(ML, function (R) return R.Lancer({ id = 100, lien = R.LienDe(100) }) end) Livrer()
Verifie("premier objet du raid : #1, journal neuf, de guilde", a1 and a1.n == 1 and M.db.soiree.guilde and M.db.soiree.evenements[1].item == 100 and #M.attributions == 1)
Verifie("annonce reçue par un candidat, qui se sait candidat", clients["Brannok Fer"].Raid.annonces[1] and clients["Brannok Fer"].Raid.annonces[1].candidat)
do local sc = clients["Brannok Fer"].Raid.annonces[1] and clients["Brannok Fer"].Raid.annonces[1].scores
	Verifie("le calcul arrive avec l'annonce (" .. (sc and #sc or 0) .. " candidats, le proposé en tête)", sc and #sc >= 2 and sc[1].nom == a1.propose and sc[1].score and sc[1].rang)
	local an = clients["Brannok Fer"].Raid.annonces[1]
	Verifie("avec les poids et les quatre termes du score", an.poids and an.poids.perso == 50 and sc[1].termes and sc[1].termes.perso and sc[1].termes.gain) end

print("2. fermer pendant un tour : refusé")
local ok, raison = Avec(ML, function (R) return R.FermerSoiree() end)
Verifie("fermeture refusée par le maître du butin (" .. tostring(raison) .. ")", ok == false and M.db.ouverte)
Avec(CHEF, function (R) R.FermerSoiree() end) Livrer() Avancer(1)
Verifie("fermeture demandée par le chef : refusée aussi", M.db.ouverte ~= nil)

print("3. objection, vote, un candidat tente de le donner à un autre")
Avec("Brannok Fer", function (R) R.Repondre("O", 1, "je le mérite") end) Livrer()
Verifie("vote ouvert", a1.etat == "vote")
Avec("Vorthas Nuit", function (R) R.Repondre("L", 1, "Brannok Fer") end) Livrer()
Verifie("Vorthas (non proposé) ne peut pas le donner à Brannok : le vote continue", a1.etat == "vote" and #a1.choix == 2)
Avec("Mira Lune", function (R) R.Repondre("B", 1, "Brannok Fer") end)
Avec("Tobin Gris", function (R) R.Repondre("B", 1, "Brannok Fer") end)
Avec(CHEF, function (R) R.Repondre("B", 1, "Brannok Fer") end) Livrer()
Avancer(130)
Verifie("vote fini : attribué à Brannok", a1.etat == "attribue" and a1.attributaire == "Brannok Fer")
Verifie("résultat reçu par les joueurs", clients["Mira Lune"].Raid.annonces[1].etat == "attribue")

print("4. beaucoup de candidats : le message garde l'objet, sans absent")
local a2 = Avec(ML, function (R) return R.Lancer({ id = 200, lien = R.LienDe(200) }) end) Livrer()
local vu = clients["Tobin Gris"].Raid.annonces
local an = vu[#vu]
Verifie("l'objet complet arrive (" .. tostring(an and an.chaine) .. ")", an and an.chaine and an.chaine:find("^item:200"))
local absent = false for _, n in ipairs(an.candidats) do if n == "Absente Loin" then absent = true end end
Verifie("l'absente n'est pas dans la liste envoyée, le proposé est en tête", not absent and an.candidats[1] == an.propose)

local eq = clients["Mira Lune"].Raid.equipe["Brannok Fer"]
Verifie("un candidat a dit ce qu'il porte : connu d'une électrice sans inspection (" .. tostring(eq and eq[10]) .. ")", eq and eq[10] == tostring(5000 + #"Brannok Fer"))
print("5. un joueur sourd pendant le résultat : l'annonce finit par s'en aller")
clients["Mira Lune"].sourd = true
Avancer(125)
Verifie("délai fini chez le maître du butin", a2.etat == "attribue")
clients["Mira Lune"].sourd = nil
local reste = clients["Mira Lune"].Raid.annonces
Verifie("chez la sourde, l'annonce est encore en cours", reste[#reste].etat == "delai")
Avancer(100)
Avec("Mira Lune", function (R) R.PurgerAnnonces() end)
local encore = false for _, a in ipairs(clients["Mira Lune"].Raid.annonces) do if a.etat == "delai" then encore = true end end
Verifie("purgée après 90 s sans résultat", not encore)

print("6. un autre membre annonce : ignoré en mode maître du butin")
local avant = #clients["Tobin Gris"].Raid.annonces
Avec("Seliane Dor", function (R) R.Diffuser("A", 9, 100, "Seliane Dor", 60, "Seliane Dor", "item:100") end) Livrer()
Verifie("pas d'annonce fantôme", #clients["Tobin Gris"].Raid.annonces == avant)

print("7. un joueur recharge : Q, l'état revient, sans rejouer les résultats connus")
local connue = clients["Tobin Gris"].Raid.annonces[1]
local finie = connue.finie
Avec("Seliane Dor", function (R) R.DemanderEtat() end) Livrer() Avancer(20)
Verifie("résultat déjà connu : inchangé", connue.finie == finie and connue.avant ~= "attribue")

print("7b. objection alors qu'un seul candidat est présent : pas de vote, les officiers décident, à un autre présent")
local a3 = Avec(ML, function (R) return R.Lancer({ id = 300, lien = R.LienDe(300) }) end) Livrer()
Avec("Seliane Dor", function (R) R.Repondre("O", a3.n, "") end) Livrer()
Verifie("la proposée n'objecte pas à elle-même", a3.etat == "delai")
Avec("Tobin Gris", function (R) R.Repondre("O", a3.n, "elle a déjà beaucoup reçu") end) Livrer()
Verifie("objection d'un non-candidat : aux officiers, sans vote", a3.etat == "trancher" and a3.sansVote)
local vuP = clients["Mira Lune"].Raid.annonces
Verifie("les joueurs voient « aux officiers »", vuP[#vuP].etat == "trancher" and vuP[#vuP].avant == "delai")
Verifie("pas de tour en cours (la soirée pourrait se fermer), mais à trancher", M.ToursEnCours() == 0)
local okD = Avec(ML, function (R) return R.Decider(a3, "Mira Lune", "wish", "butin mieux partagé") end) Livrer()
Verifie("décision : à une présente hors liste, avec motif", okD and a3.etat == "attribue" and a3.attributaire == "Mira Lune" and vuP[#vuP].attributaire == "Mira Lune")
local voieA
for _, e in ipairs(M.db.soiree.evenements) do if e.lettre == "A" and e.attributaire == "Mira Lune" then voieA = e.voie end end
Verifie("notée au rapport en voie « partage »", voieA == "partage")
print("8. fermeture, rechargement : les remises restent suivies")
local ok2 = Avec(ML, function (R) return R.FermerSoiree() end) Livrer()
Verifie("soirée fermée (plus de tour en cours)", ok2 == true and not M.db.ouverte)
Verifie("fermée chez les joueurs, annonces oubliées", not clients["Tobin Gris"].Raid.db.ouverte and #clients["Tobin Gris"].Raid.annonces == 0)
Evenement(ML, "PLAYER_LOGOUT")
local gardees = M.db.soiree.attributionsGardees
M.attributions = {}
-- (le rechargement : RaidAttribution relit ce qu'il a gardé)
actif = clients[ML] OpusDB = actif.db
local R2 = clients[ML].Raid
R2.attributions = {}
Evenement(ML, "PLAYER_LOGIN")
Verifie("après /reload soirée fermée : " .. #R2.attributions .. " attributions à remettre gardées, sans tour relancé", #R2.attributions == 3 and R2.ToursEnCours() == 0)

print("9. essai hors groupe après la soirée : journal à part")
groupe = false
local nAvant = #M.db.soiree.evenements
local debut = M.db.soiree.debut
Avancer(60)
Avec(ML, function (R) R.Lancer({ id = 100, lien = R.LienDe(100) }) end)
Verifie("nouvelle soirée d'essai, la soirée de guilde n'a rien reçu", M.db.soiree.debut ~= debut and not M.db.soiree.guilde)
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
