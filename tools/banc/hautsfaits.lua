-- HautsFaits.lua sur un faux jeu : le bloc du flux lu, les obtenus d'un perso (et d'un autre perso du même joueur),
-- un secret masqué, les notifications à la connexion (aucune la première fois, puis seulement les nouveaux)
local addon = arg[1] or "."
local ecoutes, notes = {}, {}
local Opus = { db = {}, Couleur = function () return "" end }
Opus.Ecoute = function (e, f) ecoutes[e] = f end
Opus.MonNom = function () return "Reroll" end
Opus.TrouverMembre = function (n) return ({ Illustre = { nom = "Illustre", classe = "DRUID" } })[n] end
Opus.PersosDuJoueur = function (n) return n == "Reroll" and { { nom = "Illustre" }, { nom = "Reroll" } } or { { nom = n } } end
Opus.Notification = function (t, x) notes[#notes + 1] = x end
date = os.date
C_Timer = { After = function (_, f) f() end }
local function Feed (obtenus)
	OpusBridgeFeed = { recu = 1, hautsfaits = {
		catalogue = {
			{ id = 1, titre = "Tombeur de Kathris", desc = "Kathris vaincue.", icone = "inv_misc_head_dragon_01", points = 10, cat = "Raids", secret = false },
			{ id = 2, titre = "Haut fait secret", desc = "", icone = "inv_misc_questionmark", points = 50, cat = "Tours de force", secret = true },
		},
		joueurs = { { persos = { "Illustre", "Autre" }, obtenus = obtenus }, { persos = { "Legende" }, obtenus = { { id = 1, le = 1796000000 } } } },
	} }
end
local echecs = 0
local function Verifier (ok, quoi) if not ok then echecs = echecs + 1 print("ÉCHEC : " .. quoi) end end
assert(loadfile(addon .. "/HautsFaits.lua"))("Opus", Opus)

Feed({ { id = 1, le = 1796000000, note = "premier kill" } })
Verifier(#Opus.HautsFaits() == 2, "deux hauts faits au catalogue")
local liste, points = Opus.HautsFaitsDe("illustre")
Verifier(#liste == 1 and points == 10, "Illustre : un haut fait, 10 points")
liste, points = Opus.HautsFaitsDe("Reroll")
Verifier(#liste == 1 and points == 10, "Reroll (même joueur, pas connu du site) : le haut fait de son joueur")
Verifier(#Opus.HautsFaits()[1].porteurs == 2, "deux porteurs pour Kathris")
Verifier(select(1, Opus.NomJoueurHautsFaits(Opus.HautsFaits()[1].porteurs[1])) == "Illustre", "nom du joueur : son perso de la guilde")
Verifier(Opus.IconesHautsFaits(liste):find("Interface\\Icons\\inv_misc_head_dragon_01", 1, true) ~= nil, "icône dans le texte")

-- première connexion : rien d'annoncé, tout retenu
ecoutes.PLAYER_ENTERING_WORLD()
Verifier(#notes == 0 and Opus.db.hautsFaitsVus[1], "première fois : retenus sans notification")
-- un nouveau haut fait arrive (le secret, dévoilé pour nous) : annoncé à la connexion suivante
Feed({ { id = 1, le = 1796000000 }, { id = 2, le = 1796100000 } })
OpusBridgeFeed.hautsfaits.catalogue[2].titre = "Le murloc d'or"
liste, points = Opus.HautsFaitsDe("Illustre")
Verifier(#liste == 2 and points == 60 and liste[1].hf.titre == "Le murloc d'or", "le plus récent d'abord, 60 points")
-- (l'écouteur ne sert qu'une fois par session : on rejoue la vérification comme une nouvelle session)
assert(loadfile(addon .. "/HautsFaits.lua"))("Opus", Opus)
ecoutes.PLAYER_ENTERING_WORLD()
Verifier(#notes == 1 and notes[1]:find("murloc", 1, true), "un nouveau : une notification")
-- sans bloc : rien, sans erreur
OpusBridgeFeed = { recu = 2 }
Verifier(#Opus.HautsFaits() == 0 and #(Opus.HautsFaitsDe("Illustre")) == 0, "sans bloc : vide")

-- une phrase secrète que j'écris : le haut fait tout de suite, en attente du site, jusqu'à ce que le site l'accorde
time = time or os.time
Feed({ { id = 1, le = 1796000000 } })
OpusBridgeFeed.hautsfaits.motsHf = { { h = "4:1:2", id = 2 } }
local n0 = #notes
Opus.PhraseEcrite("9:9:9")
Verifier(#notes == n0 and next(Opus.HautsFaitsEnAttente()) == nil, "une empreinte sans haut fait : rien")
Opus.PhraseEcrite("4:1:2")
Verifier(#notes == n0 + 1 and notes[#notes]:find("en attente du site", 1, true), "la phrase écrite : une notification, en attente du site")
Verifier(Opus.HautsFaitsEnAttente()[2] and Opus.db.hautsFaitsVus[2], "en attente, et déjà annoncé")
Opus.PhraseEcrite("4:1:2")
Verifier(#notes == n0 + 1, "écrite une seconde fois : pas de seconde notification")
Verifier(#(Opus.HautsFaitsDe("Reroll")) == 1, "les obtenus du site ne bougent pas (l'attente est à part)")
Feed({ { id = 1, le = 1796000000 }, { id = 2, le = 1796100000 } })
Verifier(next(Opus.HautsFaitsEnAttente()) == nil and Opus.db.hautsFaitsAttente[2] == nil, "accordé par le site : l'attente disparaît")
Opus.PhraseEcrite("4:1:2")
Verifier(#notes == n0 + 1, "déjà obtenu : rien")
Feed({ { id = 1, le = 1796000000 } })
Opus.db.hautsFaitsAttente = { [2] = time() - 8 * 86400 }
Verifier(next(Opus.HautsFaitsEnAttente()) == nil and Opus.db.hautsFaitsAttente[2] == nil, "au bout d'une semaine sans le site : oubliée")

-- le relais entre addons : A a le bridge (et un secret dévoilé, avec une note), B n'a rien
GetGuildInfo = function () return "Opus" end
IsInGuild = function () return true end
local envoyes = {}
local function Monde ()
	local O = { db = {}, Couleur = function () return "" end, MAX_MSG = 250, recepteurs = {} }
	O.Ecoute = function (e, f) O["ecoute" .. e] = f end
	O.MonNom = function () return "Illustre" end
	O.TrouverMembre = function () return nil end
	O.PersosDuJoueur = function (n) return { { nom = n } } end
	O.Notification = function () end
	O.Envoyer = function (m) envoyes[#envoyes + 1] = m end
	O.Repondre = function (_, _, f) f() end
	O.NouvelId = function () return "abcd1234" end
	assert(loadfile(addon .. "/HautsFaits.lua"))("Opus", O)
	return O
end
local function Distribuer (O, depuis)
	for i = depuis or 1, #envoyes do
		local m = envoyes[i]
		Verifier(#m <= 250, "message de 250 octets au plus (" .. #m .. ")")
		local enr = {}
		for x in (m .. "~"):gmatch("([^~]*)~") do enr[#enr + 1] = x end
		local champs = {}
		for x in (enr[1] .. ";"):gmatch("([^;]*);") do champs[#champs + 1] = x end
		local f = O.recepteurs[champs[1]]
		if f then f(enr, champs, "Illustre", "GUILD") end
	end
end
local longue = string.rep("Une description longue, très longue ; avec ~ des séparateurs = partout. ", 4)
OpusBridgeFeed = { maj = 1796000000, recu = 3, hautsfaits = {
	catalogue = {
		{ id = 1, titre = "Tombeur de Kathris", desc = longue, icone = "inv_misc_head_dragon_01", points = 10, cat = "Raids", secret = false },
		{ id = 2, titre = "Le murloc d'or", desc = "Trouvé.", icone = "inv_misc_fish_09", points = 50, cat = "Tours de force", secret = true },
		{ id = 3, titre = "Druide de niveau 60", desc = "Un perso.", icone = "classicon_druid", points = 25, cat = "Classes", sous = "Druide", secret = false },
	},
	joueurs = { { persos = { "Illustre", "Inconnu" }, obtenus = { { id = 1, le = 1796000000, note = "premier kill" }, { id = 2, le = 1796100000, note = "dans le lac" } } } },
} }
for i = 1, 40 do OpusBridgeFeed.hautsfaits.joueurs[#OpusBridgeFeed.hautsfaits.joueurs + 1] = { persos = { "Joueur" .. i, "Reroll" .. i }, obtenus = { { id = 1, le = 1796000000 + i }, { id = 3, le = 1796000100 + i, note = "Joueur" .. i } } } end
local A = Monde()
A.ecoutePLAYER_ENTERING_WORLD()
Verifier(#envoyes > 2 and envoyes[1]:sub(1, 2) == "h;", "A demande un rattrapage puis diffuse son flux")
local feedA = OpusBridgeFeed
OpusBridgeFeed = nil
local Bm = Monde()
Distribuer(Bm)
local cat = Bm.HautsFaits()
Verifier(#cat == 3, "B : trois hauts faits reçus")
Verifier(cat[2] and cat[2].titre == "Haut fait secret" and cat[2].icone:find("questionmark", 1, true), "B : le secret reste masqué, même dévoilé chez A")
Verifier(cat[3] and cat[3].sous == "Druide" and cat[3].cat == "Classes", "B : catégorie et sous-catégorie")
Verifier(cat[1] and not cat[1].desc:find("[;~=]") and #cat[1].desc > 50, "B : description sans séparateurs, coupée")
local l, pts = Bm.HautsFaitsDe("Inconnu")
Verifier(#l == 2 and pts == 60, "B : les obtenus d'Inconnu (60 points)")
local secretB, kathris
for _, o in ipairs(l) do if o.hf.id == 2 then secretB = o else kathris = o end end
Verifier(secretB and secretB.note == nil and secretB.le == 1796100000, "B : pas de note sur un secret, la date gardée")
Verifier(kathris and kathris.note == "premier kill", "B : la note d'un haut fait public")
Verifier(#Bm.HautsFaitsDe("Reroll40") == 2, "B : quarante et un joueurs, jusqu'au dernier")
-- B rediffusé : la même chose ne se reprend pas ; un rattrapage de C, qui n'a rien, obtient une réponse de B
local n = #envoyes
Distribuer(Bm, 1)
Verifier(#envoyes == n, "B : un relais déjà reçu ne déclenche rien")
local Cm = Monde()
Bm.recepteurs.h({ "h;0;x" }, { "h", "0", "x" }, "C", "GUILD")
Distribuer(Cm, n + 1)
Verifier(#Cm.HautsFaits() == 3, "C : rattrapé par B, qui n'a pas de bridge")
-- A garde son propre flux (le secret dévoilé) plutôt que son relais
OpusBridgeFeed = feedA
Verifier(A.HautsFaits()[2].titre == "Le murloc d'or", "A : son flux à lui, secret dévoilé")
print(echecs == 0 and "hautsfaits : tout est bon" or ("hautsfaits : " .. echecs .. " échec(s)"))
