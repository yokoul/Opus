-- Metiers.lua : les métiers de nos personnages et leurs recettes, lus en silence
-- Forever n'a pas les fonctions de métier de Classic (GetNumSkillLines, GetTradeSkillInfo, GetCraft…) : il a celles du
-- jeu moderne, GetProfessions et C_TradeSkillUI (relevé du 05.12.2026, /opus diagmetiers).
-- Les métiers et leur niveau se lisent à la connexion, sans rien ouvrir. Les recettes ne se lisent qu'avec la fenêtre
-- du métier ouverte : à chaque ouverture, la liste des recettes apprises est relue, sans rien afficher.
-- Tout est gardé par personnage dans OpusDB.metiers : [personnage] = { classe, vu, metiers = { [ligne] = {
--   nom, niveau, max, principal, lu (date de lecture des recettes), recettes = { { id, nom, objet, composants }, … } } } }
-- ligne : l'identifiant du métier dans le jeu (171 alchimie, 333 enchantement…). objet : l'objet fabriqué, false pour un
-- enchantement. composants : « objet:quantité,objet:quantité ».
local _, Opus = ...

local function Base ()
	Opus.db.metiers = Opus.db.metiers or {}
	return Opus.db.metiers
end

local function Fiche ()
	local base, nom = Base(), Opus.MonNom()
	if not nom or nom == "" then return nil end
	base[nom] = base[nom] or { metiers = {} }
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
	local vus, lus = {}, 0
	local index = { GetProfessions() }
	-- les deux premiers sont les métiers principaux ; GetProfessions laisse des nil pour ceux qu'on n'a pas
	for k = 1, 6 do
		local i = index[k]
		if i then
			local ok, nom, _, niveau, max, _, _, ligne = pcall(GetProfessionInfo, i)
			if ok and nom and ligne then
				local m = f.metiers[ligne] or {}
				m.nom, m.niveau, m.max, m.principal = nom, niveau or 0, max or 0, k <= 2
				f.metiers[ligne] = m
				vus[ligne] = true
				lus = lus + 1
			end
		end
	end
	-- rien de lu : le jeu n'a pas encore répondu (à la connexion), on ne retire rien
	if lus == 0 then return end
	for ligne in pairs(f.metiers) do if not vus[ligne] then f.metiers[ligne] = nil end end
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
	local recettes = {}
	for _, id in ipairs(ids) do
		local ok3, info = pcall(T.GetRecipeInfo, id)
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
	m.recettes, m.lu = recettes, time()
	f.metiers[ligne] = m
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

-- Les personnages dont on connaît les métiers, celui qui est connecté d'abord, puis par nom.
function Opus.ArtisansConnus ()
	local moi, noms = Opus.MonNom(), {}
	for nom, f in pairs(Base()) do
		if next(f.metiers or {}) then noms[#noms + 1] = nom end
	end
	table.sort(noms, function (a, b)
		if (a == moi) ~= (b == moi) then return a == moi end
		return a < b
	end)
	return noms
end

-- Les métiers d'un personnage : les principaux d'abord, puis par nom. { ligne, nom, niveau, max, principal, lu, recettes }
function Opus.MetiersDe (nom)
	local f = Base()[nom]
	local liste = {}
	for ligne, m in pairs(f and f.metiers or {}) do
		liste[#liste + 1] = { ligne = ligne, nom = m.nom or "?", niveau = m.niveau or 0, max = m.max or 0, principal = m.principal,
			lu = m.lu, recettes = m.recettes or {} }
	end
	table.sort(liste, function (a, b)
		if (a.principal and true or false) ~= (b.principal and true or false) then return a.principal and true or false end
		return a.nom < b.nom
	end)
	return liste, f and f.classe
end

-- Les composants d'une recette : { { objet, quantité }, … }
function Opus.ComposantsDe (recette)
	local t = {}
	for objet, n in (recette[4] or ""):gmatch("(%d+):(%d+)") do t[#t + 1] = { tonumber(objet), tonumber(n) } end
	return t
end

Opus.Commande("metiers", "metiers", "les métiers et recettes lus sur tes personnages (onglet Métiers)", function ()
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
