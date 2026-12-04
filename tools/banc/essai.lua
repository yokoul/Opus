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
local ok, err = xpcall(function ()
	Opus.commandes.volet("essai")
	for i = 1, 45 do
		Avancer(1)
		if i == 2 or i == 12 or i == 16 or i == 40 then
			print(("--- t=%d : %d annonces"):format(i, #Raid.annonces))
			for _, a in ipairs(Raid.annonces) do print("   #" .. a.n .. " " .. tostring(a.etat)) end
		end
	end
end, debug.traceback)
print(ok and "fin sans erreur" or err)
if OpusDB.erreurVolet then print("ERREUR VOLET : " .. OpusDB.erreurVolet) end
