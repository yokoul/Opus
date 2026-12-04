-- le vrai Partage.lua : « je m'en charge » part tout de suite, une connexion ne fait pas tout redire à chaque fois
local dossier = arg[1]
local temps, minuteries, envoyes, ecoutes = 100, {}, {}, {}
GetTime = function () return temps end time = function () return 1800000000 + temps end date = os.date
strtrim = function (s) return s end unpack = table.unpack
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
IsInGuild = function () return true end GetGuildInfo = function () return "Opus" end GetNumGuildMembers = function () return 0 end
IsInInstance = function () return false end InCombatLockdown = function () return false end
UnitGUID = function () return "x" end UnitName = function () return "Moi" end
DEFAULT_CHAT_FRAME = { AddMessage = function () end } SlashCmdList = {}
CreateFrame = function () return { SetScript = function () end, RegisterEvent = function () end } end
local function Minuterie (s, f, tous) local m = { t = temps + s, f = f, tous = tous } minuteries[#minuteries + 1] = m m.Cancel = function () m.mort = true end return m end
C_Timer = { After = function (s, f) Minuterie(s, f) end, NewTimer = function (s, f) return Minuterie(s, f) end, NewTicker = function (s, f) return Minuterie(s, f, s) end }
C_ChatInfo = { RegisterAddonMessagePrefix = function () end, SendAddonMessage = function (p, m, c) envoyes[#envoyes + 1] = { t = temps, m = m } return true end }
local function Avancer (s)
	local fin = temps + s
	while true do
		table.sort(minuteries, function (a, b) return a.t < b.t end)
		local m = minuteries[1]
		if not m or m.t > fin then break end
		table.remove(minuteries, 1)
		temps = m.t
		if not m.mort then m.f() if m.tous then m.t = temps + m.tous minuteries[#minuteries + 1] = m end end
	end
	temps = fin
end
local Opus = {}
local function Charger (f) assert(loadfile(dossier .. "/" .. f))("Opus", Opus) end
Charger("Opus.lua")
Opus.Ecoute = function (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
OpusDB = { banque = { evenements = {}, releve = 0, pairs = {} }, journal = { evenements = {}, releve = 0 }, parGuilde = {}, signatures = {} }
Opus.db = OpusDB
Opus.Config = function () return nil end
Opus.TrouverExpediteur = function () return nil end
Opus.EstMembre = function (nom, exp) return nom == exp end
Opus.MonNom = function () return "Moi" end
Charger("Partage.lua")
local publies = 0
Opus.PublierSpe = function () publies = publies + 1 end
Opus.PublierPersos = function () end
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function Recu (texte, de) for _, f in ipairs(ecoutes.CHAT_MSG_ADDON) do f("OpusBanque", texte, "GUILD", de or "Autre") end end
-- 1. vingt connexions en dix minutes
for k = 1, 20 do Recu("K;0;id" .. k, "Membre" .. k) Avancer(30) end
Avancer(120)
Verifie("vingt connexions en dix minutes : la spé redite " .. publies .. " fois (au lieu de 20)", publies >= 2 and publies <= 4)
-- 2. une demande de rattrapage : on a des opérations, la file est déjà chargée
for k = 1, 30 do Opus.Envoyer("Y;attente" .. k) end
for k = 1, 5 do OpusDB.banque.evenements[k] = { q = "or+", nom = "Moi", t = math.floor(time() / 3600) - k, c = 100 } end
local avant = #envoyes
Recu("Q;0;0;demande1")
Avancer(16)
local quand
for k = avant + 1, #envoyes do if envoyes[k].m == "P;demande1" then quand = k - avant end end
Verifie("« je m'en charge » part sans attendre les 30 messages en file (rang " .. tostring(quand) .. ")", quand and quand <= 9)
-- 3. un autre s'en charge pendant que notre réponse attend : elle est retirée
local n1 = Opus.FileDePartage()
Recu("P;demande1", "Autre")
Verifie("réponse retirée de la file quand un autre se propose (" .. n1 .. " puis " .. Opus.FileDePartage() .. ")", Opus.FileDePartage() < n1)
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
