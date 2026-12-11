-- HautsFaits.lua : les hauts faits de la guilde. Ils sont créés et accordés par les officiers sur le site ; le client
-- opus-bridge les apporte dans le flux (OpusBridgeFeed.hautsfaits) : le catalogue (un haut fait secret que l'on n'a pas
-- y arrive masqué) et, pour chaque joueur, ses persos et ses obtenus. Un haut fait appartient au joueur : tous ses
-- persos le portent. L'addon ne fait que les montrer, et prévient quand un nouveau nous arrive.
local _, Opus = ...

local ICONES = "Interface\\Icons\\"
local catalogue, parId, parPerso, lu = {}, {}, {}, nil

local function Cle (nom) return (tostring(nom or ""):match("^[^-]+") or ""):lower() end

-- relit le bloc du flux quand il change (le flux est remplacé en entier à chaque relevé)
local function Lire ()
	local bloc = type(OpusBridgeFeed) == "table" and OpusBridgeFeed.hautsfaits
	if bloc == lu then return end
	lu = bloc
	catalogue, parId, parPerso = {}, {}, {}
	if type(bloc) ~= "table" then return end
	for _, h in ipairs(type(bloc.catalogue) == "table" and bloc.catalogue or {}) do
		local id = tonumber(h.id)
		if id and type(h.titre) == "string" then
			local hf = { id = id, titre = h.titre, desc = type(h.desc) == "string" and h.desc or "", icone = ICONES .. (h.icone or "inv_misc_questionmark"),
				points = tonumber(h.points) or 0, cat = type(h.cat) == "string" and h.cat or "", sous = type(h.sous) == "string" and h.sous or nil, secret = h.secret == true, porteurs = {} }
			catalogue[#catalogue + 1] = hf
			parId[id] = hf
		end
	end
	for _, j in ipairs(type(bloc.joueurs) == "table" and bloc.joueurs or {}) do
		local joueur = { persos = {}, obtenus = {}, points = 0 }
		for _, n in ipairs(type(j.persos) == "table" and j.persos or {}) do joueur.persos[#joueur.persos + 1] = n end
		for _, o in ipairs(type(j.obtenus) == "table" and j.obtenus or {}) do
			local hf = parId[tonumber(o.id)]
			if hf then
				joueur.obtenus[#joueur.obtenus + 1] = { hf = hf, le = tonumber(o.le), note = o.note }
				joueur.points = joueur.points + hf.points
				hf.porteurs[#hf.porteurs + 1] = joueur
			end
		end
		for _, n in ipairs(joueur.persos) do parPerso[Cle(n)] = joueur end
	end
end

-- le catalogue, dans l'ordre du site (par catégorie)
function Opus.HautsFaits ()
	Lire()
	return catalogue
end

-- le joueur d'un perso, tel que le site le connaît : par le nom du perso, sinon par un autre perso du même joueur
-- (Discord ou même compte, Lien.lua) ; nil si le site ne lui connaît aucun haut fait
function Opus.JoueurHautsFaits (nom)
	Lire()
	local j = parPerso[Cle(nom)]
	if j or not Opus.PersosDuJoueur then return j end
	for _, p in ipairs(Opus.PersosDuJoueur(nom)) do
		j = parPerso[Cle(p.nom)]
		if j then return j end
	end
	return nil
end

-- les obtenus d'un perso (ceux de son joueur), du plus récent au plus ancien, et ses points
function Opus.HautsFaitsDe (nom)
	local j = Opus.JoueurHautsFaits(nom)
	if not j then return {}, 0 end
	local liste = {}
	for _, o in ipairs(j.obtenus) do liste[#liste + 1] = o end
	table.sort(liste, function (a, b) return (a.le or 0) > (b.le or 0) end)
	return liste, j.points
end

-- le nom à montrer pour un joueur : son premier perso présent dans la guilde, sinon le premier connu du site
function Opus.NomJoueurHautsFaits (j)
	for _, n in ipairs(j.persos) do
		local m = Opus.TrouverMembre(n)
		if m then return m.nom, m end
	end
	return j.persos[1] or "?", nil
end

-- une petite rangée d'icônes pour un texte (la fiche d'un membre)
function Opus.IconesHautsFaits (obtenus, max)
	local t = {}
	for i = 1, math.min(#obtenus, max or 12) do t[#t + 1] = "|T" .. obtenus[i].hf.icone .. ":16:16|t" end
	return table.concat(t, " ")
end

-- La bulle d'un haut fait : titre, description, points, et qui l'a.
function Opus.BulleHautFait (cadre, hf, obtenu)
	GameTooltip:SetOwner(cadre, "ANCHOR_RIGHT")
	GameTooltip:SetText(hf.titre, 1, 0.82, 0)
	if hf.desc ~= "" then GameTooltip:AddLine(hf.desc, 1, 1, 1, true) end
	GameTooltip:AddLine(hf.points .. " point" .. (hf.points > 1 and "s" or "") .. (hf.cat ~= "" and (" · " .. hf.cat) or ""), 0.6, 0.6, 0.6)
	if obtenu then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Obtenu le " .. (obtenu.le and date("%d/%m/%Y", obtenu.le) or "?") .. (obtenu.note and (" · " .. obtenu.note) or ""), 0.25, 1, 0.25, true)
	end
	if #hf.porteurs > 0 then
		local noms = {}
		for i, j in ipairs(hf.porteurs) do
			if i > 12 then noms[#noms + 1] = "…" break end
			local n, m = Opus.NomJoueurHautsFaits(j)
			noms[#noms + 1] = m and (Opus.Couleur(m.classe) .. n .. "|r") or n
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Obtenu par " .. #hf.porteurs .. " joueur" .. (#hf.porteurs > 1 and "s" or "") .. " : " .. table.concat(noms, ", "), 0.9, 0.9, 0.9, true)
	end
	GameTooltip:Show()
end

-- À la connexion : prévenir des hauts faits arrivés depuis la dernière fois (OpusDB.hautsFaitsVus, par joueur).
-- La première fois, on ne fait que les retenir : pas une avalanche de notifications pour ce qu'on avait déjà.
local function Prevenir ()
	local db = Opus.db
	if not db then return end
	local moi = Opus.MonNom()
	local obtenus = Opus.HautsFaitsDe(moi)
	local premiere = db.hautsFaitsVus == nil
	db.hautsFaitsVus = db.hautsFaitsVus or {}
	local nouveaux = {}
	for _, o in ipairs(obtenus) do
		if not db.hautsFaitsVus[o.hf.id] then
			db.hautsFaitsVus[o.hf.id] = true
			if not premiere then nouveaux[#nouveaux + 1] = o end
		end
	end
	if #nouveaux == 0 or not Opus.Notification then return end
	local ouvrir = function () if Opus.OuvrirHautsFaits then Opus.OuvrirHautsFaits() end end
	if #nouveaux <= 3 then
		for _, o in ipairs(nouveaux) do
			Opus.Notification("Haut fait de guilde", "|T" .. o.hf.icone .. ":16:16|t " .. o.hf.titre .. " (+" .. o.hf.points .. ")", ouvrir)
		end
	else
		Opus.Notification("Hauts faits de guilde", #nouveaux .. " nouveaux hauts faits pour toi.", ouvrir)
	end
end

local fait = false
Opus.Ecoute("PLAYER_ENTERING_WORLD", function ()
	if fait then return end
	fait = true
	-- après la liste de guilde (pour retrouver nos autres persos) et les premières notifications de la connexion
	C_Timer.After(20, Prevenir)
end)
