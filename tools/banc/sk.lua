-- la règle du Suicide King : le gagnant descend derrière les présents, les absents gardent leur rang
local addon = arg[1] or "."
local Raid = setmetatable({}, { __index = function () return function () end end })
assert(loadfile(addon .. "/RaidSuicideKing.lua"))(nil, { Raid = Raid })

local function Essai (gagnant, presents, attendu)
	local liste, la = { "A", "B", "C", "D", "E", "F" }, nil
	if presents then la = {} for nom in presents:gmatch(".") do la[nom] = true end end
	Raid.Suicide(liste, gagnant, la)
	local rendu = table.concat(liste)
	print((rendu == attendu and "ok     " or "ÉCHEC  ") .. gagnant .. " gagne, présents " .. (presents or "tous") .. " : " .. rendu .. (rendu == attendu and "" or " (attendu " .. attendu .. ")"))
end

Essai("B", "BDF", "ADCFEB")   -- C et E, absents, n'ont pas bougé
Essai("B", "BD", "ADCBEF")
Essai("D", "ABD", "ABCDEF")   -- déjà le présent le plus bas
Essai("B", nil, "ACDEFB")     -- hors groupe : tout en bas
Essai("Z", "A", "ABCDEFZ")    -- hors liste : entre en bas
