-- Temoins.lua sur un faux jeu : un boss tué dans un donjon à cinq est relevé avec les membres de la guilde du groupe
-- (pas les autres), un boss de raid ou hors instance ne l'est pas, un doublon immédiat non plus ; la liste s'élague.
local addon = arg[1] or "."
local ecoutes, commandes, dits, cible = {}, {}, {}, {}
local Opus = { db = {} }
Opus.Ecoute = function (e, f) ecoutes[e] = f end
Opus.Commande = function (mot, _, _, f) commandes[mot] = f end
Opus.Msg = function (s) dits[#dits + 1] = s end
Opus.MonNom = function () return "Illustre Inconnu" end
local guilde = { ["Illustre Inconnu"] = true, ["Jin Toxic"] = true, ["Kick Lolz"] = true }
Opus.TrouverMembre = function (n) return guilde[n] and { nom = n } or nil end
local groupe = { party1 = "Jin Toxic", party2 = "Un Inconnu", party3 = "Kick Lolz" }
UnitExists = function (u) return groupe[u] ~= nil or cible[u] ~= nil end
GetUnitName = function (u) return groupe[u] end
local instance = { "Les Mortemines", "party", 1, "", 5, 0, false, 36 }
GetInstanceInfo = function () return table.unpack(instance) end
local maintenant = 1796000000
time = function () return maintenant end
date = os.date
strsplit = function (sep, s) local t = {} for x in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = x end return table.unpack(t) end
UnitGUID = function (u) return cible[u] and cible[u].guid end
UnitName = function (u) return cible[u] and cible[u].nom end
DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) dits[#dits + 1] = s end }
local echecs = 0
local function Verifier (ok, quoi) if not ok then echecs = echecs + 1 print("ÉCHEC : " .. quoi) end end
assert(loadfile(addon .. "/Temoins.lua"))("Opus", Opus)

commandes.donjons()
Verifier(dits[1]:find("aucun", 1, true), "rien de relevé : on le dit")
ecoutes.ENCOUNTER_END(1144, "Edwin VanCleef", 1, 5, 1)
local l = Opus.db.temoins.donjons
Verifier(#l == 1 and l[1].i == 36 and l[1].e == 1144 and l[1].b == "Edwin VanCleef" and l[1].d == "Les Mortemines", "un boss relevé")
Verifier(#l[1].g == 3 and l[1].g[1] == "Illustre Inconnu" and l[1].g[2] == "Jin Toxic" and l[1].g[3] == "Kick Lolz", "les membres de la guilde présents, pas les autres")
ecoutes.ENCOUNTER_END(1144, "Edwin VanCleef", 1, 5, 1)
Verifier(#Opus.db.temoins.donjons == 1, "le même boss aussitôt : une fois")
ecoutes.ENCOUNTER_END(1145, "Cookie", 1, 5, 0)
Verifier(#Opus.db.temoins.donjons == 1, "un échec : rien")
instance = { "Coeur du Magma", "raid", 9, "", 40, 0, false, 409 }
ecoutes.ENCOUNTER_END(663, "Lucifron", 9, 40, 1)
Verifier(#Opus.db.temoins.donjons == 1, "un raid : rien")
instance = { "Kalimdor", "none", 0, "", 5, 0, false, 1 }
ecoutes.ENCOUNTER_END(1, "Un boss", 0, 5, 1)
Verifier(#Opus.db.temoins.donjons == 1, "hors instance : rien")
-- six mois plus tard : l'ancien relevé s'en va au suivant
instance = { "Les Mortemines", "party", 1, "", 5, 0, false, 36 }
maintenant = maintenant + 200 * 86400
ecoutes.ENCOUNTER_END(1144, "Edwin VanCleef", 1, 5, 1)
Verifier(#Opus.db.temoins.donjons == 1 and Opus.db.temoins.donjons[1].t == maintenant, "les relevés trop vieux s'en vont")
commandes.donjons()
Verifier(dits[#dits]:find("opus-bridge", 1, true) and dits[#dits - 1]:find("Edwin", 1, true), "la commande montre les derniers")
-- un rare (Mineur Johnson, PNJ 3586) : reconnu à sa mort, avec son nom s'il est en cible ; une seule fois même si
-- le jeu le dit deux fois (UNIT_DIED puis PARTY_KILL) ; un PNJ ordinaire : rien
local n0 = #Opus.db.temoins.donjons
cible.target = { guid = "Creature-0-1-36-1-3586-0000AB", nom = "Mineur Johnson" }
ecoutes.UNIT_DIED("Creature-0-1-36-1-3586-0000AB")
ecoutes.PARTY_KILL("Player-1-0001", "Creature-0-1-36-1-3586-0000AB")
l = Opus.db.temoins.donjons
Verifier(#l == n0 + 1 and l[#l].n == 3586 and l[#l].e == nil and l[#l].b == "Mineur Johnson" and #l[#l].g == 3, "un rare relevé une fois, par son PNJ")
ecoutes.UNIT_DIED("Creature-0-1-36-1-657-0000AC")
ecoutes.UNIT_DIED("Player-1-0002")
Verifier(#Opus.db.temoins.donjons == n0 + 1, "un PNJ ordinaire ou un joueur : rien")
cible.target = nil
ecoutes.PARTY_KILL("Player-1-0001", "Creature-0-1-36-1-5912-0000AD")
l = Opus.db.temoins.donjons
Verifier(#l == n0 + 2 and l[#l].n == 5912 and l[#l].b == "", "un rare hors de vue : relevé sans nom")
commandes.donjons()
Verifier(dits[#dits - 1]:find("PNJ 5912", 1, true), "la commande montre un rare sans nom par son PNJ")
-- les phrases secrètes : les mêmes empreintes que le site (src/hautsfaits/phrases.ts), cherchées dans le canal de
-- guilde, au milieu d'un message, sans garder le chat ; une fois par membre et par phrase
Verifier(Opus.EmpreintePhrase("Les carottes sont cuites !") == "4:844774656:3915893832", "l'empreinte du site (4 mots)")
Verifier(Opus.EmpreintePhrase("ornitorinc") == "1:2576701357:1449293789", "l'empreinte du site (1 mot)")
Verifier(Opus.EmpreintePhrase("Œuf À LA Crème, déjà") == "5:3266817155:4010052665", "l'empreinte du site (accents)")
ecoutes.CHAT_MSG_GUILD("les carottes sont cuites", "Jin Toxic-Soulseeker")
Verifier(Opus.db.temoins.phrases == nil, "sans empreinte cherchée : rien")
OpusBridgeFeed = { hautsfaits = { mots = { "4:844774656:3915893832", "1:2576701357:1449293789" } } }

Opus.TrouverMembre = function (n) n = n:match("^[^-]+") return guilde[n] and { nom = n } or nil end
guilde["Jin"] = true
ecoutes.CHAT_MSG_GUILD("Bon ben LES CAROTTES, sont cuites... on wipe", "Jin-Soulseeker")
ecoutes.CHAT_MSG_GUILD("les carottes sont cuites", "Jin-Soulseeker")
ecoutes.CHAT_MSG_GUILD("un Ornitorinc !", "Inconnu-Soulseeker")
ecoutes.CHAT_MSG_GUILD("les carottes sont crues", "Kick Lolz")
local ph = Opus.db.temoins.phrases
Verifier(ph and #ph == 1 and ph[1].h == "4:844774656:3915893832" and ph[1].q == "Jin" and ph[1].t, "une phrase reconnue, une fois, d'un membre de la guilde")
for _, k in ipairs(ph or {}) do for c, v in pairs(k) do Verifier(c == "h" or c == "q" or c == "t", "rien d'autre que l'empreinte, le membre et l'heure") end end
ecoutes.CHAT_MSG_GUILD("ornitorinc", "Kick Lolz")
Verifier(#Opus.db.temoins.phrases == 2 and Opus.db.temoins.phrases[2].q == "Kick Lolz", "un mot seul")
-- c'est moi qui écris une phrase : HautsFaits.lua est prévenu (le haut fait en attente du site), pas pour un autre
local ecrites = {}
Opus.PhraseEcrite = function (e) ecrites[#ecrites + 1] = e end
local monNom = Opus.MonNom
Opus.MonNom = function () return "Jin" end
ecoutes.CHAT_MSG_GUILD("ornitorinc", "Kick Lolz")
ecoutes.CHAT_MSG_GUILD("les carottes sont cuites !", "Jin-Soulseeker")
Verifier(#ecrites == 1 and ecrites[1] == "4:844774656:3915893832", "ma phrase : le haut fait prévenu, une fois, pas pour un autre")
Opus.MonNom, Opus.PhraseEcrite = monNom, nil
-- les noms des objets : demandés au jeu pour les objets des raids du flux, gardés avec la langue du client
local noms = { [17067] = "Grimoire de la pierre angulaire antique" }
GetLocale = function () return "frFR" end
C_Item = { GetItemNameByID = function (id) return noms[id] end, RequestLoadItemDataByID = function () end }
OpusBridgeFeed.raids = { objets = { 17067, 278607 } }
Opus.RelireNomsObjets()
local nm = Opus.db.temoins.noms
Verifier(nm and nm.l == "frFR" and #nm.o == 1 and nm.o[1].i == 17067 and nm.o[1].n == noms[17067], "un nom connu du jeu est noté")
noms[278607] = "Épaulettes aurorales"
Opus.RelireNomsObjets()
nm = Opus.db.temoins.noms
Verifier(#nm.o == 2 and nm.o[2].i == 278607, "un nom arrivé plus tard s'ajoute")
local avant = Opus.db.temoins.noms
Opus.RelireNomsObjets()
Verifier(Opus.db.temoins.noms == avant, "rien de neuf : rien ne change (le bridge n'envoie rien)")
print(echecs == 0 and "temoins : tout est bon" or ("temoins : " .. echecs .. " échec(s)"))
