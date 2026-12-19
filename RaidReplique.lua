-- RaidReplique.lua : le rapport de la soirée, recopié chez chaque addon Opus du raid
-- Le rapport ne vivait que chez le maître du butin : son jeu plante, ou il n'a pas de bridge, et la soirée ne part
-- jamais au site. Ici, il diffuse son journal ligne à ligne aux addons du raid, qui en gardent une copie dans leurs
-- rapports déposés (OpusDB.raid.rapports, copie = true) : n'importe quel bridge du raid l'envoie alors au site, qui
-- garde chaque événement par son identifiant et ne compte rien en double.
--
-- Le journal ne fait que s'allonger : la ligne k (le rang, à partir de 1, parmi les événements qui ont une ligne au
-- rapport, Raid.LigneRapport) ne change plus une fois notée. Quatre messages, sur le canal des annonces (RaidComm.lua) :
--   Y;début;instantané;raid;instance    l'en-tête de la soirée de l'expéditeur, qui en est le maître du butin (le
--                                       rapport est « lui/début ») : avant la première ligne, quand il change
--                                       (instantané pris en route, raid, instance), avant de servir une redemande
--   J;début;k;p;q;texte                 le morceau p sur q de la ligne k ; « texte » est tout le reste du message,
--                                       « ; » compris. Une ligne longue (un objet tombé devant 40 présents) part en
--                                       plusieurs morceaux, coupés entre deux caractères, jamais au milieu d'un accent
--   Z;début;n;fin;somme                 la fin : n lignes, l'heure de fin de l'en-tête E, et la somme Adler-32 du
--                                       corps du rapport (ce que Raid.Signer signe). À la fermeture de la soirée, puis
--                                       de nouveau si le journal grandit encore (une remise par échange après coup)
--   U;début;k                           un récepteur à qui il manque des lignes les redemande à partir de k
-- Une version d'avant la 0.39 ignore ces quatre lettres (RaidVote.lua n'y trouve aucune annonce).
--
-- Le débit est volontairement lent (un message par seconde, rien pendant un combat de boss) : le rapport n'est pas
-- pressé, les annonces et les votes le sont. Rien ne part pour un essai, une soirée suivie ou une soirée hors guilde.
local _, Opus = ...
local Raid = Opus.Raid
local Msg = Raid.Msg

local PREFIXE = "OpusRaid"          -- celui de RaidComm.lua
local TAILLE = 250                  -- octets par message, au plus (le jeu en accepte 255)
local DEBIT = 1                     -- secondes entre deux messages
local REESSAI = 15                  -- après un envoi refusé (messages d'addon bloqués en instance) : pas de boucle serrée
local REPOS = 10                    -- secondes entre deux redemandes servies par le maître du butin
local INTERVALLE = 15               -- un récepteur redemande au plus une fois par soirée dans ce délai
local CALME = 10                    -- après une redemande : tant que des lignes arrivent, on n'insiste pas
local ESSAIS = 5                    -- redemandes de suite sans rien recevoir : le maître du butin n'est plus là
local FAUX = 3                      -- sommes fausses de suite : on garde la copie partielle, sans plus redemander
local MAX_LIGNES, MAX_MORCEAUX = 5000, 40      -- au-delà, ce n'est pas un journal : un message abîmé ou malveillant
local JOUR = 86400

local function Propre (v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end
local function Essai (id) return tostring(id or ""):match("^essai") and true or false end
local function EnGroupe () return (IsInRaid() or IsInGroup()) and true or false end

------------------------------------------------------------------------
-- côté maître du butin : la file d'envoi
------------------------------------------------------------------------

-- La soirée que je diffuse, ou nil : la mienne (je tiens son journal), de guilde, pas un suivi, pas un essai, en
-- groupe, et encore vivante (après six heures sans événement, RaidAttribution.lua la tient pour finie : on ne
-- rediffuse pas le lendemain, à un autre raid, la fin d'un journal de la veille).
local function Emetteur ()
	local s = Raid.db and Raid.db.soiree
	if not s or not s.guilde or s.suivi or s.ml ~= Raid.MonNom() or Essai(s.instantane) then return nil end
	if #s.evenements == 0 or not EnGroupe() then return nil end
	if time() - (s.derniere or 0) > 6 * 3600 then return nil end
	return s
end

-- Les lignes de la soirée, gardées en mémoire et complétées au fil du journal (il ne fait que s'allonger) : on ne
-- réécrit pas tout le rapport à chaque message.
local cache = { vus = 0, lignes = {} }
local function Lignes (s)
	if cache.s ~= s or cache.vus > #s.evenements then cache = { s = s, vus = 0, lignes = {} } end
	for k = cache.vus + 1, #s.evenements do
		local ligne = Raid.LigneRapport(s.evenements[k])
		if ligne then cache.lignes[#cache.lignes + 1] = ligne end
	end
	cache.vus = #s.evenements
	return cache.lignes
end

-- L'en-tête diffusé (« début;instantané;raid;instance ») : repris de la ligne E elle-même, pour que le récepteur la
-- réécrive à l'octet près (champs nettoyés et champs vides compris), sans refaire ici le travail de RaidExport.lua.
local function Entete (s)
	local _, _, instantane, _, _, _, raid, instance = strsplit(";", Raid.EnTeteRapport(s, 0))
	return table.concat({ s.debut, instantane or "", raid or "", instance or "" }, ";")
end

-- Une ligne en morceaux d'au plus « place » octets, sans couper un caractère : on recule tant que l'octet qui suivrait
-- la coupe est un octet de suite UTF-8 (10xxxxxx).
local function Decouper (texte, place)
	local t, i, n = {}, 1, #texte
	while i <= n do
		local j = math.min(n, i + place - 1)
		while j < n and j > i do
			local o = texte:byte(j + 1)
			if o >= 128 and o < 192 then j = j - 1 else break end
		end
		t[#t + 1] = texte:sub(i, j)
		i = j + 1
	end
	if #t == 0 then t[1] = "" end
	return t
end

local boucle = false                -- un minuteur est posé : une seule boucle d'envoi à la fois
local enBoss = false                -- entre ENCOUNTER_START et ENCOUNTER_END
local dernierEnvoi = -1000          -- GetTime() du dernier message parti
local envoi                         -- la ligne en cours d'envoi : { s, k, morceaux, p, service }
local service                       -- la redemande servie : { s, k } (la prochaine ligne à renvoyer)
local dernierService = -1000        -- GetTime() de la fin du dernier service
local Pompe

local function Dans (secondes)
	if boucle then return end
	boucle = true
	C_Timer.After(secondes, Pompe)
end

-- Après chaque événement noté (RaidAttribution.lua) : rien de plus qu'un minuteur, s'il n'y en a pas déjà un. Tout le
-- reste (ai-je le droit de diffuser, quoi) se décide dans la boucle, une seconde plus tard.
function Raid.RepliquerBientot () Dans(DEBIT) end

-- Un pas de la boucle : un message au plus. Elle se repose elle-même tant qu'il reste à dire, et s'arrête sinon.
Pompe = function ()
	boucle = false
	local s = Emetteur()
	if not s then envoi, service = nil, nil return end
	-- Pendant un boss, rien : le canal est aux annonces, et le jeu a mieux à faire. On regarde de loin en loin plutôt
	-- que d'attendre ENCOUNTER_END seul (il manque après un rechargement en plein combat).
	if enBoss or (IsEncounterInProgress and IsEncounterInProgress()) then Dans(5) return end
	if GetTime() - dernierEnvoi < DEBIT then Dans(DEBIT) return end
	local lignes = Lignes(s)
	-- Où j'en suis, gardé dans la soirée : un /reload ne rediffuse pas tout. n : la dernière ligne partie en entier ;
	-- entete : le dernier Y parti ; z : la dernière fin partie ; finir : la soirée a été fermée, la fin est due.
	s.replique = s.replique or { n = 0 }
	local rep = s.replique
	if rep.n > #lignes then rep.n, rep.entete, rep.z = 0, nil, nil end
	if envoi and envoi.s ~= s then envoi = nil end
	if service and service.s ~= s then service = nil end
	local entete = Entete(s)
	local parti = true
	if not envoi then
		if rep.entete ~= entete then
			-- l'en-tête d'abord : sans lui, un récepteur ne sait pas réécrire la ligne E
			parti = Raid.EnvoyerBrut("Y;" .. entete)
			if parti then rep.entete = entete end
		else
			-- la redemande servie est finie : la fin repart aussi, pour qui a tout vidé
			if service and service.k > rep.n then
				service, dernierService = nil, GetTime()
				rep.z = nil
			end
			local k = (service and service.k) or (rep.n < #lignes and rep.n + 1) or nil
			if k then
				local debutMessage = "J;" .. s.debut .. ";" .. k .. ";"
				envoi = { s = s, k = k, p = 1, service = service and true or nil,
					morceaux = Decouper(lignes[k], TAILLE - #debutMessage - 6), debutMessage = debutMessage }       -- 6 : « pp;qq; »
			elseif rep.finir and not Raid.db.ouverte then
				-- La fin, une fois tout parti. Elle redevient due si le journal a grandi depuis (remise par échange
				-- après la fermeture) ou si l'en-tête a changé ; pas si la soirée a été rouverte entre-temps.
				local fin = s.derniere or time()
				local cle = entete .. ";" .. #lignes .. ";" .. fin
				if rep.z ~= cle then
					local corps = "OLS1:R:" .. Raid.EnTeteRapport(s, fin) .. "~" .. table.concat(lignes, "~")
					parti = Raid.EnvoyerBrut(table.concat({ "Z", s.debut, #lignes, fin, Raid.Adler32(corps) }, ";"))
					if parti then rep.z = cle end
				else
					return                  -- tout est dit : la boucle s'arrête jusqu'au prochain événement
				end
			else
				return
			end
		end
	end
	if envoi then
		local q = #envoi.morceaux
		parti = Raid.EnvoyerBrut(envoi.debutMessage .. envoi.p .. ";" .. q .. ";" .. envoi.morceaux[envoi.p])
		if parti then
			envoi.p = envoi.p + 1
			if envoi.p > q then
				-- la ligne est partie en entier : on avance (dans le service, ou dans le journal)
				if envoi.service then
					if service then service.k = envoi.k + 1 end
				else
					rep.n = envoi.k
				end
				envoi = nil
			end
		end
	end
	if parti then
		dernierEnvoi = GetTime()
		Dans(DEBIT)
	else
		-- refusé (messages d'addon bloqués ici) : on n'avance pas, et on réessaie plus tard, sans insister
		Dans(REESSAI)
	end
end

-- À la fermeture de la soirée (Raid.lua), après le dépôt : ce qui reste part (dont les écarts « pas_remis » que le
-- dépôt vient d'ajouter au journal), puis la fin.
function Raid.FinirReplique ()
	local s = Raid.db and Raid.db.soiree
	if not s or s.ml ~= Raid.MonNom() then return end
	s.replique = s.replique or { n = 0 }
	s.replique.finir = true
	Dans(DEBIT)
end

-- Un récepteur redemande des lignes : une seule redemande servie à la fois, et un temps de repos entre deux (vingt
-- clients qui rechargent ne font pas vingt rediffusions ; ceux qui n'ont pas été servis redemanderont, et la plupart
-- auront trouvé leurs lignes dans le service d'un autre). L'en-tête repart d'abord, puis les lignes depuis k, par la
-- même file et au même débit.
local function Servir (debut, k)
	local s = Emetteur()
	if not s or s.debut ~= debut or not s.replique then return end
	if service or GetTime() - dernierService < REPOS then return end
	service = { s = s, k = math.max(1, k) }
	dernierService = GetTime()
	s.replique.entete = nil
	Dans(DEBIT)
end

Raid.Ecoute("ENCOUNTER_START", function () enBoss = true end)
Raid.Ecoute("ENCOUNTER_END", function () enBoss = false Dans(DEBIT) end)
-- après un rechargement (ou un écran de chargement) : ce qui n'était pas parti repart
Raid.Ecoute("PLAYER_ENTERING_WORLD", function ()
	C_Timer.After(8, function () if Emetteur() then Dans(DEBIT) end end)
end)

------------------------------------------------------------------------
-- côté récepteur : la copie, ligne à ligne
------------------------------------------------------------------------

-- Les copies de travail (OpusDB.raid.copies, par « expéditeur/début ») survivent à un /reload du récepteur :
-- { de, debut, entete (Y reçu), instantane, raid, instance, lignes = { [k] = ligne }, c (lignes contiguës depuis 1),
--   max (la plus haute ligne vue), m (la ligne en morceaux en cours : { k, q, p, t }), n, fin, somme (le dernier Z),
--   ml (le nom que le journal donne à son maître du butin), complet (rangée entière), faux, vu = time() }
local function Copie (de, debut, creer)
	Raid.db.copies = Raid.db.copies or {}
	local cle = de .. "/" .. debut
	local c = Raid.db.copies[cle]
	if not c and creer then
		c = { de = de, debut = debut, lignes = {}, c = 0, max = 0 }
		Raid.db.copies[cle] = c
	end
	if c then c.vu = time() end
	return c, cle
end

local function Contigu (c)
	while c.lignes[c.c + 1] do c.c = c.c + 1 end
	return c.c
end

-- Le corps du rapport reconstruit avec les n premières lignes : l'en-tête E tel que Raid.EnTeteRapport l'écrit chez
-- le maître du butin (id, instantané, maître du butin, début, fin, raid, instance ; vides gardés vides).
local function Corps (c, n, fin)
	local ml = c.ml or c.de
	local t = { table.concat({ "E", ml .. "/" .. c.debut, c.instantane or "", ml, c.debut, fin, c.raid or "", c.instance or "" }, ";") }
	for k = 1, n do t[#t + 1] = c.lignes[k] end
	return "OLS1:R:" .. table.concat(t, "~")
end

-- Range une copie dans les rapports déposés, que le bridge envoie. Elle ne remplace jamais le dépôt d'un journal tenu
-- ici (pas une copie : il fait foi), ni une copie plus complète (vérifiée par sa somme quand celle-ci ne l'est pas,
-- ou plus longue).
local function Ranger (c, n, corps, complet)
	local id = (c.ml or c.de) .. "/" .. c.debut
	Raid.db.rapports = Raid.db.rapports or {}
	local d = Raid.db.rapports[id]
	if d and not d.copie then return false end
	if d and ((d.complet and not complet) or (d.n or 0) > n) then return false end
	local chaine = Raid.Signer(corps)
	if d and d.chaine == chaine and (d.complet or not complet) then return false end
	Raid.db.rapports[id] = { id = id, n = n, complet = complet or nil, chaine = chaine, t = time(), copie = true, de = c.de }
	return true
end

-- Ce qu'il manque à une copie : la première ligne à redemander, ou nil si rien ne manque (ou s'il ne sert plus à rien
-- de redemander).
local function Manque (c)
	if Essai(c.instantane) or (c.faux or 0) >= FAUX then return nil end
	Contigu(c)
	if c.n and c.c < c.n then return c.c + 1 end                -- la fin annonce plus de lignes
	if (c.max or 0) > c.c then return c.c + 1 end               -- une ligne plus loin est arrivée : un trou
	if not c.entete and (c.c > 0 or c.n) then return c.c + 1 end     -- l'en-tête manque : toute redemande le ramène
	return nil
end

-- Les redemandes, par copie, en mémoire : t (GetTime() de la dernière, la mienne ou celle d'un autre client pour les
-- mêmes lignes), attente (un minuteur est posé), essais (de suite, sans progrès), recu (dernier message de la copie).
local demandes = {}
local function Suivi (cle)
	demandes[cle] = demandes[cle] or { t = -1000, essais = 0, recu = GetTime() }
	return demandes[cle]
end

-- un message du maître du butin vient d'arriver pour cette copie : il est là (les redemandes restées sans réponse
-- ne comptent plus)
local function Vivant (cle)
	local d = Suivi(cle)
	d.recu = GetTime()
	if d.essais >= ESSAIS then d.essais = 0 end
end

-- Redemander, sans rafale : après un délai tiré au sort (vingt clients qui voient le même trou ne demandent pas à la
-- même seconde ; le premier parti, les autres l'entendent et s'abstiennent), et jamais deux fois en moins de quinze
-- secondes pour la même soirée. Le minuteur revient ensuite voir si le trou est comblé.
local Demander
local function Echeance (c, cle, d)
	d.attente = nil
	if not Raid.db or not Raid.db.copies or Raid.db.copies[cle] ~= c then return end
	local k = Manque(c)
	if not k then d.essais = 0 return end
	if d.essais >= ESSAIS or not EnGroupe() then return end
	local t = GetTime()
	-- un autre vient de demander ces lignes, ou le maître du butin est en train d'en envoyer : on attend de voir
	if t - d.t < INTERVALLE or (d.essais > 0 and t - d.recu < CALME) then Demander(c, cle) return end
	Raid.EnvoyerBrut("U;" .. c.debut .. ";" .. k)
	d.essais = d.essais + 1
	d.t = t
	Demander(c, cle)
end
Demander = function (c, cle)
	local d = Suivi(cle)
	if d.attente then return end
	d.attente = true
	local alea = 1 + math.random() * 4
	C_Timer.After(math.max(alea, INTERVALLE - (GetTime() - d.t) + alea), function () Echeance(c, cle, d) end)
end

-- La fin est connue et toutes ses lignes sont là : la somme du corps reconstruit dit si la copie est bonne. Fausse,
-- on ne sait pas quelle ligne est abîmée : tout est vidé et redemandé depuis la première.
local function Finir (c, cle)
	if not c.n or Essai(c.instantane) then return end
	if not c.entete or Contigu(c) < c.n then Demander(c, cle) return end
	local corps = Corps(c, c.n, c.fin)
	if Raid.Adler32(corps) ~= c.somme then
		c.faux = (c.faux or 0) + 1
		c.lignes, c.c, c.max, c.m, c.entete, c.ml = {}, 0, 0, nil, nil, nil
		Demander(c, cle)
		return
	end
	c.faux, c.complet = nil, true
	Ranger(c, c.n, corps, true)
end

local function Recevoir_Y (c, cle, instantane, raid, instance)
	instantane, raid, instance = instantane or "", raid or "", instance or ""
	if c.entete and c.instantane == instantane and c.raid == raid and c.instance == instance then return end
	c.entete, c.instantane, c.raid, c.instance = true, instantane, raid, instance
	c.complet = nil
	-- un essai ne se copie pas (le maître du butin n'en diffuse pas ; garde-fou)
	if Essai(instantane) then c.lignes, c.c, c.max, c.m = {}, 0, 0, nil return end
	if c.n and c.c >= c.n then Finir(c, cle) end
end

local function Recevoir_J (c, cle, k, p, q, texte)
	if Essai(c.instantane) or c.lignes[k] then return end           -- déjà connue : une rediffusion pour un autre
	local d = Suivi(cle)
	local m = c.m
	if p == 1 then
		m = { k = k, q = q, p = 0, t = {} }
		c.m = m
	end
	if not m or m.k ~= k or m.q ~= q or p ~= m.p + 1 then
		-- un morceau perdu en route : la ligne est à redemander
		c.m = nil
		c.max = math.max(c.max or 0, k)
		Demander(c, cle)
		return
	end
	m.p, m.t[p] = p, texte
	if p < q then return end
	c.lignes[k], c.m = table.concat(m.t), nil
	c.max = math.max(c.max or 0, k)
	c.complet = nil
	-- Le nom que le journal donne à son maître du butin, lu dans l'identifiant de sa première ligne (« nom/début/1 ») :
	-- c'est lui qui est dans la ligne E. Il peut différer de celui que je lis ici dans la guilde (son roster n'était
	-- pas chargé quand sa soirée a commencé) ; on ne le croit que s'il a le même prénom que l'expéditeur.
	if k == 1 then
		local nom = c.lignes[1]:match("^%u;([^;/]+)/" .. c.debut .. "/%d+;")
		local prenom = nom and nom:match("^(%S+)")
		c.ml = (nom and nom ~= c.de and prenom and prenom:lower() == (c.de:match("^(%S+)") or ""):lower()) and nom or nil
	end
	local avant = c.c
	if Contigu(c) > avant then d.essais = 0 end
	if c.max > c.c then Demander(c, cle) end                        -- un trou avant cette ligne
	if c.n and c.c >= c.n then Finir(c, cle) end
end

local function Recevoir_Z (c, cle, n, fin, somme)
	if Essai(c.instantane) then return end
	if c.complet and c.n == n and c.fin == fin and c.somme == somme then return end     -- la même fin, redite
	c.n, c.fin, c.somme = n, fin, somme
	c.complet = nil
	Finir(c, cle)
end

-- De qui accepter un journal : d'un membre de la guilde, qui n'est pas moi, et qui est le maître du butin du raid.
-- Le maître du butin du jeu peut avoir changé en cours de soirée alors que l'ancien tient toujours le journal (ses
-- tours finissent chez lui, RaidComm.lua) : on accepte donc aussi celui qui mène la soirée ouverte ici (ouverte.ml,
-- reçu de lui quand il l'a ouverte), et celui dont on copie déjà ce journal-là depuis moins de six heures (après la
-- fermeture, le raid repasse souvent en butin de groupe : les remises par échange et la fin suivante doivent encore
-- arriver). Un membre qui n'a jamais été maître du butin de ce raid n'ouvre aucune copie.
local function Accepte (de, debut)
	if de == Raid.MaitreButin() then return true end
	local o = Raid.db.ouverte
	if o and o.ml == de then return true end
	local c = Raid.db.copies and Raid.db.copies[de .. "/" .. debut]
	return c ~= nil and time() - (c.vu or 0) < 6 * 3600
end

Raid.Ecoute("CHAT_MSG_ADDON", function (prefixe, message, canal, expediteur)
	if prefixe ~= PREFIXE or not Raid.db then return end
	message, expediteur = Propre(message), Propre(expediteur)
	if not message or not expediteur then return end
	local lettre = message:sub(1, 2)
	if lettre ~= "Y;" and lettre ~= "J;" and lettre ~= "Z;" and lettre ~= "U;" then return end
	local m = Raid.Identifier(expediteur, true)
	if not m or m.nom == Raid.MonNom() then return end
	local de = m.nom
	if lettre == "U;" then
		local debut, k = message:match("^U;(%d+);(%d+)$")
		debut, k = tonumber(debut), tonumber(k)
		if not debut then return end
		-- c'est mon journal : je sers ; sinon, un autre récepteur demande ce qu'il me manque aussi : je m'abstiens
		local s = Raid.db.soiree
		if s and s.debut == debut and s.ml == Raid.MonNom() then Servir(debut, k) return end
		for cle, c in pairs(Raid.db.copies or {}) do
			if c.debut == debut then
				local mien = Manque(c)
				if mien and k <= mien then Suivi(cle).t = GetTime() end
			end
		end
		return
	end
	local debut = tonumber(message:match("^%u;(%d+);"))
	-- un début invraisemblable (dans le futur, ou vieux de plus de deux jours) : pas une soirée en cours
	if not debut or debut > time() + 3600 or debut < time() - 2 * JOUR then return end
	if not Accepte(de, debut) then return end
	if lettre == "Y;" then
		local _, _, instantane, raid, instance = strsplit(";", message)
		local c, cle = Copie(de, debut, true)
		Vivant(cle)
		Recevoir_Y(c, cle, instantane, raid, instance)
	elseif lettre == "J;" then
		-- les cinq premiers champs, puis tout le reste : le texte contient des « ; »
		local k, p, q, texte = message:match("^J;%d+;(%d+);(%d+);(%d+);(.*)$")
		k, p, q = tonumber(k), tonumber(p), tonumber(q)
		if not k or k < 1 or k > MAX_LIGNES or q < 1 or q > MAX_MORCEAUX or p < 1 or p > q then return end
		local c, cle = Copie(de, debut, true)
		Vivant(cle)
		Recevoir_J(c, cle, k, p, q, texte)
	else
		local n, fin, somme = message:match("^Z;%d+;(%d+);(%d+);(%x+)$")
		n = tonumber(n)
		if not n or n < 1 or n > MAX_LIGNES then return end
		local c, cle = Copie(de, debut, true)
		Vivant(cle)
		Recevoir_Z(c, cle, n, fin, somme:lower())
	end
end)

-- À la déconnexion (ou au /reload) : la fin n'est peut-être jamais venue (le jeu du maître du butin a planté). Toute
-- copie qui a au moins sa première ligne est déposée telle quelle, avec ses lignes contiguës : le site y prend ce
-- qu'il n'a pas. Sa fin : l'heure du dernier événement copié. Une copie complète arrivée ensuite la remplace.
-- Puis le ménage : les copies de travail de plus de sept jours s'oublient, et celles déjà rangées complètes après
-- une demi-journée (gardées jusque-là : une remise tardive n'oblige pas à tout redemander).
Opus.Ecoute("PLAYER_LOGOUT", function ()
	if not Raid.db or not Raid.db.copies then return end
	local maintenant = time()
	for cle, c in pairs(Raid.db.copies) do
		if not c.complet and not Essai(c.instantane) and Contigu(c) > 0 then
			local fin = c.lignes[c.c]:match("^%u;[^;]*;(%d+)") or tostring(c.vu or maintenant)
			Ranger(c, c.c, Corps(c, c.c, fin), false)
		end
		local age = maintenant - (c.vu or 0)
		if age > 7 * JOUR or (c.complet and age > JOUR / 2) then Raid.db.copies[cle] = nil end
	end
end)

------------------------------------------------------------------------
-- /opus raid replique : où en est la réplication sur ce poste
------------------------------------------------------------------------

Raid.Commande("replique", "replique", "où en est la copie du rapport entre les addons du raid", function ()
	Msg("réplication du rapport :")
	local function Dire (texte) DEFAULT_CHAT_FRAME:AddMessage("  " .. texte) end
	local s = Raid.db.soiree
	if s and s.ml == Raid.MonNom() and #s.evenements > 0 then
		local total = #Lignes(s)
		local rep = s.replique or { n = 0 }
		if not Emetteur() then
			Dire(string.format("ma soirée : %d ligne%s diffusée%s sur %d ; rien ne part maintenant (hors groupe, soirée hors guilde, suivie, d'essai ou finie).",
				rep.n, rep.n > 1 and "s" or "", rep.n > 1 and "s" or "", total))
		else
			Dire(string.format("ma soirée : %d ligne%s diffusée%s sur %d, %d en file%s%s%s.",
				rep.n, rep.n > 1 and "s" or "", rep.n > 1 and "s" or "", total, math.max(0, total - rep.n),
				rep.z and ", fin envoyée" or (rep.finir and ", fin à envoyer" or ""),
				service and (", redemande servie depuis la ligne " .. service.k) or "",
				(enBoss or (IsEncounterInProgress and IsEncounterInProgress())) and ", en pause (combat de boss)" or ""))
		end
	else
		Dire("je ne tiens pas le journal d'une soirée : rien à diffuser.")
	end
	local travail = 0
	for _, c in pairs(Raid.db.copies or {}) do
		travail = travail + 1
		Dire(string.format("copie en cours : %s, soirée du %s : %d ligne%s%s%s.", c.de, date("%d/%m à %H:%M", c.debut),
			Contigu(c), c.c > 1 and "s" or "", c.n and (" sur " .. c.n) or "", c.complet and ", complète" or (Manque(c) and ", des lignes manquent" or "")))
	end
	if travail == 0 then Dire("aucune copie en cours.") end
	local copies, completes = Raid.CopiesGardees()
	Dire(string.format("%d copie%s gardée%s pour le bridge, dont %d complète%s.", copies, copies > 1 and "s" or "", copies > 1 and "s" or "",
		completes, completes > 1 and "s" or ""))
end)
