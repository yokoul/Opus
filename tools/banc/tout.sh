#!/bin/sh
# Les bancs d'essai hors jeu (lua 5.4) : sh tools/banc/tout.sh, depuis le dossier de l'addon.
# tours : le déroulement d'une soirée à plusieurs clients ; corps : les objets d'un corps ; volet2 : le volet ;
# soiree : la soirée partagée (ouvrir, fermer, refus).
ici=$(cd "$(dirname "$0")" && pwd)
addon=$(cd "$ici/../.." && pwd)
for b in tours corps rouvert sacs ramasser volet2 soiree guildes partage suivi noms sk metiers hautsfaits temoins; do
	n=$(lua "$ici/$b.lua" "$addon" 2>&1 | grep -c "ÉCHEC\|attempt\|traceback")
	echo "$b : $n souci(s)"
done
# tout l'addon chargé, chaque onglet ouvert, chaque bouton visible cliqué (une demi-minute)
lua "$ici/tout_charger.lua" "$addon" 2>&1 | tail -2
