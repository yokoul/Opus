#!/bin/sh
# Les bancs d'essai hors jeu (lua 5.4) : sh tools/banc/tout.sh, depuis le dossier de l'addon.
# tours : le déroulement d'une soirée à plusieurs clients ; corps : les objets d'un corps ; volet2 : le volet ;
# soiree : la soirée partagée (ouvrir, fermer, refus) ; raidsoiree : le raid de la soirée (choix, instantané, en-tête du
# rapport, hors butin) ; replique : le rapport répliqué entre clients.
ici=$(cd "$(dirname "$0")" && pwd)
addon=$(cd "$ici/../.." && pwd)
for b in tours corps rouvert sacs ramasser volet2 soiree guildes partage suivi noms sk metiers hautsfaits temoins raidsoiree replique dejarecu rand; do
	n=$(lua "$ici/$b.lua" "$addon" 2>&1 | grep -c "ÉCHEC\|attempt\|traceback\|cannot open\|No such file")
	echo "$b : $n souci(s)"
done
# tout l'addon chargé, chaque onglet ouvert, chaque bouton visible cliqué (une demi-minute)
lua "$ici/tout_charger.lua" "$addon" 2>&1 | tail -2
