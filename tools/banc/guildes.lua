-- la banque et le journal suivent la guilde du personnage connecté (Opus.ActiverGuilde), avec le vrai Opus.lua
local dossier = arg[1]
local guilde = nil
local ecoutes = {}
GetTime = function () return 1 end time = os.time date = os.date strtrim = function (s) return s end
IsInGuild = function () return guilde ~= nil end
GetGuildInfo = function () return guilde end
GetNumGuildMembers = function () return 0 end
UnitGUID = function () return "x" end UnitName = function () return "Moi" end
DEFAULT_CHAT_FRAME = { AddMessage = function () end } SlashCmdList = {}
CreateFrame = function () return { SetScript = function () end, RegisterEvent = function () end } end
C_Timer = { After = function () end, NewTicker = function () end }
local Opus = {}
assert(loadfile(dossier .. "/Opus.lua"))("Opus", Opus)
OpusDB = { banque = { evenements = { "opA1", "opA2" }, releve = 5, pairs = {} }, journal = { evenements = { "jA" }, releve = 1 }, ongletsRelus = true }
-- le cadre d'Opus est factice : on retrouve les abonnés par un second chargement des écoutes
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
Opus.db = OpusDB OpusDB.parGuilde = {}
Verifie("guilde pas encore connue : rien", Opus.ActiverGuilde() == false and OpusDB.banque.guilde == nil)
guilde = "Opus"
Verifie("première fois : les données d'avant sont à cette guilde", Opus.ActiverGuilde() and OpusDB.banque.guilde == "Opus" and #OpusDB.banque.evenements == 2)
-- un autre personnage du compte, dans une autre guilde
local Opus2 = {}
assert(loadfile(dossier .. "/Opus.lua"))("Opus", Opus2)
Opus2.db = OpusDB
guilde = "Autre"
Verifie("autre guilde : banque et journal vides, ceux d'Opus rangés", Opus2.ActiverGuilde() and #OpusDB.banque.evenements == 0 and #OpusDB.journal.evenements == 0
	and #OpusDB.parGuilde.Opus.banque.evenements == 2)
OpusDB.banque.evenements[1] = "opB1"
local Opus3 = {}
assert(loadfile(dossier .. "/Opus.lua"))("Opus", Opus3)
Opus3.db = OpusDB
guilde = "Opus"
Verifie("retour dans la première : ses données reviennent, celles de l'autre attendent", Opus3.ActiverGuilde() and OpusDB.banque.evenements[1] == "opA1" and OpusDB.journal.evenements[1] == "jA"
	and OpusDB.parGuilde.Autre.banque.evenements[1] == "opB1" and OpusDB.parGuilde.Opus == nil)
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
