-- un corps rouvert plusieurs fois, quand le jeu ne dit pas de quel corps vient l'objet : pas de ligne en double
SANS_SOURCE = true
dofile((arg[0]:gsub("[^/]*$", "")) .. "corps.lua")
