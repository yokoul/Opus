-- le vrai RaidInstantane.lua : les noms de l'instantané recalés sur le roster, et l'invité homonyme d'un membre absent
local dossier = arg[1]
local temps = 1
GetTime = function () return temps end time = os.time date = os.date
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
IsInRaid = function () return true end IsInGroup = function () return true end
local RAID = { { "Moi Meme", "g1", "Opus" }, { "Basara", "g9", "Autres" }, { "Élise Dor", "g2", "Opus" } }
GetNumGroupMembers = function () return #RAID end
GetRaidRosterInfo = function (n) return RAID[n] and RAID[n][1] end
UnitGUID = function (u) local n = tonumber(u:match("raid(%d+)")) return n and RAID[n][2] or "g1" end
local avecGuid = true
GetGuildInfo = function (u) local n = tonumber((u or ""):match("raid(%d+)")) return n and RAID[n][3] or "Opus" end
local ROSTER = { { nom = "Moi Meme", guid = "g1" }, { nom = "Élise Dor", guid = "g2" }, { nom = "Basara Nore", guid = "g3" }, { nom = "Légende Urbaine", guid = "g4" } }
local Opus, Raid = {}, {}
Opus.Raid = Raid
Raid.Msg = function () end Raid.Commande = function () end Raid.Ecoute = function () end
Raid.Court = function (n) return n end
Raid.Membres = function () return ROSTER end
Raid.Liste = function (s) local t = {} for n in tostring(s or ""):gmatch("[^,]+") do t[#t + 1] = n end return t end
Raid.Identifier = function (n) for _, m in ipairs(ROSTER) do if m.nom == n or m.nom:match("^(%S+)") == n then return m end end end
Raid.LireChaine = function () end
function Opus.MembreParGuid (g) if not avecGuid then return nil, false end for _, m in ipairs(ROSTER) do if m.guid == g then return m, true end end return nil, true end
Raid.Dechiffrer = function (chaine)
	local e = {}
	for r in chaine:gmatch("[^~]+") do e[#e + 1] = { strsplit(";", r) } end
	return e
end
local src = io.open(dossier .. "/RaidInstantane.lua"):read("a")
-- le lecteur de chaîne du contrat est remplacé par le découpage ci-dessus
local lecteur = src:match("local enregistrements, erreur = ([%w%.]+)%(")
assert(load(src, "RaidInstantane", "t"))("Opus", Opus)
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
print("  (lecteur du contrat : " .. tostring(lecteur) .. ")")
local l = Raid.MembresDuRaid()
Verifie("par le GUID : l'invité « Basara » n'est pas Basara Nore (" .. l[2].nom .. ", " .. tostring(l[2].sur) .. ")", l[2].nom == "Basara" and l[2].sur == false and l[3].sur == true)
avecGuid = false Raid.OublierRaid()
l = Raid.MembresDuRaid()
Verifie("sans GUID, par la guilde de l'unité : pareil", l[2].sur == false and l[3].sur == true and l[3].nom == "Élise Dor")
-- l'instantané d'exemple, avec le vrai lecteur du contrat : le roster écrit « Basara NORE » et « Kibrom felheart »
local O2, R2 = {}, {}
O2.Raid = R2
R2.Msg = function () end R2.Commande = function () end R2.Ecoute = function () end R2.Court = function (n) return n end
R2.Membres = function () return { { nom = "Basara NORE" }, { nom = "Kibrom felheart" } } end
R2.Identifier = function () end
assert(loadfile(dossier .. "/RaidContrat.lua"))("Opus", O2)
assert(load(src, "RaidInstantane", "t"))("Opus", O2)
local i, err = R2.DecoderInstantane((io.open(dossier .. "/tools/raid-instantane-essai.txt"):read("a"):gsub("%s+$", "")))
Verifie("instantané d'exemple lu (" .. tostring(err) .. ")", i ~= nil)
if i then
	Verifie("joueurs recalés sur le roster", i.joueurs["Basara NORE"] ~= nil and i.joueurs["Basara Nore"] == nil and i.joueurs["Kibrom felheart"] ~= nil)
	local c = i.souhaits[19019]
	Verifie("candidats recalés aussi (" .. c[1].nom .. ", " .. c[2].nom .. ")", c[1].nom == "Basara NORE" and c[2].nom == "Kibrom felheart")
	local dansSk = true for _, n in ipairs(i.sk) do if not i.joueurs[n] then dansSk = false end end
	Verifie("la liste Suicide King suit", dansSk)
end
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
