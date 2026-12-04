-- RaidVote.lua : chez chaque joueur, les annonces reçues du maître du butin (Raid.annonces) et leur état
-- Un candidat à l'objet peut objecter, pas voter. Le volet (Volet.lua) les montre et porte les boutons ; le canal raid
-- (« !objection »…) reste possible : le maître du butin compte une voix par joueur.
local _, Opus = ...
local Raid = Opus.Raid

Raid.annonces = {}                  -- reçues, dans l'ordre : { ml, n, id, lien, propose, etat, fin, candidat, monVote… }

local function Trouver (ml, n)
	for _, a in ipairs(Raid.annonces) do if a.ml == ml and a.n == n then return a end end
end

-- Un tour dont la fin est passée depuis un moment sans que son résultat arrive (maître du butin déconnecté ou changé,
-- message perdu pendant un écran de chargement) : l'annonce s'en va, au lieu de rester à « 0:00 » jusqu'au /reload.
local PERDUE = 90
function Raid.PurgerAnnonces ()
	local maintenant = GetTime()
	for k = #Raid.annonces, 1, -1 do
		local a = Raid.annonces[k]
		local tourne = a.etat == "delai" or a.etat == "vote" or a.etat == "sk"
		if not a.finie and tourne and a.fin and maintenant - a.fin > PERDUE then table.remove(Raid.annonces, k) end
	end
end
-- les annonces d'un maître du butin (ou toutes) s'oublient : soirée fermée, groupe quitté
function Raid.OublierAnnonces (ml)
	for k = #Raid.annonces, 1, -1 do
		if not ml or Raid.annonces[k].ml == ml then table.remove(Raid.annonces, k) end
	end
	Raid.RafraichirVote()
end

-- l'affichage est celui du volet (Volet.lua), qui remplace cette fonction à son chargement
function Raid.RafraichirVote () end

-- un message du maître du butin (Comm.lua)
function Raid.RecevoirAnnonce (ml, c)
	local genre, n = c[1], tonumber(c[2])
	-- le calcul de l'annonce n (« nom=score=rang », du meilleur au moins bon), pour la ligne dépliée du volet
	if genre == "C" then
		local a = Trouver(ml, tonumber(c[3]) or -1)
		if not a then return end
		local p1, p2, p3, p4 = (c[4] or ""):match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
		if not p1 then return end
		a.poids = { perso = tonumber(p1), perdues = tonumber(p2), dernier = tonumber(p3), gain = tonumber(p4) }
		a.scores = {}
		for _, brut in ipairs(Raid.Liste(c[5])) do
			local nom, score, rang, t1, t2, t3, t4, role = brut:match("^(.-)=([%d%.]+)=(%d+)=(%d+)%.(%d+)%.(%d+)%.(%d+)=(.*)$")
			if nom then
				a.scores[#a.scores + 1] = { nom = nom, score = tonumber(score), rang = tonumber(rang), role = role,
					termes = { perso = t1 / 100, perdues = t2 / 100, dernier = t3 / 100, gain = t4 / 100 } }
			end
		end
		if Raid.RafraichirVote then Raid.RafraichirVote() end
		return
	end
	if not n then return end
	if genre == "S" then
		local id, secondes = tonumber(c[3]), tonumber(c[4])
		if not id or not secondes then return end
		local a = Trouver(ml, n)
		if not a then
			a = { ml = ml, n = n, id = id, lien = Raid.LienDe(id), propose = "" }
			Raid.annonces[#Raid.annonces + 1] = a
		end
		a.etat, a.fin, a.duree = "sk", GetTime() + secondes, secondes
		if c[5] and c[5]:find("^item:") then a.chaine = c[5] end
	elseif genre == "A" then
		local id, secondes = tonumber(c[3]), tonumber(c[5])
		if not id or not secondes or Trouver(ml, n) then return end
		local moi, candidat = Raid.MonNom(), false
		for _, nom in ipairs(Raid.Liste(c[6])) do if nom == moi then candidat = true end end
		Raid.annonces[#Raid.annonces + 1] = { ml = ml, n = n, id = id, lien = Raid.LienDe(id), propose = c[4] or "?", etat = "delai", fin = GetTime() + secondes, duree = secondes, candidat = candidat,
			candidats = Raid.Liste(c[6]), chaine = (c[7] and c[7]:find("^item:")) and c[7] or nil }
		-- leur équipement, pour comparer au moment du vote ; le mien, je le dis moi-même
		Raid.Prioriser(Raid.Liste(c[6]))
		if candidat and Raid.DireEquipement then Raid.DireEquipement(id) end
	else
		local a = Trouver(ml, n)
		-- un résultat d'une annonce qu'on n'a pas vue : donné directement par le maître du butin (en direct), ou repris
		-- après un rechargement (déjà ancien, sans banderole)
		if not a and genre == "R" and tonumber(c[5]) then
			a = { ml = ml, n = n, id = tonumber(c[5]), lien = Raid.LienDe(tonumber(c[5])), propose = "", resync = c[6] ~= "1" }
			Raid.annonces[#Raid.annonces + 1] = a
		end
		if not a then return end
		if genre == "V" then
			a.etat, a.fin, a.auteur, a.duree = "vote", GetTime() + (tonumber(c[3]) or 0), c[6], tonumber(c[3])
			a.choix = Raid.Liste(c[7])
			a.motif = (c[8] and c[8] ~= "") and c[8] or nil
		elseif genre == "K" then
			a.declares = Raid.Liste(c[3])
		elseif genre == "R" then
			-- le même résultat, redit après le rechargement de quelqu'un : rien de neuf, pas de banderole
			if a.finie and a.etat == (c[3] or "") and a.attributaire == (c[4] or "") then return end
			a.avant = a.etat            -- d'où vient le résultat : délai sans objection, vote, Suicide King
			if c[7] == "d" then a.avant = "trancher" end     -- ou décidé par les officiers, même en plein vote
			a.etat, a.attributaire = c[3] or "", c[4] or ""
			-- un résultat repris (rechargement) n'a pas à sortir de banderole
			if a.etat ~= "trancher" then a.finie = GetTime() - (a.resync and 30 or 0) end
		end
	end
	Raid.RafraichirVote()
end

-- comptes à rebours, effacement des résultats, noms d'objets arrivés après coup
C_Timer.NewTicker(1, function ()
	if #Raid.annonces == 0 then return end
	Raid.PurgerAnnonces()
	Raid.RafraichirVote()
end)
Raid.Ecoute("GET_ITEM_INFO_RECEIVED", function (id)
	for _, a in ipairs(Raid.annonces) do
		if a.id == id and not a.lien:find("|H", 1, true) then a.lien = Raid.LienDe(id) end
	end
end)
