# OpusLootSystem : contrat entre le site et l'addon

Brouillon du 20 novembre 2026. Ce document fixe ce que le site Opus (opus-guild.eu) et l'addon s'échangent pour le
butin de raid. Il ne dépend pas des tables de butin, inconnues avant l'ouverture des raids (9 décembre 2026).

## Principes

- **Le site est la source de vérité.** Il garde les wishlists, les compteurs et tout l'historique. L'addon applique un
  instantané pendant la soirée et tient le journal de cette soirée, sans mémoire longue.
- **Seuls les officiers portent l'instantané.** Le maître du butin l'importe ; un second officier l'importe aussi pour
  reprendre la main si le premier se déconnecte. Le raid ne reçoit que l'annonce de chaque objet quand il tombe
  (candidats, scores, proposition). Une synchronisation plus large viendra si le besoin se confirme en raid.
- **Deux voies, une seule donnée.** Une chaîne à copier-coller marche sans rien installer ; le client de la barre des
  tâches (officiers seulement) écrit et lit les mêmes chaînes dans les SavedVariables, jeu fermé. Il reste un confort.
- **Le retour est un journal d'événements, jamais un état.** Chaque événement a un identifiant unique : soumettre deux
  fois le même rapport ne compte rien en double.
- **Rien ne s'efface, tout se corrige.** Une correction est un nouvel événement qui vise l'événement corrigé (voir plus
  bas). Le site recalcule les compteurs à partir de tous les événements, corrections comprises.
- **Un personnage se désigne par son nom complet** « Prénom Nom », tel que le roster l'écrit. Jamais le prénom seul :
  Basara, Kibrom et d'autres sont portés par plusieurs membres.

## Encodage commun

- Texte ASCII imprimable plus UTF-8 pour les noms, une chaîne par sens.
- Préfixe : `OLS1:I:` pour un instantané, `OLS1:R:` pour un rapport (`1` = version du contrat).
- Enregistrements séparés par `~`, champs par `;` (les mêmes séparateurs que les messages de l'addon ; aucun nom de
  personnage ne les contient). Une liste dans un champ se sépare par `,`.
- Les nombres sont en base 10, les dates en secondes Unix (UTC).
- Fin de chaîne : `~#` suivi de la somme de contrôle Adler-32 en hexadécimal, calculée sur tout ce qui précède `~#`.
  Une chaîne tronquée ou abîmée au collage est refusée en entier.

## Instantané (site → addon)

Chaque enregistrement commence par sa lettre.

| Lettre | Champs | Rôle |
| --- | --- | --- |
| `E` | id, tier, date, version des tables, taille des listes | En-tête. `id` est cité par le rapport ; `version des tables` change quand le site corrige une table de butin ; la taille des listes du palier sert au calcul de la prio perso. |
| `P` | prio perso, prios perdues, dernier loot, gain | Les poids en vigueur (50, 25, 15, 10 au départ). Un changement voté sur le site s'applique au prochain instantané. |
| `J` | nom complet, rôle, prios perdues, dernier loot, gain, `main` ou `reroll` | Un joueur et ses compteurs, déjà normalisés par le site (0 à 1), pour que l'addon ne fasse qu'une somme pondérée. Le rôle est celui de sa liste (`tank`, `heal`, `dps`). |
| `W` | itemID, liste de « nom complet:rang » | Les candidats d'un objet et leur rang dans leur wishlist validée. |
| `S` | liste ordonnée des noms complets | La liste Suicide King, du premier au dernier. |
| `Z` | liste des noms complets | Les désenchanteurs désignés, dans l'ordre de préférence. |

L'instantané couvre toute la guilde, pas seulement le raid du soir : un joueur absent n'est simplement pas candidat,
et rien ne bloque. Seules les incohérences internes refusent l'instantané (un candidat qui n'est pas dans les `J`, un
compteur hors bornes, un joueur en double, une somme de contrôle fausse).

Exemple (abrégé) :

```
OLS1:I:E;i-2026-12-09-a;T1;1765230000;1;12~P;50;25;15;10~J;Basara Nore;tank;0.5;1;0;main~J;Kibrom Felheart;heal;0;0.2;0.4;reroll~W;19019;Basara Nore:1,Kibrom Felheart:3~S;Kibrom Felheart,Basara Nore~#1a2b3c4d
```

## Par le bridge

Le client opus-bridge écrit dans `OpusBridgeFeed.raids` ce que le site prépare pour le membre connecté (`GET /bridge/feed`,
clés françaises) : `maj` (date de génération), `paliers` (les paliers en cours, du plus récent au plus ancien ; pour
chacun ses `listes` — perso, statut, rôle, objets avec leur rang et la date de réception, prios perdues, dernier loot
en soirées (-1 : jamais servi), rang et longueur du Suicide King, présences — et ses `soirees` validées, les 12 plus
récentes, avec les présents et les attributions dans l'ordre de la soirée), et pour un officier du butin
`instantanes`, la chaîne `OLS1:I:` de chaque palier, que l'onglet Raids importe d'un clic. L'instantané ainsi
apporté date de la dernière connexion.

Depuis la 0.39, la soirée dit son raid (voir « Le raid de la soirée ») et l'addon lit dans `OpusBridgeFeed.raids` les
champs suivants. Tous sont facultatifs : un bridge ou un site d'avant ne les écrit pas, et l'addon fait sans.

| Champ | Contenu |
| --- | --- |
| `maj` | Date de production du flux par le site, en secondes Unix. Passé 15 minutes, l'addon dit que les listes ont pu bouger et propose de recharger l'interface (le bridge rafraîchit le fichier, le jeu ne le relit qu'au rechargement). |
| `officier` | Booléen : le membre connecté est officier du butin du site. Seuls eux reçoivent `instantanes` ; à `false`, l'addon dit pourquoi les listes manquent. |
| `paliers[]` | Les raids ouverts sur le site, dans l'ordre du flux. Pour chacun : `code` (le code du raid, « P1-10 »), `nom`, `instances` (les noms d'instance, en anglais), `instancesId` (les instanceID du jeu, appris des rapports validés), `table` (la version de sa table de butin), `compte = { validees, soumises, brouillons }` (l'état de ses listes de souhaits), et comme avant `listes` et `soirees`. |
| `instantanes[code]` | La chaîne `OLS1:I:` du raid `code`. Son en-tête `E` porte le code du raid (champ `tier`) et la date de calcul des listes. |
| `rapports[]` | Ce que le site a reçu : `{ id = "ML/debut", raid = code ou "", etat = "imported" \| "review" \| "validated" \| "a_rattacher", n }`, `n` étant le nombre d'événements connus du site. L'addon en tire l'état du rapport (voir « Rapport »). |

`instancesId` et `instances` ne servent qu'à présélectionner le raid à l'ouverture (par l'instanceID, sinon par le nom,
sans casse ni accents) et à alerter quand on entre dans l'instance d'un autre raid que celui de la soirée. Ils ne
choisissent jamais à la place de qui ouvre : on ouvre souvent dehors.

Dans l'autre sens, le rapport part sans copier-coller. Opus dépose la chaîne `OLS1:R:` dans `OpusDB.raid.rapports`,
par id de soirée (`chaine`, `id`, `n` événements, `complet`, `t`), jamais effacée ; `OpusDB.raid.rapport` reprend le
dernier dépôt de la soirée en cours, pour les bridges d'avant la v0.8. Le dépôt se fait quand la soirée de guilde se ferme, à l'export, et à la
déconnexion ou au /reload (la soirée encore ouverte part alors sans les écarts « pas_remis », notés à sa fermeture).
Seule une soirée de guilde se dépose : une annonce faite en groupe, soirée ouverte, la marque (`soiree.guilde`) ; les
essais hors groupe restent en jeu. Le bridge l'envoie à `POST /bridge/report` (`{ text }`) dès que WoW a écrit le
fichier : chaque soirée déposée, une seule fois par chaîne. Depuis la 0.39, la fermeture de la soirée propose de
recharger l'interface pour que le rapport parte tout de suite, et les autres addons du raid en gardent une copie que
leur bridge envoie aussi (voir « Réplication du rapport »). Une soirée que la suivante remplace est déposée complète
puis rangée dans `OpusDB.raid.historique`, qui garde toutes les soirées (`/opus raid soirees`, `/opus raid export n`). Le site l'importe comme s'il était collé, dans le raid que dit son en-tête `E` (`codeDuRaid`) ; à défaut, dans
celui de son instantané (ou celui où le rapport est déjà) ; sinon le rapport est gardé à l'état « a_rattacher », à
ranger dans un raid par un officier. Depuis la 0.39, le site accepte un rapport envoyé par n'importe quel membre (le
maître du butin, ou un membre du raid qui en tient une copie) et ignore les événements qu'il connaît déjà : le
dédoublonnage se fait par identifiant d'événement. Un refus (422, avec son message) n'est pas renvoyé.

L'addon dit où en est le rapport d'une soirée, d'après `rapports[]` du flux (relu au rechargement) :

| Ce que dit le flux | État affiché |
| --- | --- |
| rien pour cet id | « déposé, pas encore parti » (ou « pas encore déposé ») ; « en cours » tant que la soirée est ouverte |
| `n` ≥ le nombre d'événements du journal | « reçu par le site (n événements) » |
| `n` plus petit | « reçu en partie (n événements sur N) » : la suite part au prochain envoi |
| `etat = "a_rattacher"` | « reçu, à ranger dans un raid par un officier » |
| `etat = "validated"` | « validé sur le site » |

## Proposition calculée

Pour un objet, l'addon classe les candidats **présents dans le raid** par un score sur 100 :

```
score = P.perso × (taille − rang + 1) / taille
      + P.perdues × prios perdues + P.dernier × dernier loot + P.gain × gain
```

Les trois compteurs arrivent normalisés entre 0 et 1, **1 étant le plus méritant** : beaucoup de prios perdues, pas
de loot depuis longtemps, gros gain. En cas d'égalité, le meilleur rang passe devant, puis le plus de prios perdues ;
l'égalité est annoncée et le maître du butin tranche. Un objet sans candidat présent part en Suicide King.

### Objection et vote

Dans le canal raid, sans addon côté joueurs. Chaque annonce porte un numéro `n`. « !objection n [motif] » pendant 3
minutes, d'un joueur ou d'un officier, ouvre un vote de 2 minutes **entre les candidats présents** (dans l'ordre du
calcul, numérotés dans l'annonce du vote) : « !vote n k » (k, le numéro du candidat, ou son nom ; « !vote k » s'il n'y a
qu'un vote en cours). Votent tous les présents sauf les joueurs qui ont l'objet en liste, officiers compris, une voix
chacun ; le dernier vote compte. Quorum : la moitié des électeurs (arrondie au-dessus). Quorum atteint : le vote
s'applique, le candidat en tête reçoit l'objet ; une égalité en tête passe aux officiers. Pas de quorum : la
proposition du calcul s'applique.

Les officiers (le raid et le progress : rôle clé, boss bloquant, égalité) peuvent trancher **à tout moment** avant
l'attribution, pendant le délai comme pendant le vote, toujours avec un motif (`D`).

## Rapport (addon → site)

Un enregistrement `E` d'en-tête : id du rapport (`<maître du butin>/<début du raid>`), id de l'instantané utilisé,
maître du butin, début, fin, puis depuis la 0.39 le code du raid de la soirée et l'instanceID du jeu :

```
E;id;instantane;ml;debut;fin;codeDuRaid;instanceID
```

Les deux derniers champs sont en fin d'enregistrement ; vides ou absents, ils sont acceptés (rapports d'avant la 0.39,
soirée ouverte sans raid, journal noté hors instance). Le site range le rapport dans le raid `codeDuRaid` (à défaut
d'après l'instantané ; sinon à l'état « a_rattacher ») et apprend de `instanceID` quelle instance du jeu est quel raid
(c'est ce qui revient dans `paliers[].instancesId` du flux). `instanceID` est celui de la première instance (raid ou
donjon) où un événement s'est noté. Deux raids le même soir font deux rapports : une soirée rouverte sur un autre raid
commence un nouveau journal, et l'ancien est archivé.

Puis un enregistrement par événement, dans l'ordre du journal. Chaque événement commence
par sa lettre, son identifiant et sa date ; l'identifiant est `<maître du butin>/<début du raid>/<numéro d'ordre>`.

| Lettre | Événement | Champs propres, dans l'ordre |
| --- | --- | --- |
| `T` | Objet tombé | boss, itemID, présents (liste des noms complets) |
| `O` | Proposition | id de `T`, candidat retenu, scores (liste de « nom:score », score avec un point décimal) |
| `X` | Objection | id de `O`, auteur |
| `V` | Vote | id de `X`, voix du proposé, voix des autres candidats, abstentions, quorum atteint (0/1), gagnant (vide : égalité ou pas de quorum), voix de chaque candidat `nom:voix,…` |
| `D` | Décision des officiers | id de `O` (vide après un rechargement en plein Suicide King), attributaire, officier, motif |
| `A` | Attribution | id de `T`, attributaire (vide pour la banque), voie (`wish`, `sk`, `de`, `banque`, `suivi`, `partage`, `divers` ou `invite`) |
| `M` | Remise | id de `A`, destinataire, mode (`echange` : par échange ; `ramasse` : le maître du butin lui-même ; `maitre` : donné depuis le corps par le menu du maître du butin) |
| `K` | Écart constaté | id de `A`, nature (`autre_destinataire`, `pas_remis`, `delai_proche`), détail (le destinataire réel, l'attributaire, ou les secondes d'échange restantes) |
| `C` | Correction | voir ci-dessous |

Le même rapport peut s'exporter plusieurs fois dans la soirée : le site garde chaque événement par son identifiant et
n'ajoute que les nouveaux. Un `K` `pas_remis` noté à un export est résolu de lui-même si une remise `M` de la même
attribution arrive dans un export suivant.

`T` porte les présents parce que le site en a besoin pour compter les prios perdues : un candidat absent ne perd rien.

## Partage du butin

Une décision des officiers peut donner l'objet à un présent qui ne l'avait pas en liste (un reroll, une seconde
spécialisation), quand le candidat a déjà beaucoup reçu ce soir-là : c'est un `D` (avec son motif) suivi d'un `A` de
voie `partage`. Une objection alors qu'un seul candidat est présent n'ouvre pas de vote : elle passe aux officiers,
qui décident ainsi, ou autrement. Celui qui reçoit voit ses compteurs repartir de zéro ; le candidat qui ne reçoit pas
ne compte pas de prio perdue.

## Hors butin (voie `divers`)

Certains objets ne passent ni par les listes ni par le Suicide King : un objet de quête, un objet commun ou gris, un
objet que le maître du butin a marqué hors butin sur son poste (`/opus raid horsbutin <id|lien> [non]`), ou un objet
qu'il donne directement (« Donner à… »), faute de candidat présent en liste. Il le remet sans dés ; le rapport porte un
`T` puis un `A` de voie `divers`.

Côté site, une attribution `divers` est hors butin : elle ne fait perdre de prio à personne, ne fait bouger aucun
compteur et ne déplace personne dans la liste Suicide King. La remise suit le
même chemin que les autres (`M`, et un écart `K` si l'objet n'est pas remis). Jusqu'à la 0.38, « Donner à… » notait
`wish`, qui comptait comme un souhait servi.

## Le raid de la soirée

Le site ouvre plusieurs raids à la fois, chacun avec ses listes et son instantané. Depuis la 0.39, la soirée de guilde
dit lequel elle joue : le choix est explicite à l'ouverture (menu du pupitre, ou `/opus raid ouvrir [code]`), présélectionné
d'après l'instance où l'on se trouve, jamais pris en silence. Chez qui gère le butin, l'instantané de ce raid est importé
du flux à l'ouverture, et l'addon dit ce qui cloche : aucune liste validée, flux de plus de 15 minutes, pas officier du
butin du site, listes importées d'un autre raid. Le code du raid part dans l'annonce d'ouverture, dans les messages `G`
et `H` (voir « Messages d'addon »), dans le journal (`raid`, `instance`) et dans l'en-tête `E` du rapport. Sans flux
(pas de bridge) ou pour un essai, la soirée s'ouvre sans raid, comme avant.

## Soirée suivie (raid hors Opus)

Dans un raid où Opus ne mène pas le butin (à 40 en alliance, sur un autre système), un membre peut **suivre** la soirée
(`/opus raid suivre`, ou « Suivre » au pupitre). L'addon n'annonce rien, n'envoie rien aux autres addons et n'ouvre
aucune fenêtre : il lit le chat de butin et note, pour chaque objet épique (ou d'une liste de l'instantané importé) reçu
par un membre de la guilde, un `T` (présents : les membres de la guilde dans le raid) puis un `A` de voie `suivi`. Ni
proposition, ni remise, ni écart.

Un seul membre suit la soirée : celui qui suit le dit aux addons de la guilde (message `F`, sans rien afficher), et un
second suivi est refusé ; si deux membres cliquent ensemble, le plus récent s'arrête. Si deux rapports de la même
soirée arrivent quand même au site (deux bridges), il ne compte qu'une fois le même objet au même joueur à moins d'un
quart d'heure d'écart, et une seule soirée pour deux rapports qui se chevauchent. Le même rapport reçu plusieurs fois
ne change rien : chaque événement est gardé par son identifiant.

Côté site, une attribution `suivi` compte comme un objet reçu (liste de souhaits, historique) et remet les compteurs
du servi à zéro si l'objet était dans sa liste ; elle ne fait perdre de prio à personne et ne touche pas la liste
Suicide King.

### Déjà reçu ailleurs (Opus 0.40)

Un objet déjà reçu n'est plus proposé au même joueur : le site le retire des candidats `W` de l'instantané d'après les
rapports validés du raid (toutes voies, corrections appliquées), et l'addon fait de même pour ce que ce poste a vu dans
ses soirées des dix derniers jours. La ligne reste dans la liste du joueur, à son rang.

Quand un joueur a reçu l'objet hors d'une soirée d'Opus, le maître du butin ou un officier le note en jeu
(« Déjà reçu… », `/opus raid dejarecu`) : un `T` de boss « déjà reçu ailleurs », sans présents, puis un `A` de voie
`suivi`. La date de ces deux événements est **celle où l'objet a été reçu** (demandée à qui le note), pas celle de la
note : elle peut précéder le début de la soirée du rapport. Le site applique l'attribution à cette date : les compteurs
du joueur repartent de zéro ce jour-là, et ce qu'il a perdu depuis reste compté. Depuis le site, la correction
« objet ajouté » accepte la même date en quatrième champ (`itemID,nom,voie,AAAA-MM-JJ`) ; sans elle, l'objet compte à
la fin de la soirée du rapport.

### Au rand, avec des invités (Opus 0.41)

Quand un invité (hors de la guilde) est intéressé, le maître du butin met l'objet au `/rand` du jeu entre tous les
intéressés ; il confirme le gagnant. Au rapport : le `T`, puis
- un invité gagne : `A` de voie `invite`. Le site n'y compte ni prio perdue ni Suicide King ;
- un membre gagne un objet de sa liste : un `O` dont les « scores » sont les jets (`nom:jet`), un `D` de motif
  « au rand (jet) », puis `A` de voie `wish` ;
- un membre gagne un objet hors de sa liste : `A` de voie `sk`.
Un site qui ne connaît pas la voie `invite` refuse le rapport : le site se déploie avant l'addon.

## Suicide King

Un objet sans candidat présent en wishlist part en Suicide King. Pendant 1 minute, les intéressés se déclarent
(fenêtre de l'addon, ou « !sk n » dans le canal raid). L'intéressé présent le plus haut dans la liste gagne et passe en
bas ; les autres gardent leur ordre ; un intéressé absent de la liste vient après tous ceux qui y sont, et y entre en
bas s'il gagne. La liste de la soirée part de l'instantané (`S`) ; le site la recalcule depuis les attributions `A`
de voie `sk`, dans l'ordre du rapport.

## Objets dont personne ne veut

Un objet sans candidat en wishlist, que personne ne prend en Suicide King dans le délai, ne compte pour personne. Il
part au désenchantement s'il y a un désenchanteur présent, sinon à la banque :

- **`de`, désenchantement** : l'objet va au premier désenchanteur désigné (`Z`) présent dans le raid. L'addon le
  propose ; le maître du butin peut en choisir un autre.
- **`banque`** : l'objet va à la banque de guilde, par exemple un objet lié quand équipé qu'on préfère vendre.

Ces deux voies ne touchent aucun compteur et ne déplacent personne dans la liste Suicide King. La remise suit le même
chemin que les autres (`M`, et un écart `K` si l'objet n'est pas remis).

Les composants de désenchantement vont à la banque de guilde, où les membres peuvent les demander (décision du
2026-11-22).

## Messages d'addon

Les addons Opus du raid se parlent par messages d'addon, préfixe « OpusRaid », sur le canal du raid (ou du groupe) ;
champs séparés par `;`, messages d'au plus 250 octets. Une lettre inconnue est ignorée : une version d'avant ne casse
pas sur les messages d'après. Le détail des tours (annonces, objections, votes, Suicide King) est en tête de
`RaidComm.lua` ; ce qui touche la soirée et son rapport est fixé ici.

### La soirée

| Message | Sens |
| --- | --- |
| `G;ouverte;début;par;objection;vote;sk;seuil;raid` | Le maître du butin dit où en est sa soirée : ouverte (1) ou non (0), depuis quand, par qui, ses durées (secondes), son seuil (%), et en 9e champ (0.39) le code de son raid, vide pour une soirée sans raid. Envoyé à l'ouverture, à la fermeture, et en réponse à `Q`. Un `G` à 8 champs (0.38) se lit comme une soirée sans raid. |
| `H;ouvrir;raid` | Un chef du raid ou un officier qui n'est pas maître du butin lui demande d'ouvrir la soirée sur ce raid (0.39 : le code en 3e champ). Un `H;ouvrir` sans code (0.38) ouvre sans raid ; une 0.38 qui reçoit le code ne le lit pas. `H;fermer` demande la fermeture. |

### Réplication du rapport

Le rapport ne partait qu'à la déconnexion du maître du butin, et se perdait s'il plantait ou n'avait pas de bridge.
Depuis la 0.39 (`RaidReplique.lua`), le maître du butin diffuse son journal ligne à ligne aux addons Opus du raid ;
chacun garde une copie, que son bridge envoie aussi. Le site dédoublonne par identifiant d'événement.

| Message | Sens |
| --- | --- |
| `Y;debut;instantane;raid;instance` | L'en-tête de la soirée du maître du butin, qui est l'expéditeur : l'id du rapport est « ML/debut ». Envoyé au début, quand l'en-tête change, et avant une réponse à une redemande. |
| `J;debut;k;p;q;texte` | Le morceau `p` sur `q` de la ligne `k` du rapport (`k` à partir de 1 : la ligne telle que le rapport l'écrit, lettre, identifiant, date et champs). `texte` est tout le reste du message, « ; » compris. |
| `Z;debut;n;fin;somme` | La fin : `n` lignes, l'heure de fin de l'en-tête `E`, et la somme Adler-32 du corps complet du rapport. La copie vérifiée est rangée dans `OpusDB.raid.rapports[id]` avec `copie = true` et `de = ML`. |
| `U;debut;k` | Un récepteur redemande les lignes à partir de `k`. Le maître du butin ne sert qu'une redemande à la fois. |

Règles :

- des messages d'au plus 250 octets, au plus environ un par seconde, et rien pendant un combat de boss ;
- jamais pour un essai, ni hors soirée de guilde ;
- une copie ne remplace ni le dépôt du maître du butin ni une copie plus complète ;
- sans `Z` (le maître du butin a planté), la copie partielle est déposée à la déconnexion du récepteur ;
- les addons 0.38 ignorent ces lettres.

## Corrections

Les journaux ne voient pas tout : un objet remis à quelqu'un d'autre avec l'accord des officiers en vocal, un objet
qui change de mains entre deux joueurs, un butin ramassé hors de l'addon, une erreur de clic. Ces cas passent par un
événement `C`, jamais par une modification.

`C` : identifiant, date, événement visé (ou vide pour un ajout), nature, nouvelle valeur, auteur, motif, officiers
qui ont donné leur accord (liste, peut être vide).

| Nature | Usage | Nouvelle valeur |
| --- | --- | --- |
| `reattribution` | L'objet est allé à quelqu'un d'autre que l'attributaire. | nom complet |
| `annulation` | L'attribution ne compte pas (objet perdu, rendu). | vide |
| `ajout` | Un objet attribué sans que l'addon le voie. | itemID, attributaire, voie |
| `voie` | L'attribution est passée par la mauvaise voie (wishlist, Suicide King, désenchantement, banque). | `wish`, `sk`, `de` ou `banque` |
| `compteur` | Un ajustement direct des prios perdues d'un joueur, en dernier recours. | nom complet, écart (+1, −2…) |

| `confirmation` | Un écart `K` était voulu (l'événement visé est le `K`). | vide |

Le motif est obligatoire. Le site garde l'événement d'origine et la correction côte à côte : l'historique affiche
« corrigé » et le détail au survol.

### Où saisir une correction

1. **Sur le site, à la revue du rapport (première version).** Un rapport soumis passe par trois états : *importé*,
   *en revue*, *validé*. Pendant la revue, les officiers voient les attributions et les écarts `K`, et ajoutent les
   corrections. Seuls les rapports validés entrent dans les compteurs du prochain instantané. Un rapport validé peut
   encore recevoir une correction plus tard ; les compteurs sont alors recalculés.
2. **En jeu, plus tard.** Un bouton « Réattribuer » ou « Annuler » sur une attribution, chez le maître du butin, produit
   le même événement `C` dans le rapport. Le site n'a rien à changer pour l'accepter.

### Ce que l'addon détecte seul

Pour limiter la saisie, l'addon du maître du butin compare chaque remise à l'attribution :

- l'objet part par échange à quelqu'un d'autre que l'attributaire → `K` `autre_destinataire` ;
- l'objet n'est pas remis à la fin du raid → `K` `pas_remis` ;
- il reste moins de 20 minutes sur le temps d'échange → `K` `delai_proche`, et une alerte en jeu.

Chaque écart doit être résolu à la revue : par une correction, ou par une confirmation (« c'était voulu »). Un échange
entre deux joueurs, sans le maître du butin, reste invisible : il passe par une correction saisie à la main.

## Les compteurs

Le site les calcule à chaque instantané, à partir des rapports **validés** du palier, corrections comprises, dans
l'ordre des attributions (spécification WishVote, § 3). Les candidats d'un objet sont les joueurs présents (`T`) qui
l'ont dans leur wishlist validée.

- **Prios perdues** : +1 à chaque candidat présent quand l'objet part à un autre, quelle que soit la voie ; remise à 0
  quand le joueur reçoit un objet de sa wishlist. Un absent ne bouge pas. Normalisé : compteur ÷ le plus grand
  compteur de la guilde.
- **Dernier loot de wishlist** : le nombre de soirées validées du tier où le joueur était présent (dans la liste des
  présents d'au moins un objet tombé) depuis son dernier objet de wishlist ; 0 s'il l'a reçu à sa dernière soirée, une
  absence ne compte pas. Normalisé : soirées ÷ (le plus grand écart + 1) ; un joueur jamais servi vaut 1 et passe devant
  tous.
- **Gain** : 0 pour l'instant. Il dépend de l'équipement porté (bonus de set, écart de paliers), que le site ne
  connaît pas encore.
- **Liste Suicide King** : l'ordre de départ fixé par les officiers sur le site, puis, rapport après rapport, chaque
  gagnant d'une attribution `sk` passe en bas. L'instantané porte la liste qui en résulte (`S`) et les
  désenchanteurs (`Z`) ; chaque nom de `S` a son enregistrement `J`, wishlist ou pas.

## Décisions

- Les compteurs « dernier loot » et « gain » se calculent sur tout le tier, pour commencer ; on ajustera à l'usage.
- Le quorum du vote est la moitié des présents non candidats (arrondie au-dessus).
- Un seul officier valide un rapport.
- Les composants issus du désenchantement vont à la banque de guilde, où les membres peuvent les demander.
- Le Suicide King reste simple : le gagnant passe en bas de la liste à chaque attribution (variante confirmée le
  2026-11-22).
- Ces règles sont celles des raids de guilde (10 et 20). Les raids à 40 se feront en alliance, avec des règles propres
  définies avec l'alliance.
