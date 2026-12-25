# Opus — notes de mise à jour

Outils de guilde pour WoW Forever, faits pour la guilde **Opus** (royaume PvE, Europe).
Contact : **Illustre Inconnu** en jeu, ou le Discord de la guilde : https://discord.gg/XtSksuFU6v

## 0.41.0

Les raids avec des invités.

### Raids : les invités, au rand
- **« AU RAND »** sur la ligne d'un objet à annoncer, chez le maître du butin : quand un invité (un joueur hors de la guilde, sans l'addon ni nos listes) est intéressé, l'objet part au `/rand` du jeu entre tous les intéressés, membres et invités. L'addon l'annonce au raid, lit les jets (le premier de chacun, de 1 à 100) et montre le classement.
- **Rien ne part tout seul** : le maître du butin donne au meilleur jet d'un clic, ou à un autre par « AUTRE JET… », qui dit ce que chacun a déjà reçu ce soir (un invité déjà servi). « ANNULER LE RAND » remet l'objet à annoncer.
- **Un membre gagne** : l'objet dans sa liste compte comme un objet de liste reçu ; hors de sa liste, comme un Suicide King gagné (il descend derrière les présents). **Un invité gagne** : il reçoit l'objet, sans prio perdue pour personne ni mouvement au Suicide King.
- **Le seuil de guilde passe de 80 à 50 %** : une soirée s'ouvre avec des invités. C'est le maître du butin qui décide d'ouvrir la soirée ; sans soirée, ce sont les outils du jeu. Le seuil reste réglable (Réglages du butin, `/opus raid seuil`).

### English

Raids with guests.

**Raids: guests, by /roll**
- **"AU RAND" (roll it)** on the line of an item to announce, for the master looter: when a guest (a player outside the guild, without the addon or our lists) wants an item, it goes to the game's `/roll` between everyone interested, members and guests. The addon announces it to the raid, reads the rolls (each player's first one, 1 to 100) and shows the ranking.
- **Nothing is given automatically**: the master looter gives it to the best roll in one click, or to another one with "AUTRE JET…" (other roll), which shows what each player already received tonight. "ANNULER LE RAND" (cancel) puts the item back to be announced.
- **A member wins**: an item on their list counts as a list item received; off their list, as a Suicide King win (they move down behind those present). **A guest wins**: they get the item, nobody loses a priority and the Suicide King list does not move.
- **The guild threshold goes from 80 to 50%**: a night can open with guests. The master looter decides whether to open the night; without one, the game's own tools apply. The threshold can still be changed (loot settings, `/opus raid seuil`).

## 0.40.0

Plus de latitude pour le maître du butin.

### Raids : plus de latitude pour le maître du butin
- **Un objet déjà reçu n'est plus proposé au même joueur.** Deux jetons identiques sur un boss étaient proposés deux fois au même candidat, et celui qui venait de recevoir le premier restait candidat au second. Le servi sort des candidats, ce soir et les soirs suivants (le site le retire aussi des listes envoyées à l'addon, d'après les rapports validés). Il vote alors comme les autres.
- **« DÉJÀ REÇU… »** sur la ligne d'un objet à annoncer : le maître du butin ou un officier coche le candidat qui a déjà cet objet d'ailleurs (un raid d'alliance, une soirée sans Opus). L'addon demande **le jour où il l'a reçu** (aujourd'hui par défaut) : ses compteurs repartent de zéro à cette date, pas au jour où on le note. C'est annoncé au raid, noté au rapport comme un objet reçu hors Opus, et personne d'autre n'y perd de prio. Décocher le remet candidat. En commande : `/opus raid dejarecu <id ou lien> <nom> [jj/mm[/aaaa]] [non]`.
- **« DÉCIDER… »** sur la ligne d'un objet annoncé, pendant le délai ou le vote : la décision des officiers (un autre candidat, un présent hors liste, le Suicide King ou le désenchantement), avec un motif annoncé au raid et noté au rapport. Elle existait, cachée derrière « Détails ».
- Le volet et la fiche disent qui a déjà reçu l'objet et n'en est plus candidat.

### English

More latitude for the master looter.

**Raids: more latitude for the master looter**
- **An item a player already received is no longer offered to them.** Two identical tokens on one boss were offered twice to the same candidate, and the player who had just received the first one was still a candidate for the second. The player who was served leaves the candidates, tonight and on later nights (the site also removes them from the lists sent to the addon, based on validated reports). They then vote like everyone else.
- **"DÉJÀ REÇU…" (already received)** on the line of an item to announce: the master looter or an officer ticks the candidate who already got this item elsewhere (an alliance raid, a night without Opus). The addon asks for **the day they received it** (today by default): their counters restart from zero at that date, not on the day it is noted. It is announced to the raid, written to the report as an item received outside Opus, and nobody else loses a priority. Unticking makes them a candidate again. As a command: `/opus raid dejarecu <id or link> <name> [dd/mm[/yyyy]] [non]`.
- **"DÉCIDER…" (decide)** on the line of an announced item, during the objection delay or the vote: the officers' decision (another candidate, a present player without it on their list, Suicide King or disenchant), with a reason announced to the raid and written to the report. It already existed, hidden behind "Détails".
- The side panel and the item sheet show who already received the item and is no longer a candidate.

## 0.39.0

La soirée dit son raid.

### Raids : le raid de la soirée
- **Tu choisis le raid à l'ouverture.** Jusqu'ici, l'addon prenait sans rien demander les listes du raid créé le plus récemment sur le site : des soirées de Barrow Deeps ont tourné sur les listes d'un autre raid, tout partait en Suicide King et le rapport était rangé dans le mauvais raid. Le pupitre propose maintenant un menu des raids ouverts sur le site, et `/opus raid ouvrir [code]` fait de même (sans code, à plusieurs raids, il les liste et n'ouvre rien).
- **Le raid est présélectionné d'après l'instance où tu te trouves**, jamais choisi à ta place : on ouvre souvent dehors, avant d'entrer.
- **Les listes de ce raid sont importées toutes seules à l'ouverture**, chez qui gère le butin.
- **L'addon dit ce qui cloche** : aucune liste validée pour ce raid, flux du site de plus de 15 minutes, tu n'es pas officier du butin sur le site (les listes ne viennent qu'à eux), et en rouge quand les listes importées sont celles d'un autre raid.
- **Une alerte quand tu entres dans l'instance d'un autre raid** que celui de la soirée.
- Le raid figure dans l'annonce d'ouverture, chez tous les addons du raid et dans le rapport : le site le range dans le bon raid. Deux raids le même soir font deux rapports.

### Raids : la fraîcheur des listes
- **Le pupitre et l'onglet Raids montrent le raid de la soirée, l'âge des listes et combien sont validées ou en attente.**
- **Un bouton « Recharger »** apparaît quand le flux du site a plus de 15 minutes : le bridge le rafraîchit toutes les 2 minutes, mais le jeu ne le relit qu'au rechargement de l'interface.

### Raids : hors butin
- **Les objets de quête, les objets communs ou gris** sont « HORS BUTIN » dans le volet : le maître du butin les donne directement (« DONNER À… »), sans dés.
- `/opus raid horsbutin <id ou lien>` marque un autre objet hors butin sur ton poste, `/opus raid horsbutin <id> non` le démarque, `/opus raid horsbutin` liste les objets marqués.
- Un objet hors butin ne fait perdre de prio à personne et ne déplace personne au Suicide King. « Donner à… » compte désormais ainsi, et plus comme un souhait servi.

### Raids : le rapport
- **Le rapport ne dépend plus du seul maître du butin.** Il ne partait qu'à sa déconnexion, et se perdait s'il plantait ou n'avait pas le bridge. Son addon diffuse maintenant le journal de la soirée, ligne à ligne, aux addons Opus du raid : chacun en garde une copie que son bridge envoie aussi au site, qui ne compte rien en double. Si le maître du butin plante, la copie partielle part quand même.
- **À la fermeture de la soirée, l'addon propose de recharger l'interface** pour envoyer le rapport tout de suite. Sinon il part au prochain rechargement ou à la déconnexion.
- **L'état du rapport est visible** : déposé mais pas encore parti, reçu par le site (avec le nombre d'événements), reçu en partie, reçu mais à ranger dans un raid par un officier, validé.
- **Relance le jeu** après la mise à jour : un `/reload` ne suffit pas (un fichier ajouté).

*The evening names its raid. Until now the addon silently took the lists of the raid most recently created on the site: Barrow Deeps evenings ran on another raid's lists, everything went to Suicide King and the report was filed under the wrong raid. You now pick the raid when opening the evening (a menu on the desk, or `/opus raid ouvrir [code]`); it is preselected from the instance you are in, never chosen for you. That raid's lists are imported automatically for whoever handles the loot, and the addon warns when no list is validated, when the site feed is older than 15 minutes, when you are not a loot officer on the site, when the imported lists belong to another raid, or when you enter another raid's instance. The raid goes into the opening announcement and into the report; two raids in one night make two reports. The desk and the Raids tab show the evening's raid, the age of the lists and how many are validated or pending, with a "Recharger" button when the feed is older than 15 minutes. Off-loot items: quest items, common or grey items, and items marked with `/opus raid horsbutin <id or link>` are handed out directly by the master looter; nobody loses a priority or moves in the Suicide King list, and "Donner à…" now counts this way. The report no longer depends on the master looter alone: their addon broadcasts the evening's log to the raid's Opus addons, each keeps a copy that its own bridge also sends, and the site never counts anything twice; a partial copy still goes out if the master looter crashes. Closing the evening offers to reload the interface to send the report right away, and the report's status is shown (deposited, received, partly received, waiting to be filed under a raid, validated). Restart the game after updating: a /reload is not enough (a file was added).*

## 0.38.0

### Raids
- **Plus aucune soirée perdue** : l'addon garde désormais l'historique de toutes les soirées. Jusqu'ici, la soirée suivante effaçait la précédente, avec son rapport s'il n'était pas encore parti au site.
- **Nouvelle vue « Soirées menées »** dans l'onglet Raids : à gauche, toutes les soirées menées ou suivies sur ce compte, la plus récente en premier ; à droite, la soirée choisie, objet par objet sous son boss, avec le gagnant, la voie (Suicide King, liste, désenchantement, banque, décision des officiers et son motif) et la remise. Les objets pas remis et les écarts ressortent en orange. Le bouton « Exporter… » sort le rapport de cette soirée, et la vue dit si elle est déjà validée sur le site.
- `/opus raid soirees` liste les soirées gardées, la plus récente en premier ; `/opus raid export 2` ressort le rapport de la deuxième de la liste, à coller sur le site comme d'habitude.
- Chaque soirée de guilde reste déposée pour le bridge (v0.8 et suivantes), sans jamais s'effacer, qui les envoie toutes au site : un bridge éteint un soir rattrape tout au lancement suivant. Le site ne compte rien en double.
- Le message « le rapport de la soirée précédente n'est pas encore parti, fais /reload » disparaît : il n'a plus lieu d'être.

*No raid evening is lost anymore: the addon now keeps the history of every evening. Until now the next evening erased the previous one, along with its report if it had not reached the site yet. A new "Soirées menées" view in the Raids tab lists every evening led or followed on this account; pick one to see each item under its boss, its winner, its route and its hand-over, and export its report. `/opus raid soirees` lists the kept evenings, most recent first; `/opus raid export 2` brings back the report of the second one, to paste on the site as usual. Each guild evening stays deposited for the bridge, never erased (v0.8 and later), which sends them all to the site: a bridge that was off one evening catches up at its next start. The site never counts anything twice.*

## 0.37.4

### Hauts faits
- **Une phrase secrète trouvée s'affiche tout de suite** : quand tu écris en guilde la phrase d'un haut fait secret, ton addon te le montre aussitôt, avec sa notification, marqué « en attente du site ». La confirmation arrive au `/reload` suivant, une fois qu'un membre qui a le bridge a transmis la phrase. Le haut fait compte dans tes points à partir de ce moment.
- Les hauts faits secrets ne sont plus visibles des officiers : seul le gardien des secrets les voit, ainsi que ceux qui les ont obtenus.

*A secret phrase you find shows up right away: when you write a secret achievement's phrase in guild chat, your addon shows it at once, with its notification, marked "waiting for the site". It is confirmed at the next /reload, once a guild member with the bridge has passed the phrase on, and counts in your points from then on. Secret achievements are no longer visible to officers: only the keeper of secrets and those who earned them see them.*

## 0.37.3

### Hauts faits
- **Les boss rares et optionnels comptent aussi** : l'addon les reconnaît à leur mort dans un donjon à cinq, même quand le jeu ne lance pas de rencontre (le dragon féerique déviant, Mineur Johnson, Panzor l'Invincible…). Le site en tire des **hauts faits secrets**, un par boss.
- Pour chaque donjon, le site accorde aussi tout seul le haut fait du **dernier boss** et celui de **tous les boss**.
### Raids
- **Les objets en français sur le site** : l'addon de ceux qui ont le bridge demande au jeu le nom des objets des raids ouverts, dans la langue du client, et le site les montre en français ou en anglais au choix de chacun (« Noms des objets » au-dessus de la liste de souhaits).

### Hauts faits (suite)
- **Des phrases secrètes** : certains hauts faits secrets s'obtiennent en écrivant une phrase précise dans le canal de guilde. Pour ça, l'addon de ceux qui ont le bridge reçoit du site des **empreintes** de phrases (pas les phrases elles-mêmes) et les compare à chaque message de la guilde. Quand une empreinte correspond, il note seulement le membre qui l'a écrite et l'heure. **Rien d'autre n'est gardé ni envoyé : ni le message, ni le reste du chat.** Les murmures, les groupes et les autres canaux ne sont pas regardés.

*Rare and optional bosses count too: the addon spots their death in a five-player dungeon, even without an encounter. The site turns them into secret achievements, one per boss. Each dungeon also has an achievement for its last boss and one for all its bosses. Secret phrases: some secret achievements are earned by writing a given phrase in guild chat. The addon only gets fingerprints of the phrases from the site, compares them with guild messages, and notes only who wrote a match and when: nothing else from the chat is kept or sent. Whispers, groups and other channels are not looked at. Item names in French: the addon asks the game for the names of open raids' items, in the client's language, so the site can show them in French or English.*

## 0.37.2

### Hauts faits
- **Les donjons comptent** : à chaque boss tué dans un donjon à cinq, l'addon note le donjon, le boss et les membres de la guilde présents dans le groupe (personne d'autre, et rien d'autre). Le client opus-bridge l'envoie au site, qui compte les sorties de chacun et accorde les hauts faits que les officiers y attachent (« 25 sorties aux Mortemines », secrets ou non). Un seul membre du groupe avec l'addon et le bridge suffit pour tout le groupe.
- `/opus donjons` montre les derniers boss relevés.
- **Relance le jeu** après la mise à jour : un `/reload` ne suffit pas (un fichier ajouté).

*Dungeons count: each boss killed in a five-player dungeon is noted with the guild members in the group (no one else, nothing else). opus-bridge sends it to the site, which counts everyone's runs and awards the achievements officers attach to them. One member of the group with the addon and the bridge is enough. `/opus donjons` shows the latest bosses. Restart the game after updating.*

## 0.37.1

### Hauts faits
- **Plus besoin du bridge pour les voir en jeu** : les addons qui ont opus-bridge partagent les hauts faits à la guilde, comme la banque. À la connexion, l'addon demande ce qui lui manque à un membre en ligne. Ce qui passe ainsi est la version publique : **les secrets y restent masqués pour tout le monde**, même pour qui les a obtenus (avec le bridge, ou sur le site, tu vois les tiens).
- **Les niveaux par classe** (15, 30, 45, 55 et 60) et les **nouvelles catégories** créées sur le site par les officiers apparaissent dans l'onglet, avec un sous-menu par classe.

*Guild achievements no longer need opus-bridge to show in game: addons that have it share them with the guild, and you catch up from an online member when you log in. Only the public version travels: secret achievements stay hidden for everyone. Class level achievements and new categories created on the site show in the tab.*

## 0.37.0

Les hauts faits de la guilde.

### Hauts faits
- **Un nouvel onglet « Hauts faits »** (ou `/opus hf`) : la barre de tes points de guilde ; à gauche, les catégories et leur compte (Métiers se déplie en un sous-menu par métier) ; à droite, les hauts faits de la catégorie choisie, en couleur avec leur date s'ils sont à toi, grisés sinon. La bulle dit qui les a.
- **Ils suivent ton compte** : un haut fait appartient au joueur, et tous ses persos le portent. Sur la fiche d'un membre (Guilde), une ligne montre ses hauts faits et ses points.
- **Une notification** quand un nouveau haut fait t'arrive (pas la première fois : ce que tu avais déjà est retenu sans bruit).
- **Créés et accordés par les officiers sur le site** (opus-guild.eu, Hauts faits), certains **secrets** jusqu'à ce qu'on les obtienne. **Les métiers s'accordent tout seuls** : 150, 225 et 300 dans chaque métier, dès qu'un de tes persos (reroll compris) y arrive.
- Ils arrivent en jeu par le client **opus-bridge 0.7.0** (mise à jour automatique) ; sans lui, tu les trouves sur le site.

*Guild achievements. New "Hauts faits" tab (or `/opus hf`): your guild points bar, categories on the left (professions unfold per profession), the chosen category's achievements on the right, coloured with their date when earned. They belong to the player, so all your characters carry them; a member's sheet shows them too. A notification tells you when a new one arrives. Officers create and award them on the site, some are secret until earned; profession tiers (150, 225, 300) are awarded automatically when any of your characters reaches them. They come through opus-bridge 0.7.0.*

## 0.36.0

Les retours du premier raid de guilde (Pic Rochenoire, 5 décembre).

### Butin : le maître du butin
- **Le volet s'ouvre en combat.** Un clic sur la languette l'ouvre à tout moment. Chez le maître du butin, il ne se referme plus tout seul à l'entrée en combat ; chez les autres, il se referme pour dégager l'écran et se rouvre d'un clic.
- **L'état d'une ligne se lit au bord gauche**, sans la déplier : ce qui t'attend colle au bord avec un liseré orange ; un tour qui tourne est en retrait, en bleu pour les objections, en or pour un vote, en violet pour un Suicide King ; ce qui est fini est plus en retrait encore, pâli.
- **À l'ouverture d'un corps, le volet revient à l'onglet « Objets ».**
- **Les boutons ne débordent plus** : ils passent à la ligne. Un bouton **« Banque »** s'ajoute à côté de « Désenchanter » pour un objet que personne de présent n'a en liste.
- **« Tout ramasser »** (Réglages > Butin > Objets du corps, coupé par défaut) : à l'ouverture d'un corps, le maître du butin prend tous les objets relevés ; ils restent dans le butin de la soirée et se remettent par échange, sans revenir au corps après le délai d'objection. Il lui faut de la place dans les sacs ; un objet ramassé ne s'échange que pendant un temps limité. Nouveau : à essayer en donjon avant un raid.
- `/opus raid essai corps` : seul et hors groupe, trois objets posés dans le volet, pour l'essayer sans monter un groupe.

### Le site, par le bridge
- **Les données du site arrivent au `/reload`.** Jusqu'ici, l'instantané, les listes et les métiers apportés par le bridge n'étaient relus qu'à une vraie reconnexion. Avec le client opus-bridge 0.6.0, un `/reload` suffit, après un premier redémarrage du jeu (le temps qu'il découvre l'addon « Opus Bridge (données) » créé par le client). Dans l'onglet Raids, « Du bridge » adopte ensuite le nouvel instantané.

### Métiers
- **Où en est le partage** : le pied de l'onglet dit si tes métiers ont été annoncés à la guilde et à quelle heure, si l'annonce attend parce que tu es en instance ou en combat, et si ton bridge les envoie au site. Au survol d'un artisan, la date à laquelle ses niveaux ont été reçus.

### Corrections
- Échange automatique : le gagnant est reconnu dès l'ouverture de l'échange, les objets se posent un par un, et un objet lié (la pierre de foyer d'un essai) n'est plus tenté.
- `/opus raid oublier` après un essai efface aussi ses objets et ses annonces.
- Plus d'erreur Lua en combat quand un message système arrive : le jeu masque alors son texte aux addons, Opus le laisse passer sans le lire.
- Le maj-clic sur un objet (recettes, contenu et journal de la banque) remet bien son lien dans la discussion.

*First guild raid feedback. Loot: the panel opens in combat and stays open for the master looter; a row's state shows on its left edge (orange: your move; blue, gold, purple: objection, vote, Suicide King running; faded: done); the panel returns to the "Objets" tab when a corpse opens; buttons wrap, with a new "Banque" button; optional "loot everything" for the master looter, handing items out by trade. Site data (snapshot, lists, professions) now arrives on `/reload` with opus-bridge 0.6.0, after one game restart. Professions: the tab footer shows whether your professions were announced to the guild and sent to the site.*

## 0.35.1

- **Métiers : les artisans hors ligne.** Avec le client opus-bridge (0.5.0 ou plus), l'addon reçoit du site le relevé de toute la guilde : les métiers et les recettes de chaque artisan, même déconnecté. La recherche « qui sait faire X » porte alors sur tout le monde, sans avoir à ouvrir chaque artisan. Le site a aussi sa page Métiers.
- *Professions: offline crafters. With the opus-bridge client (0.5.0+), the addon receives the whole guild's professions and recipes from the site, so "who can craft X" covers everyone.*

## 0.35.0

- **Nouvel onglet « Métiers ».** Les métiers de tes personnages et leur niveau sont lus à la connexion ; les recettes d'un métier sont lues en silence quand tu ouvres sa fenêtre.
- **Les artisans de la guilde.** Chaque addon annonce à la guilde les métiers de son personnage. La vue d'ensemble est un tableau : qui a quel niveau dans quel métier. La vue « Par métier » montre, pour le métier choisi par son icône, ses artisans, en ligne d'abord ; ouvrir un artisan lui demande ses recettes, qui arrivent en quelques secondes. Clic droit : lui chuchoter.
- **« Qui sait faire X »** : la recherche de l'onglet cherche dans toutes les recettes connues, les tiennes et celles reçues de la guilde.
- **Partage réglable** : Réglages > Mes métiers, ou `/opus metiers partage non`, pour garder ses métiers pour soi.
- **La grille des grades** quitte la barre d'onglets : elle est maintenant une vue des Réglages (Réglages > Grades).
- *New "Métiers" (professions) tab: professions and levels are read at login, recipes silently when you open a profession window. Each addon announces its character's professions to the guild; pick a profession to see who has it, open a crafter to fetch their recipes, and search "who can craft X" across everything known. Sharing can be turned off in Réglages. The rank grid moved to Réglages > Grades.*

## 0.34.1

- **Suicide King : les absents gardent leur rang.** Le gagnant descend derrière les présents du raid, qui remontent d'un cran ; ceux qui ne sont pas là ne montent ni ne descendent.
- *Suicide King: absent players keep their rank. The winner drops below the raid members present, who each move up one step; players who are not there neither rise nor fall.*

## 0.34.0

### Raids : la soirée et son pupitre
- Le pupitre de la soirée, pour qui mène le butin : un petit cadre déplaçable, repliable en une ligne, qui dit l'état de la soirée (ouverte depuis quand, suspendue et pourquoi), la part de la guilde, le maître du butin, l'instantané chargé (et s'il en arrive un plus neuf par le bridge), le tour en cours avec son compte à rebours, ce qui reste à trancher ou à remettre. Il ouvre et ferme la soirée, ouvre le volet, importe l'instantané, exporte le rapport. Il s'ouvre de lui-même quand un raid de guilde se forme sans soirée ouverte. Clic droit sur le bouton de la minimap, ou /opus pupitre.
- Les rôles de la soirée (la roue dentée du pupitre) : le désenchanteur, le banquier (qui reçoit ce qui part à la banque de guilde : le maître du butin par défaut, ou un présent), les règles fixes, et l'accès aux réglages du butin. À l'ouverture, le maître du butin lit ses rôles ; si celui qu'il avait choisi quitte le raid, Opus le dit. Opus prévient aussi si le groupe n'est pas en mode « maître du butin ».
- La soirée est partagée : c'est celle du maître du butin qui mène le butin, et tout le raid la voit, avec ses durées de tour et son seuil de guilde. Le chef du raid ou un officier qui ouvre ou ferme la soirée sans être maître du butin lui transmet la demande. Ouvrir la soirée puis désigner le maître du butin ne la referme plus : il la reprend à son compte.
- Ouvrir et fermer la soirée est réservé aux officiers de la guilde, au chef du raid et au maître du butin (plus aux assistants : bien des raids font tout le monde assistant). Fermer demande confirmation et prévient s'il reste des objets à remettre. La soirée ne se ferme pas pendant un tour, ni tant qu'un objet attend la décision des officiers. Fermée puis rechargée, elle garde ses objets à remettre.
- Soirée suivie, pour les raids où Opus ne mène pas le butin (à 40 en alliance, sur un autre système) : « Suivre » au pupitre, ou /opus raid suivre. Opus n'annonce rien et n'ouvre aucune fenêtre chez personne ; il note seulement les objets épiques (et ceux des listes) que les membres de la guilde reçoivent, pour l'historique du site et les listes de souhaits.
- Changer de maître du butin pendant un tour est signalé haut et fort : le tour reste chez l'ancien, mieux vaut lui rendre la main jusqu'à sa fin.
- Si l'ancien addon OpusRaid est encore activé, la soirée ne s'ouvre plus (les deux addons menaient le butin ensemble) : le pupitre le dit en rouge et explique quoi faire.
- L'onglet Raids se lit au calme (état de la soirée, instantané, « Ce soir », rapport) : les gestes de la soirée sont au pupitre. On parle désormais de « raid » et non plus de « palier », comme sur le site.

### Raids : l'attribution
- La transparence du calcul pour tout le raid : la ligne dépliée du volet montre les candidats présents, leur score et le rang de l'objet dans leur liste, et « Détails » ouvre le même tableau que chez le maître du butin (la barre du score et ses quatre parts, ce que chacun porte, ce qu'il a reçu ce soir).
- Une objection alors qu'un seul candidat est présent, ou que tous les présents sont candidats, n'ouvre plus un vote sans choix ou sans électeur : les officiers décident. Dans la fiche de décision, « Un autre présent… » donne l'objet à quelqu'un qui ne l'a pas en liste (un reroll, une seconde spécialisation), pour mieux partager le butin de la soirée, avec un motif : celui qui reçoit voit ses compteurs repartir de zéro, le candidat qui ne reçoit pas ne perd rien.
- Un présent qui n'est pas candidat peut objecter depuis la ligne dépliée du volet. Pendant un vote, seul le proposé choisit à qui il laisse l'objet ; les autres candidats se retirent du vote.
- Un candidat qui a Opus dit lui-même ce qu'il porte à l'emplacement de l'objet : la comparaison est là tout de suite, sans attendre l'inspection (qui reste pour les autres, et ne tourne plus hors soirée).
- En mode maître du butin, seules ses annonces ouvrent un tour chez les joueurs. Annoncer en groupe demande le droit de gérer le butin, comme ajouter ou retirer une règle fixe. Un joueur qui rejoint le raid en cours de tour reçoit l'état de la soirée.
- Un objet donné par le menu du maître du butin du jeu (et non par « Donner » d'Opus) est noté comme remis ; donné à un autre que l'attributaire, c'est un écart noté au rapport.
- /opus raid essai ombrecroc : un essai sur de vraies listes, avec le groupe seul et les objets des deux premiers boss d'Ombrecroc.

### Raids : le volet
- Le tour qui tourne se déplie tout seul : objecter, se retirer et l'explication sont sous les yeux.
- Les onglets « Ma liste » et « Ce soir » sont remplis : ta liste du raid avec ce qui est reçu, tombé ce soir et à qui, ou encore en attente ; et le butin de la soirée, objet par objet. « Ce soir » est la même liste partout (onglet Raids, volet, /opus raid soir), et elle est remplie aussi chez qui n'est pas maître du butin.
- Les fenêtres d'avant le volet (annonces et votes) s'en vont, ainsi que sa démonstration : il reste /opus volet essai pour s'entraîner.
- Clic droit sur le bouton de la minimap : un menu (ouvrir Opus, le tableau de la guilde, et pour qui gère le butin, le pupitre et le volet).

### Donjons
- L'onglet Groupe dit combien de membres en ligne font tourner le client opus-bridge (« relais Discord : 2 en ligne ») : c'est ce qui porte une envie de donjon jusqu'à Discord. /opus bridge les nomme. Les membres restés sur une version d'avant ne sont pas comptés.
- Les envies de donjon ne proposent plus « Maintenant » : l'expédition Raid-Helper qui en naissait, un quart d'heure plus tard, avait déjà ses inscriptions closes. « Ce soir » devient le choix par défaut.

### Guilde
- L'onglet Roster rejoint l'onglet Guilde : c'est sa vue « Composition » (classes, spés, rôles, avec ses filtres). Un onglet de moins.
- La banque et le journal de guilde sont rangés par guilde : un personnage d'une autre guilde du même compte ne mélange plus ses relevés avec ceux de la première.
- Moins de messages entre addons : à une demande de rattrapage, un seul membre répond ; une connexion ne fait plus redire sa spé à toute la guilde à chaque fois ; ranger la banque n'envoie plus qu'une photo par onglet.
- Deux officiers sur deux fuseaux horaires ne se corrigent plus sans fin la date d'un essai.

### Corrections
- Un objet que le maître du butin s'attribue n'est plus reproposé à chaque réouverture du corps (sacs pleins, ou corps refermé avant de le prendre) : il reste « à donner » et sa remise est notée quand il quitte le corps.
- Un corps rouvert n'empile plus de lignes en double quand le jeu ne dit pas de quel corps vient un objet. Deux exemplaires du même objet sur un corps font bien deux lignes, et le second ne part plus au premier gagnant sans annonce.
- Un essai fait avant ou après le raid ne se mêle plus au rapport de la soirée. Un vote entre plus de trois candidats a ses boutons dans le volet. Une annonce dont le résultat s'était perdu ne reste plus à « 0:00 » en sonnant en boucle.
- Un invité qui porte le prénom d'un membre absent n'est plus pris pour lui. Les noms de l'instantané sont remis comme le roster les écrit. Le gagnant est reconnu même quand le jeu ne donne que son prénom ; une règle fixe accepte un nom en deux mots.
- En raid à 40, Opus ne relit plus la liste de la guilde des dizaines de fois par seconde.
- Le pupitre ne saute plus quand on le replie après l'avoir déplacé ; la languette répond au premier clic après un glissement ; le volet ouvert à la main ne se referme plus aussitôt.

### English

**Raids: the night and its console**
- The raid night console, for whoever runs the loot: a small movable panel that collapses to one line, showing the night's state (open since when, suspended and why), the guild share, the master looter, the loaded snapshot (and whether a newer one came through the bridge), the current round with its countdown, and what is left to decide or hand over. It opens and closes the night, opens the side panel, imports the snapshot and exports the report. It shows up by itself when a guild raid forms with no night open. Right-click the minimap button, or /opus pupitre.
- Night roles (the console's gear): the disenchanter, the banker (who receives what goes to the guild bank: the master looter by default, or someone present), the fixed rules, and a shortcut to the loot settings. On opening, the master looter is told the roles, and warned when the chosen one leaves the raid. Opus also warns when the group is not in master loot mode.
- The night is shared: the master looter's night runs the loot and the whole raid sees it, with its round timers and guild threshold. A raid leader or officer who opens or closes the night without being master looter sends the request to them. Opening the night and then appointing the master looter no longer closes it: they take it over.
- Opening and closing the night is limited to guild officers, the raid leader and the master looter (no longer raid assistants: many raids make everyone an assistant). Closing asks for confirmation and warns if items are still to be handed over. The night does not close during a round, nor while an item awaits the officers' decision. Closed then reloaded, it keeps its items to hand over.
- Followed night, for raids where Opus does not run the loot (40-player alliance raids on another system): "Suivre" on the console, or /opus raid suivre. Opus announces nothing and opens no window for anyone; it only records the epic items (and list items) guild members receive, for the website's history and wish lists.
- Changing master looter during a round is flagged loudly: the round stays with the previous one, better hand it back until it ends.
- If the old OpusRaid addon is still enabled, the night no longer opens (both addons used to run the loot together): the console says so in red and explains what to do.
- The Raids tab is for reading (night state, snapshot, "Tonight", report): the night's actions live on the console. "Tier" (palier) is now called "raid", as on the website.

**Raids: assignment**
- The calculation is open to the whole raid: the unfolded line of the side panel shows the candidates present, their score and the item's rank in their list, and "Details" opens the same table the master looter sees (the score bar and its four parts, what each candidate wears, what they received tonight).
- An objection when only one candidate is present, or when everyone present is a candidate, no longer opens a vote with no choice or no voter: officers decide. In the decision sheet, "Someone else present…" gives the item to a player who does not have it on their list (an alt, an off-spec), to share the night's loot better, with a reason: the receiver's counters restart from zero, the candidate who does not receive loses nothing.
- Someone present who is not a candidate can object from the unfolded line of the side panel. During a vote, only the proposed player chooses who to leave the item to; other candidates withdraw from the vote.
- A candidate with Opus reports what they wear in the item's slot: the comparison is there at once, without waiting for inspection (which remains for the others, and no longer runs outside a night).
- In master loot mode, only the master looter's announcements open a round for players. Announcing in a group requires the right to manage loot, as does adding or removing a fixed rule. A player joining mid-round receives the night's state.
- An item handed out through the game's own master loot menu (rather than Opus's "Give") is recorded as delivered; given to someone other than the winner, it is logged as a discrepancy in the report.
- /opus raid essai ombrecroc: a trial on real lists, with the group only and the items of the first two Shadowfang Keep bosses.

**Raids: the side panel**
- The running round unfolds by itself: object, withdraw and the explanation are in view.
- The "My list" and "Tonight" tabs are filled: your raid list with what was received, dropped tonight and to whom, or still pending; and the night's loot, item by item. "Tonight" is one list everywhere (Raids tab, side panel, /opus raid soir), and it is filled for non-master-looters too.
- The pre-panel windows (announcements and votes) are gone, along with the panel's demo mode: /opus volet essai remains for practice.
- Right-clicking the minimap button opens a menu (open Opus, the guild board, and for loot managers, the console and the side panel).

**Dungeons**
- The Group tab shows how many online members are running the opus-bridge client ("Discord relay: 2 online"): that is what carries a dungeon wish to Discord. /opus bridge lists them. Members on an older version are not counted.
- Dungeon wishes no longer offer "Now": the Raid-Helper event it created, a quarter of an hour later, already had its sign-ups closed. "Tonight" is now the default.

**Guild**
- The Roster tab joins the Guild tab as its "Composition" view (classes, specs, roles, with its filters). One tab fewer.
- Bank and guild logs are kept per guild: a character in another guild on the same account no longer mixes its records with the first.
- Fewer addon messages: one member answers a catch-up request; a login no longer makes everyone repeat their spec each time; tidying the bank sends one snapshot per tab.
- Trial dates no longer bounce between officers in different time zones.

**Fixes**
- An item the master looter awards to themselves is no longer offered again each time the corpse is reopened (full bags, or corpse closed before taking it): it stays "to give" and its handover is recorded when it leaves the corpse.
- A corpse opened again no longer piles up duplicate lines when the game does not say which corpse an item comes from. Two copies of the same item on one corpse make two lines, and the second no longer goes to the first winner unannounced.
- A test run before or after the raid no longer gets mixed into the night's report. A vote between more than three candidates has its buttons in the side panel. An announcement whose result was lost no longer stays at "0:00" playing its sound.
- A guest sharing a first name with an absent member is no longer mistaken for them. Snapshot names are written the way the roster writes them. The winner is recognised even when the game only gives a first name; a fixed rule accepts a two-word name.
- In a 40-player raid, Opus no longer rereads the guild roster dozens of times per second.
- The console no longer jumps when collapsed after being moved; the tab responds to the first click after a drag; the panel opened by hand no longer closes right away.

## 0.33.0

### Raids : le volet du butin
- Le volet latéral remplace les fenêtres des annonces et du butin. Une languette au bord gauche de l'écran (à glisser vers le haut ou le bas) dit l'état d'un coup d'œil : gemme pâle quand rien ne se passe, or quand des objets circulent, rubis quand une décision t'attend. Une banderole en sort pour décider en un clic (Je le veux, Passer, les noms d'un vote, Le laisser) et suit le tour jusqu'au résultat ; le volet garde le butin de la soirée, ligne par ligne, avec l'explication de chaque décision. Épinglable (il reste ouvert, même en combat). /opus volet ancien rend les fenêtres d'avant.
- Le maître du butin retrouve dans le volet les objets du corps, qui s'ouvre de lui-même avec le corps, et les attributions en cours ou à remettre : Annoncer, Donner, Trancher, Clore le délai ou le tour, Donner à…, Désenchanter ou Pour la banque, Détails (la fiche de l'objet s'ouvre collée au volet).
- L'infobulle de l'objet au survol d'une ligne ou de la banderole (Maj+clic : le lien dans la discussion). Les infobulles s'ouvrent au-dessus de l'élément survolé.

### Raids : l'attribution
- Le vote suit WishVote. Une objection, avec son motif, ouvre un vote entre les candidats présents : chacun vote pour celui qui le mérite selon lui (dans le volet, ou « !vote n k » dans le canal raid). Votent tous les présents sauf ceux qui ont l'objet en liste. Quorum atteint, le candidat en tête reçoit l'objet ; une égalité passe aux officiers ; sans quorum, la proposition tient.
- Les officiers peuvent trancher à tout moment, toujours avec un motif. La fiche de l'objet montre les candidats présents (classe, rang et rôle, score décomposé, ce qu'ils ont déjà reçu, comparaison d'équipement), les voix pendant un vote, et permet d'annoncer ou de trancher en un clic.
- « Je le laisse » : un candidat peut renoncer à un objet pendant le délai ou le vote, au profit d'un autre candidat présent ou du suivant du calcul (« !laisse n [nom] »).
- Suicide King : chacun voit qui s'est déclaré et qui est en tête ; « Passer » (ou « !passe n ») ; le tour finit dès que tous les présents ont répondu. Le maître du butin peut se déclarer lui aussi. Entre déclarés hors liste, le premier déclaré passe devant.
- Le maître du butin peut abréger un tour : « Clore le délai » donne l'objet au proposé quand personne n'a objecté, « Clore le tour » finit un Suicide King avec les déclarés du moment.
- Sans instantané (import oublié, bridge en panne), le butin ne bloque plus : « Annoncer » lance un Suicide King direct, « Donner à… » donne l'objet à un présent choisi dans un menu (aussi pour un objet que personne de présent n'a en liste), le désenchantement reste possible ; tout est noté au rapport.
- Un objet que personne de présent n'a en liste peut partir droit au désenchanteur, choisi parmi les présents. Règles fixes du maître du butin : « /opus raid regle scarabée Bob » (ou « de », « banque ») ; ces objets partent tout seuls à l'ouverture du corps.
- L'objet attribué est donné tout seul depuis le corps, par le menu du maître du butin ; si le jeu refuse, « Donner » permet de réessayer, l'échange reste possible. Alt+clic sur un objet des sacs l'ajoute au volet, à annoncer.
- Les durées des tours se règlent dans Réglages, vue « Butin » (objection de 1 à 5 min, vote de 1 à 3 min, Suicide King de 30 s à 2 min), avec la part de la guilde pour ouvrir une soirée, l'échange automatique et les annonces au raid (courtes par défaut, détaillées au choix).

### Raids : la soirée
- Un rechargement ne ferme plus la soirée de guilde. Le maître du butin retrouve ses attributions telles quelles (les tours reprennent avec le temps qui leur restait), et un joueur qui recharge ou arrive en cours de soirée retrouve les annonces.
- La comparaison d'équipement : chaque client inspecte les membres du raid (hors combat, à portée). Avec Pawn, le verdict est le gain de l'objet dans la meilleure spé de chacun (« +53 % »), sinon l'écart de niveau d'objet ; au survol, ce que l'objet change caractéristique par caractéristique, face à la pièce qu'il remplacerait.
- Infobulle des objets : qui l'a en liste (et à quel rang), et à qui il est allé ce soir.
- L'onglet Raids : « Ce soir » résume la soirée, l'instantané, les objets du soir et le rapport ; « Ma liste » donne un bloc par perso (statut, rôle, soirées, prios perdues, dernier loot, place au Suicide King, objets reçus).
- /opus raid essai pour essayer une soirée en donjon à quelques-uns (rien ne part au site) ; /opus raid oublier efface l'instantané pour essayer sans.

### Donjons
- « Comparer le butin en donjon » (Réglages, vue « Butin », éteint par défaut : sans lui, Opus ne montre rien en donjon). Sous chaque cadre de jet du jeu, une ligne discrète compte les choix (dé, pièce, désenchantement, passer) puis nomme le gagnant et son jet ; un clic montre la liste : le jet de chacun et ce que l'objet lui vaut, ou « ne peut pas ». La bande reste jusqu'au résultat, même après ton choix. Les jets du donjon se suivent aussi dans le volet, avec une courte banderole de résultat quand tu as jeté les dés. Tout est lu en jeu : ça marche avec des joueurs sans Opus. /opus volet essai donjon pour essayer seul.

### Corrections
- Roster : le filtre « Raiders » compte aussi le Magister et les Architectes.
- Raids : l'infobulle d'un candidat ne lève plus d'erreur quand Pawn calcule son gain.
- Un souci d'affichage du volet ne se répète plus dans la discussion : il est dit une fois, et /opus raid diag en donne le détail à signaler sur le Discord.

### English

**Raids: the loot side panel**
- A side panel replaces the announcement and loot windows. A tab on the left edge of the screen (drag it up or down) shows the state at a glance: pale gem when nothing is happening, gold when items are in play, ruby when a decision is waiting for you. A banner slides out so you can decide in one click (I want it, Pass, the names in a vote, Let it go) and follows the round until the result; the panel keeps the evening's loot line by line, with the reason for each decision. It can be pinned (stays open, even in combat). /opus volet ancien brings back the old windows.
- The master looter finds the corpse's items in the panel, which opens by itself with the corpse, along with assignments in progress or still to hand over: Announce, Give, Decide, Close the delay or the round, Give to…, Disenchant or For the bank, Details (the item sheet opens docked to the panel).
- Item tooltip when hovering a line or the banner (Shift+click: link in chat). Tooltips now open above the hovered element.

**Raids: assignment**
- Voting follows WishVote. An objection, with its reason, opens a vote between the candidates present: everyone votes for whoever deserves it in their view (in the panel, or "!vote n k" in raid chat). Everyone present votes except those who have the item on their list. With quorum, the leading candidate gets the item; a tie goes to the officers; without quorum, the proposal stands.
- Officers can decide at any time, always with a reason. The item sheet shows the candidates present (class, rank and role, detailed score, what they already received, gear comparison), the votes during a vote, and lets you announce or decide in one click.
- "Let it go": a candidate can give up an item during the delay or the vote, in favour of another candidate present or the next one in the calculation ("!laisse n [name]").
- Suicide King: everyone sees who declared and who leads; "Pass" (or "!passe n"); the round ends as soon as everyone present has answered. The master looter can declare too. Among off-list declarers, the first to declare goes first.
- The master looter can shorten a round: "Close the delay" gives the item to the proposed player when nobody objected, "Close the round" ends a Suicide King with the current declarers.
- Without a snapshot (forgotten import, bridge down), loot no longer gets stuck: "Announce" starts a direct Suicide King, "Give to…" hands the item to someone present picked from a menu (also for an item nobody present has on their list), disenchanting is still possible; everything goes into the report.
- An item nobody present has on their list can go straight to the disenchanter, chosen among those present. Master looter fixed rules: "/opus raid regle scarab Bob" (or "de", "banque"); these items go out by themselves when the corpse is opened.
- The assigned item is given straight from the corpse through the master loot menu; if the game refuses, "Give" lets you retry, trading still works. Alt+click on an item in your bags adds it to the panel, to be announced.
- Round durations are set in Settings, "Loot" view (objection 1 to 5 min, vote 1 to 3 min, Suicide King 30 s to 2 min), together with the guild share needed to open an evening, auto-trade and raid announcements (short by default, detailed if you prefer).

**Raids: the evening**
- A reload no longer closes the guild evening. The master looter gets the assignments back as they were (rounds resume with their remaining time), and a player who reloads or joins mid-evening gets the announcements back.
- Gear comparison: each client inspects raid members (out of combat, in range). With Pawn, the verdict is the item's gain in each player's best spec ("+53 %"), otherwise the item level difference; on hover, what the item changes stat by stat, against the piece it would replace.
- Item tooltips: who has it on their list (and at what rank), and who received it tonight.
- Raids tab: "Tonight" sums up the evening, the snapshot, tonight's items and the report; "My list" gives one block per character (status, role, evenings, lost priorities, last loot, Suicide King position, items received).
- /opus raid essai to try an evening in a dungeon with a few people (nothing is sent to the site); /opus raid oublier clears the snapshot to try without one.

**Dungeons**
- "Compare loot in dungeons" (Settings, "Loot" view, off by default: without it, Opus shows nothing in dungeons). Under each of the game's roll frames, a discreet line counts the choices (dice, coin, disenchant, pass) then names the winner and their roll; one click shows the list: each player's roll and what the item is worth to them, or "can't use". The line stays until the result, even after you pick. Dungeon rolls also show in the side panel, with a short result banner when you rolled. Everything is read in game: it works with players who don't have Opus. /opus volet essai donjon to try it alone.

**Fixes**
- Roster: the "Raiders" filter now includes the Magister and the Architects.
- Raids: a candidate's tooltip no longer throws an error when Pawn computes its gain.
- A display issue in the side panel no longer repeats in chat: it is reported once, and /opus raid diag gives the details to share on Discord.

## 0.32.0
- Raids : avec le bridge, le rapport de la soirée part tout seul au site à la déconnexion (ou au /reload), sans copier-coller. Il est déposé à la fermeture de la soirée de guilde (ou en quittant le raid), et complété s'il change encore ; les essais hors groupe ne partent pas. L'export à coller reste possible sans bridge.

## 0.31.1
- Raids : « Ma liste » et « Historique » restaient vides en jeu (le texte n'était pas affiché, et la barre de défilement débordait de la fenêtre).

## 0.31.0
- Raids : l'onglet a trois vues. « Ce soir » (la soirée de guilde, l'instantané, les annonces du soir, le rapport), « Ma liste » (tes listes de souhaits avec leurs rangs et les objets déjà reçus, tes soirées, tes prios perdues, ton dernier loot et ta place au Suicide King) et « Historique » (les soirées validées des paliers en cours : qui était là, chaque objet et comment il est parti ; l'infobulle de l'objet au survol). Ma liste et l'historique viennent du site par le client opus-bridge, mis à jour à chaque connexion.
- Raids : avec le bridge, le maître du butin ou un officier importe l'instantané d'un clic (« Du bridge »), sans copier-coller.
- Envies : à la connexion, les envies en cours arrivent en 10 à 20 secondes au lieu d'une minute (le rattrapage part dès que la liste de guilde est chargée, en tête de file).

## 0.30.0
- Raids : l'addon Opus Raid rejoint Opus. Le butin des raids de guilde suit les règles publiées sur opus-guild.eu (page Raids) : listes de souhaits validées sur le site, proposition calculée quand un objet tombe, 3 minutes pour faire objection, vote des non-candidats, décision motivée des officiers, Suicide King pour ce que personne n'a en liste, puis désenchantement ou banque, remise par échange. Si Opus Raid est encore installé, désactive-le : Opus reprend ses données à la première connexion.
- Raids : nouvel onglet « Raids ». La soirée de guilde (l'ouvrir, la fermer, son état), l'instantané du site (importer, détail), les annonces du soir, ta liste de souhaits et ta place au Suicide King, et le rapport à rendre au site. Les fenêtres du butin, des attributions et de la décision des officiers restent à part, elles s'ouvrent en pleine soirée.
- Raids : l'addon ne s'engage que dans une soirée de guilde. Le maître du butin ou un officier l'ouvre de lui-même, et seulement si au moins 80 % du raid est de la guilde (réglable par les officiers : /opus raid seuil). Si le raid passe sous ce seuil en cours de soirée, tout est suspendu jusqu'à ce qu'il redevienne un raid de guilde ; quitter le raid ferme la soirée. Chez les joueurs, seule une annonce d'un membre de la guilde ouvre la fenêtre des attributions.
- Raids : les commandes passent sous /opus raid (/opus raid aide pour la liste) ; /opusraid reste un raccourci.
- Réglages : « À propos » n'est plus un onglet mais une vue de l'onglet Réglages (et /opus apropos), pour laisser la place à « Raids ».

## 0.29.0
- Groupe : les expéditions prévues sur Discord (forum Raid-Helper de la guilde) arrivent en jeu avec le client **opus-bridge** (à installer depuis opus-guild.eu/pont, une ligne à coller). Une envie qui a son expédition porte un badge Discord dans l'angle de sa carte (date, meneur et inscrits au survol) ; les expéditions sans envie en jeu sont listées sous les envies.
- Envies : avec le client opus-bridge, chaque donjon d'une envie devient une expédition sur Discord (à l'heure déduite du créneau : maintenant, ce soir 20 h 30, ce week-end samedi 14 h), et un « Moi aussi » une inscription à l'expédition déjà prévue. Retirer ou clore son envie rend sa place sur Discord, et annule l'expédition si elle reste vide.
- Envies : une envie retirée ou close laisse une trace de 7 jours dans les sauvegardes (OpusDB.retraits), que le client lit ; une envie arrivée à sa fin n'en laisse pas.

## 0.28.3
- Banque, Contenu : la photo des onglets n'arrivait plus chez les autres membres depuis la 0.27.0 (son message portait la même lettre que celui des liaisons Discord, qui le recevait à sa place) : seul celui qui était passé à la banque voyait la grille. Les photos partent sous une nouvelle lettre, et celles des versions 0.27.0 à 0.28.2 sont lues aussi.
- Banque, Contenu : ouvrir la vue sans photo (ou avec une photo de plus d'une heure) la demande aussitôt aux membres en ligne, au lieu d'attendre la minute qui suit la connexion.
- Noms : deux membres au même prénom (Basara Auberdine et Basara Nore, Kibrom Felheart et Kibrom Stormheart…) ne sont plus confondus. Un nom écrit « Prénom-Nom » est rangé en « Prénom Nom », et un prénom seul n'est attribué que s'il ne désigne qu'un membre (ou qu'un membre en ligne).
- Réglages, Diagnostics : bouton « Noms » (/opus diagnoms), comment le jeu écrit les noms ; le relevé est aussi gardé dans les sauvegardes.
- Infobulles : survoler un membre dans Guilde > Par voie ou En ligne pouvait lever une erreur Lua (« bad argument #1 to 'SetText' »). Une infobulle que le jeu refuse ne s'affiche simplement pas, et le refus est noté dans les sauvegardes (OpusDB.diagBulle) pour en trouver la cause.

## 0.28.2
- Réglages, « Teinte des boutons » : en plus du bouton du jeu (par défaut), des boutons aux teintes des planches de la guilde (pétrole de la bannière, écarlate noble, vert de gris, aubergine, ardoise froide, bronze fumé), en relief avec un filet doré ; au prochain /reload.
- Réglages : le texte des diagnostics ne passe plus sous les boutons.

## 0.28.1
- Notifications : un clic droit passe la notification (sans ouvrir la fiche ni l'onglet), maj + clic droit passe aussi celles en attente ; leur nombre s'affiche en bas.
- Envies : « Clore pour mon groupe », dans le menu « Mon envie » de la carte (donjon fait ou abandonné), clôt ton envie sur ce donjon et celles des membres de ton groupe qui en avaient une ; la carte disparaît quand plus personne n'y a d'envie. Sans envie sur ce donjon mais en groupe avec des intéressés, « Moi aussi » le propose aussi.
- Envies : « Former le groupe » disparaît (il recopiait la carte dans « Ton groupe », en double). La carte a son propre bouton « Inviter les dispo » : la composition d'abord, puis les autres disponibles maintenant et en ligne, quatre au plus. La notification « Groupe complet possible » ouvre la carte.
- Onglet Groupe : le panneau « Ton groupe » disparaît, il venait d'avant les envies. Un groupe se monte par une envie (« J'ai besoin d'un donjon… ») et sa carte, qui invite. Le choix du donjon passe en tête de « En ligne à ta portée » et règle la tranche de niveaux des membres proposés ; « Écrire » et « Proposer » restent, et un membre déjà dans ton groupe est signalé.
- Une envie « jusqu'à ce soir » publiée tard dure au moins deux heures (près de minuit, elle expirait presque aussitôt).

## 0.28.0
- Envies : « PL accepté ». Une case du formulaire (et du menu « Mon envie ») dit que le groupe veut bien d'un 60, ou d'un grand, pour le booster dans le donjon, quitte à perdre l'XP des monstres (gris pour lui). La carte l'affiche, les grands qui s'y joignent apparaissent en doré « booste » au lieu du rouge, leur repère sur la barre de niveaux aussi, et la notification comme l'annonce en /g le précisent.

## 0.27.1
- Guilde et Roster : les vues et les filtres passent aussi en onglets dans le bandeau (Par voie, En ligne, Calendrier, Journal, Grades ; Tous, Niveau 60, Raiders, En ligne).
- Les onglets du haut sont posés sur un filet doré, pour les distinguer des onglets de navigation du bas.

## 0.27.0
- Banque : les vues (Participation, Contenu, Journal, Prêts, Sorties) passent en onglets dans le bandeau, à la place du menu ; la ligne d'état (relevé, photo, nombre) passe sous le contenu.
- Contenu : vue en grille, comme la banque du jeu (98 cases, un onglet à la fois), ou en liste. La recherche et « Pour moi » éteignent ce qui ne correspond pas. La photo garde maintenant la case de chaque objet ; une photo de la 0.26.0 se refait au prochain passage à la banque.

## 0.26.0
- Banque, vue « Contenu » : ce que contient chaque onglet, sans aller à la banque. À l'ouverture de la banque, l'addon photographie chaque onglet visible et partage la photo à la guilde. Recherche par nom, filtre par onglet ; le survol montre l'infobulle de l'objet (avec celle de Pawn s'il est installé), maj-clic le met dans la discussion. Chacun ne voit que les onglets que son grade peut voir d'après la grille.
- « Pour moi » : ce que ta classe peut porter à ton niveau (ou dans 5 niveaux) et qui vaut mieux que ce que tu portes, d'après Pawn s'il est installé, sinon d'après le niveau d'objet ; les améliorations d'abord.
- Banque, vue « Journal » : toutes les entrées et sorties, objets, or ou tout, filtrables par onglet et par nom de joueur ou d'objet.

## 0.25.4
- Banque : la vue « Remises » devient « Sorties » (sorties d'objets), « remise » prêtant à confusion avec une réduction.

## 0.25.3
- Banque : un onglet payé avec l'or de la guilde était compté deux fois (le jeu inscrit le retrait pour l'onglet, puis l'achat). Seul l'achat compte ; les relevés de la 0.25.1 sont oubliés et relus au prochain passage à la banque.
- `/opus diagbanque` (banque ouverte) affiche le solde et le journal de l'or tel que le jeu le donne.

## 0.25.2
- Notifications : elles restent 10 secondes au lieu de 4, réglable dans l'onglet Réglages (5, 10 ou 20 secondes, ou jusqu'à un clic) ; le survol les retient toujours.
- Montées de niveau : chaque niveau annoncé s'affiche aussi en notification en haut de l'écran ; un clic ouvre la fiche du membre. Les annonces restent chez toi, jamais en /g.

## 0.25.1
- Banque : le solde réel de la banque s'affiche sous le tableau de participation, lu à chaque passage à la banque et partagé à toute la guilde (le total du tableau n'additionne que les opérations des joueurs).
- Banque : l'achat d'un onglet est relevé dans le journal (« achat d'onglet ») et affiché à côté du solde ; il ne compte plus comme un retrait du joueur qui l'a acheté.

## 0.25.0
- Banque : l'onglet a trois vues, « Participation », « Prêts » et « Remises » (menu en haut à gauche).
- Prêts : le chef et les officiers notent un prêt dans un sens ou dans l'autre, « la guilde lui doit » (un joueur a avancé de l'or) ou « il doit à la guilde ». Le dépôt qui fait le prêt est retrouvé à la banque et y est relié : il ne compte pas comme cotisation. Chaque remboursement s'ajoute au prêt, avec le reste dû. L'addon propose comme remboursements les dépôts d'un débiteur et les retraits d'un créancier (clic sur le prêt pour les confirmer), et demande à un officier qui envoie de l'or à un créancier, par courrier ou par échange, s'il faut le compter.
- Remises : un objet retiré de la banque puis envoyé par courrier ou par échange est noté tout seul, avec qui l'a donné, à qui et comment, un autre de ses personnages compris. Tes retraits pas encore remis restent affichés deux semaines, avec « Remis à… » (en main propre) et « Gardé ».
- Prêts et remises sont visibles de toute la guilde, partagés entre les addons, avec rattrapage à la connexion.
- Banque : les journaux sont redemandés après chaque retrait, pour que l'objet soit connu avant d'être envoyé.

## 0.24.9
- Envies : rôle, créneau et retrait se règlent donjon par donjon. Une envie qui couvre plusieurs donjons est découpée quand tu la modifies depuis une carte : seul ce donjon change, les autres gardent l'envie d'origine.

## 0.24.8
- Envies : sur un donjon où tu as déjà une envie, le menu de la carte devient « Mon envie » : changer ton rôle ou ton créneau met l'envie à jour tout de suite (et la partage), « Retirer mon envie » y est aussi. Le menu n'affiche plus le rôle choisi en guise de titre.

## 0.24.7
- Groupe : un seul bouton pour prévenir la guilde. « J'ai besoin d'un donjon… » reprend le donjon choisi dans « Ton groupe » ; « Proposer à la guilde » disparaît.

## 0.24.6
- Envies : choisis avec quel rôle tu viens. Le formulaire coche tous les rôles que tu sais jouer (décoche pour n'en garder qu'un) ; « Moi aussi » propose le rôle en haut du menu avant le créneau.

## 0.24.5
- Groupe : le donjon choisi dans « Ton groupe » est expliqué (il règle qui t'est proposé plus bas).
- Envies : une nouvelle envie remplace tes envies précédentes sur les mêmes donjons au lieu de s'y ajouter, et une carte ne montre qu'une ligne par joueur (disponible maintenant d'abord).

## 0.24.4
- Envies : les places d'une carte montrent aussi la composition prévue. Pleine : quelqu'un est disponible maintenant ; à demi teintée : un intéressé s'y est déclaré pour un autre créneau (ton envie compte, toi compris) ; grisée : personne. Au survol, qui tient la place.

## 0.24.3
- Donjons : noms et tranches recommandées lus dans la recherche de groupe du jeu (ses activités, par leur numéro), avec un relevé du 19/11/2026 si le jeu ne répond pas. Ce sont les tranches du jeu (et de Dungeon Journal), pas celles du guide Wowhead, qui s'en écartent par endroits. Le jeu n'impose aucun niveau pour entrer. `/opus diagdonjons` enregistre ce que le jeu donne dans les données sauvegardées (visible après /reload).

## 0.24.2
- Donjons : la liste des 35 donjons de Forever (dont les nouveaux : salle des Thanes, ruines de Lordaeron, Excavations des Paluns, Dalaran, cité Submergée, bastion Krol'dok, prison d'Alcaz, repaire des Noiregueules, terrasse du Façonneur); plus de doublons venus du jeu d'origine ni de raids.
- Monstres gris : la barre de niveaux montre en rouge la zone où les monstres du donjon deviennent gris (13 niveaux au-dessus de son maximum) ; les autres joueurs (ton groupe, ou les intéressés d'une envie) y ont leur repère, rouge s'ils feraient perdre l'XP à tout le groupe. Leur niveau passe aussi en rouge, avec l'explication dans la bulle.

## 0.24.1
- Groupe : « Chercher en /g » et « Annoncer mon envie en /g » n'envoient plus rien d'eux-mêmes : le texte s'ouvre dans la discussion de guilde, à relire et envoyer. L'annonce d'une envie renvoie vers l'addon (onglet Groupe) plutôt que vers un chuchotement.

## 0.24.0
- **Onglet Groupe en une seule page** : « Ton groupe » en haut (le donjon et sa barre de niveaux, les cinq places, ce qui manque, l'alerte d'XP, inviter, chercher en /g, vider ; replié en une ligne tant que tu y es seul), puis les envies de donjon de la guilde en cartes (« Former le groupe » remplit la carte du haut), puis les membres en ligne à ta portée (un clic les place, Proposer, Écrire). Le choix du donjon montre tous les donjons, grisés hors de ton niveau.
- La page défile dans une hauteur fixe : la molette fait glisser les cartes au lieu d'en retirer, et la fenêtre ne change plus de taille en défilant.

## 0.23.2
- Envies : tes rôles apparaissent sur tes propres envies même avant la première publication de ta spé ; l'état d'une carte n'est plus coupé.

## 0.23.1
- Envies de donjon : une carte par donjon, comme la recherche de groupe du jeu. Les cinq places du groupe (pleines quand quelqu'un de disponible maintenant la tient), une barre de niveaux qui situe la tranche du donjon face au tien (vert : dans la tranche, jaune : à portée, gris : trop loin), puis les intéressés, les disponibles d'abord ; la note et le détail dans la bulle.
- Réglages : sans rôle déclaré, celui de ta spé est coché ; tu n'as plus qu'à ajouter ceux que tu sais jouer.

## 0.23.0
- **Envies de donjon** (onglet Groupe, bouton « Envies de donjon », ou `/opus envies`) : annonce que tu dois faire un ou plusieurs donjons (quêtes, objets, expérience, avec une note), quand tu es disponible (maintenant, ce soir, ce week-end, ou une précision libre) et combien de temps l'envie reste affichée (3 jours par défaut, jusqu'à ce soir pour « maintenant » et « ce soir »). Toute la guilde voit tous les donjons demandés, grisés hors de ton niveau (un reroll peut être du bon niveau), avec qui les veut, ses rôles, pourquoi et quand.
- « Moi aussi » sur un donjon : tu es partant, au créneau choisi. « Former » remplit le panneau de groupe avec ceux qui sont disponibles maintenant et en ligne ; « Annoncer en /g » prévient ceux qui n'ont pas l'addon.
- Une notification (quelques secondes, en haut de l'écran) annonce chaque nouvelle envie, et prévient quand un groupe complet est possible pour un donjon où tu es disponible. Réglable dans Réglages.

## 0.22.0
- **Plusieurs rôles** : dans Réglages, coche tout ce que tu sais jouer en donjon (un druide en dégâts qui soigne aussi) ; rien de coché, c'est le rôle de ta spé. Le groupe te place à une place libre de l'un de tes rôles, et une proposition te demande le rôle qui manque. Roster et Groupe montrent tous tes rôles (le principal en plus grand). `/opus role soin degats` fait la même chose.
- **Durée des essais** : devient un réglage de la guilde, partagé à tous et modifiable par le chef de guilde seulement (onglet Réglages, ou `/opus duree <grade> <jours>`), pour chaque grade d'essai de la grille.

## 0.21.0
- Guilde : **arrivées et départs en calendrier**, comme celui du jeu. Une case par jour avec le blason de classe de ceux qui arrivent (ligne verte) et de ceux qui partent (ligne rouge), le total du mois, et le détail du jour choisi en dessous (un clic sur un membre ouvre sa fiche). L'addon retient désormais la classe de chaque membre vu, pour garder son blason après son départ.

## 0.20.2
- Onglets dans l'ordre : Guilde, Roster, Groupe, Banque, Grades, Essais, Réglages, À propos.

## 0.20.1
- Guilde : le groupe « Commun » disparaît. Le chef et les officiers forment la « Direction » ; les autres grades sans voie (Pierre brute, les rerolls) ont leur propre groupe, à leur nom.
- Guilde : la colonne d'ancienneté est assez large pour « 05/11 (création) ».

## 0.20.0
- **Onglet Réglages** : ce qui ne se faisait que par `/opus` — annonce des montées de niveau, rôle, bouton de la minimap, durée des essais ; banque (synchroniser) et liaisons Discord (état, import) ; pour le chef et les officiers, restriction et cotisation, contrôle des droits, réglages à faire à la main ; diagnostics. Les commandes `/opus` restent.
- Onglets : Banque, Guilde, Roster, Groupe, Grades, Réglages, Essais, À propos (Essais passe juste avant À propos).

## 0.19.1
- **Niveaux** : l'addon note chaque montée de niveau des membres de la guilde (roster relu chaque minute) et annonce le niveau 60 dans la discussion et au milieu de l'écran, avec le son de montée de niveau. `/opus niveaux` règle les annonces : `60` (par défaut), `paliers` (10, 20… 60), `tous` ou `aucun`. Les dates passent d'un membre à l'autre : on retrouve à la connexion celles qu'on a manquées.
- Fiche d'un membre : bloc « Ses niveaux », avec le 60 mis en avant (ou le dernier niveau), et la liste complète en dépliant ; bloc « Ses persos », une ligne par perso du même joueur (classe, niveau, grade, connexion), un clic ouvre sa fiche.
- Guilde : la banque quitte la liste et la fiche (elle a son onglet) ; la liste montre à la place la dernière connexion avec la dernière zone connue, et « +N » à côté du pseudo Discord pour ses autres persos.

## 0.18.3
- Guilde : nouvelle colonne « Joueur » dans la liste des membres, avec le pseudo Discord de chacun (étoile sur son main, en gris sur un reroll), sans avoir à ouvrir sa fiche.
- Guilde : l'étoile d'un main est l'icône du jeu (marqueur de raid) ; l'emoji ⭐ s'affichait en carré.

## 0.18.2
- Guilde : dans la fiche, note publique et note d'officier côte à côte, chacune avec son bouton « Modifier » et sa boîte qui défile ; sans les droits d'officier, la note publique prend toute la largeur.

## 0.18.1
- Guilde : les notes longues restent dans une boîte de hauteur limitée de la fiche, qui défile à la molette (avec ascenseur), au lieu d'agrandir la fenêtre au-delà de l'écran.

## 0.18.0
- **Liaisons Discord** : avec le bot de la guilde, un officier colle le code de `/persoadmin export` (`/opus import`) ; l'addon le partage aux membres. La fiche d'un membre montre son pseudo Discord, s'il s'agit de son main ou d'un reroll, et ses autres persos. Le plafond de la banque du cœur couvre tous les persos d'un joueur relié, même sans l'addon. `/opus discord` : état des liaisons.
- **Notes de l'addon**, sans la limite de 31 caractères du jeu (jusqu'à 1000) : note publique, lue par tous (écrite par le chef, les officiers ou le joueur sur ses propres persos), et note d'officier, réservée au chef et aux officiers (canal des officiers, effacée chez qui perd ce grade). Boutons dans la fiche du membre ; rattrapées à la connexion.

## 0.17.2 — première version publique
Outils de guilde pour WoW Forever, faits pour la guilde Opus (PvE, EU) et configurables pour toute guilde.

- **Essais** : suivi des Apprentis et des Aspirants, jours restants et grades visés ; promotions et annulations en un clic par boutons sécurisés (selon tes droits), note d'officier préparée à coller ; dates d'essai partagées à ceux qui ne lisent pas les notes d'officier (à défaut, le passage au grade d'essai relevé dans le journal).
- **Banque** : qui a déposé ou retiré de l'or et des objets, qui a utilisé les réparations ; relevé à chaque ouverture et partagé entre les membres qui ont l'addon, il suffit que l'un d'eux passe à la banque. Avec la banque du cœur : une cotisation hebdomadaire entièrement volontaire, barème par niveau et plafond par joueur.
- **Guilde** : membres par voie, fiches (arrivée, histoire, banque, notes) et journal de guilde conservé un an.
- **Roster** : rôles, classes et spés annoncées par l'addon de chacun.
- **Groupe** : former un groupe de donjon avec les membres en ligne de la bonne tranche (avec Dungeon Journal), chuchotement tout prêt, proposition par fenêtre, annonce en guilde, alerte quand l'écart de niveau rend les monstres gris.
- **Grades** : grille des droits comparée en direct au jeu, éditeur de grade, restriction temporaire et cotisation, partagés par le chef et les officiers.
- Apparence native de Forever, bouton de minimap et compartiment d'addons ; `/opus` ouvre la fenêtre.

## 0.17.1
- Guilde : les icônes de classe s'affichent correctement en début de ligne.
- Guilde : l'ancienneté d'un membre arrivé avant le journal relevé affiche la date de création de la guilde (Opus) ou « avant le » début du journal (autres guildes), au lieu de « aujourd'hui ».
- Banque : le texte de la banque du cœur ne dépasse plus en bas de la fenêtre.

## 0.17.0
- Réglages de la guilde (chef et officiers, `/opus reglages` ou bouton dans l'onglet Grades) : restriction temporaire (date de fin, réparations et/ou retraits d'or coupés) et barème de la cotisation, partagés avec la grille.

## 0.16.0
- Banque : la banque du cœur, cotisation hebdomadaire **entièrement volontaire** qui finance les onglets de banque et les recettes rares. Repère par personnage selon son niveau, plafonné par joueur ; colonne « Semaine » (✓ quand c'est fait, jamais de rouge) et total de la semaine. La semaine commence au reset du mercredi.
- Les personnages d'un même joueur sont reconnus (ceux qui se connectent sur le même compte avec l'addon) pour le plafond.

## 0.15.0
- Nouvel onglet **Groupe** : la formation de groupe de donjon quitte le Roster.

## 0.14.0
- Nouvel onglet **À propos** : la guilde, le contact, le Discord et toutes les commandes.

## 0.13.0
- Groupe : changer de donjon prévient les membres déjà placés.
- Groupe : alerte d'XP quand l'écart de niveau rend les monstres gris (13 niveaux ou plus) — dans le groupe, la liste des candidats et la proposition.

## 0.12.0
- Groupe : « Écrire » ouvre un chuchotement avec la proposition déjà rédigée.
- Groupe : « Proposer » ouvre une fenêtre chez les membres qui ont l'addon (« Je viens ! » / « Pas cette fois ») ; une acceptation les place dans le groupe et propose l'invitation.

## 0.11.0
- Former un groupe de donjon : tranche de niveaux du donjon (avec l'addon Dungeon Journal, sinon ±3 niveaux), une place par rôle, invitation et annonce en guilde.
- `/opus role tank|soin|degats|auto` : déclarer son rôle quand la spé ne le dit pas (druide farouche…).

## 0.10.0
- Nouvel onglet **Roster** : rôles de la guilde, classes et spés (annoncées par l'addon de chacun), membres triables ; un clic ouvre la fiche.

## 0.9.0
- Grille configurable par guilde : éditeur de grade (rôle, voie, essai et sorties, droits, or, onglets), partagée par le chef et les officiers.
- Nouvel onglet **Guilde** : membres par voie, fiches (arrivée, histoire, banque, notes) et journal de guilde.
- Essais : les boutons n'apparaissent que si l'on a le droit en jeu ; dates d'essai partagées aux membres qui ne lisent pas les notes d'officier.

## 0.8.0
- Grades : une seule grille, rôle et voie de chaque grade expliqués ; restriction avant l'ouverture des raids appliquée d'office.

## 0.7.0
- Journal de guilde (arrivées, départs, grades) relevé et conservé un an.
- Bouton de minimap et entrée dans le compartiment d'addons.

## 0.6.0
- Fenêtre aux cadres natifs du client : médaillon à l'emblème, onglets, boutons et menus du jeu.

## 0.5.0
- Banque : les relevés sont partagés entre les membres qui ont l'addon (il suffit qu'un seul passe à la banque) ; rattrapage à la connexion.

## 0.4.0
- Banque : participation de chacun (or, réparations, objets), relevée dans les journaux de la banque de guilde.

## 0.1.0 à 0.3.0
- Suivi des membres à l'essai (Apprentis, Aspirants), promotions par boutons sécurisés (`/gpromote`), annulation, note d'officier préparée à coller.
- Contrôle des droits des grades face à la grille.
