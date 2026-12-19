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
	-- les lignes du maître du butin : un objet hors butin (objet de quête) que personne n'a en liste se donne
	-- directement (« DONNER À… » en action principale, pas d'annonce) ; en liste chez un présent, il s'annonce comme
	-- les autres ; un objet hors liste ordinaire s'annonce, et peut être marqué hors butin
	local corps = { { id = 500, lien = Raid.LienDe(500) }, { id = 501, lien = Raid.LienDe(501) }, { id = 502, lien = Raid.LienDe(502) } }
	local marques, donnes = {}, {}
	Raid.ObjetsDuCorps = function () return corps end
	Raid.Presents = function () return { Moi = true, Vorthas = true } end
	Raid.PeutGerer = function () return true end
	Raid.DesenchanterLibre = function (o) return not o.attribution end
	Raid.DonnerDirect = function (o, nom) donnes[#donnes + 1] = o.id .. ">" .. nom end
	Raid.RafraichirButin = function () end
	Raid.ActionObjet = function () end
	Raid.HorsButin = function (id) if id == 500 or id == 501 then return true, "quete" end if marques[id] then return true, "marque" end return false end
	Raid.MarquerHorsButin = function (id, oui) marques[id] = oui or nil end
	-- 500 : personne en liste ; 501 : en liste chez Vorthas ; 502 : hors liste
	Raid.EtatObjet = function (o)
		local r = { candidats = o.id == 501 and { { nom = "Vorthas", score = 1 } } or {} }
		return o.id == 501 and "en liste" or "hors liste", "neutre", "", { "Annoncer", true }, r
	end
	local function Lignes () local t = {} Opus.Volet.SourcesML(t) return t end
	local function Bouton (d, texte) for _, b in ipairs(d.boutons) do if b.texte == texte then return b end end end
	local l = Lignes()
	Verifie("trois lignes pour le maître du butin (" .. #l .. ")", #l == 3)
	local d = l[1].d
	Verifie("objet de quête hors liste : étiquette HORS BUTIN", d.etiquette[1] == "HORS BUTIN")
	Verifie("… son action principale est DONNER À…, sans ANNONCER", Bouton(d, "DONNER À…") and Bouton(d, "DONNER À…").principal and not Bouton(d, "ANNONCER"))
	Verifie("… ni désenchantement ni marquage", not Bouton(d, "DÉSENCHANTER") and not Bouton(d, "POUR LA BANQUE") and not Bouton(d, "HORS BUTIN"))
	Verifie("… l'explication dit la raison et que rien ne bouge", d.explication[1]:find("Objet de quête", 1, true) and d.explication[2]:find("Suicide King", 1, true))
	d = l[2].d
	Verifie("objet de quête en liste chez un présent : annoncé comme les autres", d.etiquette[1] == "À ANNONCER" and Bouton(d, "ANNONCER") and Bouton(d, "ANNONCER").principal and not Bouton(d, "DONNER À…"))
	d = l[3].d
	Verifie("objet hors liste ordinaire : ANNONCER, DONNER À… en second, et HORS BUTIN avec son infobulle",
		Bouton(d, "ANNONCER") and Bouton(d, "DONNER À…") and not Bouton(d, "DONNER À…").principal and Bouton(d, "HORS BUTIN") and Bouton(d, "HORS BUTIN").bulle[2]:find("horsbutin 502 non", 1, true))
	Bouton(d, "HORS BUTIN").clic()
	d = Lignes()[3].d
	Verifie("marqué : HORS BUTIN, DONNER À… en action principale, le désenchantement reste possible",
		d.etiquette[1] == "HORS BUTIN" and Bouton(d, "DONNER À…").principal and not Bouton(d, "ANNONCER") and not Bouton(d, "HORS BUTIN") and d.explication[3]:find("horsbutin 502 non", 1, true))
	-- sans menu sur ce client (banc) : rien n'est donné, rien ne casse
	Bouton(d, "DONNER À…").clic({})
	Verifie("sans menu : aucun don", #donnes == 0)
	-- le volet ouvert dessine ces lignes sans erreur (le pied du volet lit les réglages du maître du butin)
	Raid.db.reglages = Raid.db.reglages or {}
	Opus.Volet.Synchroniser() Avancer(1)
	Raid.ObjetsDuCorps = function () return {} end
end, debug.traceback)
print(ok and "fin sans erreur" or err)
if OpusDB.erreurVolet then print("ERREUR VOLET : " .. OpusDB.erreurVolet) echecs = echecs + 1 end
print(echecs == 0 and ok and "TOUT PASSE" or "ÉCHEC")
