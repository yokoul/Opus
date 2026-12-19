-- RaidComm.lua : les annonces et les votes entre addons, par messages d'addon dans le raid (ou le groupe)
-- Le maître du butin diffuse :
--   A;n;itemID;proposé;secondes;candidat,candidat…;item:…   une annonce, le délai d'objection qui reste, l'objet complet
--   V;n;secondes;quorum;électeurs;auteur;candidats;motif   une objection : le vote est ouvert, entre ces candidats
--   S;n;itemID;secondes;item:…                        un Suicide King : les intéressés se déclarent
--   R;n;état;attributaire;itemID;1                    la fin : attribue, trancher, de ou banque (1 : en direct)
--   K;n;déclaré,déclaré…                              au Suicide King : les déclarés, du mieux placé au moins bien
--   G;ouverte;début;par;objection;vote;sk;seuil;raid  la soirée : ouverte (1) ou non (0), depuis quand, par qui, ses
--                                                     durées (s), son seuil (%) et le code de son raid (0.39 ; vide :
--                                                     sans raid) ; à l'ouverture, à la fermeture, à Q
--   N;nom;raison                                       une demande de ce joueur refusée, et pourquoi
-- Un joueur qui recharge envoie Q (où en est la soirée ?) : le maître du butin renvoie l'état des annonces.
-- Un chef du raid ou un officier qui n'est pas maître du butin envoie H;ouvrir;raid ou H;fermer : le maître du butin le
-- fait chez lui (c'est sa soirée qui mène le butin), puis diffuse G. Le code du raid est en fin de message : une
-- version d'avant la 0.39 ne le lit pas (elle ouvre sans raid), et son H sans code ouvre sans raid ici.
-- La réplication du rapport (messages Y, J, Z, U) est dans RaidReplique.lua.
-- Les joueurs lui répondent, sur le même canal : O;n;motif (objection), B;n;candidat (un vote), W;n (je le veux),
-- X;n (je passe, au Suicide King), L;n;nom (je le laisse, à ce candidat).
-- Le canal raid (« !objection »…) reste ouvert à côté : un joueur sans addon, ou des messages d'addon bloqués en
-- instance, n'empêchent rien. Le maître du butin compte une voix par joueur, d'où qu'elle vienne.
local _, Opus = ...
local Raid = Opus.Raid
local Msg = Raid.Msg

local PREFIXE = "OpusRaid"
local FS = ";"
local R = (Enum and Enum.SendAddonMessageResult) or {}
local OK, VERROU = R.Success or 0, R.AddOnMessageLockdown or 11

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIXE) end

local function Propre (v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function Canal () return IsInRaid() and "RAID" or (IsInGroup() and "PARTY") or nil end

local averti = false
local function Envoyer (texte)
	local canal = Canal()
	if not canal or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIXE, texte, canal)
	if ok and (res == nil or res == true or res == OK) then return true end
	if not averti then
		averti = true
		Msg(res == VERROU and "messages d'addon bloqués ici : les joueurs objectent et votent dans le canal raid."
			or "message d'addon refusé (" .. tostring(res) .. ") : le canal raid prend le relais.")
	end
	return false
end

Raid.EnvoyerBrut = Envoyer

-- côté maître du butin (Attribution.lua)
function Raid.Diffuser (...)
	local champs = { ... }
	for k, v in ipairs(champs) do champs[k] = tostring(v):gsub("[;~]", " ") end
	return Envoyer(table.concat(champs, FS):sub(1, 250))
end

------------------------------------------------------------------------
-- la soirée partagée : celle du maître du butin, la même pour tous
------------------------------------------------------------------------

local function Champ (v) return (tostring(v or ""):gsub("[;~]", " ")) end

-- le maître du butin dit où en est sa soirée, avec ses réglages
function Raid.DiffuserSoiree ()
	if Raid.MaitreButin() ~= Raid.MonNom() then return false end
	local o = Raid.db and Raid.db.ouverte
	return Envoyer(table.concat({ "G", o and 1 or 0, o and o.debut or 0, Champ(o and o.par), Raid.Duree("objection"), Raid.Duree("vote"),
		Raid.Duree("sk"), math.floor(Raid.Seuil() * 100 + 0.5), Champ(o and o.raid) }, FS))
end

-- un chef du raid ou un officier demande au maître du butin d'ouvrir ou de fermer ; sans réponse, on le dit
local attenteDe
function Raid.DemanderAuMaitre (quoi, ml, code)
	if not Envoyer("H" .. FS .. quoi .. ((quoi == "ouvrir" and code) and (FS .. Champ(code)) or "")) then Msg("impossible de joindre " .. ml .. " (messages d'addon refusés ici).") return false end
	Msg((quoi == "ouvrir" and "ouverture" or "fermeture") .. " de la soirée demandée à " .. ml .. ", maître du butin : c'est sa soirée qui mène le butin.")
	local jeton = {}
	attenteDe = jeton
	C_Timer.After(6, function ()
		if attenteDe ~= jeton then return end
		attenteDe = nil
		Msg("|cffff5555pas de réponse " .. Raid.De(ml) .. "|r : il n'a peut-être pas Opus, ou une version sans soirée partagée. Il peut ouvrir la soirée lui-même.")
	end)
	return true
end

local function Recevoir_G (de, c)
	if de ~= Raid.MaitreButin() then return end           -- seule la soirée du maître du butin compte
	attenteDe = nil
	local ouverte, debut = c[2] == "1", tonumber(c[3])
	Raid.ref = { ml = de, ouverte = ouverte, debut = debut, par = c[4] ~= "" and c[4] or nil,
		objection = tonumber(c[5]), vote = tonumber(c[6]), sk = tonumber(c[7]), seuil = tonumber(c[8]) and tonumber(c[8]) / 100 or nil }
	local o = Raid.db.ouverte
	-- le raid de la soirée (0.39) ; absent d'un maître du butin en 0.38 : sans raid
	local code = c[9] ~= nil and c[9] ~= "" and c[9] or nil
	Raid.ref.raid = code
	if ouverte and not (o and o.debut == debut) then
		local r = code and Raid.RaidDuFlux(code)
		Raid.db.ouverte = { debut = debut or time(), par = Raid.ref.par or de, ml = de, raid = code, nomRaid = r and r.nom or nil }
		Msg("soirée de guilde ouverte par " .. (Raid.ref.par or de) .. (Raid.ref.par ~= de and (", menée par " .. de .. ", maître du butin") or "")
			.. (code and (" · raid " .. Raid.NomDuRaid(code, r and r.nom)) or "") .. ".")
		-- un second qui gère le butin tient les mêmes listes prêtes (import du flux, avertissements)
		if code and Raid.PeutGerer() then Raid.PreparerSoiree(code) end
	elseif ouverte and o and o.ml == de and o.raid ~= code then
		-- la même soirée, redite avec son raid (ou sans) : celle du maître du butin fait foi
		local r = code and Raid.RaidDuFlux(code)
		o.raid, o.nomRaid = code, r and r.nom or nil
		if code and Raid.PeutGerer() then Raid.PreparerSoiree(code) end
	elseif not ouverte and o and not o.ml and not o.demande and Raid.PeutMenerSoiree() then
		-- La soirée a été ouverte ici avant qu'il ne soit maître du butin (on ouvre, puis on le désigne) : il ne la
		-- connaît pas, et son « fermée » la fermait chez tout le monde. On lui demande de la reprendre, une fois.
		o.demande = true
		Raid.DemanderAuMaitre("ouvrir", de, o.raid)
		return
	elseif not ouverte and o then
		Raid.db.ouverte = nil
		Msg("soirée de guilde fermée par " .. de .. ", maître du butin.")
	end
	-- soirée fermée : ses tours sont finis, même si leur résultat s'est perdu en route
	if not ouverte and Raid.OublierAnnonces then Raid.OublierAnnonces(de) end
	if Opus.Rafraichir then Opus.Rafraichir() end
	if Opus.Pupitre then Opus.Pupitre.Rafraichir() end
end

-- La soirée suivie (Raid.Suivre) : qui la suit le dit aux addons de la guilde, sans rien afficher chez personne, pour
-- qu'un second membre ne la suive pas aussi (deux suivis feraient deux rapports des mêmes objets).
--   F;x;début;1        je suis la soirée depuis « début » (0 : je ne la suis plus) ; « x » : ignoré des versions d'avant
function Raid.DireSuivi ()
	local s = Raid.db and Raid.db.suivi
	return Envoyer(table.concat({ "F", "x", s and s.debut or 0 }, FS))
end
local function Recevoir_F (de, c)
	local debut = tonumber(c[3]) or 0
	if debut == 0 then
		if Raid.suiviPar and Raid.suiviPar.par == de then Raid.suiviPar = nil end
		return
	end
	Raid.suiviPar = { par = de, debut = debut, vu = GetTime() }
	-- deux membres ont cliqué en même temps : le premier garde le suivi, l'autre s'arrête (le site écarte les doublons
	-- de ce qu'il aurait déjà noté)
	local mien = Raid.db.suivi
	if mien and (debut < mien.debut or (debut == mien.debut and de < Raid.MonNom())) then
		Raid.ArreterSuivi(de .. " suit déjà la soirée")
	elseif mien then
		Raid.DireSuivi()
	end
end

-- chez le maître du butin : une demande d'un chef du raid ou d'un officier de la guilde
local function EstChef (nom)
	if IsInRaid() then
		for n = 1, GetNumGroupMembers() or 0 do
			local rnom, rang = GetRaidRosterInfo(n)
			if rang == 2 and rnom then
				local m = Raid.Identifier(rnom, true)
				if (m and m.nom or Raid.Court(rnom)) == nom then return true end
			end
		end
		return false
	end
	for k = 1, 4 do
		local u = "party" .. k
		if UnitExists(u) and UnitIsGroupLeader(u) then
			local prenom, famille = UnitName(u)
			local brut = prenom and (famille and famille ~= "" and (prenom .. "-" .. famille) or prenom)
			local m = brut and Raid.Identifier(brut, true)
			if brut and (m and m.nom or Raid.Court(brut)) == nom then return true end
		end
	end
	return false
end

local function Recevoir_H (de, m, c)
	if Raid.MaitreButin() ~= Raid.MonNom() then return end
	local quoi = c[2]
	if quoi ~= "ouvrir" and quoi ~= "fermer" then return end
	if not ((m and Opus.PeutConfigurer(m.grade)) or EstChef(de)) then
		Envoyer(table.concat({ "N", Champ(de), "réservé aux officiers de la guilde et au chef du raid" }, FS))
		return
	end
	local ok, raison
	if quoi == "ouvrir" then
		if Raid.db.ouverte then ok = true else ok, raison = Raid.OuvrirSoiree(de, c[3]) end
	else
		if not Raid.db.ouverte then ok = true else ok, raison = Raid.FermerSoiree(de) end
	end
	if ok then Raid.DiffuserSoiree() else Envoyer(table.concat({ "N", Champ(de), Champ(raison or "refusé") }, FS)) end
end

-- l'état est redit quand le groupe change (un joueur qui arrive) et quand le maître du butin change
local diffusion
local function DireBientot ()
	if diffusion then return end
	diffusion = true
	C_Timer.After(3, function () diffusion = nil Raid.DiffuserSoiree() end)
end
Raid.Ecoute("GROUP_ROSTER_UPDATE", function () if IsInGroup() and Raid.MaitreButin() == Raid.MonNom() then DireBientot() end end)
-- qui suit la soirée le redit quand le groupe change, pour ceux qui arrivent
local suiviBientot
Raid.Ecoute("GROUP_ROSTER_UPDATE", function ()
	if not IsInGroup() then Raid.suiviPar = nil return end
	if suiviBientot or not (Raid.db and Raid.db.suivi) then return end
	suiviBientot = true
	C_Timer.After(5, function () suiviBientot = nil if Raid.db.suivi and IsInGroup() then Raid.DireSuivi() end end)
end)
-- Le maître du butin change pendant qu'un tour tourne : le tour reste chez l'ancien (ses minuteurs, son décompte, sa
-- liste Suicide King), qui ne peut plus donner depuis le corps. On le dit haut et fort, à lui et à qui mène le raid.
local mlConnu
local function Passation ()
	local ml = Raid.MaitreButin()
	local avant = mlConnu
	mlConnu = ml
	if not avant or ml == avant then return end
	local moi = Raid.MonNom()
	if avant == moi then
		local tours = Raid.ToursEnCours and Raid.ToursEnCours() or 0
		local reste = Raid.ARemettre and #Raid.ARemettre() or 0
		if tours > 0 then
			Raid.Annoncer(string.format("Attention : le maître du butin a changé pendant %d tour%s. %s les termine ; ses objets seront remis par échange. Mieux : lui rendre la main jusqu'à la fin du tour.",
				tours, tours > 1 and "s" or "", moi))
			Msg(string.format("|cffff5555tu n'es plus maître du butin, avec %d tour%s en cours|r : ils se terminent chez toi, mais tu ne peux plus donner depuis le corps. Demande à reprendre la main, ou remets par échange.", tours, tours > 1 and "s" or ""))
		elseif reste > 0 then
			Msg(string.format("|cffff8800tu n'es plus maître du butin|r : %d objet%s encore à remettre, par échange.", reste, reste > 1 and "s" or ""))
		end
	elseif Raid.PeutMenerSoiree() then
		local n = 0
		for _, a in ipairs(Raid.annonces or {}) do
			if a.ml == avant and not a.finie and (a.etat == "delai" or a.etat == "vote" or a.etat == "sk") then n = n + 1 end
		end
		if n > 0 then
			Msg(string.format("|cffff5555le maître du butin vient de changer pendant %d tour%s|r : %s les menait. Rends-lui la main jusqu'à la fin du tour (%s ne voit pas ces tours).",
				n, n > 1 and "s" or "", avant, ml or "le nouveau"))
		end
	end
end
Raid.Ecoute("GROUP_ROSTER_UPDATE", function () if IsInGroup() then mlConnu = mlConnu or Raid.MaitreButin() else mlConnu = nil end end)
Raid.Ecoute("PARTY_LOOT_METHOD_CHANGED", function ()
	if not IsInGroup() then return end
	Passation()
	if Raid.MaitreButin() == Raid.MonNom() then DireBientot()
	else
		Raid.ref = nil
		C_Timer.After(2, function () if IsInGroup() then Raid.DemanderEtat() end end)
	end
end)
Raid.Ecoute("GROUP_LEFT", function ()
	Raid.ref = nil
	if Raid.OublierAnnonces then Raid.OublierAnnonces() end
end)
-- on rejoint un groupe en cours de soirée : où en est-elle, quels tours sont ouverts ?
Raid.Ecoute("GROUP_JOINED", function ()
	C_Timer.After(3, function () if IsInGroup() and Raid.MaitreButin() ~= Raid.MonNom() then Raid.DemanderEtat() end end)
end)

-- côté joueur : après un rechargement en groupe, demander l'état de la soirée au maître du butin
function Raid.DemanderEtat () return Envoyer("Q;0") end
Raid.Ecoute("PLAYER_ENTERING_WORLD", function (premiere, rechargement)
	if not (premiere or rechargement) then return end
	C_Timer.After(4, function () if IsInGroup() then Raid.DemanderEtat() end end)
end)

-- côté joueur (Vote.lua) : mot = « O » (objection, avec son motif), « B » (un vote, pour ce candidat) ou « W »
function Raid.Repondre (mot, n, quoi)
	-- qui se déclare ou objecte dit aussi ce qu'il porte à cet emplacement, pour la comparaison
	if (mot == "W" or mot == "O") and Raid.DireEquipement then
		for _, a in ipairs(Raid.annonces or {}) do if a.n == tonumber(n) and not a.finie then Raid.DireEquipement(a.id) break end end
	end
	return Envoyer(mot .. FS .. n .. (quoi and (FS .. tostring(quoi):gsub("[;~]", " ")) or ""))
end

local REPONSES = { O = "objection", B = "vote", P = "pour", W = "sk", X = "passe", L = "laisse" }

Raid.Ecoute("CHAT_MSG_ADDON", function (prefixe, message, canal, expediteur)
	if prefixe ~= PREFIXE then return end
	message, expediteur = Propre(message), Propre(expediteur)
	if not message or not expediteur then return end
	local c = { strsplit(FS, message) }
	local moi = Raid.MonNom()
	local m = Raid.Identifier(expediteur, true)
	local de = m and m.nom or Raid.Court(expediteur)
	-- « où en est la soirée ? » : le maître du butin renvoie l'état
	if c[1] == "Q" then
		-- une seule réponse pour plusieurs demandes rapprochées (tout le raid qui entre dans l'instance)
		if de ~= moi and Raid.MaitreButin() == moi then DireBientot() end
		if de ~= moi and #Raid.attributions > 0 and Raid.RenvoyerEtat then Raid.RenvoyerEtat() end
		if de ~= moi and Raid.db.suivi then Raid.DireSuivi() end
		return
	end
	-- ce qu'un joueur porte, dit par lui (RaidEquipement.lua)
	if c[1] == "E" then
		if de ~= moi and Raid.RecevoirEquipement then Raid.RecevoirEquipement(de, c[3]) end
		return
	end
	-- la soirée suivie : qui la suit (d'un membre de la guilde seulement)
	if c[1] == "F" then if de ~= moi and m then Recevoir_F(de, c) end return end
	-- la soirée partagée
	if c[1] == "G" then if de ~= moi then Recevoir_G(de, c) end return end
	if c[1] == "H" then if de ~= moi then Recevoir_H(de, m, c) end return end
	if c[1] == "N" then
		if c[2] == moi then attenteDe = nil Msg("|cffff5555" .. de .. " (maître du butin) refuse|r : " .. (c[3] or "?") .. ".") end
		return
	end
	-- une réponse d'un joueur : seul le client qui a annoncé l'écoute
	if REPONSES[c[1]] then
		if #Raid.attributions > 0 then Raid.Recevoir(REPONSES[c[1]], tonumber(c[2]), expediteur, c[3]) end
		return
	end
	-- nos propres annonces nous reviennent : seul le Suicide King (et son résultat) passe, le maître du butin peut aussi
	-- s'y déclarer d'un bouton ; le reste, il le suit dans sa fenêtre du butin et la fiche
	if de == moi and c[1] ~= "S" and c[1] ~= "R" and c[1] ~= "K" then return end
	-- une annonce ne compte que d'un membre de la guilde : un autre maître du butin n'ouvre rien chez nous
	if not m then return end
	-- et, en mode « maître du butin », que de lui : un autre membre n'ouvre pas de tour chez tout le monde
	local ml = Raid.MaitreButin()
	if ml and de ~= ml then return end
	if Raid.RecevoirAnnonce then Raid.RecevoirAnnonce(de, c) end
end)
