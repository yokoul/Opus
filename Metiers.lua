-- Metiers.lua : les métiers de nos personnages et leurs recettes, lus en silence
-- Forever n'a pas les fonctions de métier de Classic (GetNumSkillLines, GetTradeSkillInfo, GetCraft…) : il a celles du
-- jeu moderne, GetProfessions et C_TradeSkillUI (relevé du 05.12.2026, /opus diagmetiers).
-- Les métiers et leur niveau se lisent à la connexion, sans rien ouvrir. Les recettes ne se lisent qu'avec la fenêtre
-- du métier ouverte : à chaque ouverture, la liste des recettes apprises est relue, sans rien afficher.
-- Tout est gardé par personnage dans OpusDB.metiers : [personnage] = { classe, vu, metiers = { [ligne] = {
--   nom, niveau, max, principal, lu (date de lecture des recettes), recettes = { { id, nom, objet, composants }, … } } } }
-- ligne : l'identifiant du métier dans le jeu (171 alchimie, 333 enchantement…). objet : l'objet fabriqué, false pour un
-- enchantement. composants : « objet:quantité,objet:quantité ».
-- Partage (seconde moitié du fichier) : chacun annonce à la guilde les métiers de son personnage (« T »), et envoie les
-- recettes d'un métier à qui les demande (« t ») ; le client opus-bridge envoie le tout au site, qui rend le relevé de
-- toute la guilde (LireFlux), artisans hors ligne compris. Les personnages des autres sont gardés dans la même table, marqués
-- « distant » ; leurs recettes arrivent sans nom ni composants (le nom vient du catalogue OpusDB.recettes, du jeu, ou
-- de l'objet fabriqué).
local _, Opus = ...

local function Base ()
	Opus.db.metiers = Opus.db.metiers or {}
	return Opus.db.metiers
end

local function Fiche ()
	local base, nom = Base(), Opus.MonNom()
	if not nom or nom == "" then return nil end
	-- un personnage à nous, connu jusque-là par les annonces d'un autre compte : il redevient local
	if not base[nom] or base[nom].distant then base[nom] = { metiers = {} } end
	local f = base[nom]
	f.classe = select(2, UnitClass("player")) or f.classe
	f.vu = time()
	return f
end

-- Les métiers du personnage et leur niveau : sans fenêtre. Un métier oublié disparaît avec ses recettes.
local function LireMetiers ()
	if not GetProfessions or not GetProfessionInfo then return end
	local f = Fiche()
	if not f then return end
	local vus, lus, change = {}, 0, false
	local index = { GetProfessions() }
	-- les deux premiers sont les métiers principaux ; GetProfessions laisse des nil pour ceux qu'on n'a pas
	for k = 1, 6 do
		local i = index[k]
		if i then
			local ok, nom, _, niveau, max, _, _, ligne = pcall(GetProfessionInfo, i)
			if ok and nom and ligne then
				local m = f.metiers[ligne] or {}
				if m.niveau ~= (niveau or 0) or m.max ~= (max or 0) then change = true end
				m.nom, m.niveau, m.max, m.principal = nom, niveau or 0, max or 0, k <= 2
				f.metiers[ligne] = m
				vus[ligne] = true
				lus = lus + 1
			end
		end
	end
	-- rien de lu : le jeu n'a pas encore répondu (à la connexion), on ne retire rien
	if lus == 0 then return end
	for ligne in pairs(f.metiers) do if not vus[ligne] then f.metiers[ligne] = nil change = true end end
	if change and Opus.AnnoncerMetiers then Opus.AnnoncerMetiers() end
	if Opus.Rafraichir then Opus.Rafraichir() end
end

local function Composants (schema)
	local t = {}
	for _, s in ipairs(type(schema) == "table" and schema.reagentSlotSchematics or {}) do
		local r = type(s.reagents) == "table" and s.reagents[1]
		-- reagentType 1 : un composant de base (pas un ajout facultatif)
		if r and r.itemID and (s.reagentType or 1) == 1 then t[#t + 1] = r.itemID .. ":" .. (s.quantityRequired or 1) end
	end
	return table.concat(t, ",")
end

-- La fenêtre de métier ouverte est-elle la nôtre ? Celle d'un autre joueur (lien), de la guilde ou d'un PNJ ne dit
-- rien de nos recettes.
local function LaNotre (T)
	for _, f in ipairs { T.IsTradeSkillLinked, T.IsTradeSkillGuild, T.IsNPCCrafting } do
		if f then
			local ok, oui = pcall(f)
			if ok and oui then return false end
		end
	end
	return true
end

-- Les recettes apprises du métier ouvert. Rend le nombre lu, ou nil si la fenêtre n'est pas lisible.
local function LireRecettes ()
	local T = C_TradeSkillUI
	if not T or not T.GetAllRecipeIDs or not T.GetRecipeInfo or not T.GetBaseProfessionInfo then return nil end
	if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return nil end
	if not LaNotre(T) then return nil end
	local ok, base = pcall(T.GetBaseProfessionInfo)
	local ligne = ok and type(base) == "table" and base.professionID
	if not ligne or ligne == 0 then return nil end
	local ok2, ids = pcall(T.GetAllRecipeIDs)
	if not ok2 or type(ids) ~= "table" or #ids == 0 then return nil end
	local f = Fiche()
	if not f then return nil end
	Opus.db.recettes = Opus.db.recettes or {}
	local recettes = {}
	for _, id in ipairs(ids) do
		local ok3, info = pcall(T.GetRecipeInfo, id)
		-- le nom de chaque recette du métier, apprise ou non : il sert à nommer celles des autres (catalogue)
		if ok3 and type(info) == "table" and info.name and info.name ~= "" then Opus.db.recettes[id] = info.name end
		if ok3 and type(info) == "table" and info.learned and info.name then
			local ok4, schema = false, nil
			if T.GetRecipeSchematic then ok4, schema = pcall(T.GetRecipeSchematic, id, false) end
			schema = ok4 and type(schema) == "table" and schema or nil
			recettes[#recettes + 1] = { id, info.name, schema and schema.outputItemID or false, Composants(schema) }
		end
	end
	table.sort(recettes, function (a, b) return a[2] < b[2] end)
	local m = f.metiers[ligne] or { principal = base.isPrimaryProfession and true or false }
	m.nom = base.professionName ~= "" and base.professionName or m.nom
	m.niveau, m.max = base.skillLevel or m.niveau or 0, base.maxSkillLevel or m.max or 0
	-- la date de lecture ne bouge que si la liste a changé : c'est elle qui dit aux autres de redemander
	local avant = {}
	for _, r in ipairs(m.recettes or {}) do avant[#avant + 1] = r[1] end
	local apres = {}
	for _, r in ipairs(recettes) do apres[#apres + 1] = r[1] end
	table.sort(avant) table.sort(apres)
	local change = not m.lu or table.concat(avant, ",") ~= table.concat(apres, ",")
	m.recettes = recettes
	if change then m.lu = time() end
	f.metiers[ligne] = m
	if change and Opus.AnnoncerMetiers then Opus.AnnoncerMetiers() end
	if Opus.Rafraichir then Opus.Rafraichir() end
	return #recettes
end
Opus.LireRecettes = LireRecettes

-- Une lecture par salve d'événements : le jeu en envoie plusieurs à l'ouverture, la liste n'est complète qu'au dernier.
local attente = false
local function Bientot ()
	if attente then return end
	attente = true
	C_Timer.After(0.5, function ()
		attente = false
		LireRecettes()
	end)
end

Opus.Ecoute("PLAYER_ENTERING_WORLD", function ()
	Opus.db.diagMetiers = nil    -- le relevé de /opus diagmetiers (0.34.1-1 et -2), qui n'existe plus
	C_Timer.After(3, LireMetiers)
end)
Opus.Ecoute("SKILL_LINES_CHANGED", LireMetiers)
Opus.Ecoute("TRADE_SKILL_SHOW", Bientot)
Opus.Ecoute("TRADE_SKILL_LIST_UPDATE", Bientot)
-- une recette apprise fenêtre ouverte : la liste est relue ; fenêtre fermée, elle le sera à la prochaine ouverture
Opus.Ecoute("NEW_RECIPE_LEARNED", Bientot)

------------------------------------------------------------------------
-- pour l'onglet (PageMetiers.lua)

-- Un personnage d'un autre joueur ne se montre que s'il est encore dans la guilde.
local function Visible (nom, f)
	return next(f.metiers or {}) ~= nil and (not f.distant or Opus.TrouverMembre(nom) ~= nil)
end

-- Nos personnages dont on connaît les métiers (ceux de ce compte), celui qui est connecté d'abord, puis par nom.
function Opus.ArtisansConnus ()
	local moi, noms = Opus.MonNom(), {}
	for nom, f in pairs(Base()) do
		if not f.distant and next(f.metiers or {}) then noms[#noms + 1] = nom end
	end
	table.sort(noms, function (a, b)
		if (a == moi) ~= (b == moi) then return a == moi end
		return a < b
	end)
	return noms
end

-- Tous les personnages connus, les nôtres et ceux de la guilde : { nom, classe, distant, enLigne }
function Opus.Artisans ()
	local liste = {}
	for nom, f in pairs(Base()) do
		if Visible(nom, f) then
			local m = Opus.TrouverMembre(nom)
			liste[#liste + 1] = { nom = nom, classe = f.classe or (m and m.classe), distant = f.distant and true or false, recu = f.recu,
				enLigne = (m and m.enLigne) or nom == Opus.MonNom() }
		end
	end
	table.sort(liste, function (a, b) return a.nom < b.nom end)
	return liste
end

-- Le nom d'une recette reçue d'un autre : le catalogue (une fenêtre de ce métier ouverte ici un jour), le jeu, ou
-- l'objet fabriqué ; nil tant que rien ne répond (le jeu charge les objets à la demande).
local function NomRecette (id, objet)
	local nom = Opus.db.recettes and Opus.db.recettes[id]
	if nom then return nom end
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and type(n) == "string" and n ~= "" then return n end
	end
	if objet then
		local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
		local n = f and f(objet)
		if n then return n end
	end
	return nil
end

-- Les métiers d'un personnage : les principaux d'abord, puis par nom.
-- { ligne, nom, niveau, max, principal, lu, recettes, n (recettes annoncées), aJour (les recettes gardées sont celles annoncées) }
function Opus.MetiersDe (nom)
	local f = Base()[nom]
	local liste = {}
	for ligne, m in pairs(f and f.metiers or {}) do
		local recettes = m.recettes or {}
		-- les recettes d'un autre arrivent sans nom : on le cherche, et on le garde une fois trouvé
		if f.distant then
			for _, r in ipairs(recettes) do
				if not r[2] then r[2] = NomRecette(r[1], r[3]) or false end
			end
		end
		liste[#liste + 1] = { ligne = ligne, nom = m.nom or Opus.NomMetier(ligne), niveau = m.niveau or 0, max = m.max or 0,
			principal = m.principal, lu = m.lu, recettes = recettes, n = f.distant and (m.n or 0) or #recettes,
			aJour = not f.distant or (m.recettes ~= nil and m.recettesLu == m.lu) }
	end
	table.sort(liste, function (a, b)
		if (a.principal and true or false) ~= (b.principal and true or false) then return a.principal and true or false end
		return a.nom < b.nom
	end)
	return liste, f and f.classe, f and f.distant and true or false
end

-- Les composants d'une recette : { { objet, quantité }, … }
function Opus.ComposantsDe (recette)
	local t = {}
	for objet, n in (recette[4] or ""):gmatch("(%d+):(%d+)") do t[#t + 1] = { tonumber(objet), tonumber(n) } end
	return t
end

------------------------------------------------------------------------
-- partage avec la guilde
--   T;nom;classe;ligne:niveau:max:principal:recettes:lu,…   les métiers de mon personnage (à la connexion, quand ils
--                                                           changent, et quand quelqu'un se connecte)
--   t;?;nom;ligne                                           « envoie-moi les recettes de ce métier » (répond : lui seul)
--   t;nom;ligne;lu;k;n~id.objet~id.objet…                   ses recettes, message k sur n ; id et objet en base 36,
--                                                           objet 0 pour un enchantement
-- Tout passe par le canal de guilde : la réponse à une demande sert à tous ceux qui l'entendent.

local NOMS = { [171] = "Alchimie", [164] = "Forge", [333] = "Enchantement", [202] = "Ingénierie", [182] = "Herboristerie",
	[186] = "Minage", [165] = "Travail du cuir", [393] = "Dépeçage", [197] = "Couture", [185] = "Cuisine",
	[129] = "Secourisme", [356] = "Pêche" }
local ICONES = { [171] = 136240, [164] = 136241, [333] = 136244, [202] = 136243, [182] = 136246, [186] = 136248,
	[165] = 136247, [393] = 134366, [197] = 136249, [185] = 133971, [129] = 135966, [356] = 136245 }
function Opus.IconeMetier (ligne) return ICONES[ligne] or 134400 end
Opus.METIERS = { 171, 197, 333, 164, 202, 165, 182, 186, 393, 185, 129, 356 }
function Opus.NomMetier (ligne) return NOMS[ligne] or ("métier " .. tostring(ligne)) end

local CHIFFRES = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Base36 (n)
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then return "0" end
	local s = ""
	while n > 0 do
		local r = n % 36
		s = CHIFFRES:sub(r + 1, r + 1) .. s
		n = (n - r) / 36
	end
	return s
end

function Opus.PartageMetiers () return Opus.db.partageMetiers ~= false end

-- Les métiers de mon personnage, en un message. Rien si le partage est coupé ou si rien n'est lu.
local function Publier ()
	if not IsInGuild() or not Opus.PartageMetiers() then return end
	local nom = Opus.MonNom()
	local f = Base()[nom]
	if not f or f.distant or not next(f.metiers) then return end
	local t = {}
	for ligne, m in pairs(f.metiers) do
		t[#t + 1] = table.concat({ ligne, m.niveau or 0, m.max or 0, m.principal and 1 or 0, #(m.recettes or {}), m.lu or 0 }, ":")
	end
	table.sort(t)
	Opus.Envoyer(table.concat({ "T", nom, f.classe or "", table.concat(t, ",") }, Opus.FS))
	f.annonce = time()
end
Opus.PublierMetiers = Publier

-- Où en est le partage des métiers de ce personnage, en deux phrases pour le pied de l'onglet : l'annonce à la guilde
-- (partie, en attente, coupée) et le site (le bridge de ce poste, ou pas). C'est la réponse à « pourquoi mes métiers
-- ne sont pas à jour chez les autres ».
function Opus.EtatPartageMetiers ()
	local f = Base()[Opus.MonNom()]
	local guilde
	if not Opus.PartageMetiers() then
		guilde = Opus.Rouge("Partage coupé") .. " : tes métiers restent sur ce poste (Réglages > Mes métiers)."
	elseif not f or f.distant or not next(f.metiers or {}) then
		guilde = "Tes métiers ne sont pas encore lus."
	elseif (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) then
		guilde = Opus.Normal("Annonce en attente") .. " : le jeu bloque les messages d'addon en instance et en combat, elle partira à la sortie."
	elseif f.annonce then
		guilde = Opus.Vert("Annoncés à la guilde") .. " à " .. date("%H:%M", f.annonce) .. " : les membres en ligne hors instance les ont."
	else
		guilde = "Annonce à la guilde dans la minute qui suit ta connexion."
	end
	local flux = type(OpusBridgeFeed) == "table" and OpusBridgeFeed
	local site
	if Opus.BridgeActif and Opus.BridgeActif() and flux and tonumber(flux.recu) then
		site = Opus.Vert("Bridge actif") .. " : relevé du site du " .. date("%d.%m à %H:%M", tonumber(flux.recu))
			.. " ; tes métiers y partent à chaque /reload ou déconnexion."
	else
		site = Opus.Normal("Pas de bridge sur ce poste") .. " : tes métiers ne vont pas sur le site, et tu ne vois que les artisans croisés en ligne."
	end
	return guilde, site
end

-- les changements arrivent par rafales (plusieurs fenêtres ouvertes à la suite) : une annonce, une fois le calme revenu
local annonce
function Opus.AnnoncerMetiers ()
	if annonce then annonce:Cancel() end
	annonce = C_Timer.NewTimer(20, function () annonce = nil Publier() end)
end

Opus.recepteurs.T = function (_, champs, expediteur)
	local nom, classe, liste = champs[2], champs[3], champs[4]
	-- on n'annonce que son propre personnage
	if not nom or nom == "" or not liste or not Opus.EstMembre(nom, expediteur) then return end
	local base = Base()
	local f = base[nom]
	-- un personnage lu sur ce compte fait foi : l'annonce d'un autre client ne le remplace pas
	if f and not f.distant then return end
	f = f or { distant = true, metiers = {} }
	f.classe, f.recu = classe ~= "" and classe or f.classe, time()
	local vus, n = {}, 0
	for l, niveau, max, principal, recettes, lu in liste:gmatch("(%d+):(%d+):(%d+):(%d):(%d+):(%d+)") do
		local ligne = tonumber(l)
		if n < 8 then
			n = n + 1
			local m = f.metiers[ligne] or {}
			m.nom, m.niveau, m.max, m.principal = Opus.NomMetier(ligne), tonumber(niveau), tonumber(max), principal == "1"
			m.n, m.lu = tonumber(recettes), tonumber(lu) > 0 and tonumber(lu) or nil
			f.metiers[ligne] = m
			vus[ligne] = true
		end
	end
	if n == 0 then return end
	for ligne in pairs(f.metiers) do if not vus[ligne] then f.metiers[ligne] = nil end end
	base[nom] = f
	if Opus.Rafraichir then Opus.Rafraichir() end
end

-- Mes recettes d'un métier, en autant de messages qu'il faut.
local envoyees = {}                 -- [ligne] = GetTime() du dernier envoi : pas deux fois dans la minute
local function EnvoyerRecettes (ligne)
	local nom = Opus.MonNom()
	local f = Base()[nom]
	local m = f and not f.distant and f.metiers[ligne]
	if not m or not m.lu or not Opus.PartageMetiers() then return end
	if envoyees[ligne] and GetTime() - envoyees[ligne] < 60 then return end
	envoyees[ligne] = GetTime()
	local morceaux, courant, long = {}, {}, 0
	-- la place d'un message, moins l'en-tête (nom, métier, date, k sur n)
	local place = Opus.MAX_MSG - (#nom + 40)
	for _, r in ipairs(m.recettes or {}) do
		local e = Base36(r[1]) .. "." .. Base36(r[3] or 0)
		if long + #e + 1 > place then
			morceaux[#morceaux + 1] = table.concat(courant, Opus.RS)
			courant, long = {}, 0
		end
		courant[#courant + 1] = e
		long = long + #e + 1
	end
	if #courant > 0 or #morceaux == 0 then morceaux[#morceaux + 1] = table.concat(courant, Opus.RS) end
	for k, corps in ipairs(morceaux) do
		Opus.Envoyer(table.concat({ "t", nom, ligne, m.lu, k, #morceaux }, Opus.FS) .. (corps ~= "" and (Opus.RS .. corps) or ""))
	end
end

local recues = {}                   -- [nom|ligne|lu] = { n, [k] = { recettes } } : une réponse en cours d'arrivée
local demandees = {}                -- [nom|ligne] = GetTime() de ma dernière demande

-- Demande les recettes d'un métier à son artisan, s'il est en ligne et qu'on ne vient pas de le faire.
-- Rend "demande" (partie), "attente" (déjà demandée il y a peu), "absent" (hors ligne), ou nil (rien à demander).
function Opus.DemanderRecettes (nom, ligne)
	local f = Base()[nom]
	local m = f and f.distant and f.metiers[ligne]
	if not m or not m.lu or (m.recettes and m.recettesLu == m.lu) then return nil end
	local membre = Opus.TrouverMembre(nom)
	if not membre or not membre.enLigne then return "absent" end
	local cle = nom .. "|" .. ligne
	if demandees[cle] and GetTime() - demandees[cle] < 90 then return "attente" end
	demandees[cle] = GetTime()
	Opus.Envoyer(table.concat({ "t", "?", nom, ligne }, Opus.FS))
	return "demande"
end

Opus.recepteurs.t = function (enregistrements, champs, expediteur)
	if champs[2] == "?" then
		-- une demande : pour moi seulement
		if champs[3] == Opus.MonNom() and tonumber(champs[4]) then EnvoyerRecettes(tonumber(champs[4])) end
		return
	end
	local nom, ligne, lu, k, n = champs[2], tonumber(champs[3]), tonumber(champs[4]), tonumber(champs[5]), tonumber(champs[6])
	if not nom or not ligne or not lu or not k or not n or n < 1 or n > 60 or k < 1 or k > n then return end
	if not Opus.EstMembre(nom, expediteur) then return end
	local f = Base()[nom]
	local m = f and f.distant and f.metiers[ligne]
	-- un métier qu'il n'a pas annoncé, ou des recettes plus vieilles que celles qu'on a : on laisse
	if not m or (m.recettesLu and m.recettesLu >= lu) then return end
	local cle = nom .. "|" .. ligne .. "|" .. lu
	local r = recues[cle] or { n = n }
	recues[cle] = r
	local morceau = {}
	for i = 2, #enregistrements do
		local id, objet = enregistrements[i]:match("^(%w+)%.(%w+)$")
		id, objet = id and tonumber(id, 36), objet and tonumber(objet, 36)
		if id and id > 0 and #morceau < 60 then morceau[#morceau + 1] = { id, false, objet and objet > 0 and objet or false } end
	end
	r[k] = morceau
	for i = 1, r.n do if not r[i] then return end end
	-- tous les morceaux sont là
	local recettes = {}
	for i = 1, r.n do for _, x in ipairs(r[i]) do recettes[#recettes + 1] = x end end
	recues[cle] = nil
	m.recettes, m.recettesLu, m.n = recettes, lu, #recettes
	if not m.lu or m.lu < lu then m.lu = lu end
	if Opus.Rafraichir then Opus.Rafraichir() end
end

-- Le relevé du site, apporté par le client opus-bridge (OpusBridgeFeed.metiers) : tous les artisans de la guilde, hors
-- ligne compris, avec leurs recettes. persos = { [nom] = { c = classe, v = date du relevé, m = { ["ligne"] = { n =
-- niveau, x = max, p = principal, k = nombre de recettes, lu = date de lecture, r = "id.objet id.objet" (base 36) } } } }
-- Il complète ce qu'on a reçu en jeu : le plus récent l'emporte, métier par métier ; nos personnages ne sont pas touchés.
local function LireFlux ()
	local flux = type(OpusBridgeFeed) == "table" and OpusBridgeFeed.metiers
	local persos = type(flux) == "table" and flux.persos
	if type(persos) ~= "table" then return end
	local base = Base()
	for nom, p in pairs(persos) do
		local f = base[nom]
		if type(p) == "table" and type(p.m) == "table" and not (f and not f.distant) then
			local v = tonumber(p.v) or 0
			local plusRecent = not f or v > (f.recu or 0)
			f = f or { distant = true, metiers = {} }
			if plusRecent then f.classe, f.recu = (p.c ~= "" and p.c) or f.classe, v end
			local vus = {}
			for l, x in pairs(p.m) do
				local ligne = tonumber(l)
				if ligne and type(x) == "table" then
					vus[ligne] = true
					local m = f.metiers[ligne]
					if not m or plusRecent then
						m = m or {}
						m.nom, m.niveau, m.max, m.principal = Opus.NomMetier(ligne), tonumber(x.n) or 0, tonumber(x.x) or 0, x.p == true
						m.n = m.recettes and m.n or tonumber(x.k) or 0
						f.metiers[ligne] = m
					end
					local lu = tonumber(x.lu)
					if lu and (m.recettesLu or 0) < lu then
						local recettes = {}
						for i, o in (type(x.r) == "string" and x.r or ""):gmatch("(%w+)%.(%w+)") do
							local id, objet = tonumber(i, 36), tonumber(o, 36)
							if id and id > 0 then recettes[#recettes + 1] = { id, false, objet and objet > 0 and objet or false } end
						end
						m.recettes, m.recettesLu, m.n = recettes, lu, #recettes
						if not m.lu or m.lu < lu then m.lu = lu end
					end
				end
			end
			if plusRecent then
				for ligne in pairs(f.metiers) do if not vus[ligne] then f.metiers[ligne] = nil end end
			end
			base[nom] = f
		end
	end
	if Opus.Rafraichir then Opus.Rafraichir() end
end

local annonceFaite = false
Opus.Ecoute("PLAYER_ENTERING_WORLD", function ()
	if annonceFaite then return end
	annonceFaite = true
	LireFlux()
	C_Timer.After(50, Publier)
end)

Opus.Commande("metiers", "metiers [partage oui|non]", "les métiers et recettes lus sur tes personnages (onglet Métiers) ; partage : les annoncer ou non à la guilde", function (reste)
	local choix = (reste or ""):lower():match("^partage%s*(%a*)")
	if choix then
		if choix == "oui" or choix == "non" then Opus.db.partageMetiers = choix == "oui" end
		Opus.Msg("métiers : " .. (Opus.PartageMetiers() and "annoncés à la guilde, recettes envoyées à qui les demande." or "gardés pour toi, rien n'est envoyé à la guilde.")
			.. Opus.Gris(" (/opus metiers partage oui ou non)"))
		if choix == "oui" then Publier() end
		return
	end
	LireMetiers()
	local noms = Opus.ArtisansConnus()
	if #noms == 0 then Opus.Msg("aucun métier lu pour l'instant.") return end
	for _, nom in ipairs(noms) do
		local t = {}
		for _, m in ipairs((Opus.MetiersDe(nom))) do
			t[#t + 1] = ("%s %d/%d%s"):format(m.nom, m.niveau, m.max, m.lu and (" (" .. #m.recettes .. " recettes)") or "")
		end
		Opus.Msg(Opus.Normal(nom) .. " : " .. table.concat(t, ", "))
	end
	Opus.Msg(Opus.Gris("Les recettes d'un métier sont lues quand tu ouvres sa fenêtre."))
end)
