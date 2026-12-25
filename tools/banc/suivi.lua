-- la soirée suivie (alliance) : Opus note ce que la guilde reçoit, sans rien mener ni envoyer
local dossier = arg[1]
local temps = 1000
GetTime = function () return temps end time = function () return 1800000000 + temps end date = os.date
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end unpack = table.unpack tinsert = table.insert
strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
local groupe = true
IsInRaid = function () return groupe end IsInGroup = function () return groupe end
local RAID = { { "Moi Meme", "Opus" }, { "Seliane Dor", "Opus" }, { "Basara Autre", "Alliés" }, { "Karn Vide", "Alliés" } }
GetNumGroupMembers = function () return #RAID end
GetRaidRosterInfo = function (n) return RAID[n] and RAID[n][1], 0 end
GetUnitName = function (u) local n = tonumber(u:match("raid(%d+)")) return n and RAID[n][1] or "Moi Meme" end
UnitIsUnit = function (a, b) return a == "raid1" and b == "player" end
GetGuildInfo = function (u) local n = tonumber((u or ""):match("raid(%d+)")) return n and RAID[n][2] or "Opus" end
GetLootMethod = function () return "master", nil, 3 end
UnitName = function () return "Moi Meme" end UnitGUID = function () return "moi" end UnitIsGroupLeader = function () return false end
InCombatLockdown = function () return false end IsGuildLeader = function () return false end
GetItemInfo = function (id) return "Objet " .. id, nil, 4 end
StaticPopupDialogs = {} SlashCmdList = {} DEFAULT_CHAT_FRAME = { AddMessage = function () end }
local envoyes, dits, timers = 0, 0, {}
C_ChatInfo = { RegisterAddonMessagePrefix = function () end, SendAddonMessage = function () envoyes = envoyes + 1 return true end }
SendChatMessage = function () dits = dits + 1 end
C_Timer = { After = function (s, f) timers[#timers + 1] = f end, NewTicker = function () end }
LOOT_ITEM = "%s reçoit le butin : %s." LOOT_ITEM_SELF = "Vous recevez le butin : %s."
local ecoutes = {}
local Opus = {}
function Opus.Ecoute (e, f) ecoutes[e] = ecoutes[e] or {} table.insert(ecoutes[e], f) end
function Opus.Commande () end function Opus.Msg () end function Opus.Rafraichir () end
function Opus.Court (n) return (n:gsub("%-", " ")) end
function Opus.MonNom () return "Moi Meme" end
local GUILDE = { "Moi Meme", "Seliane Dor", "Basara Nore" }       -- Basara Nore est de la guilde, mais pas dans ce raid
function Opus.Identifier (n)
	for _, g in ipairs(GUILDE) do if g == n then return { nom = g, grade = 2 } end end
	local seuls = {}
	for _, g in ipairs(GUILDE) do if g:match("^(%S+)") == n then seuls[#seuls + 1] = g end end
	if #seuls == 1 then return { nom = seuls[1], grade = 2 } end
end
function Opus.Membres () return {} end function Opus.PeutConfigurer () return true end
OpusDB = { raid = {} }
local function Charger (f) assert(loadfile(dossier .. "/" .. f))("Opus", Opus) end
Charger("Raid.lua")
local Raid = Opus.Raid
for _, f in ipairs(ecoutes.ADDON_LOADED or {}) do f("Opus") end
Raid.db = OpusDB.raid Raid.db.droits = { tous = true }
Raid.MembresDuRaid = function () local l = {} for _, r in ipairs(RAID) do l[#l + 1] = { nom = r[1], sur = r[2] == "Opus" } end return l end
Raid.LienDe = function (id) return "[" .. id .. "]" end Raid.Figurant = function () return false end
Raid.Signer = function (s) return s .. "~#x" end
Raid.Cadre = function () return {} end
Raid.Unites = function () local l = { { unite = "player", nom = "Moi Meme" } } for k = 2, #RAID do l[#l + 1] = { unite = "raid" .. k, nom = RAID[k][1] } end return l end
for _, f in ipairs({ "RaidScore.lua", "RaidAttribution.lua", "RaidSuicideKing.lua", "RaidComm.lua" }) do Charger(f) end
Opus.ButinGroupeLire = function (m)
	local nom, objet = m:match("^(.-) reçoit le butin : (.+)%.$")
	if not nom then objet = m:match("^Vous recevez le butin : (.+)%.$") nom = objet and "Moi Meme" end
	return nom and { quoi = "recoit", nom = nom, id = tonumber(objet:match("item:(%d+)")) } or nil
end
Charger("RaidRemise.lua") Charger("RaidExport.lua")
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function Butin (qui, id, couleur) for _, f in ipairs(ecoutes.CHAT_MSG_LOOT) do f((qui and (qui .. " reçoit") or "Vous recevez") .. " le butin : |cff" .. (couleur or "a335ee") .. "|Hitem:" .. id .. "::::|h[Objet]|h|r.") end end
local function Attributions () local t = {} for _, e in ipairs(Raid.db.soiree and Raid.db.soiree.evenements or {}) do if e.lettre == "A" then t[#t + 1] = e.attributaire .. ":" .. e.voie end end return table.concat(t, " ") end

Raid.db.reglages.seuilGuilde = 0.8   -- le banc est écrit pour l'ancien seuil (50 % depuis la 0.41)
Verifie("pas un raid de guilde : la soirée ne s'ouvre pas", Raid.OuvrirSoiree() == false)
Butin("Seliane Dor", 500)
Verifie("sans suivi, rien n'est noté", Raid.db.soiree == nil)
local function Addon (texte, de) for _, f in ipairs(ecoutes.CHAT_MSG_ADDON) do f("OpusRaid", texte, "RAID", de) end end
Addon("F;x;1800000500", "Seliane Dor")
Verifie("Seliane suit déjà : un second suivi est refusé", Raid.Suivre() == false and Raid.db.suivi == nil)
Addon("F;x;0", "Seliane Dor")
Verifie("elle arrête : suivre", Raid.Suivre() == true)
Verifie("le suivi est dit aux addons de la guilde, d'un seul message discret", envoyes == 1 and dits == 0)
envoyes = 0
Butin("Seliane Dor", 500)            -- une des nôtres, épique
Butin("Karn Vide", 501)              -- un allié
Butin("Basara", 502)                 -- l'allié « Basara Autre », homonyme d'un membre absent
Butin("Seliane Dor", 503, "0070dd")  -- un bleu
Butin(nil, 504)                      -- moi
Verifie("noté : les deux objets épiques de la guilde, rien des alliés ni du bleu (" .. Attributions() .. ")", Attributions() == "Seliane Dor:suivi Moi Meme:suivi")
local t = Raid.db.soiree.evenements[1]
Verifie("présents : les membres de la guilde seulement", #t.presents == 2)
Verifie("rien d'annoncé au raid, aucun message d'addon pour les objets", dits == 0 and envoyes == 0)
Verifie("Opus n'est pas actif comme système de butin", Raid.Actif() == false)
-- deux membres ont cliqué en même temps : le plus ancien garde le suivi
Addon("F;x;" .. (Raid.db.suivi.debut - 5), "Seliane Dor")
Verifie("suivi simultané : le plus récent des deux s'arrête de lui-même", Raid.db.suivi == nil)
Addon("F;x;0", "Seliane Dor")
envoyes = 0
Raid.Suivre()
Raid.FermerSoiree()
Verifie("suivi terminé, rapport déposé, sans écart « pas remis »", Raid.db.suivi == nil and Raid.db.rapport and Raid.db.rapport.chaine:find("suivi") and not Raid.db.rapport.chaine:find("pas_remis"))
print(echecs == 0 and "TOUT PASSE" or (echecs .. " ÉCHEC(S)"))
