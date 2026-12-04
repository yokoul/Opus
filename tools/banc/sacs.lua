-- le maître du butin s'attribue un objet, sacs pleins : rouvrir le corps ne le repropose pas
SACS_PLEINS = true
dofile((arg[0]:gsub("[^/]*$", "")) .. "corps.lua")
