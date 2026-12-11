-- Temoins.lua : ce que l'addon voit en jeu pour les hauts faits de la guilde. Pour l'instant, les boss de donjon tués :
-- à chaque boss tombé dans un donjon à cinq, l'addon note le donjon, le boss, l'heure et les membres de la guilde présents
-- dans le groupe (personne d'autre). Le client opus-bridge envoie ces relevés au site (OpusDB.temoins), qui en tire les
-- sorties de chaque joueur et accorde les hauts faits des officiers (« 25 sorties aux Mortemines »). Un seul témoin par
-- groupe suffit : le site ne compte qu'une fois un boss relevé par plusieurs addons.
-- Rien n'est gardé du chat ni d'autre chose : seulement ces boss.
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

Opus.Ecoute("ENCOUNTER_END", function (rencontre, boss, _, _, reussi)
	rencontre, boss, reussi = Propre(rencontre), Propre(boss), Propre(reussi)
	if reussi ~= 1 or not tonumber(rencontre) then return end
	local nom, genre, _, _, _, _, _, instance = GetInstanceInfo()
	nom, genre, instance = Propre(nom), Propre(genre), Propre(instance)
	if genre ~= "party" or not tonumber(instance) then return end
	local liste = Releves()
	if not liste then return end
	local g = Presents()
	if #g == 0 then return end
	-- (un même boss signalé deux fois de suite par le jeu : une seule fois)
	local dernier = liste[#liste]
	if dernier and dernier.e == rencontre and dernier.i == instance and time() - (dernier.t or 0) < 300 then return end
	liste[#liste + 1] = { i = tonumber(instance), d = tostring(nom or ""), e = tonumber(rencontre), b = tostring(boss or ""), t = time(), g = g }
	Opus.db.temoins.donjons = Elaguer(liste)
end)

-- ce qui a été relevé, pour vérifier en jeu
Opus.Commande("donjons", "donjons", "les boss de donjon relevés pour les hauts faits de la guilde", function ()
	local liste = Releves() or {}
	if #liste == 0 then
		Opus.Msg("aucun boss de donjon relevé pour l'instant : ils le sont dans un donjon à cinq, à chaque boss tué.")
		return
	end
	Opus.Msg(("%d boss de donjon relevé(s) ; les derniers :"):format(#liste))
	for i = math.max(1, #liste - 4), #liste do
		local k = liste[i]
		DEFAULT_CHAT_FRAME:AddMessage(("  %s · %s, %s (%s)"):format(date("%d/%m %H:%M", k.t), k.d ~= "" and k.d or ("instance " .. k.i), k.b, table.concat(k.g, ", ")))
	end
	Opus.Msg("le client opus-bridge les envoie au site, qui compte les sorties de chacun.")
end)
