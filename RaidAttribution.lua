-- RaidAttribution.lua : d'une annonce à l'attribution, avec le délai, l'objection et le vote (WishVote)
-- Tout passe par le canal raid, sans que les joueurs aient besoin de l'addon :
--   « !objection n [motif] » pendant les 3 minutes après l'annonce n° n (n facultatif s'il n'y a qu'une annonce en
--   cours) ; une objection ouvre un vote de 2 minutes entre les candidats présents : « !vote n k » (k, le numéro du
--   candidat dans l'annonce du vote, ou son nom). Seuls votent les présents qui ne sont pas candidats, officiers
--   compris, une voix chacun ; le dernier vote compte. Quorum : la moitié des électeurs. Quorum atteint : le vote
--   s'applique, une égalité en tête passe aux officiers ; sans quorum, la proposition tient. Les officiers peuvent
--   trancher à tout moment (pour le raid et le progress), toujours avec un motif.
-- Seul le client qui a annoncé compte : c'est celui du maître du butin. Chaque étape est notée pour le rapport.
local _, Opus = ...
local Raid = Opus.Raid
local Msg = Raid.Msg

local QUORUM = 0.5                  -- part des électeurs qui doivent voter
-- le délai d'objection et la durée du vote : Raid.Duree("objection"), Raid.Duree("vote") (réglables)
Raid.attributions = {}              -- de la soirée, dans l'ordre des annonces : { n, lien, id, etat, … }

-- un texte que le jeu masque aux addons (valeur secrète) ne se lit pas : on l'ignore
local function Propre (v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

------------------------------------------------------------------------
-- le journal de la soirée (les événements du rapport, docs/contrat-butin.md)
------------------------------------------------------------------------

-- Une soirée commence à la première annonce, et se termine après 6 heures sans annonce.
-- annonce : un objet s'annonce (pas une remise ni un écart, qui suivent la soirée d'où ils viennent). Le journal repart
-- alors de zéro si ce n'est plus la même soirée : un essai (hors groupe, ou sur un instantané d'essai) avant ou après
-- la soirée de guilde. Sans cela, l'essai de 19 h 45 partait au site avec le raid de 20 h.
local function EnGuilde () return (Raid.db.ouverte or Raid.db.suivi) and (IsInRaid() or IsInGroup()) and true or false end
local function EnSuivi () return Raid.db.suivi and not Raid.db.ouverte and true or false end
local function Essai (id) return tostring(id or ""):match("^essai") and true or false end
local function Autre (s)
	local i = Raid.db.instantane
	if #s.evenements > 0 and (s.guilde or false) ~= EnGuilde() then return true end
	-- une soirée suivie (alliance) et une soirée de guilde ne font pas le même rapport
	if #s.evenements > 0 and (s.suivi or false) ~= EnSuivi() then return true end
	-- La soirée ouverte dit son raid : deux raids le même soir font deux rapports (le site range chaque rapport dans
	-- son raid). Un journal sans raid (commencé avant le choix, ou par une version d'avant) prend celui de la soirée.
	local o = Raid.db.ouverte
	if o and o.raid then
		if #s.evenements > 0 and s.raid and s.raid ~= o.raid then return true end
		s.raid = s.raid or o.raid
	end
	-- le premier objet annoncé avant l'import : la soirée prend l'instantané en route, tant qu'aucun rang n'a bougé
	if not s.instantane and i and not s.skBouge then
		s.instantane = i.id
		wipe(s.sk)
		for k, nom in ipairs(i.sk or {}) do s.sk[k] = nom end
	end
	return #s.evenements > 0 and Essai(s.instantane) ~= Essai(i and i.id)
end
local function Soiree (annonce)
	local s = Raid.db.soiree
	if not s or time() - (s.derniere or 0) > 6 * 3600 or (annonce and Autre(s)) then
		-- la soirée finie ne se perd pas : son rapport est déposé, et elle part dans l'historique
		if s and Raid.Archiver then Raid.Archiver(s) end
		local i = Raid.db.instantane
		local sk = {}
		for k, nom in ipairs(i and i.sk or {}) do sk[k] = nom end
		-- sk : la liste Suicide King de la soirée, qui bouge à chaque objet gagné (SuicideKing.lua)
		-- raid : le code du raid de la soirée ouverte ; instance : l'instanceID du jeu, relevé au premier événement
		-- noté dans un raid ou un donjon (Raid.Noter) : le site y apprend quelle instance est quel raid
		s = { debut = time(), ml = Raid.MonNom(), instantane = i and i.id, evenements = {}, n = 0, sk = sk,
			raid = Raid.db.ouverte and Raid.db.ouverte.raid or nil }
		Raid.db.soiree = s
		wipe(Raid.attributions)
	end
	s.derniere = time()
	return s
end

-- Dans cette soirée-là, sans en ouvrir une autre : pour ce qui la relit après coup (les écarts du rapport).
function Raid.NoterDans (s, lettre, champs)
	s.n = s.n + 1
	local e = { lettre = lettre, id = s.ml .. "/" .. s.debut .. "/" .. s.n, t = time() }
	for k, v in pairs(champs or {}) do e[k] = v end
	s.evenements[#s.evenements + 1] = e
	if s == Raid.db.soiree and Raid.RepliquerBientot then Raid.RepliquerBientot() end
	return e.id
end

-- Note un événement ; rend son identifiant (« maître du butin/début/numéro »).
Raid.Soiree = Soiree
function Raid.Noter (lettre, champs)
	local s = Soiree()
	s.n = s.n + 1
	-- une soirée de guilde (pas un essai hors groupe) : son rapport part au site par le bridge
	if EnGuilde() then s.guilde = true end
	if #s.evenements == 0 and EnSuivi() then s.suivi = true end
	-- l'instance de la soirée : la première où un événement se note suffit
	if not s.instance and Raid.InstanceCourante then s.instance = Raid.InstanceCourante() end
	if not s.raid and Raid.db.ouverte and Raid.db.ouverte.raid and EnGuilde() then s.raid = Raid.db.ouverte.raid end
	local e = { lettre = lettre, id = s.ml .. "/" .. s.debut .. "/" .. s.n, t = time() }
	for k, v in pairs(champs or {}) do e[k] = v end
	s.evenements[#s.evenements + 1] = e
	if Raid.RepliquerBientot then Raid.RepliquerBientot() end
	return e.id
end

------------------------------------------------------------------------
-- les étapes
------------------------------------------------------------------------

local Rafraichir = function () if Raid.RafraichirButin then Raid.RafraichirButin() end end

local function Ensemble (liste) local t = {} for _, v in ipairs(liste) do t[v] = true end return t end
local function Compter (t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

local function EnCours (etat) return etat == "delai" or etat == "vote" end

-- l'attribution que vise « !objection n » : le numéro donné, ou la seule en cours
local function Visee (n, etat)
	if n then
		local a = Raid.attributions[n]
		return a and a.etat == etat and a or nil
	end
	local seule
	for _, a in ipairs(Raid.attributions) do
		if a.etat == etat then
			if seule then return nil end
			seule = a
		end
	end
	return seule
end

-- « item:12345:0:…:suffixe » : de quoi retrouver le nom complet (« … du tigre ») chez les joueurs ; le numéro seul ne
-- donne que le nom de base
function Raid.ChaineObjet (lien) return lien and lien:match("item:[%-%d:]+") or "" end

-- aux addons du raid (Comm.lua), s'il est chargé
local function Diffuser (...) if Raid.Diffuser then Raid.Diffuser(...) end end
-- « 1 » en dernier : un résultat en direct (le renvoi après un rechargement ne le met pas)
-- « d » ensuite : tranché par les officiers (Raid.Decider), pour que le volet ne dise pas « après le vote »
Raid.DiffuserAttribution = function (a) Diffuser("R", a.n, a.etat, a.attributaire or "", a.id or "", "1", a.tranche and "d" or "") end

local function Attribuer (a, nom, voie, comment)
	a.etat, a.attributaire = "attribue", nom
	Raid.DiffuserAttribution(a)
	a.evenementA = Raid.Noter("A", { tombe = a.evenementT, attributaire = nom, voie = voie })
	if Raid.ApresAttribution then Raid.ApresAttribution(a) end
	-- courte : le gagnant ; le comment (vote, Suicide King…) en détaillé, ou toujours pour une décision des officiers
	if Raid.Detaillees() or a.decision then Raid.Annoncer(string.format("#%d %s attribué à %s%s.", a.n, a.lien, nom, comment or ""))
	else Raid.Annoncer(string.format("#%d %s » %s.", a.n, a.lien, nom)) end
	Rafraichir()
end

Raid.Attribuer = Attribuer

-- les tours qui tournent encore (délai, vote, Suicide King) : on ne ferme pas la soirée par-dessus
function Raid.ToursEnCours ()
	local n = 0
	for _, a in ipairs(Raid.attributions) do
		if a.etat == "delai" or a.etat == "vote" or a.etat == "sk" or a.etat == "rand" then n = n + 1 end
	end
	return n
end

local function FinDelai (a, comment)
	if a.etat ~= "delai" then return end
	Attribuer(a, a.propose, "wish", comment or " (pas d'objection)")
end

-- Un objet que personne de présent n'a en liste (ou sans instantané), ou hors butin (objet de quête, commun, marqué :
-- Raid.HorsButin) : donné directement à un présent par le maître du butin, sans dés. Noté au rapport comme une
-- attribution (T puis A), par la voie « divers » : hors butin, le site n'y compte ni prio perdue ni Suicide King
-- (jusqu'à la 0.38 c'était « wish », qui comptait comme un souhait servi). Le don depuis le corps suit.
function Raid.DonnerDirect (o, nom)
	local actif, raison = Raid.Actif()
	if not actif then Msg(raison .. ".") return nil end
	if not Raid.PeutGerer() then Msg("attribution " .. Raid.QuiPeut() .. ".") return nil end
	if o.attribution then return o.attribution end
	local r = Raid.Proposer(o.id, Raid.Presents())
	if r and #r.candidats > 0 then Msg(o.lien .. " est en liste chez " .. r.candidats[1].nom .. " : annonce-le.") return nil end
	Soiree(true)
	local a = { n = #Raid.attributions + 1, lien = o.lien, id = o.id, source = o.source, votes = {}, objecteurs = {}, candidats = {} }
	Raid.attributions[a.n] = a
	local noms = {}
	for p in pairs(Raid.Presents() or {}) do noms[#noms + 1] = p end
	table.sort(noms)
	a.evenementT = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = o.id, presents = noms })
	a.decision = true
	a.divers = true
	Attribuer(a, nom, "divers", r and " (hors butin, donné par le maître du butin)" or " (hors butin, donné par le maître du butin, sans liste ce soir)")
	o.attribution = a
	return a
end

-- « Il l'a déjà » : le maître du butin (ou un officier) note qu'un joueur a déjà reçu cet objet ailleurs (un raid
-- d'alliance, une soirée sans Opus, avant les listes). Cela se dit en vocal, et se note ici : le joueur n'en est plus
-- candidat, ce soir et les suivants. Au rapport, c'est un objet reçu hors Opus (T sans présents, puis A voie « suivi ») :
-- personne n'y perd de prio, il apparaît dans les objets reçus du joueur, et l'instantané du site ne le propose plus.
-- non = vrai : le remettre candidat sur ce poste (erreur de clic) ; l'objet noté au rapport s'annule sur le site.
-- quand : la date où il l'a reçu (secondes ; par défaut maintenant). C'est elle qui est notée au rapport : ses
-- compteurs repartent de zéro à cette date-là, pas au jour où on le note (les prios perdues depuis lui restent).

-- « 12/12 », « 12/12/26 », « 12/12/2026 » → ce jour-là à midi ; vide → maintenant. Sans année : la dernière fois que
-- ce jour est passé. nil et la raison pour une date illisible ou à venir.
function Raid.DateDite (texte)
	texte = strtrim(texte or "")
	if texte == "" then return time() end
	local j, m, a = texte:match("^(%d%d?)[/%.%-](%d%d?)[/%.%-]?(%d*)$")
	j, m = tonumber(j), tonumber(m)
	if not j or not m or j < 1 or j > 31 or m < 1 or m > 12 then return nil, "date illisible : jj/mm ou jj/mm/aaaa" end
	local maintenant = time()
	local annee = tonumber(a)
	if annee and annee < 100 then annee = annee + 2000 end
	local sansAnnee = not annee
	annee = annee or tonumber(date("%Y", maintenant))
	local t = time({ year = annee, month = m, day = j, hour = 12 })
	if sansAnnee and t > maintenant + 43200 then t = time({ year = annee - 1, month = m, day = j, hour = 12 }) end
	if not t or tonumber(date("%d", t)) ~= j then return nil, "ce jour n'existe pas" end
	if t > maintenant + 43200 then return nil, "cette date est à venir" end
	-- aujourd'hui : l'heure qu'il est, pas midi (l'objet noté ne doit pas tomber après ceux du soir)
	if date("%Y%m%d", t) == date("%Y%m%d", maintenant) then return maintenant end
	return t
end

function Raid.NoterDejaRecu (itemID, nom, non, quand)
	itemID = tonumber(itemID)
	if not itemID or not nom or nom == "" then return false end
	if not Raid.PeutGerer() then Msg("noter un objet déjà reçu " .. Raid.QuiPeut() .. ".") return false end
	for _, a in ipairs(Raid.attributions) do
		if a.id == itemID and (EnCours(a.etat) or a.etat == "sk" or a.etat == "trancher") then
			Msg("un tour est en cours pour cet objet (#" .. a.n .. ") : finis-le d'abord, ou tranche-le par une décision.")
			return false
		end
	end
	local lien = Raid.LienDe and Raid.LienDe(itemID) or ("objet " .. itemID)
	Raid.db.readmis = Raid.db.readmis or {}
	local remis = Raid.db.readmis[itemID]
	if non then
		if not Raid.DejaRecu(nom, itemID) then Msg(nom .. " est déjà candidat pour " .. lien .. ".") return false end
		Raid.db.readmis[itemID] = remis or {}
		Raid.db.readmis[itemID][nom] = time()
		Msg(nom .. " redevient candidat pour " .. lien .. " sur ce poste. Ce qui est noté au rapport s'annule sur le site (correction du rapport).")
		Rafraichir()
		return true
	end
	if remis and remis[nom] then remis[nom] = nil end
	if Raid.DejaRecu(nom, itemID) then Msg(nom .. " a déjà " .. lien .. " : hors des candidats pour cet objet.") Rafraichir() return true end
	Soiree(true)
	quand = tonumber(quand)
	if quand and quand > time() then quand = nil end
	local tombe = Raid.Noter("T", { boss = "déjà reçu ailleurs", item = itemID, presents = {}, t = quand })
	Raid.Noter("A", { tombe = tombe, attributaire = nom, voie = "suivi", t = quand })
	local jour = quand and date("%Y%m%d", quand) ~= date("%Y%m%d") and (" le " .. date("%d/%m", quand)) or ""
	Raid.Annoncer(string.format("%s a déjà reçu %s%s : hors des candidats pour cet objet (noté par %s).", nom, lien, jour, Raid.MonNom()))
	Rafraichir()
	return true
end

-- La date se demande : une petite fenêtre, préremplie à aujourd'hui (une entrée de plus dans la table du jeu, jamais
-- « StaticPopupDialogs = … »). Sans fenêtre (bancs d'essai) : noté à maintenant.
local function ValiderDejaRecu (popup)
	local d = popup.data
	local boite = popup.editBox or popup.EditBox
	local quand, raison = Raid.DateDite(boite and boite:GetText() or "")
	if not quand then Msg(raison .. ". Rien n'est noté : recommence.") return end
	if d then Raid.NoterDejaRecu(d.id, d.nom, false, quand) end
end
StaticPopupDialogs.OPUS_DEJA_RECU = {
	text = "%s a déjà reçu cet objet.\nQuel jour ? (jj/mm ou jj/mm/aaaa)\nSes compteurs repartent de zéro à cette date.",
	button1 = OKAY or "OK", button2 = CANCEL or "Annuler", hasEditBox = true, editBoxWidth = 120,
	OnShow = function (self)
		local boite = self.editBox or self.EditBox
		if boite then boite:SetText(date("%d/%m/%Y")) boite:HighlightText() boite:SetFocus() end
	end,
	OnAccept = function (self) ValiderDejaRecu(self) end,
	EditBoxOnEnterPressed = function (self) local popup = self:GetParent() ValiderDejaRecu(popup) popup:Hide() end,
	EditBoxOnEscapePressed = function (self) self:GetParent():Hide() end,
	timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function Raid.DemanderDejaRecu (itemID, nom)
	if not Raid.PeutGerer() then Msg("noter un objet déjà reçu " .. Raid.QuiPeut() .. ".") return end
	if not StaticPopup_Show then return Raid.NoterDejaRecu(itemID, nom) end
	StaticPopup_Show("OPUS_DEJA_RECU", nom, nil, { id = itemID, nom = nom })
end

Raid.Commande("dejarecu", "dejarecu <id|lien> <nom> [jj/mm[/aaaa]] [non]", "noter qu'un joueur a déjà reçu cet objet ailleurs, à cette date (par défaut aujourd'hui) : il n'en est plus candidat (« non » : le remettre candidat)", function (texte)
	texte = texte or ""
	local id = tonumber(texte:match("item:(%d+)")) or tonumber(texte:match("^%s*(%d+)"))
	local reste = strtrim((texte:gsub("|c.-|h|r", ""):gsub("^%s*%d+", "")))
	local non = reste:match("%s+non$") and true or false
	reste = strtrim((reste:gsub("%s+non$", "")))
	local jour = reste:match("%s+(%d%d?[/%.%-]%d%d?[/%.%-]?%d*)$")
	local nom = strtrim(jour and reste:sub(1, #reste - #jour - 1) or reste)
	if not id or nom == "" then Msg("/opus raid dejarecu <id ou lien de l'objet> <nom du joueur> [jj/mm[/aaaa]] [non]") return end
	local quand, raison = Raid.DateDite(jour)
	if not quand then Msg(raison .. ".") return end
	Raid.NoterDejaRecu(id, Raid.Nomme and Raid.Nomme(nom) or nom, non, quand)
end)

-- Le maître du butin abrège un tour : le délai sans objection attribue tout de suite au proposé, le Suicide King
-- classe les déclarés du moment. Le minuteur d'origine, plus tard, ne trouve plus rien à faire.
function Raid.CloreTour (a)
	if not Raid.PeutGerer() then Msg("clore " .. Raid.QuiPeut() .. ".") return false end
	if a.etat == "delai" then FinDelai(a, " (pas d'objection, délai clos par le maître du butin)") return true end
	if a.etat == "sk" then Raid.FinSK(a) return true end
	return false
end

-- Les voix de chaque candidat du vote, dans l'ordre de l'annonce : { { nom, voix }, … }, le nombre de votants, et les
-- candidats en tête (plusieurs : égalité).
function Raid.Decompte (a)
	local voix, votants = {}, 0
	for _, nom in pairs(a.votes or {}) do voix[nom] = (voix[nom] or 0) + 1 votants = votants + 1 end
	local liste, haut, tete = {}, 0, {}
	for _, nom in ipairs(a.choix or {}) do
		local v = voix[nom] or 0
		liste[#liste + 1] = { nom = nom, voix = v }
		if v > haut then haut, tete = v, { nom } elseif v == haut and v > 0 then tete[#tete + 1] = nom end
	end
	return liste, votants, tete
end

-- « Essai Lame 6 – Légende Urbaine 3 » : les candidats qui ont des voix, du plus au moins
local function Bilan (liste)
	local t = {}
	for _, c in ipairs(liste) do if c.voix > 0 then t[#t + 1] = c end end
	table.sort(t, function (x, y) return x.voix > y.voix end)
	for k, c in ipairs(t) do t[k] = c.nom .. " " .. c.voix end
	return #t > 0 and table.concat(t, " – ") or "aucune voix"
end

local function FinVote (a)
	if a.etat ~= "vote" then return end
	local liste, votants, tete = Raid.Decompte(a)
	local atteint = votants >= a.quorum
	local gagnant = atteint and #tete == 1 and tete[1] or ""
	local pour = 0
	for _, c in ipairs(liste) do if c.nom == a.propose then pour = c.voix end end
	local detail = {}
	for _, c in ipairs(liste) do detail[#detail + 1] = c.nom .. ":" .. c.voix end
	Raid.Noter("V", { objection = a.evenementX, pour = pour, contre = votants - pour, electeurs = a.nElecteurs, quorum = atteint and 1 or 0,
		gagnant = gagnant, detail = detail })
	local bilan = Bilan(liste)
	local qui = a.objecteurs[1] and (" · objection de " .. a.objecteurs[1]) or ""
	if not atteint then
		Attribuer(a, a.propose, "wish", string.format(" · vote %s, quorum non atteint (%d sur %d)%s : la proposition tient", bilan, votants, a.quorum, qui))
	elseif gagnant == "" then
		a.etat = "trancher"
		Raid.DiffuserAttribution(a)
		Raid.Annoncer(string.format("#%d %s : vote %s, égalité entre %s : les officiers tranchent.", a.n, a.lien, bilan, table.concat(tete, " et ")))
		Rafraichir()
		if Raid.OuvrirDecision then Raid.OuvrirDecision(a) end
	else
		Attribuer(a, gagnant, "wish", string.format(" · vote %s · quorum atteint%s", bilan, qui))
	end
end

-- Un objet que personne de présent n'a en liste, envoyé droit au désenchantement par le maître du butin : ni annonce,
-- ni délai, ni Suicide King. Il est noté au rapport comme les autres (T puis A « de »). Rend l'attribution.
-- banque : droit à la banque de guilde (au banquier de la soirée), même avec un désenchanteur présent.
function Raid.DesenchanterObjet (o, banque)
	local actif, raison = Raid.Actif()
	if not actif then Msg(raison .. ".") return nil end
	if not Raid.PeutGerer() then Msg("désenchantement " .. Raid.QuiPeut() .. ".") return nil end
	local presents = Raid.Presents()
	local r = Raid.Proposer(o.id, presents)
	if r and #r.candidats > 0 then Msg(o.lien .. " est en liste chez " .. r.candidats[1].nom .. " : annonce-le.") return nil end
	Soiree(true)
	local a = { n = #Raid.attributions + 1, lien = o.lien, id = o.id, source = o.source, votes = {}, objecteurs = {}, candidats = {} }
	Raid.attributions[a.n] = a
	local noms = {}
	for nom in pairs(presents or {}) do noms[#noms + 1] = nom end
	table.sort(noms)
	a.evenementT = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = o.id, presents = noms })
	Raid.Desenchanter(a, " (hors liste)", banque)
	return a
end

-- Les candidats dits aux addons dans l'annonce : les présents seulement (un absent n'a pas de fenêtre), le proposé
-- en tête, et pas plus que le message n'en porte (250 octets, l'objet complet compris) : coupée en plein nom, la liste
-- emportait aussi l'objet.
local function CandidatsDits (a, secondes)
	local presents = Raid.Presents()
	local noms = {}
	for nom in pairs(a.candidats or {}) do
		if nom ~= a.propose and (not presents or presents[nom]) then noms[#noms + 1] = nom end
	end
	table.sort(noms)
	if a.candidats and a.candidats[a.propose] then table.insert(noms, 1, a.propose) end
	local place = 250 - #table.concat({ "A", a.n, a.id, a.propose or "", secondes, "", Raid.ChaineObjet(a.lien) }, ";")
	local dits, long = {}, 0
	for _, nom in ipairs(noms) do
		long = long + #nom + (#dits > 0 and 1 or 0)
		if long > place then break end
		dits[#dits + 1] = nom
	end
	return table.concat(dits, ",")
end

-- Le calcul, pour que chacun le lise dans son volet et sa fiche : les poids (« 50.25.15.10 »), puis par candidat
-- « nom=score=rang=termes=rôle », du meilleur au moins bon, les quatre termes en centièmes (« 80.45.100.0 »). Autant
-- de candidats que le message en porte (250 octets). Message à part (« C;x;n;… »), que les versions d'avant ignorent.
local function ScoresDits (a)
	local r = Raid.Proposer(a.id, Raid.Presents())
	local i = Raid.db.instantane
	local p = i and i.poids or {}
	local poids = table.concat({ p.perso or 0, p.perdues or 0, p.dernier or 0, p.gain or 0 }, ".")
	local function Cent (x) return math.floor((x or 0) * 100 + 0.5) end
	local dits, long = {}, #("C;x;" .. a.n .. ";" .. poids .. ";")
	for _, c in ipairs(r and r.candidats or {}) do
		local t = c.termes
		local dit = table.concat({ c.nom, string.format("%.1f", c.score), c.rang,
			table.concat({ Cent(t.perso), Cent(t.perdues), Cent(t.dernier), Cent(t.gain) }, "."), c.role or "" }, "=")
		long = long + #dit + 1
		if long > 250 then break end
		dits[#dits + 1] = dit
	end
	return poids, table.concat(dits, ",")
end

-- Annonce un objet et lance le délai. o = { lien, id } ; rend l'attribution.
function Raid.Lancer (o)
	local actif, raison = Raid.Actif()
	if not actif then Msg(raison .. ".") return nil end
	-- en groupe, annoncer est réservé à qui gère le butin (hors groupe, c'est un essai : rien ne part)
	if IsInGroup() and not Raid.PeutGerer() then Msg("annoncer " .. Raid.QuiPeut() .. ".") return nil end
	local presents = Raid.Presents()
	local r = Raid.Proposer(o.id, presents)
	-- sans instantané (pas de listes sur ce poste) : le Suicide King, directement
	if not r then
		Soiree(true)
		local a = { n = #Raid.attributions + 1, lien = o.lien, id = o.id, source = o.source, votes = {}, objecteurs = {}, candidats = {} }
		Raid.attributions[a.n] = a
		local noms = {}
		for nom in pairs(presents or {}) do noms[#noms + 1] = nom end
		table.sort(noms)
		a.evenementT = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = o.id, presents = noms })
		Raid.LancerSK(a, o.lien .. " (sans liste ce soir)")
		return a
	end
	Soiree(true)
	-- source : le corps d'où vient l'objet (son GUID), pour le reconnaître quand on le rouvre
	local a = { n = #Raid.attributions + 1, lien = o.lien, id = o.id, source = o.source, votes = {}, objecteurs = {} }
	Raid.attributions[a.n] = a
	-- tous les candidats en wishlist, présents ou non : aucun ne vote sur cet objet
	-- (celui qui l'a déjà reçu n'en est plus candidat : il vote comme les autres)
	a.candidats = {}
	for _, c in ipairs(Raid.db.instantane.souhaits[o.id] or {}) do
		if not Raid.DejaRecu(c.nom, o.id) then a.candidats[c.nom] = true end
	end
	local noms = {}
	for nom in pairs(presents or {}) do noms[#noms + 1] = nom end
	table.sort(noms)
	a.evenementT = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = o.id, presents = noms })
	local c1 = r.candidats[1]
	if not c1 then
		Raid.LancerSK(a, Raid.TexteAnnonce(o.lien, r))
		return a
	end
	a.propose, a.score = c1.nom, c1.score
	a.evenementO = Raid.Noter("O", { tombe = a.evenementT, candidat = c1.nom,
		scores = (function () local t = {} for _, c in ipairs(r.candidats) do t[#t + 1] = string.format("%s:%.1f", c.nom, c.score) end return t end)() })
	local delai = Raid.Duree("objection")
	a.etat, a.fin, a.duree = "delai", GetTime() + delai, delai
	local texte = Raid.Detaillees() and Raid.TexteAnnonce(o.lien, r, string.format(" Objection : « !objection %d » (%s).", a.n, Raid.TexteDuree(delai)))
		or string.format("%s » %s%s. Objection : « !objection %d » (%s).", o.lien, c1.nom, r.egalite and " (ex aequo)" or "", a.n, Raid.TexteDuree(delai))
	Raid.Annoncer("#" .. a.n .. " " .. texte)
	Diffuser("A", a.n, a.id, a.propose, delai, CandidatsDits(a, delai), Raid.ChaineObjet(a.lien))
	Diffuser("C", "x", a.n, ScoresDits(a))
	C_Timer.After(delai, function () FinDelai(a) end)
	Rafraichir()
	return a
end

local function Objecter (a, nom, motif)
	if nom == a.propose then return end         -- on n'objecte pas à sa propre proposition : « je le laisse »
	a.objecteurs[#a.objecteurs + 1] = nom
	motif = strtrim((motif or ""):gsub("[;~]", " ")):sub(1, 80)
	a.motif = motif ~= "" and motif or nil
	a.evenementX = Raid.Noter("X", { proposition = a.evenementO, auteur = nom })
	-- les électeurs : les présents qui ne sont pas candidats ; hors groupe (essais), tout le monde
	local presents = Raid.Presents()
	if presents then
		a.electeurs = {}
		for p in pairs(presents) do if not a.candidats[p] then a.electeurs[p] = true end end
		a.nElecteurs = Compter(a.electeurs)
	else
		a.electeurs, a.nElecteurs = nil, 1
	end
	a.quorum = math.max(1, math.ceil(a.nElecteurs * QUORUM))
	-- le vote se fait entre les candidats présents, dans l'ordre du calcul
	a.choix = {}
	local r = Raid.Proposer(a.id, presents)
	for _, c in ipairs(r and r.candidats or {}) do a.choix[#a.choix + 1] = c.nom end
	-- Un seul candidat présent : un vote n'aurait qu'un choix. L'objection dit autre chose (il a déjà beaucoup reçu ce
	-- soir, le reroll d'untel en ferait meilleur usage…) : aux officiers de décider, à lui, à un autre présent, en
	-- Suicide King ou au désenchantement, avec un motif.
	-- Pareil quand tous les présents sont candidats : personne pour voter (un essai à deux, un petit groupe).
	if #a.choix <= 1 or a.nElecteurs == 0 then
		a.etat, a.fin, a.sansVote = "trancher", nil, true
		Raid.DiffuserAttribution(a)
		Raid.Annoncer(string.format("#%d objection de %s%s : %s, les officiers décident.", a.n, nom, a.motif and (" (« " .. a.motif .. " »)") or "",
			#a.choix <= 1 and "un seul candidat présent" or "tous les présents sont candidats, personne pour voter"))
		Rafraichir()
		if Raid.OuvrirDecision then Raid.OuvrirDecision(a) end
		return
	end
	local vote = Raid.Duree("vote")
	a.etat, a.fin, a.votes, a.duree = "vote", GetTime() + vote, {}, vote
	Diffuser("V", a.n, vote, a.quorum, a.nElecteurs, nom, table.concat(a.choix, ","), a.motif or "")
	local numeros = {}
	for k, c in ipairs(a.choix) do numeros[k] = k .. " " .. c end
	local motifTexte = a.motif and (" (« " .. a.motif .. " »)") or ""
	if Raid.Detaillees() then
		Raid.Annoncer(string.format("#%d objection de %s%s. Vote %s entre les candidats, « !vote %d <numéro> » : %s. Votent les non-candidats, quorum %d sur %d.",
			a.n, nom, motifTexte, Raid.TexteDuree(vote), a.n, table.concat(numeros, ", "), a.quorum, a.nElecteurs))
	else
		Raid.Annoncer(string.format("#%d objection de %s%s. Vote (%s) : « !vote %d <numéro> », %s.",
			a.n, nom, motifTexte, Raid.TexteDuree(vote), a.n, table.concat(numeros, ", ")))
	end
	C_Timer.After(vote, function () FinVote(a) end)
	Rafraichir()
	-- chez celui qui a annoncé : la fiche s'ouvre sur l'objection, pour suivre le vote (et y voter)
	if Raid.OuvrirFiche then Raid.OuvrirFiche(a) end
end

-- « Je le laisse » : un candidat renonce, pendant le délai ou le vote. Le proposé qui le laisse à un candidat présent
-- le lui donne ; sinon il sort des candidats du vote (s'il n'en reste qu'un, l'objet est à lui), ou, pendant le délai,
-- la proposition passe au suivant du calcul.
local function Laisser (a, nom, choix)
	if a.etat ~= "delai" and a.etat ~= "vote" then return end
	local presents = Raid.Presents()
	local r = Raid.Proposer(a.id, presents)
	local suivants = {}
	for _, c in ipairs(r and r.candidats or {}) do if c.nom ~= nom then suivants[#suivants + 1] = c.nom end end
	local pour = strtrim(tostring(choix or ""))
	local valide = false
	for _, c in ipairs(suivants) do if c:lower() == pour:lower() then pour, valide = c, true end end
	if a.etat == "vote" then
		local reste = {}
		for _, c in ipairs(a.choix) do if c ~= nom then reste[#reste + 1] = c end end
		if #reste == #a.choix then return end           -- il n'était pas candidat du vote
		for votant, c in pairs(a.votes) do if c == nom then a.votes[votant] = nil end end
		-- seul le proposé choisit à qui il le laisse ; un autre candidat se retire, et le vote continue sans lui
		if valide and nom == a.propose then Attribuer(a, pour, "wish", " (laissé par " .. nom .. ")") return end
		a.choix = reste
		if #reste == 1 then Attribuer(a, reste[1], "wish", " (" .. nom .. " le laisse)") return end
		Diffuser("V", a.n, math.max(1, math.floor(a.fin - GetTime())), a.quorum, a.nElecteurs, a.objecteurs[1] or "", table.concat(a.choix, ","), a.motif or "")
		Raid.Annoncer(string.format("#%d %s le laisse : vote entre %s.", a.n, nom, table.concat(a.choix, ", ")))
		Rafraichir()
		return
	end
	if nom ~= a.propose then return end
	if valide then Attribuer(a, pour, "wish", " (laissé par " .. nom .. ")") return end
	if #suivants == 0 then Raid.LancerSK(a, a.lien .. " : " .. nom .. " le laisse, Suicide King.", true) return end
	Attribuer(a, suivants[1], "wish", " (" .. nom .. " le laisse au suivant)")
end

-- Une objection, un vote ou un « je le veux » (Suicide King), venu du canal raid ou de la fenêtre d'un joueur
-- (Comm.lua) : mot = « objection », « vote », « pour », « sk » ou « passe » ; n = le numéro de l'annonce, ou nil.
function Raid.Recevoir (mot, n, expediteur, choix)
	local m = Raid.Identifier(expediteur, true)
	local nom = m and m.nom or Raid.Court(expediteur)
	if not nom then return end
	if mot == "sk" or mot == "passe" then
		local a = Visee(n, "sk")
		if not a then return end
		a.passes = a.passes or {}
		if mot == "sk" then
			a.interesses[nom], a.passes[nom] = true, nil
			-- l'ordre des déclarations départage ceux que la liste ne classe pas
			a.ordre = a.ordre or {}
			if not a.ordre[nom] then a.nOrdre = (a.nOrdre or 0) + 1 a.ordre[nom] = a.nOrdre end
		else a.passes[nom], a.interesses[nom] = true, nil end
		-- les déclarés, du mieux placé au moins bien : chacun voit qui est en tête (un envoi par seconde au plus)
		if not a.classementPrevu then
			a.classementPrevu = true
			C_Timer.After(1, function ()
				a.classementPrevu = nil
				if a.etat == "sk" then Diffuser("K", a.n, table.concat((Raid.ClassementSK(a)), ",")) end
			end)
		end
		Rafraichir()
		-- tout le monde a répondu (je le veux ou je passe) : inutile d'attendre la fin du temps
		if Raid.ToutLeMondeARepondu(a) then Raid.FinSK(a) end
		return
	end
	if mot == "objection" then
		local a = Visee(n, "delai")
		if a then Objecter(a, nom, choix) end
		return
	end
	if mot == "laisse" then
		local a = (n and Raid.attributions[n]) or Visee(nil, "delai") or Visee(nil, "vote")
		if a then Laisser(a, nom, choix) end
		return
	end
	local a = Visee(n, "vote")
	if not a or a.candidats[nom] then return end
	if a.electeurs and not a.electeurs[nom] then return end
	-- « !pour n » (ancienne forme) : la proposition ; sinon le numéro du candidat dans l'annonce, ou son nom
	local pour
	if mot == "pour" then pour = a.propose
	elseif mot == "vote" then
		local k, bas = tonumber(choix), strtrim(tostring(choix or "")):lower()
		if k then pour = a.choix[k]
		elseif bas ~= "" then
			for _, c in ipairs(a.choix) do
				local cb = c:lower()
				if cb == bas or cb:match("^%S+") == bas then
					if pour then pour = nil break end   -- deux candidats du même prénom : ambigu
					pour = c
				end
			end
		end
	end
	if not pour then return end
	a.votes[nom] = pour
	Rafraichir()
end

-- Un message du canal raid (ou de groupe) : « !objection n [motif] », « !vote n k », « !sk n », « !passe n » (et « !pour n »).
function Raid.Entendre (message, expediteur)
	message, expediteur = Propre(message), Propre(expediteur)
	if not message or not expediteur then return end
	local mot, n, reste = strtrim(message):match("^!(%a+)%s*(%d*)%s*(.-)$")
	mot = mot and mot:lower()
	if mot ~= "objection" and mot ~= "vote" and mot ~= "pour" and mot ~= "sk" and mot ~= "passe" and mot ~= "laisse" then return end
	-- « !vote 2 » : le candidat n° 2 du seul vote en cours
	if mot == "vote" and reste == "" then n, reste = nil, n end
	Raid.Recevoir(mot, tonumber(n), expediteur, reste)
end

for _, e in ipairs({ "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }) do
	Raid.Ecoute(e, function (message, expediteur) if #Raid.attributions > 0 then Raid.Entendre(message, expediteur) end end)
end

-- le dernier boss vaincu, noté avec l'objet tombé
Raid.Ecoute("ENCOUNTER_END", function (_, nom, _, _, reussi) if reussi == 1 then Raid.dernierBoss = Propre(nom) end end)

-- La décision des officiers, pour le raid et le progress, à tout moment avant l'attribution (pendant le délai, le vote,
-- ou après une égalité) : à un candidat, en Suicide King ou au désenchantement, avec un motif obligatoire.
local FINS_EN_COURS = { delai = true, vote = true, sk = true, trancher = true }
local DECIDABLE = { delai = true, vote = true, trancher = true }
Raid.Decidable = function (a) return a and DECIDABLE[a.etat] or false end
function Raid.Decider (a, nom, voie, motif)
	if not Raid.PeutGerer() then Msg("décision " .. Raid.QuiPeut() .. ".") return false end
	if not DECIDABLE[a.etat] then Msg("rien à trancher pour #" .. a.n .. ".") return false end
	motif = strtrim(motif or "")
	if motif == "" then Msg("une décision demande un motif.") return false end
	Raid.Noter("D", { proposition = a.evenementO, attributaire = nom or "", officier = Raid.MonNom(), motif = motif })
	a.decision = true               -- une décision s'annonce toujours avec son motif
	a.tranche = true
	if voie == "wish" and nom and not (a.candidats and a.candidats[nom]) then
		-- à un présent qui ne l'avait pas en liste : un partage du butin (voie « partage » : ses compteurs repartent de
		-- zéro, le candidat qui ne reçoit pas n'y perd rien)
		Attribuer(a, nom, "partage", " en partage du butin, sur décision des officiers : " .. motif)
	elseif voie == "wish" then
		Attribuer(a, nom, "wish", " sur décision des officiers : " .. motif)
	elseif voie == "sk" then
		Raid.LancerSK(a, a.lien .. " : décision des officiers (" .. motif .. "), Suicide King.", true)
	else
		Raid.Desenchanter(a, " sur décision des officiers : " .. motif)
	end
	return true
end

-- Un joueur qui recharge (ou arrive) demande où en est la soirée : on lui renvoie l'état des annonces récentes et en
-- cours, comme au moment de les faire (A, V, S, K, R). Les clients qui les ont déjà ignorent ce qu'ils connaissent.
-- Une seule reprise à la fois, les messages espacés.
local renvoi = false
function Raid.RenvoyerEtat ()
	if renvoi or #Raid.attributions == 0 or not Raid.PeutGerer() then return end
	renvoi = true
	local file = {}
	local premier = math.max(1, #Raid.attributions - 9)
	for n, a in ipairs(Raid.attributions) do
		local actif = a.etat == "delai" or a.etat == "vote" or a.etat == "sk" or a.etat == "trancher"
		if not actif and n >= premier then
			-- déjà tranché : le résultat seul (avec l'objet, pour qui ne connaissait pas l'annonce)
			file[#file + 1] = { "R", a.n, a.etat, a.attributaire or "", a.id or "" }
		elseif actif then
			local reste = a.fin and math.max(1, math.floor(a.fin - GetTime())) or 1
			-- un Suicide King né d'un « je le laisse » garde son proposé : c'est l'état qui dit quoi renvoyer
			if a.etat ~= "sk" and a.propose and a.propose ~= "?" then
				local secondes = a.etat == "delai" and reste or 1
				file[#file + 1] = { "A", a.n, a.id, a.propose, secondes, CandidatsDits(a, secondes), Raid.ChaineObjet(a.lien) }
				file[#file + 1] = { "C", "x", a.n, ScoresDits(a) }
			else
				file[#file + 1] = { "S", a.n, a.id, a.etat == "sk" and reste or 1, Raid.ChaineObjet(a.lien) }
			end
			if a.etat == "vote" then
				file[#file + 1] = { "V", a.n, reste, a.quorum or 1, a.nElecteurs or 1, a.objecteurs[1] or "", table.concat(a.choix or {}, ","), a.motif or "" }
			elseif a.etat == "sk" then
				file[#file + 1] = { "K", a.n, table.concat((Raid.ClassementSK(a)), ",") }
			end
			if a.etat == "trancher" then file[#file + 1] = { "R", a.n, a.etat, a.attributaire or "", a.id or "" } end
		end
	end
	for k, m in ipairs(file) do
		C_Timer.After(k * 0.5, function () Diffuser(unpack(m)) end)
	end
	C_Timer.After(#file * 0.5 + 8, function () renvoi = false end)
end

-- ce qu'affiche la fenêtre pour une attribution
function Raid.EtatAttribution (a)
	local reste = a.fin and math.max(0, math.floor(a.fin - GetTime())) or 0
	local chrono = string.format("%d:%02d", math.floor(reste / 60), reste % 60)
	if a.etat == "delai" then return "#" .. a.n .. " " .. a.propose .. " — objections encore " .. chrono end
	if a.etat == "vote" then
		local _, votants, tete = Raid.Decompte(a)
		return string.format("#%d vote %s : %d votant%s, quorum %d%s", a.n, chrono, votants, votants > 1 and "s" or "", a.quorum,
			#tete == 1 and (" · en tête : " .. tete[1]) or #tete > 1 and " · égalité en tête" or "")
	end
	if a.etat == "trancher" then return "#" .. a.n .. " : aux officiers de trancher" end
	local remise = a.remis and (a.remis == a.attributaire and " — remis" or (" — remis à " .. a.remis .. " !")) or ""
	if a.etat == "attribue" then return "#" .. a.n .. " attribué à " .. a.attributaire .. (remise ~= "" and remise or " — à remettre") end
	if a.etat == "sk" then
		local n = 0
		for _ in pairs(a.interesses) do n = n + 1 end
		local tete = Raid.ClassementSK and Raid.ClassementSK(a)[1]
		return string.format("#%d Suicide King %s : %d intéressé%s%s", a.n, chrono, n, n > 1 and "s" or "", tete and (" · en tête : " .. tete) or "")
	end
	if a.etat == "de" then return "#" .. a.n .. " désenchantement" .. (a.attributaire and (" : " .. a.attributaire) or "") .. remise end
	if a.etat == "banque" then return "#" .. a.n .. " pour la banque" end
	if a.etat == "rand" then
		local c = Raid.ClassementRand(a)
		return string.format("#%d au rand : %d jet%s%s", a.n, #c, #c > 1 and "s" or "", c[1] and (" · en tête : " .. c[1].nom .. " (" .. c[1].jet .. ")") or "")
	end
	return ""
end

-- La fin d'un essai (/opus raid oublier) : ses annonces ne restent pas à remettre. Un tour encore en cours les garde
-- (son minuteur tourne) ; rend vrai si tout est effacé.
function Raid.OublierAttributions ()
	for _, a in ipairs(Raid.attributions) do if FINS_EN_COURS[a.etat] then return false end end
	wipe(Raid.attributions)
	if Raid.db.soiree then Raid.db.soiree.attributionsGardees = nil end
	return true
end

-- Un essai fait seul ne suit pas dans un groupe : sans cela, ses faux objets restaient « à remettre » dans la soirée
-- d'après, et l'échange automatique tentait de les poser.
Raid.Ecoute("GROUP_JOINED", function ()
	local s = Raid.db and Raid.db.soiree
	if #Raid.attributions == 0 or (s and s.guilde) then return end
	if Raid.OublierAttributions() then
		if Raid.ViderButin then Raid.ViderButin() end
		if Raid.RafraichirButin then Raid.RafraichirButin() end
	end
end)

-- À la déconnexion (et à chaque rechargement), les attributions de la soirée sont gardées telles quelles, avec l'heure
-- de fin de chaque tour en cours ; elles reprennent au retour.
local FINS = { delai = function (a) FinDelai(a) end, vote = function (a) FinVote(a) end, sk = function (a) Raid.FinSK(a) end }
Raid.Ecoute("PLAYER_LOGOUT", function ()
	local s = Raid.db.soiree
	if not s or #Raid.attributions == 0 then return end
	for _, a in ipairs(Raid.attributions) do
		a.finT = a.fin and (time() + math.floor(a.fin - GetTime() + 0.5)) or nil
		a.classementPrevu = nil
	end
	s.attributionsGardees = Raid.attributions
end)

-- Au retour : les tours en cours reprennent avec le temps qui leur restait ; un tour fini pendant l'absence se termine
-- comme il l'aurait fait (le délai sans objection attribue, le vote compte ses voix, le Suicide King classe).
local function Reprendre (s)
	Raid.attributions = s.attributionsGardees
	s.attributionsGardees = nil
	local reprises, finies = 0, 0
	for _, a in ipairs(Raid.attributions) do
		local fin = FINS[a.etat]
		if fin then
			local reste = (a.finT or 0) - time()
			if reste > 1 then
				a.fin = GetTime() + reste
				C_Timer.After(reste, function () fin(a) end)
				reprises = reprises + 1
			else
				-- le groupe se relit d'abord (présents, électeurs)
				C_Timer.After(3, function () fin(a) end)
				finies = finies + 1
			end
		end
	end
	Msg(string.format("soirée reprise : %d annonce%s, %d tour%s en cours repris, %d terminé%s pendant le rechargement.",
		#Raid.attributions, #Raid.attributions > 1 and "s" or "", reprises, reprises > 1 and "s" or "", finies, finies > 1 and "s" or ""))
	-- les joueurs se recalent sur l'état repris
	C_Timer.After(5, function () if IsInGroup() and Raid.RenvoyerEtat then Raid.RenvoyerEtat() end end)
	Rafraichir()
end

-- Après un rechargement en cours de soirée, les attributions reprennent (ci-dessus) ; sans elles (une version d'avant),
-- elles se relisent dans le journal : les remises restent suivies, et une annonce qui n'avait pas abouti est à trancher.
Raid.Ecoute("PLAYER_LOGIN", function ()
	local s = Raid.db.soiree
	if not s or time() - (s.derniere or 0) > 6 * 3600 or #Raid.attributions > 0 then return end
	-- une soirée fermée ne reprend pas ses tours ; ses objets attribués pas encore remis restent suivis (on ferme, on
	-- recharge pour envoyer le rapport, puis on distribue par échange : la remise doit encore se noter)
	if not Raid.db.ouverte then
		for _, a in ipairs(s.attributionsGardees or {}) do
			if (a.etat == "attribue" or a.etat == "de" or a.etat == "banque") and a.attributaire and not a.remis then
				a.n = #Raid.attributions + 1
				Raid.attributions[a.n] = a
			end
		end
		s.attributionsGardees = nil
		return
	end
	if s.attributionsGardees and #s.attributionsGardees > 0 then Reprendre(s) return end
	local par, i = {}, Raid.db.instantane
	for _, e in ipairs(s.evenements) do
		if e.lettre == "T" then
			local a = { n = #Raid.attributions + 1, id = e.item, lien = Raid.LienDe(e.item), votes = {}, objecteurs = {},
				candidats = {}, interesses = {}, evenementT = e.id, etat = "trancher", propose = "?" }
			for _, c in ipairs(i and i.souhaits[e.item] or {}) do a.candidats[c.nom] = true end
			Raid.attributions[a.n], par[e.id] = a, a
		elseif e.lettre == "O" and par[e.tombe] then
			local a = par[e.tombe]
			a.evenementO, a.propose, par[e.id] = e.id, e.candidat, a
		elseif e.lettre == "A" and par[e.tombe] then
			local a = par[e.tombe]
			-- « divers » (hors butin, donné directement) : remis à quelqu'un, comme les autres attributions
			a.etat = (e.voie == "wish" or e.voie == "sk" or e.voie == "partage" or e.voie == "divers") and "attribue" or e.voie
			a.divers = e.voie == "divers" or nil
			a.attributaire = e.attributaire ~= "" and e.attributaire or nil
			a.evenementA, par[e.id] = e.id, a
		elseif e.lettre == "M" and par[e.attribution] then
			par[e.attribution].remis = e.destinataire
		elseif e.lettre == "K" and e.nature == "delai_proche" and par[e.attribution] then
			par[e.attribution].alerte = true
		end
	end
	local interrompues = {}
	for _, a in ipairs(Raid.attributions) do if a.etat == "trancher" then interrompues[#interrompues + 1] = "#" .. a.n end end
	if #Raid.attributions > 0 then
		Msg(string.format("soirée reprise : %d annonce%s relue%s dans le journal.", #Raid.attributions,
			#Raid.attributions > 1 and "s" or "", #Raid.attributions > 1 and "s" or ""))
	end
	if #interrompues > 0 then
		Msg("|cffffd100interrompues par le rechargement|r : " .. table.concat(interrompues, ", ") .. ", à trancher (/opus raid trancher n).")
	end
end)

Raid.Commande("trancher", "trancher <n>", "la décision des officiers pour l'annonce n° n (après un vote renversé ou un rechargement)", function (texte)
	local a = Raid.attributions[tonumber(texte) or 0]
	if not a then Msg("usage : /opus raid trancher <n> (les numéros : /opus raid soir)") return end
	if a.etat ~= "trancher" then Msg("rien à trancher pour #" .. a.n .. ".") return end
	Raid.OuvrirDecision(a)
end)

-- (« objections », l'ancien nom de la commande, marche encore : Raid.lua)
local ETATS = { delai = "délai d'objection", vote = "vote", sk = "Suicide King", trancher = "aux officiers", attribue = "attribué", de = "désenchanté", banque = "banque" }
Raid.Commande("soir", "soir", "les objets de la soirée et leur état (la même liste que l'onglet « Ce soir »)", function ()
	local soir = Raid.ButinDuSoir and Raid.ButinDuSoir() or {}
	if #soir == 0 then Msg("aucune annonce ce soir.") return end
	for _, e in ipairs(soir) do
		DEFAULT_CHAT_FRAME:AddMessage("  " .. (e.lien or "?") .. " : " .. (e.a and Raid.EtatAttribution(e.a)
			or ("#" .. (e.n or "?") .. " " .. (ETATS[e.etat] or e.etat or "?") .. (e.qui and e.qui ~= "" and (" » " .. e.qui) or ""))))
	end
end)

-- ------------------------------------------------------------------------------------------------- Au rand (invités)
-- Une soirée avec des invités (des joueurs hors de la guilde, sans l'addon ni nos listes) : quand un invité se dit
-- intéressé par un objet, le maître du butin le met « au rand » au lieu de l'annoncer. Tous les intéressés, membres et
-- invités, font le /rand du jeu ; l'addon lit les jets (le premier de chacun, de 1 à 100) et montre le classement.
-- Rien ne part tout seul : le maître du butin donne au meilleur jet, ou au suivant (un invité déjà servi ce soir).
--   un membre gagne : l'objet dans sa liste compte comme un objet de liste reçu (voie « wish », avec au rapport un O
--                     dont les « scores » sont les jets, et un D « au rand ») ; sinon comme un Suicide King gagné
--                     (voie « sk » : il descend derrière les présents) ;
--   un invité gagne : voie « invite » : ni prio perdue ni Suicide King.
local DUREE_RAND = 30
local motifJet
local function MotifJet ()
	if motifJet then return motifJet end
	-- « %s obtient un %d (%d-%d) » (ou « %1$s … » selon la langue) → un motif Lua
	local m = (RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"):gsub("%%%d%$", "%%")
	m = m:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	m = m:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
	motifJet = "^" .. m .. "$"
	return motifJet
end

-- membre de la guilde (d'après le roster) ou invité
function Raid.EstInvite (nom) return not (Raid.Identifier and Raid.Identifier(nom)) end

-- ce qu'un joueur a déjà reçu ce soir (toutes voies) : pour le « +1 » d'un invité
function Raid.RecusCeSoir (nom)
	local n = 0
	local s = Raid.db.soiree
	for _, e in ipairs(s and s.evenements or {}) do
		if e.lettre == "A" and e.attributaire == nom and e.voie ~= "de" and e.voie ~= "banque" and e.t >= (s.debut or 0) then n = n + 1 end
	end
	return n
end

function Raid.LancerRand (o)
	local actif, raison = Raid.Actif()
	if not actif then Msg(raison .. ".") return nil end
	if not Raid.PeutGerer() then Msg("mettre un objet au rand " .. Raid.QuiPeut() .. ".") return nil end
	if o.attribution then return o.attribution end
	Soiree(true)
	local a = { n = #Raid.attributions + 1, lien = o.lien, id = o.id, source = o.source, votes = {}, objecteurs = {}, candidats = {}, jets = {}, rangJet = {} }
	Raid.attributions[a.n] = a
	local noms = {}
	for p in pairs(Raid.Presents() or {}) do noms[#noms + 1] = p end
	table.sort(noms)
	a.evenementT = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = o.id, presents = noms })
	a.etat, a.fin, a.duree = "rand", GetTime() + DUREE_RAND, DUREE_RAND
	o.attribution = a
	Raid.Annoncer(string.format("#%d %s : au /rand pour les intéressés, membres et invités (%s). Un seul jet, de 1 à 100.", a.n, o.lien, Raid.TexteDuree(DUREE_RAND)))
	C_Timer.After(DUREE_RAND, function ()
		if a.etat ~= "rand" then return end
		local c = Raid.ClassementRand(a)
		Msg(#c == 0 and ("#" .. a.n .. " : personne n'a fait de jet. Donne-le autrement (annule le rand), ou attends un jet.")
			or string.format("#%d : %d jet%s, en tête %s (%d)%s. À toi de le donner.", a.n, #c, #c > 1 and "s" or "", c[1].nom, c[1].jet, c[1].invite and ", invité" or ""))
		Rafraichir()
	end)
	Rafraichir()
	return a
end

-- Les jets, du meilleur au moins bon : { nom, jet, invite, recus (ce soir) }. À jet égal, le premier lancé.
function Raid.ClassementRand (a)
	local c = {}
	for nom, jet in pairs(a.jets or {}) do c[#c + 1] = { nom = nom, jet = jet, invite = Raid.EstInvite(nom), recus = Raid.RecusCeSoir(nom) } end
	table.sort(c, function (x, y)
		if x.jet ~= y.jet then return x.jet > y.jet end
		return (a.rangJet[x.nom] or 0) < (a.rangJet[y.nom] or 0)
	end)
	return c
end

-- Un jet lu dans le chat : il va au plus ancien rand ouvert où ce joueur n'a pas encore lancé.
function Raid.NoterJet (nom, jet, mini, maxi)
	jet, mini, maxi = tonumber(jet), tonumber(mini), tonumber(maxi)
	if not nom or not jet or mini ~= 1 or maxi ~= 100 then return false end
	nom = (Raid.Nomme and Raid.Nomme(nom)) or nom
	for _, a in ipairs(Raid.attributions) do
		if a.etat == "rand" and a.jets and not a.jets[nom] then
			local n = 0
			for _ in pairs(a.jets) do n = n + 1 end
			a.jets[nom], a.rangJet[nom] = jet, n + 1
			Rafraichir()
			return true
		end
	end
	return false
end
Raid.Ecoute("CHAT_MSG_SYSTEM", function (texte)
	if type(texte) ~= "string" or (issecretvalue and issecretvalue(texte)) then return end
	local actif = false
	for _, a in ipairs(Raid.attributions or {}) do if a.etat == "rand" then actif = true break end end
	if not actif then return end
	local nom, jet, mini, maxi = texte:match(MotifJet())
	if nom then Raid.NoterJet(nom, jet, mini, maxi) end
end)

-- Le maître du butin donne l'objet : au meilleur jet (nom absent), ou à un autre du classement.
function Raid.DonnerRand (a, nom)
	if not Raid.PeutGerer() then Msg("attribution " .. Raid.QuiPeut() .. ".") return false end
	if not a or a.etat ~= "rand" then return false end
	local c = Raid.ClassementRand(a)
	if #c == 0 then Msg("#" .. a.n .. " : personne n'a encore fait de jet.") return false end
	nom = nom or c[1].nom
	local jet = a.jets[nom]
	if not jet then Msg(nom .. " n'a pas fait de jet pour #" .. a.n .. ".") return false end
	local suite = nom ~= c[1].nom and string.format(" ; le meilleur jet était %s, %d", c[1].nom, c[1].jet) or ""
	a.decision = true               -- toujours annoncé avec son comment
	if Raid.EstInvite(nom) then
		Attribuer(a, nom, "invite", string.format(" (invité, au rand : %d%s)", jet, suite))
		return true
	end
	local enListe = false
	local i = Raid.db.instantane
	for _, w in ipairs(i and not i.essai and i.souhaits[a.id] or {}) do
		if w.nom == nom and not Raid.DejaRecu(nom, a.id) then enListe = true end
	end
	if enListe then
		local scores = {}
		for _, x in ipairs(c) do scores[#scores + 1] = string.format("%s:%.1f", x.nom, x.jet) end
		a.evenementO = Raid.Noter("O", { tombe = a.evenementT, candidat = nom, scores = scores })
		Raid.Noter("D", { proposition = a.evenementO, attributaire = nom, officier = Raid.MonNom(), motif = "au rand (" .. jet .. ")" })
		Attribuer(a, nom, "wish", string.format(" (au rand : %d ; objet de sa liste%s)", jet, suite))
	else
		local s = Soiree()
		Raid.Suicide(s.sk, nom, Raid.Presents())
		s.skBouge = true
		Attribuer(a, nom, "sk", string.format(" (au rand : %d ; hors de sa liste, compté comme un Suicide King%s)", jet, suite))
	end
	return true
end

-- Personne n'en veut finalement, ou erreur de clic : l'objet redevient « à annoncer ».
function Raid.AnnulerRand (a, o)
	if not Raid.PeutGerer() then Msg("annuler " .. Raid.QuiPeut() .. ".") return false end
	if not a or a.etat ~= "rand" then return false end
	a.etat, a.fin = "annule", nil
	if o and o.attribution == a then o.attribution = nil end
	Raid.Annoncer(string.format("#%d %s : rand annulé.", a.n, a.lien))
	Rafraichir()
	return true
end
