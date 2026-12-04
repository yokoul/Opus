-- deux clients : Rad Chef (chef du raid, officier) et Illustre Inconnu (maître du butin)
dofile((arg[0]:gsub("[^/]*$", "")) .. "wow.lua")
local dossier = arg[1]
date = os.date time = os.time
local ML, CHEF = "Illustre Inconnu", "Rad Chef"
local ROSTER = { { ML, 1 }, { CHEF, 2 }, { "Seliane", 0 }, { "Brannok", 0 }, { "Vorthas", 0 } }
local actif                 -- le client qui s'exécute
local clients = {}
local file = {}             -- messages en vol
IsInRaid = function () return true end
IsInGroup = function () return true end
GetNumGroupMembers = function () return #ROSTER end
GetRaidRosterInfo = function (n) local r = ROSTER[n] return r[1], r[2] end
local mode = "master"
GetLootMethod = function () return mode, nil, 1 end
UnitIsGroupLeader = function (u) return u == "player" and actif.nom == CHEF end
UnitIsUnit = function (a, b) return b == "player" and actif.nom == ML end
UnitExists = function () return true end
UnitName = function () return actif.nom end
InCombatLockdown = function () return false end
IsGuildLeader = function () return false end
GetGuildInfo = function () return "Opus", "Officier", actif.nom == CHEF and 1 or 3 end
C_GuildInfo = { GuildControlGetRankFlags = function (r) return { [22] = r == 2 } end }
C_ChatInfo = { RegisterAddonMessagePrefix = function () end, SendAddonMessage = function (p, m, c) file[#file + 1] = { de = actif.nom, p = p, m = m } return true end }
StaticPopupDialogs = {} SlashCmdList = {} DEFAULT_CHAT_FRAME = { AddMessage = function (_, s) print("  " .. s) end }
C_Timer = { After = function (s, f) actif.timers[#actif.timers + 1] = f end, NewTicker = function () end }
local function Client (nom, reglages)
	local Opus = { commandes = {}, recepteurs = {} }
	local ecoutes = {}
	function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
	function Opus.Commande () end
	function Opus.Msg (s) print("  [" .. nom .. "] " .. s) end
	function Opus.Court (n) return (n:gsub("%-", " ")) end
	function Opus.MonNom () return nom end
	function Opus.Identifier (n) return { nom = Opus.Court(n), grade = (Opus.Court(n) == CHEF) and 2 or 5 } end
	function Opus.Membres () return {} end
	function Opus.PeutConfigurer (rang) if rang == nil then rang = nom == CHEF and 2 or 5 end return rang == 2 end
	function Opus.Rafraichir () end
	local c = { nom = nom, Opus = Opus, ecoutes = ecoutes, timers = {} }
	actif = c
	OpusDB = { raid = { reglages = reglages } }
	for _, fichier in ipairs({ "Raid.lua", "RaidComm.lua" }) do assert(loadfile(dossier .. "/" .. fichier))("Opus", Opus) end
	local Raid = Opus.Raid
	for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
	Raid.db = OpusDB.raid
	Raid.attributions, Raid.annonces = {}, {}
	Raid.MembresDuRaid = function () local l = {} for _, r in ipairs(ROSTER) do l[#l + 1] = { nom = r[1], sur = true } end return l end
	function Raid.Annoncer (t) print("  [" .. nom .. " /raid] " .. t) end
	Raid.AncienActif = function () return false end
	c.Raid = Raid
	return c
end
clients[ML] = Client(ML, { duree_objection = 120, seuilGuilde = 0.6 })
clients[CHEF] = Client(CHEF, { duree_objection = 300 })
local function Avec (c, f) actif = c return f(c.Raid) end
local function Livrer ()
	while #file > 0 do
		local m = table.remove(file, 1)
		for nom, c in pairs(clients) do
			actif = c
			for _, f in ipairs(c.ecoutes.CHAT_MSG_ADDON or {}) do f(m.p, m.m, "RAID", m.de) end
		end
	end
end
local function Temps () for _, c in pairs(clients) do actif = c local t = c.timers c.timers = {} for _, f in ipairs(t) do f() end end Livrer() end
local function Etat (titre)
	print("== " .. titre)
	for _, nom in ipairs({ ML, CHEF }) do
		local c = clients[nom] actif = c
		local o = c.Raid.db.ouverte
		print(("  %s : %s · objection %s · seuil %s"):format(nom, o and ("ouverte par " .. tostring(o.par)) or "fermée", c.Raid.Duree("objection"), c.Raid.Seuil()))
	end
end
Etat("au départ")
print("-- le chef ouvre")
Avec(clients[CHEF], function (R) R.OuvrirSoiree() end) Livrer() Temps()
Etat("après l'ouverture demandée par le chef")
print("-- un joueur recharge (Q)")
Avec(clients[CHEF], function (R) R.DemanderEtat() end) Livrer()
print("-- le chef ferme")
Avec(clients[CHEF], function (R) R.FermerSoiree() end) Livrer() Temps()
Etat("après la fermeture demandée par le chef")
print("-- Seliane (ni chef ni officier) demande l'ouverture")
clients["Seliane"] = Client("Seliane", {}) Livrer()
Avec(clients["Seliane"], function (R) R.OuvrirSoiree(nil) end)
-- elle n'a pas le droit chez elle ; on force la demande pour voir le refus du maître du butin
Avec(clients["Seliane"], function (R) R.DemanderAuMaitre("ouvrir", ML) end) Livrer()
Etat("après la demande de Seliane")
print("-- le maître du butin ouvre lui-même")
Avec(clients[ML], function (R) R.OuvrirSoiree() end) Livrer() Temps()
Etat("fin")
print("-- maître du butin sans Opus : le chef demande, personne ne répond")
clients[ML] = nil
Avec(clients[CHEF], function (R) R.db.ouverte = nil R.ref = nil R.OuvrirSoiree() end) Livrer() Temps()
Avec(clients[CHEF], function (R) print("  durée vue par le chef sans réponse :", R.Duree("objection")) end)

print("-- le chef ouvre AVANT de désigner le maître du butin, puis le désigne")
clients[ML] = Client(ML, { duree_objection = 120, seuilGuilde = 0.6 })
clients[CHEF] = Client(CHEF, { duree_objection = 300 })
clients["Seliane"] = nil
mode = "group"
Avec(clients[CHEF], function (R) R.OuvrirSoiree() end) Livrer() Temps()
mode = "master"
-- le nouveau maître du butin dit où en est sa soirée (fermée, il ne la connaît pas)
Avec(clients[ML], function (R) R.DiffuserSoiree() end) Livrer() Temps() Livrer()
Etat("après la désignation du maître du butin")
local okc = clients[CHEF].Raid.db.ouverte ~= nil and clients[ML].Raid.db.ouverte ~= nil
print(okc and "  ok   la soirée ouverte par le chef est reprise par le maître du butin" or "  ÉCHEC la soirée s'est fermée")
