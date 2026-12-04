local dossier = arg[1]
dofile((arg[0]:gsub("[^/]*$", "")) .. "wow.lua")
date = os.date time = os.time unpack = table.unpack tinsert = table.insert
wipe = function (t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local Opus = { commandes = {}, version = "banc" }
function Opus.Msg (s) print("[Opus] " .. s) end
function Opus.Ecoute () end
function Opus.Commande (mot, u, a, f) Opus.commandes[mot] = f end
function Opus.MonNom () return "Moi" end
OpusDB = {}
local Raid = { db = {} }
Opus.Raid = Raid
Raid.MonNom = Opus.MonNom
function Raid.Ecoute () end
function Raid.LienDe (id) return "|cffa335ee|Hitem:" .. id .. "|h[Objet " .. id .. "]|h|r" end
function Raid.Prioriser () end
function Raid.Repondre (mot, n, quoi) print("[réponse] " .. mot .. " " .. n .. " " .. tostring(quoi)) return false end
function Raid.ListeSK () return { "Vorthas", "Moi", "Brannok" } end
function Raid.Liste (c) local t = {} for v in ((c or "") .. ","):gmatch("(.-),") do if v ~= "" then t[#t + 1] = v end end return t end
local function Charger (f) local code = assert(loadfile(dossier .. "/" .. f)) code("Opus", Opus) end
Charger("RaidVote.lua")
Charger("Volet.lua")
IsInGroup = function () return true end IsInRaid = function () return true end
UnitInRaid = function () return 1 end
local sons = 0
PlaySound = function () sons = sons + 1 end
local echecs = 0
local function Verifie (quoi, ok) print((ok and "  ok   " or "  ÉCHEC ") .. quoi) if not ok then echecs = echecs + 1 end end
local function T (c) local t = c.texte if type(t) == "table" then t = t.texte end return type(t) == "string" and t or "" end
local function Montres (motif) local n = 0 for _, c in ipairs(cadres) do if c.montre and type(c.texte) == "string" and c.texte:find(motif, 1, true) then n = n + 1 end end return n end
local ok, err = xpcall(function ()
	-- un vote entre cinq candidats, je suis électeur
	Raid.RecevoirAnnonce("Chef", { "A", "1", "100", "Alba", "60", "Alba,Bryn,Cato,Dara,Eren", "item:100" })
	Raid.RecevoirAnnonce("Chef", { "V", "1", "120", "3", "6", "Bryn", "Alba,Bryn,Cato,Dara,Eren", "" })
	Avancer(1)
	Opus.Volet.Ouvrir(true)
	Avancer(1)
	-- déplier la ligne : le bouton « VOTER… » de la banderole le fait
	local voter
	for _, c in ipairs(cadres) do if T(c) == "VOTER…" and c.scripts.OnClick and c.montre then voter = c end end
	Verifie("la banderole propose VOTER…", voter ~= nil)
	if voter then voter.scripts.OnClick(voter) end
	Avancer(1)
	local vus = 0
	for _, n in ipairs({ "Alba", "Bryn", "Cato", "Dara", "Eren" }) do
		for _, c in ipairs(cadres) do if c.montre and c.scripts.OnClick and T(c):find(n, 1, true) then vus = vus + 1 break end end
	end
	Verifie("la ligne dépliée montre les cinq candidats à cliquer (" .. vus .. ")", vus == 5)
	-- le résultat n'arrive jamais : pas de son en boucle, puis l'annonce s'en va
	Avancer(125)
	local avant = sons
	Avancer(40)
	Verifie("tour échu sans résultat : aucun son rejoué (" .. (sons - avant) .. ")", sons == avant)
	Avancer(60)
	Verifie("annonce purgée", #Raid.annonces == 0)
end, debug.traceback)
print(ok and "fin sans erreur" or err)
if OpusDB.erreurVolet then print("ERREUR VOLET : " .. OpusDB.erreurVolet) echecs = echecs + 1 end
print(echecs == 0 and ok and "TOUT PASSE" or "ÉCHEC")
