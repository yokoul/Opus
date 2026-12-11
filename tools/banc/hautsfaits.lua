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
print(echecs == 0 and "hautsfaits : tout est bon" or ("hautsfaits : " .. echecs .. " échec(s)"))
