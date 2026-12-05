-- le vrai RaidButin.lua : deux exemplaires du même objet sur un corps
dofile((arg[0]:gsub("[^/]*$", "")) .. "wow.lua")
local dossier = arg[1]
time = os.time date = os.date unpack = table.unpack tinsert = table.insert
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
IsInRaid = function () return true end IsInGroup = function () return true end
StaticPopupDialogs = {} SlashCmdList = {} UISpecialFrames = {}
DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) end }
GetLootMethod = function () return "master", nil, 1 end
UnitIsUnit = function () return true end UnitName = function () return "Illustre Inconnu" end
GetNumGroupMembers = function () return 3 end
GetRaidRosterInfo = function (n) return ({ "Illustre Inconnu", "Seliane Dor", "Brannok Fer" })[n], 0 end
local function Lien (id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[Objet " .. id .. "]|h|r" end
local corps = {}
GetNumLootItems = function () return #corps end
GetLootSlotLink = function (s) return corps[s] and Lien(corps[s]) end
GetLootSlotInfo = function (s) return "icone", "Objet " .. tostring(corps[s]), 1, nil, 4 end
GetLootSourceInfo = function () if SANS_SOURCE then return nil end return "Creature-0-1" end
GetLootThreshold = function () return 4 end
local dons = {}
GetMasterLootCandidate = function (slot, i) return ({ "Illustre", "Seliane", "Brannok" })[i] end
GiveMasterLoot = function (slot, i) dons[#dons + 1] = { slot = slot, a = ({ "Illustre Inconnu", "Seliane Dor", "Brannok Fer" })[i] } end
local Opus = {}
local ecoutes = {}
function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
function Opus.Commande () end function Opus.Msg () end function Opus.Rafraichir () end
function Opus.Court (n) return (n:gsub("%-", " ")) end
function Opus.MonNom () return "Illustre Inconnu" end
local NOMS = { Illustre = "Illustre Inconnu", Seliane = "Seliane Dor", Brannok = "Brannok Fer" }
function Opus.Identifier (n) local c = NOMS[n] or n return { nom = c, grade = 2 } end
function Opus.Membres () return {} end
function Opus.PeutConfigurer () return true end
OpusDB = { raid = {} }
local function Charger (f) assert(loadfile(dossier .. "/" .. f))("Opus", Opus) end
Charger("Raid.lua")
local Raid = Opus.Raid
for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
Raid.db = OpusDB.raid
Raid.db.droits = { tous = true }
Raid.db.ouverte = { debut = 1 }
Raid.MembresDuRaid = function () return { { nom = "Illustre Inconnu", sur = true }, { nom = "Seliane Dor", sur = true }, { nom = "Brannok Fer", sur = true } } end
Raid.Annoncer = function () end Raid.AncienActif = function () return false end Raid.Figurant = function () return false end
Raid.LienDe = Lien Raid.LienAJour = function (l) return l end Raid.TexteAnnonce = function (l) return l end
Raid.PrioriserObjets = function () end Raid.Prioriser = function () end
local remises = {}
Raid.Remettre = function (a, dest, mode) a.remis = dest remises[#remises + 1] = a.n .. ">" .. dest end
Raid.db.instantane = { id = "raid-1", taille = 5, poids = { perso = 50, perdues = 25, dernier = 15, gain = 10 },
	joueurs = { ["Seliane Dor"] = { perdues = 0, dernier = 0, gain = 0 }, ["Brannok Fer"] = { perdues = 0, dernier = 0, gain = 0 } },
	souhaits = { [100] = { { nom = "Seliane Dor", rang = 1 }, { nom = "Brannok Fer", rang = 2 } } }, sk = {}, de = {} }
for _, f in ipairs({ "RaidScore.lua", "RaidAttribution.lua", "RaidSuicideKing.lua" }) do Charger(f) end
local ok, err = pcall(Charger, "RaidButin.lua")
if not ok then print("chargement :", err) os.exit(1) end
Raid.MontrerButin = function () end
local function Ev (e, ...) for _, f in ipairs(ecoutes[e] or {}) do f(...) end end
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end

if SACS_PLEINS then
	-- le maître du butin se donne un objet, sacs pleins : le jeu refuse, l'objet reste sur le corps
	GetContainerNumSlots = function () return 0 end
	Charger("RaidRemise.lua")
	local vraie = Raid.Remettre
	Raid.Remettre = function (a, dest, mode) remises[#remises + 1] = a.n .. ">" .. dest .. ":" .. mode return vraie(a, dest, mode) end
	corps = { 300 }
	Ev("LOOT_OPENED")
	local o = Raid.ObjetsDuCorps()[1]
	local a = Raid.DonnerDirect(o, "Illustre Inconnu")
	Raid.RafraichirButin()
	Verifie("attribué à soi, pas encore remis : il est sur le corps", a and a.etat == "attribue" and not a.remis and #remises == 0)
	Verifie("le don est tenté", #dons == 1)
	for tour = 1, 3 do Ev("LOOT_CLOSED") Avancer(15) Ev("LOOT_OPENED") Raid.RafraichirButin() end
	local lignes, libres = 0, 0
	for _, x in ipairs(Raid.ObjetsDuCorps()) do if x.id == 300 then lignes = lignes + 1 if not x.attribution then libres = libres + 1 end end end
	Verifie("corps rouvert trois fois : une seule ligne, rien à annoncer (" .. lignes .. " ligne, " .. libres .. " libre)", lignes == 1 and libres == 0)
	Verifie("une seule attribution de toute la soirée (" .. #Raid.attributions .. ")", #Raid.attributions == 1)
	Verifie("le don est retenté à chaque ouverture (" .. #dons .. ")", #dons == 4)
	-- une place se libère : il le ramasse à la main, bien après la dernière tentative
	Avancer(60)
	Ev("LOOT_SLOT_CLEARED", 1)
	Verifie("ramassé : remise notée une fois (" .. table.concat(remises, ", ") .. ")", #remises == 1 and remises[1] == "1>Illustre Inconnu:ramasse" and a.remis)
	-- un objet déjà dans les sacs (Alt+clic), attribué à soi : remis d'office, comme avant
	Raid.AjouterAuButin(Lien(301))
	local o2
	for _, x in ipairs(Raid.ObjetsDuCorps()) do if x.id == 301 then o2 = x end end
	local a2 = Raid.DonnerDirect(o2, "Illustre Inconnu")
	Verifie("objet des sacs attribué à soi : remis tout de suite", a2 and a2.remis == "Illustre Inconnu")
	print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
	return
end
if SANS_SOURCE then
	corps = { 100, 300 }
	Ev("LOOT_OPENED")
	local o = Raid.ObjetsDuCorps()
	local a = Raid.Lancer(o[1]) o[1].attribution = a
	for tour = 1, 3 do Ev("LOOT_CLOSED") Avancer(5) Ev("LOOT_OPENED") end
	local n100, libres = 0, 0
	for _, x in ipairs(Raid.ObjetsDuCorps()) do if x.id == 100 then n100 = n100 + 1 if not x.attribution then libres = libres + 1 end end end
	Verifie("corps rouvert trois fois pendant le délai : une seule ligne pour l'objet annoncé (" .. n100 .. ")", n100 == 1 and libres == 0)
	Ev("LOOT_CLOSED") Avancer(200)
	Verifie("attribué corps fermé", a.etat == "attribue" and #dons == 0)
	Ev("LOOT_OPENED") Raid.RafraichirButin()
	n100, libres = 0, 0
	for _, x in ipairs(Raid.ObjetsDuCorps()) do if x.id == 100 then n100 = n100 + 1 if not x.attribution then libres = libres + 1 end end end
	Verifie("rouvert après l'attribution : pas de nouvelle ligne à annoncer, l'objet est donné (" .. #dons .. " don)", libres == 0 and #dons == 1)
	Verifie("un seul tour lancé de toute la soirée", #Raid.attributions == 1)
	print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
	return
end
if RAMASSER then
	-- « Tout ramasser » : à l'ouverture du corps, le maître du butin prend tout ; les objets restent au butin de la soirée
	Raid.db.reglages = Raid.db.reglages or {}
	Raid.db.reglages.ramasser = true
	corps = { 100, 300 }
	Ev("LOOT_OPENED")
	Verifie("les deux objets partent chez le maître du butin (" .. #dons .. " dons)", #dons == 2 and dons[1].a == "Illustre Inconnu" and dons[2].a == "Illustre Inconnu")
	Ev("LOOT_SLOT_CLEARED", 1) Ev("LOOT_SLOT_CLEARED", 2)
	local lignes = Raid.ObjetsDuCorps()
	Verifie("ramassés, ils restent dans le butin de la soirée, à annoncer (" .. #lignes .. " lignes)", #lignes == 2 and not lignes[1].attribution and not lignes[1].corps and not lignes[1].slot)
	Ev("LOOT_CLOSED")
	local a = Raid.Lancer(lignes[1]) lignes[1].attribution = a
	Avancer(181)
	Raid.RafraichirButin()
	Verifie("annoncé depuis les sacs, attribué à Seliane, sans don depuis un corps", a.etat == "attribue" and a.attributaire == "Seliane Dor" and #dons == 2)
	Verifie("pas encore remis : il part par échange", not a.remis)
	-- le corps, vide, se rouvre : rien de neuf
	corps = {}
	GetNumLootItems = function () return 0 end
	Ev("LOOT_OPENED") Raid.RafraichirButin()
	local libres = 0
	for _, o in ipairs(Raid.ObjetsDuCorps()) do if not o.attribution then libres = libres + 1 end end
	Verifie("corps rouvert vide : une seule ligne attend encore son annonce", libres == 1 and #dons == 2)
	-- sans le réglage, un objet ramassé à la main avant l'annonce quitte la liste (comportement d'avant, gardé)
	Raid.db.reglages.ramasser = nil
	print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
	return
end
corps = { 100, 100, 300 }
Ev("LOOT_OPENED")
local objets = Raid.ObjetsDuCorps()
Verifie("trois lignes pour trois objets, dont deux identiques (" .. #objets .. ")", #objets == 3)
Verifie("chacun son emplacement", objets[1].slot == 1 and objets[2].slot == 2)
-- on annonce le premier ; le délai passe ; il est donné
local a = Raid.Lancer(objets[1]) objets[1].attribution = a
Avancer(181)
Verifie("attribué à Seliane", a.etat == "attribue" and a.attributaire == "Seliane Dor")
Raid.RafraichirButin()
Verifie("donné une fois, depuis l'emplacement 1, à Seliane (prénom seul dans le menu du jeu)", #dons == 1 and dons[1].slot == 1 and dons[1].a == "Seliane Dor")
Ev("LOOT_SLOT_CLEARED", 1)
Verifie("remise notée", a.donne and remises[1] == "1>Seliane Dor")
-- le corps se referme et se rouvre : il reste l'autre exemplaire et le troisième objet
Ev("LOOT_CLOSED")
corps = { [2] = 100, [3] = 300 }
GetNumLootItems = function () return 3 end
Ev("LOOT_OPENED")
Raid.RafraichirButin()
Verifie("le second exemplaire ne part pas tout seul au premier gagnant (" .. #dons .. " don)", #dons == 1)
local libre = 0
for _, o in ipairs(Raid.ObjetsDuCorps()) do if o.id == 100 and not o.attribution then libre = libre + 1 end end
Verifie("il attend son annonce", libre == 1)
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
