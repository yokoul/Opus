-- Temoins.lua : ce que l'addon voit en jeu pour les hauts faits de la guilde. Pour l'instant, les boss de donjon tués :
-- à chaque boss tombé dans un donjon à cinq, l'addon note le donjon, le boss, l'heure et les membres de la guilde présents
-- dans le groupe (personne d'autre). Le client opus-bridge envoie ces relevés au site (OpusDB.temoins), qui en tire les
-- sorties de chaque joueur et accorde les hauts faits des officiers (« 25 sorties aux Mortemines »). Un seul témoin par
-- groupe suffit : le site ne compte qu'une fois un boss relevé par plusieurs addons.
-- Les boss rares ou optionnels (qui ne lancent pas toujours de rencontre) sont reconnus à leur mort, par leur numéro
-- de PNJ (liste tirée du journal ForeverDungeonJournal) : relevés de la même façon, avec n = le PNJ au lieu de e.
-- Les phrases secrètes du canal de guilde : le site donne des empreintes de phrases (jamais les phrases), l'addon les
-- cherche dans chaque message de la guilde et ne note que « tel membre a écrit l'empreinte X » (OpusDB.temoins.phrases).
-- Rien n'est gardé du chat ni d'autre chose : seulement ces boss et ces empreintes.
local _, Opus = ...

local MAX = 1500                 -- relevés gardés, au plus
local DUREE = 180 * 86400        -- et pas plus vieux que ça (le site les a reçus depuis longtemps)

local function Propre (v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Releves ()
	local db = Opus.db
	if not db then return nil end
	db.temoins = type(db.temoins) == "table" and db.temoins or {}
	db.temoins.donjons = type(db.temoins.donjons) == "table" and db.temoins.donjons or {}
	return db.temoins.donjons
end

-- les membres de la guilde dans le groupe, nous compris, sous leur nom du roster
local function Presents ()
	local noms, vus = {}, {}
	local function Ajouter (n)
		local m = n and Opus.TrouverMembre(n)
		if m and not vus[m.nom] then vus[m.nom] = true noms[#noms + 1] = m.nom end
	end
	Ajouter(Opus.MonNom())
	for i = 1, 4 do
		local u = "party" .. i
		if UnitExists(u) then Ajouter(Propre(GetUnitName(u, true))) end
	end
	return noms
end

-- garder la liste courte : les plus vieux d'abord dehors
local function Elaguer (liste)
	local limite, garde = time() - DUREE, {}
	for _, k in ipairs(liste) do if (k.t or 0) >= limite then garde[#garde + 1] = k end end
	while #garde > MAX do table.remove(garde, 1) end
	return garde
end

-- les boss rares ou optionnels des donjons, par numéro de PNJ
local RARES = { [12902]=true, [269104]=true, [269111]=true, [250034]=true, [269151]=true, [247412]=true, [16059]=true, [8923]=true, [8929]=true, [247032]=true, [16097]=true, [11467]=true, [14506]=true, [6228]=true, [262716]=true, [9219]=true, [9218]=true, [9217]=true, [16080]=true, [10376]=true, [10584]=true, [9596]=true, [10263]=true, [9718]=true, [12237]=true, [7356]=true, [7354]=true, [4425]=true, [4842]=true, [6490]=true, [6488]=true, [6489]=true, [14516]=true, [16118]=true, [3872]=true, [261993]=true, [10393]=true, [10558]=true, [11058]=true, [11032]=true, [11143]=true, [11120]=true, [16101]=true, [10809]=true, [11121]=true, [8443]=true, [3586]=true, [264177]=true, [264172]=true, [260468]=true, [1720]=true, [10509]=true, [16042]=true, [5912]=true, [10082]=true, [10080]=true, [10081]=true }

-- noter un boss tombé (champ : "e" pour une rencontre, "n" pour un PNJ), dans un donjon à cinq seulement
local function Noter (champ, id, boss)
	local nom, genre, _, _, _, _, _, instance = GetInstanceInfo()
	nom, genre, instance = Propre(nom), Propre(genre), Propre(instance)
	if genre ~= "party" or not tonumber(instance) then return end
	local liste = Releves()
	if not liste then return end
	local g = Presents()
	if #g == 0 then return end
	-- (un même boss signalé deux fois par le jeu : une seule fois)
	for i = #liste, math.max(1, #liste - 9), -1 do
		local k = liste[i]
		if k[champ] == id and k.i == tonumber(instance) and time() - (k.t or 0) < 300 then return end
	end
	local k = { i = tonumber(instance), d = tostring(nom or ""), b = tostring(boss or ""), t = time(), g = g }
	k[champ] = id
	liste[#liste + 1] = k
	Opus.db.temoins.donjons = Elaguer(liste)
end

Opus.Ecoute("ENCOUNTER_END", function (rencontre, boss, _, _, reussi)
	rencontre, boss, reussi = Propre(rencontre), Propre(boss), Propre(reussi)
	if reussi ~= 1 or not tonumber(rencontre) then return end
	Noter("e", tonumber(rencontre), boss)
end)

-- le PNJ d'un GUID de créature (« Creature-0-…-<pnj>-<apparition> »)
local function Pnj (guid)
	guid = Propre(guid)
	if type(guid) ~= "string" then return nil end
	local genre, _, _, _, _, pnj = strsplit("-", guid)
	if genre ~= "Creature" and genre ~= "Vehicle" then return nil end
	return tonumber(pnj)
end

-- son nom, si on le voit encore (cible, focalisation, survol, barres de vie)
local function NomDe (guid)
	local function Voir (u)
		if UnitExists(u) and Propre(UnitGUID(u)) == guid then return Propre(UnitName(u)) end
	end
	local n = Voir("target") or Voir("focus") or Voir("mouseover")
	for i = 1, 40 do
		if n then break end
		n = Voir("nameplate" .. i)
	end
	return n
end

local function Mort (guid)
	local pnj = Pnj(guid)
	if pnj and RARES[pnj] then Noter("n", pnj, NomDe(guid)) end
end
-- Forever donne la mort d'une créature à part (UNIT_DIED) ; PARTY_KILL quand c'est le groupe qui l'a tuée
Opus.Ecoute("UNIT_DIED", function (guid) Mort(guid) end)
Opus.Ecoute("PARTY_KILL", function (_, guid) Mort(guid) end)

-- ---------------------------------------------------------------- Phrases secrètes

-- le même nettoyage que le site (src/hautsfaits/phrases.ts) : minuscules sans accents, des mots séparés d'une espace
local ACCENTS = {
	{"à","a"},{"â","a"},{"ä","a"},{"á","a"},{"ã","a"},{"å","a"},{"À","a"},{"Â","a"},{"Ä","a"},{"Á","a"},
	{"é","e"},{"è","e"},{"ê","e"},{"ë","e"},{"É","e"},{"È","e"},{"Ê","e"},{"Ë","e"},
	{"î","i"},{"ï","i"},{"í","i"},{"ì","i"},{"Î","i"},{"Ï","i"},
	{"ô","o"},{"ö","o"},{"ó","o"},{"ò","o"},{"õ","o"},{"Ô","o"},{"Ö","o"},
	{"ù","u"},{"û","u"},{"ü","u"},{"ú","u"},{"Ù","u"},{"Û","u"},{"Ü","u"},
	{"ç","c"},{"Ç","c"},{"ñ","n"},{"Ñ","n"},{"ÿ","y"},
	{"œ","oe"},{"Œ","oe"},{"æ","ae"},{"Æ","ae"},{"ß","ss"},
}
local function Normaliser (texte)
	local s = texte
	for _, a in ipairs(ACCENTS) do s = s:gsub(a[1], a[2]) end
	s = s:lower():gsub("[^a-z0-9]+", " ")
	return (s:gsub("^ +", ""):gsub(" +$", ""))
end

-- l'empreinte de mots déjà nettoyés : « <nombre de mots>:<h1>:<h2> », le même calcul que le site
local function Empreinte (mots, n)
	local h1, h2, s = 5381, 7, "opus:" .. mots
	for i = 1, #s do
		local o = s:byte(i)
		h1 = (h1 * 33 + o) % 4294967296
		h2 = (h2 * 131 + o) % 4294967296
	end
	return n .. ":" .. tostring(h1) .. ":" .. tostring(h2)
end
Opus.EmpreintePhrase = function (texte)
	local n = Normaliser(texte)
	local mots = 0
	for _ in n:gmatch("%S+") do mots = mots + 1 end
	return Empreinte(n, mots)
end

-- les empreintes cherchées (le flux du bridge), et leurs longueurs en mots ; relues quand le flux change
local cherchees, longueurs, vu
local function Cherchees ()
	local f = type(OpusBridgeFeed) == "table" and type(OpusBridgeFeed.hautsfaits) == "table" and OpusBridgeFeed.hautsfaits.mots or nil
	if f ~= vu or not cherchees then
		vu, cherchees, longueurs = f, {}, {}
		local l = {}
		for _, h in ipairs(type(f) == "table" and f or {}) do
			local n = type(h) == "string" and tonumber(h:match("^(%d+):"))
			if n and n >= 1 and n <= 6 then cherchees[h] = true l[n] = true end
		end
		for n in pairs(l) do longueurs[#longueurs + 1] = n end
	end
	return cherchees, longueurs
end

local function Phrases ()
	local db = Opus.db
	if not db then return nil end
	db.temoins = type(db.temoins) == "table" and db.temoins or {}
	db.temoins.phrases = type(db.temoins.phrases) == "table" and db.temoins.phrases or {}
	return db.temoins.phrases
end

Opus.Ecoute("CHAT_MSG_GUILD", function (texte, auteur)
	texte, auteur = Propre(texte), Propre(auteur)
	if type(texte) ~= "string" or type(auteur) ~= "string" then return end
	local h, l = Cherchees()
	if #l == 0 then return end
	local m = Opus.TrouverMembre(auteur)
	if not m then return end
	local mots = {}
	for w in Normaliser(texte):gmatch("%S+") do mots[#mots + 1] = w end
	for _, n in ipairs(l) do
		for i = 1, #mots - n + 1 do
			local e = Empreinte(table.concat(mots, " ", i, i + n - 1), n)
			if h[e] then
				-- c'est moi qui l'écris : le haut fait aussitôt, en attente du site (HautsFaits.lua)
				if Opus.PhraseEcrite and m.nom == Opus.MonNom() then Opus.PhraseEcrite(e) end
				local liste = Phrases()
				if not liste then return end
				local deja = false
				for _, k in ipairs(liste) do if k.h == e and k.q == m.nom then deja = true break end end
				if not deja then
					liste[#liste + 1] = { h = e, q = m.nom, t = time() }
					while #liste > 300 do table.remove(liste, 1) end
				end
			end
		end
	end
end)

-- ---------------------------------------------------------------- Noms des objets

-- Le site (tables de That's My BIS) n'a les objets des raids qu'en anglais ; le jeu, lui, les connaît dans la langue du
-- client. L'addon demande au jeu le nom des objets des raids ouverts (le flux du bridge en donne la liste) et le note
-- (OpusDB.temoins.noms), pour que le site les montre en français à qui le veut.
local function NomObjet (id)
	local n
	if C_Item and C_Item.GetItemNameByID then n = Propre(C_Item.GetItemNameByID(id)) end
	if not n and GetItemInfo then n = Propre((GetItemInfo(id))) end
	return type(n) == "string" and n ~= "" and n or nil
end

local attendus, prevu = {}, false
local function RelireNoms ()
	prevu = false
	local f = type(OpusBridgeFeed) == "table" and type(OpusBridgeFeed.raids) == "table" and OpusBridgeFeed.raids.objets or nil
	local db = Opus.db
	if type(f) ~= "table" or not db or not GetLocale then return end
	db.temoins = type(db.temoins) == "table" and db.temoins or {}
	local l = GetLocale()
	local avant = type(db.temoins.noms) == "table" and db.temoins.noms.l == l and db.temoins.noms.o or {}
	local connus, change = {}, false
	for _, e in ipairs(avant) do if type(e) == "table" and e.i and e.n then connus[e.i] = e.n end end
	for _, id in ipairs(f) do
		id = tonumber(id)
		if id then
			local n = NomObjet(id)
			if n then
				if connus[id] ~= n then connus[id] = n change = true end
				attendus[id] = nil
			elseif not connus[id] then
				attendus[id] = true
				if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
			end
		end
	end
	if not change and type(db.temoins.noms) == "table" and db.temoins.noms.l == l then return end
	local o = {}
	for i, n in pairs(connus) do o[#o + 1] = { i = i, n = n } end
	table.sort(o, function (a, b) return a.i < b.i end)
	db.temoins.noms = { l = l, o = o }
end
local function Prevoir (delai)
	if prevu or not C_Timer then return end
	prevu = true
	C_Timer.After(delai, RelireNoms)
end
Opus.Ecoute("PLAYER_ENTERING_WORLD", function () Prevoir(30) end)
-- un nom arrivé du serveur : on relit, une fois que les réponses du lot sont arrivées
Opus.Ecoute("GET_ITEM_INFO_RECEIVED", function (id)
	if attendus[tonumber(Propre(id)) or 0] then Prevoir(3) end
end)
Opus.RelireNomsObjets = RelireNoms

-- ce qui a été relevé, pour vérifier en jeu
Opus.Commande("donjons", "donjons", "les boss de donjon relevés pour les hauts faits de la guilde", function ()
	local liste = Releves() or {}
	if #liste == 0 then
		Opus.Msg("aucun boss de donjon relevé pour l'instant : ils le sont dans un donjon à cinq, à chaque boss tué (rares compris).")
		return
	end
	Opus.Msg(("%d boss de donjon relevé(s) ; les derniers :"):format(#liste))
	for i = math.max(1, #liste - 4), #liste do
		local k = liste[i]
		local qui = k.b ~= "" and k.b or ("PNJ " .. tostring(k.n or k.e))
		DEFAULT_CHAT_FRAME:AddMessage(("  %s · %s, %s (%s)"):format(date("%d/%m %H:%M", k.t), k.d ~= "" and k.d or ("instance " .. k.i), qui, table.concat(k.g, ", ")))
	end
	Opus.Msg("le client opus-bridge les envoie au site, qui compte les sorties de chacun.")
end)
