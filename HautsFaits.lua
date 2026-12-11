-- HautsFaits.lua : les hauts faits de la guilde. Ils sont créés et accordés par les officiers sur le site ; le client
-- opus-bridge les apporte dans le flux (OpusBridgeFeed.hautsfaits) : le catalogue (un haut fait secret que l'on n'a pas
-- y arrive masqué) et, pour chaque joueur, ses persos et ses obtenus. Un haut fait appartient au joueur : tous ses
-- persos le portent. L'addon ne fait que les montrer, et prévient quand un nouveau nous arrive.
-- Sans bridge : les addons qui l'ont relaient à la guilde une version publique (tous les secrets masqués, sans leurs
-- notes) ; elle est gardée (OpusDB.hautsFaitsRelais) et montrée à qui n'a pas de flux à lui, ou un flux bien plus vieux.
-- Messages : « U » (en-tête : date, nombre d'enregistrements, empreinte), « u » (enregistrements), « h » (rattrapage).
local _, Opus = ...

local ICONES = "Interface\\Icons\\"
local SECRET = "inv_misc_questionmark"
local PREFERER_LOCAL = 6 * 3600       -- un relais n'éclipse notre propre flux que s'il est bien plus récent
local MAX_ENREG = 3000
local catalogue, parId, parPerso, lu = {}, {}, {}, nil

local function Cle (nom) return (tostring(nom or ""):match("^[^-]+") or ""):lower() end

-- le relais gardé pour la guilde : { t, h, par, catalogue, joueurs } (même forme que le bloc du flux)
local function Relais ()
	local db, g = Opus.db, GetGuildInfo and GetGuildInfo("player")
	return db and g and type(db.hautsFaitsRelais) == "table" and db.hautsFaitsRelais[g] or nil
end

-- notre flux à nous (le bridge), et sa date
local function Local ()
	local f = type(OpusBridgeFeed) == "table" and OpusBridgeFeed or nil
	if not f or type(f.hautsfaits) ~= "table" then return nil, 0 end
	return f.hautsfaits, tonumber(f.maj) or tonumber(f.recu) or 0
end

-- ce que l'on montre : notre flux, sauf s'il manque ou si un relais est bien plus récent
local function Source ()
	local bloc, t = Local()
	local r = Relais()
	if r and (not bloc or r.t > t + PREFERER_LOCAL) then return r, r.t end
	return bloc, t
end

-- relit la source quand elle change (le flux est remplacé en entier à chaque relevé, le relais à chaque réception)
local function Lire ()
	local bloc = Source()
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

-- Les phrases secrètes : qui écrit une phrase dans le canal de guilde voit aussitôt son haut fait, « en attente du site ».
-- Le flux dit à quel haut fait mène chaque empreinte (motsHf : rien de la phrase) ; le site reste seul à l'accorder,
-- quand un bridge lui a envoyé la phrase relevée. OpusDB.hautsFaitsAttente : { [id] = date } ; retiré dès que le site l'a
-- accordé, ou au bout d'une semaine.
local ATTENTE_MAX = 7 * 86400

local function DejaObtenu (id)
	for _, o in ipairs((Opus.HautsFaitsDe(Opus.MonNom()))) do
		if o.hf.id == id then return true end
	end
	return false
end

-- les hauts faits en attente du site, pour moi : { [id] = date }
function Opus.HautsFaitsEnAttente ()
	local a = Opus.db and type(Opus.db.hautsFaitsAttente) == "table" and Opus.db.hautsFaitsAttente or nil
	if not a then return {} end
	Lire()
	local out = {}
	for k, t in pairs(a) do
		local id = tonumber(k)
		if not id or not parId[id] or DejaObtenu(id) or time() - (tonumber(t) or 0) > ATTENTE_MAX then
			a[k] = nil
		else
			out[id] = tonumber(t)
		end
	end
	return out
end

-- Temoins.lua : je viens d'écrire en guilde une phrase dont l'empreinte est e
function Opus.PhraseEcrite (e)
	local bloc = Local()
	local liens = type(bloc) == "table" and type(bloc.motsHf) == "table" and bloc.motsHf or {}
	local id
	for _, x in ipairs(liens) do
		if type(x) == "table" and x.h == e then id = tonumber(x.id) break end
	end
	Lire()
	local hf = id and parId[id]
	if not hf or not Opus.db or Opus.HautsFaitsEnAttente()[id] or DejaObtenu(id) then return end
	Opus.db.hautsFaitsAttente = type(Opus.db.hautsFaitsAttente) == "table" and Opus.db.hautsFaitsAttente or {}
	Opus.db.hautsFaitsAttente[id] = time()
	-- déjà annoncé : pas une seconde notification quand le site l'aura accordé
	if type(Opus.db.hautsFaitsVus) == "table" then Opus.db.hautsFaitsVus[id] = true end
	if Opus.Notification then
		Opus.Notification("Haut fait de guilde", "|T" .. hf.icone .. ":16:16|t " .. hf.titre .. " (+" .. hf.points .. ") : en attente du site",
			function () if Opus.OuvrirHautsFaits then Opus.OuvrirHautsFaits() end end)
	end
	if Opus.Rafraichir then Opus.Rafraichir() end
end

-- La bulle d'un haut fait : titre, description, points, et qui l'a.
function Opus.BulleHautFait (cadre, hf, obtenu)
	GameTooltip:SetOwner(cadre, "ANCHOR_RIGHT")
	GameTooltip:SetText(hf.titre, 1, 0.82, 0)
	if hf.desc ~= "" then GameTooltip:AddLine(hf.desc, 1, 1, 1, true) end
	GameTooltip:AddLine(hf.points .. " point" .. (hf.points > 1 and "s" or "") .. (hf.cat ~= "" and (" · " .. hf.cat) or ""), 0.6, 0.6, 0.6)
	if obtenu then
		GameTooltip:AddLine(" ")
		if obtenu.attente then
			GameTooltip:AddLine("Obtenu le " .. date("%d/%m/%Y", obtenu.le) .. ", en attente du site : confirmé dès qu'un bridge l'aura relevé (après un /reload).", 1, 0.82, 0, true)
		else
			GameTooltip:AddLine("Obtenu le " .. (obtenu.le and date("%d/%m/%Y", obtenu.le) or "?") .. (obtenu.note and (" · " .. obtenu.note) or ""), 0.25, 1, 0.25, true)
		end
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

------------------------------------------------------------------------
-- le relais entre addons
------------------------------------------------------------------------

-- la version publique d'un bloc : chaque secret masqué (même ceux qu'on a), pas de note sur un secret
local function Publique (bloc)
	local cat, secrets, joueurs = {}, {}, {}
	for _, h in ipairs(type(bloc.catalogue) == "table" and bloc.catalogue or {}) do
		local id = tonumber(h.id)
		if id then
			if h.secret == true then
				secrets[id] = true
				cat[#cat + 1] = { id = id, titre = "Haut fait secret", desc = "", icone = SECRET, points = tonumber(h.points) or 0, cat = h.cat or "", secret = true }
			else
				cat[#cat + 1] = { id = id, titre = h.titre or "?", desc = h.desc or "", icone = h.icone or SECRET, points = tonumber(h.points) or 0, cat = h.cat or "", sous = h.sous, secret = false }
			end
		end
	end
	for _, j in ipairs(type(bloc.joueurs) == "table" and bloc.joueurs or {}) do
		local o = {}
		for _, x in ipairs(type(j.obtenus) == "table" and j.obtenus or {}) do
			local id = tonumber(x.id)
			if id then o[#o + 1] = { id = id, le = tonumber(x.le), note = not secrets[id] and type(x.note) == "string" and x.note ~= "" and x.note or nil } end
		end
		local p = {}
		for _, n in ipairs(type(j.persos) == "table" and j.persos or {}) do p[#p + 1] = tostring(n) end
		joueurs[#joueurs + 1] = { persos = p, obtenus = o }
	end
	return { catalogue = cat, joueurs = joueurs }
end

local function Coupe (s, max)
	if #s <= max then return s end
	return (s:sub(1, max):gsub("[\192-\255][\128-\191]*$", ""))
end
-- un champ d'un enregistrement : sans les séparateurs des messages ; Liste : sans ceux des listes non plus
local function Champ (s, max) return Coupe((tostring(s or ""):gsub("[;~=|]", " ")), max or 60) end
local function Liste (s, max) return Coupe((tostring(s or ""):gsub("[;~=|,/]", " ")), max or 24) end

local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Base36 (n)
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then return "0" end
	local t = ""
	while n > 0 do local r = n % 36 t = B36:sub(r + 1, r + 1) .. t n = (n - r) / 36 end
	return t
end

-- même calcul que les liaisons Discord : somme pondérée des octets, modulo 65521
local function Empreinte (liste)
	local s, t = table.concat(liste, "~"), 0
	for i = 1, #s do t = (t + s:byte(i) * ((i - 1) % 7 + 1)) % 65521 end
	return ("%04x"):format(t)
end

local TAILLE = 200     -- un enregistrement, au plus (un message en porte au moins un, avec son en-tête)

-- les enregistrements d'un bloc public : « c=… » par haut fait, « j=k=persos=obtenus » par joueur (en morceaux)
local function Enregistrements (pub)
	local liste = {}
	for _, h in ipairs(pub.catalogue) do
		local debut = table.concat({ "c", h.id, h.points, h.secret and 1 or 0, Champ(h.icone, 60), Champ(h.cat, 30), Champ(h.sous or "", 30), Champ(h.titre, 60) }, "=") .. "="
		liste[#liste + 1] = debut .. Champ(h.desc, math.max(0, TAILLE - #debut))
	end
	for k, j in ipairs(pub.joueurs) do
		local noms, long = {}, 0
		for _, n in ipairs(j.persos) do
			local x = Liste(n, 24)
			if long + #x + 1 > 100 then break end
			noms[#noms + 1], long = x, long + #x + 1
		end
		local debut = "j=" .. k .. "=" .. table.concat(noms, ",") .. "="
		local morceau, long = {}, #debut
		for _, o in ipairs(j.obtenus) do
			local x = o.id .. "/" .. Base36(o.le) .. (o.note and ("/" .. Liste(o.note, 24)) or "")
			if #morceau > 0 and long + #x + 1 > TAILLE then
				liste[#liste + 1] = debut .. table.concat(morceau, ",")
				morceau, long = {}, #debut
			end
			morceau[#morceau + 1] = x
			long = long + #x + 1
		end
		liste[#liste + 1] = debut .. table.concat(morceau, ",")
	end
	return liste
end

-- relire des enregistrements en bloc public
local function Decoder (liste)
	local cat, joueurs, parK = {}, {}, {}
	for _, r in ipairs(liste) do
		local genre = r:sub(1, 2)
		if genre == "c=" then
			local id, points, secret, icone, c, sous, titre, desc = r:match("^c=(%d+)=(%d+)=([01])=([^=]*)=([^=]*)=([^=]*)=([^=]*)=(.*)$")
			if id then
				cat[#cat + 1] = { id = tonumber(id), points = tonumber(points), secret = secret == "1", icone = icone ~= "" and icone or SECRET, cat = c,
					sous = sous ~= "" and sous or nil, titre = titre, desc = desc }
			end
		elseif genre == "j=" then
			local k, noms, obtenus = r:match("^j=(%d+)=([^=]*)=(.*)$")
			if k then
				local j = parK[k]
				if not j then
					j = { persos = {}, obtenus = {} }
					for n in noms:gmatch("[^,]+") do j.persos[#j.persos + 1] = n end
					parK[k] = j
					joueurs[#joueurs + 1] = j
				end
				for x in obtenus:gmatch("[^,]+") do
					local id, le, note = x:match("^(%d+)/(%w+)/?(.*)$")
					if id then j.obtenus[#j.obtenus + 1] = { id = tonumber(id), le = tonumber(le, 36), note = note ~= "" and note or nil } end
				end
			end
		end
	end
	return { catalogue = cat, joueurs = joueurs }
end

local function Garder (pub, t, h, par)
	local g = GetGuildInfo and GetGuildInfo("player")
	if not Opus.db or not g then return end
	Opus.db.hautsFaitsRelais = Opus.db.hautsFaitsRelais or {}
	Opus.db.hautsFaitsRelais[g] = { t = t, h = h, par = par, catalogue = pub.catalogue, joueurs = pub.joueurs }
end

-- envoyer à la guilde ce que l'on a de mieux : notre flux (rendu public), sinon le relais reçu
local function Diffuser ()
	if not Opus.Envoyer or not IsInGuild or not IsInGuild() then return end
	local bloc, t = Source()
	if not bloc then return end
	local liste = Enregistrements(bloc == Relais() and bloc or Publique(bloc))
	if #liste == 0 or #liste > MAX_ENREG then return end
	local h = Empreinte(liste)
	Opus.Envoyer(table.concat({ "U", t, #liste, h, Champ(Opus.MonNom(), 48) }, ";"))
	local entete = "u;" .. t .. ";" .. h
	local message = entete
	for i, r in ipairs(liste) do
		local x = i .. ":" .. r
		if #message + 1 + #x > (Opus.MAX_MSG or 250) then Opus.Envoyer(message) message = entete end
		message = message .. "~" .. x
	end
	if message ~= entete then Opus.Envoyer(message) end
end
Opus.DiffuserHautsFaits = Diffuser

local enCours = {}     -- [t;h] = { n, par, recus = { [i] = enregistrement } }
local Prevenir         -- (plus bas)

local function Complet (cle)
	local r = enCours[cle]
	if not r or not r.n then return end
	for i = 1, r.n do if not r.recus[i] then return end end
	enCours[cle] = nil
	local liste = {}
	for i = 1, r.n do liste[i] = r.recus[i] end
	if Empreinte(liste) ~= r.h then return end
	local actuel = Relais()
	if actuel and (actuel.t >= r.t or actuel.h == r.h) then return end
	Garder(Decoder(liste), r.t, r.h, r.par)
	if Opus.Rafraichir then Opus.Rafraichir() end
	if Prevenir then Prevenir(true) end
end

local function Recu (t, h)
	local cle = t .. ";" .. h
	local r = enCours[cle] or { recus = {}, t = t, h = h }
	enCours[cle] = r
	return r, cle
end

if Opus.recepteurs then
	Opus.recepteurs.U = function (_, champs, _, canal)
		local t, n, h = tonumber(champs[2]), tonumber(champs[3]), champs[4]
		if canal ~= "GUILD" or not t or not n or n < 1 or n > MAX_ENREG or not h or not h:match("^%x%x%x%x$") then return end
		local actuel = Relais()
		if actuel and (actuel.t >= t or actuel.h == h) then return end
		local r, cle = Recu(t, h)
		r.n, r.par = n, champs[5] ~= "" and champs[5] or nil
		Complet(cle)
	end

	Opus.recepteurs.u = function (enregistrements, champs, _, canal)
		local t, h = tonumber(champs[2]), champs[3]
		if canal ~= "GUILD" or not t or not h then return end
		local r, cle = Recu(t, h)
		for i = 2, #enregistrements do
			local k, x = enregistrements[i]:match("^(%d+):(.+)$")
			k = tonumber(k)
			if k and k <= MAX_ENREG then r.recus[k] = x end
		end
		Complet(cle)
	end

	-- une demande de rattrapage : qui a plus récent répond (un seul, Opus.Repondre)
	Opus.recepteurs.h = function (_, champs, _, canal)
		local _, t = Source()
		if canal ~= "GUILD" or t <= (tonumber(champs[2]) or 0) then return end
		Opus.Repondre(champs[3], "GUILD", Diffuser)
	end
end

-- À la connexion, une fois la guilde connue : demander ce qui nous manque ; et si notre flux a changé depuis ce que la
-- guilde a reçu, le diffuser
local function Connexion ()
	if not Opus.Envoyer or not IsInGuild or not IsInGuild() then return end
	local _, t = Source()
	Opus.Envoyer(table.concat({ "h", t, Opus.NouvelId() }, ";"))
	local bloc, tl = Local()
	if not bloc then return end
	local liste = Enregistrements(Publique(bloc))
	local h, actuel = Empreinte(liste), Relais()
	if actuel and (actuel.h == h or actuel.t >= tl) then return end
	Garder(Publique(bloc), tl, h, Opus.MonNom())
	C_Timer.After(20 + math.random() * 40, Diffuser)
end

local dejaPrevenu = false
-- À la connexion : prévenir des hauts faits arrivés depuis la dernière fois (OpusDB.hautsFaitsVus, par joueur).
-- La première fois, on ne fait que les retenir : pas une avalanche de notifications pour ce qu'on avait déjà.
Prevenir = function (relais)
	local db = Opus.db
	if relais and not dejaPrevenu then return end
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
	C_Timer.After(20, function () Prevenir() dejaPrevenu = true end)
	C_Timer.After(40, Connexion)
end)
