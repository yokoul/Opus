-- Tout l'addon, dans l'ordre du .toc, sur une imitation très permissive du jeu : chaque fenêtre s'ouvre, chaque onglet
-- s'affiche, les commandes passent. Ne vérifie pas ce qui s'affiche : attrape les erreurs Lua (une fonction retirée
-- encore appelée, une variable locale oubliée), que le jeu ne montrerait qu'au clic.
local dossier = arg[1]
local temps = 1000
local cadres, minuteries = {}, {}
local Mock = {}
local function Nouveau (parent) local m = setmetatable({ montre = true, scripts = {}, parent = parent }, Mock) cadres[#cadres + 1] = m return m end
local function Visible (c) while c do if not rawget(c, "montre") then return false end c = rawget(c, "parent") end return true end
Mock.__index = function (t, k)
	if type(k) ~= "string" or not k:match("^%u") then return nil end
	if k:match("^Create") or k:match("^Get.*Texture$") or k == "GetFontString" or k == "GetParent" or k == "GetScrollChild" then return function (self) return Nouveau(k:match("^Create") and self or nil) end end
	if k == "Show" then return function (self) self.montre = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
	if k == "Hide" then return function (self) self.montre = false if self.scripts.OnHide then self.scripts.OnHide(self) end end end
	if k == "IsShown" or k == "IsVisible" then return function (self) return self.montre end end
	if k == "SetShown" then return function (self, v) if v then self:Show() else self:Hide() end end end
	if k == "SetScript" or k == "HookScript" then return function (self, n, f) self.scripts[n] = f end end
	if k == "GetScript" then return function (self, n) return self.scripts[n] end end
	-- comme le jeu : SetText n'accepte qu'un texte, un nombre ou rien
	if k == "SetText" then return function (self, v) assert(v == nil or type(v) == "string" or type(v) == "number", "bad argument #1 to 'SetText'") self.texte = v end end
	if k == "GetText" then return function (self) return self.texte or "" end end
	if k == "IsEnabled" then return function () return true end end
	if k == "IsMouseOver" or k:match("^Is") then return function () return false end end
	if k:match("Width$") or k:match("Height$") or k == "GetLeft" or k == "GetTop" or k == "GetBottom" or k == "GetRight" or k == "GetNumLines" then return function () return 40 end end
	if k:match("Scale$") then return function () return 1 end end
	if k == "GetFrameLevel" or k == "GetID" then return function () return 5 end end
	if k == "GetPoint" then return function () return "TOPLEFT", UIParent, "TOPLEFT", 0, 0 end end
	if k == "GetName" then return function () return "Cadre" end end
	if k == "SetFont" then return function () return true end end
	if k == "Click" then return function (self) if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end end
	-- le reste : une chose qui s'appelle (et ne rend rien) et qui s'indexe (Enum.X.Y, C_Truc.Machin())
	local m = setmetatable({ montre = true, scripts = {}, sansEssai = true }, Mock)
	rawset(t, k, m)
	return m
end
Mock.__call = function () return nil end
local connus = {
	GetTime = function () return temps end, time = function () return 1800000000 + math.floor(temps) end, date = os.date,
	strtrim = function (s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end,
	strsplit = function (sep, s) local t = {} for m in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = m end return table.unpack(t) end,
	wipe = function (t) for k in pairs(t) do t[k] = nil end return t end, unpack = table.unpack, tinsert = table.insert, tremove = table.remove,
	tContains = function (t, v) for _, x in ipairs(t) do if x == v then return true end end return false end,
	CopyTable = function (t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end return c end,
	format = string.format, strlenutf8 = function (s) return #s end, floor = math.floor, max = math.max, min = math.min,
	CreateFrame = function (_, nom, parent) local c = Nouveau(type(parent) == "table" and parent or nil) if type(nom) == "string" then rawset(_G, nom, c) end return c end, CreateFont = function () return Nouveau() end,
	GetItemInfo = function (id) return "Objet " .. tostring(id), nil, 4, 60 end, GetItemInfoInstant = function (id) return id, "Armure", "Tissu", "INVTYPE_HAND", "icone", 4, 1 end,
	UnitName = function () return "Moi", "Meme" end, UnitGUID = function () return "g1" end, UnitClass = function () return "Démoniste", "WARLOCK" end,
	UnitLevel = function () return 60 end, GetRealmName = function () return "Forever" end,
	IsInGuild = function () return true end, GetGuildInfo = function () return "Opus", "Officier", 1 end,
	GetNumGuildMembers = function () return 3 end,
	GetGuildRosterInfo = function (i) local n = ({ "Moi Meme", "Seliane Dor", "Brannok Fer" })[i] return n, "Officier", 1, 60, "Démoniste", "Orgrimmar", "", "", true, 0, "WARLOCK", 0, 0, false, false, 0, "g" .. i end,
	GuildControlGetNumRanks = function () return 8 end, GuildControlGetRankName = function (i) return "Grade " .. i end,
	IsInRaid = function () return false end, IsInGroup = function () return false end, InCombatLockdown = function () return false end,
	GetNumGroupMembers = function () return 0 end, GetNumSubgroupMembers = function () return 0 end,
	hooksecurefunc = function () end, issecretvalue = function () return false end, geterrorhandler = function () return function (e) error(e, 0) end end,
	GetCoinTextureString = function (c) return tostring(c) .. " c" end, GetMoneyString = function (c) return tostring(c) .. " c" end,
	CreateAtlasMarkup = function () return "" end,
	PlaySound = function () end, GetCursorPosition = function () return 0, 0 end, GetMoney = function () return 0 end,
	GetNumGuildBankTabs = function () return 0 end, GetNumLootItems = function () return 0 end,
	SlashCmdList = {}, StaticPopupDialogs = {}, UISpecialFrames = {}, RAID_CLASS_COLORS = { WARLOCK = { r = 1, g = 1, b = 1, colorStr = "ffffffff" } },
	ITEM_QUALITY_COLORS = setmetatable({}, { __index = function () return { r = 1, g = 1, b = 1, hex = "|cffffffff" } end }),
	C_Timer = { After = function (s, f) minuteries[#minuteries + 1] = { t = temps + math.max(s or 0, 0.016), f = f } end,
		NewTicker = function (s, f) local m = { t = temps + math.max(s, 0.016), f = f, tous = math.max(s, 0.016), Cancel = function (self) self.mort = true end } minuteries[#minuteries + 1] = m return m end,
		NewTimer = function (s, f) local m = { t = temps + s, f = f, Cancel = function (self) self.mort = true end } minuteries[#minuteries + 1] = m return m end },
	LOOT_ITEM = "%s reçoit le butin : %s.", LOOT_ITEM_SELF = "Vous recevez le butin : %s.", LOOT_ITEM_MULTIPLE = "%s reçoit le butin : %sx%d.",
	LOOT_ITEM_SELF_MULTIPLE = "Vous recevez le butin : %sx%d.", ERR_GUILD_JOIN_S = "%s a rejoint la guilde.",
	SOUNDKIT = setmetatable({}, { __index = function () return 1 end }), MAX_GUILDBANK_TABS = 6, MAX_GUILDBANK_SLOTS_PER_TAB = 98, NUM_BAG_SLOTS = 4,
	STANDARD_TEXT_FONT = "x", YES = "Oui", NO = "Non", OKAY = "D'accord",
}
-- le reste du jeu : toute globale inconnue en majuscule est une fonction (ou une table) qui ne fait rien
setmetatable(_G, { __index = function (_, k)
	if connus[k] ~= nil then return connus[k] end
	if type(k) == "string" and k:match("_COLOR$") then return { r = 1, g = 1, b = 1, GetRGB = function () return 1, 1, 1 end, WrapTextInColorCode = function (_, t) return t end, GenerateHexColor = function () return "ffffffff" end } end
	if type(k) == "string" and k:match("^[A-Z][A-Z_0-9]+$") then return nil end          -- une constante absente : nil, comme dans le jeu
	if type(k) == "string" and k:match("^%u") then local m = Nouveau() rawset(_G, k, m) return m end
end })
UIParent, GameTooltip, DEFAULT_CHAT_FRAME, Minimap = Nouveau(), Nouveau(), Nouveau(), Nouveau()
local dits = {}
DEFAULT_CHAT_FRAME.AddMessage = function (_, s) dits[#dits + 1] = s end
local function Avancer (s)
	local fin = temps + s
	for _ = 1, 3000 do
		table.sort(minuteries, function (a, b) return a.t < b.t end)
		local m = minuteries[1]
		if not m or m.t > fin then break end
		table.remove(minuteries, 1)
		temps = m.t
		if not m.mort then m.f(m) if m.tous then m.t = temps + m.tous minuteries[#minuteries + 1] = m end end
	end
	temps = fin
	for i = 1, #cadres do local c = cadres[i] local f = c.scripts.OnUpdate if f and c.montre then f(c, 0.016) end end
end

local Opus = {}
local erreurs = {}
local function Essayer (quoi, f, ...)
	local ok, err = xpcall(f, debug.traceback, ...)
	if not ok then erreurs[#erreurs + 1] = quoi .. " : " .. tostring(err):gsub("\n.*", "", 1) .. "\n      " .. (tostring(err):match("\n%s*([^\n]*Opus/[^\n]*)") or "") end
	return ok
end
-- un flux du site avec des hauts faits (le joueur du banc en a un), pour que l'onglet et la fiche les dessinent
OpusBridgeFeed = { recu = os.time(), hautsfaits = {
	catalogue = { { id = 1, titre = "Tombeur de Kathris", desc = "Kathris vaincue.", icone = "inv_misc_head_dragon_01", points = 10, cat = "Raids", secret = false },
		{ id = 2, titre = "Haut fait secret", desc = "", icone = "inv_misc_questionmark", points = 50, cat = "Tours de force", secret = true },
		{ id = 3, titre = "Compagnon en couture", desc = "150 en Couture.", icone = "trade_tailoring", points = 5, cat = "Métiers", sous = "Couture", secret = false } },
	joueurs = { { persos = { UnitName and UnitName("player") or "Moi" }, obtenus = { { id = 1, le = os.time() } } } },
} }
local fichiers = {}
for ligne in io.lines(dossier .. "/Opus.toc") do if ligne:match("%.lua%s*$") then fichiers[#fichiers + 1] = ligne:gsub("%s+$", "") end end
for _, f in ipairs(fichiers) do
	Essayer("chargement de " .. f, function () assert(loadfile(dossier .. "/" .. f))("Opus", Opus) end)
end
local function Evenement (e, ...)
	local cadre = Opus.cadre
	if cadre and cadre.scripts.OnEvent then Essayer("événement " .. e, cadre.scripts.OnEvent, cadre, e, ...) end
end
Evenement("ADDON_LOADED", "Opus") Evenement("PLAYER_LOGIN") Evenement("PLAYER_ENTERING_WORLD", true, false) Evenement("GUILD_ROSTER_UPDATE")
Avancer(60)
local function Slash (texte) if os.getenv("VERB") then io.stderr:write(string.format("%.1fs /opus %s (%d cadres, %d minuteries)\n", os.clock(), texte, #cadres, #minuteries)) end Essayer("/opus " .. texte, function () SlashCmdList.OPUS(texte) end) Avancer(2) end
-- tout ce qui se clique et se survole dans ce qui est montré, une fois par bouton
local n, faits = 0, {}
local function Cliquer (ou)
	if os.getenv("VERB") then io.stderr:write(string.format("%.1fs clics : %s (%d cadres)\n", os.clock(), ou, #cadres)) end
	local debut, max = os.clock(), #cadres       -- les boutons déjà là ; pas ceux que les clics font naître, sans fin
	for i = 1, max do
		if os.clock() - debut > 8 then print("  (" .. ou .. " : arrêt après 8 s de clics)") break end
		local c = cadres[i]
		if not faits[c] and Visible(c) and not rawget(c, "sansEssai") then
			local clic, survol = c.scripts.OnClick, c.scripts.OnEnter
			if clic or survol then
				faits[c] = true
				local nom = tostring(type(c.texte) == "table" and c.texte.texte or c.texte)
				if survol then Essayer(ou .. ", survol de « " .. nom .. " »", survol, c) end
				-- (fermer la fenêtre couperait la suite)
				if clic and not nom:find("Fermer") then n = n + 1 if os.getenv("VERB") then io.stderr:write("   clic " .. nom .. "\n") end Essayer(ou .. ", clic sur « " .. nom .. " »", clic, c, "LeftButton") Avancer(0.2) end
			end
		end
	end
end
-- des métiers à montrer : un personnage à nous, un artisan de la guilde dont les recettes sont arrivées, un autre non
if Opus.db then
	Opus.db.metiers = {
		["Moi Meme"] = { classe = "WARLOCK", metiers = {
			[171] = { nom = "Alchimie", niveau = 242, max = 300, principal = true, lu = 1795000000, recettes = { { 7837, "Huile de feu", 6371, "6359:2,3371:1" }, { 13607, "Ench. de plastron", false, "11082:1" } } },
			[182] = { nom = "Herboristerie", niveau = 238, max = 300, principal = true } } },
		["Seliane Dor"] = { distant = true, classe = "MAGE", metiers = {
			[171] = { nom = "Alchimie", niveau = 300, max = 300, principal = true, lu = 5, n = 2, recettesLu = 5, recettes = { { 7836, false, 6370 }, { 99, "Huile rare", false } } } } },
		["Brannok Fer"] = { distant = true, metiers = { [171] = { nom = "Alchimie", niveau = 120, max = 150, principal = true, lu = 9, n = 14 }, [164] = { nom = "Forge", niveau = 10, max = 75 } } },
	}
end
-- chaque onglet de la fenêtre, ses vues, ses boutons
Slash("")
Slash("hf") Slash("metiers") Slash("metiers partage non") Slash("metiers partage oui")
Slash("raid essai corps")
for _, p in ipairs(Opus.PagesPourEssai and Opus.PagesPourEssai() or { "guilde", "groupe", "raids", "banque", "metiers", "essais", "reglages" }) do
	if Opus.Afficher then
		if _G.OpusFenetre and not _G.OpusFenetre.montre then Slash("") end
		Essayer("onglet " .. p, Opus.Afficher, p) Avancer(2)
		Cliquer("onglet " .. p)
		if p == "metiers" and Opus.VoirMetiers then
			for _, essai in ipairs { { 171 }, { 164 }, { 333 }, { "tous", "huile" }, { 171, "introuvable" }, { "tous" } } do
				Essayer("métiers, vue " .. tostring(essai[1]) .. " " .. (essai[2] or ""), Opus.VoirMetiers, essai[1], essai[2]) Avancer(1)
				Cliquer("métiers, vue " .. tostring(essai[1]))
			end
		end
		-- une seconde passe : ce que les clics ont fait apparaître (une vue, une fiche)
		if _G.OpusFenetre and not _G.OpusFenetre.montre then Slash("") end
		Essayer("onglet " .. p .. " (retour)", Opus.Afficher, p) Avancer(2)
		if p == "guilde" and Opus.OuvrirGuilde then Essayer("vue Composition", Opus.OuvrirGuilde, "composition") Avancer(1) end
		Cliquer("onglet " .. p .. ", seconde passe")
		if _G.OpusFenetre and not _G.OpusFenetre.montre then Slash("") end
	end
end
for _, c in ipairs({ "aide", "raid aide", "raid", "raid etat", "raid sk", "raid remises", "raid soir", "raid objections", "raid diag", "raid butin 19019", "pupitre",
	"volet", "volet aide", "volet essai", "raid essai", "raid fermer", "envies", "volet demo", "journal", "banque", "apropos", "fiche", "controle" }) do
	Slash(c)
	Cliquer("/opus " .. c)
end
Avancer(120)
Cliquer("à la fin")
Slash("volet essai donjon") Avancer(60) Cliquer("essai donjon")
-- la fiche lue par un joueur : le calcul reçu avec l'annonce, sans instantané sur ce poste
do
	local R = Opus.Raid
	local garde = R.db.instantane
	R.db.instantane = nil
	local lue = { n = 7, id = 19019, lien = "[objet]", propose = "Seliane Dor", etat = "delai", fin = GetTime() + 30, duree = 30,
		poids = { perso = 50, perdues = 25, dernier = 15, gain = 10 },
		scores = { { nom = "Seliane Dor", score = 75.2, rang = 2, role = "dps", termes = { perso = 0.8, perdues = 1, dernier = 0.5, gain = 0 } },
			{ nom = "Brannok Fer", score = 62.4, rang = 2, role = "", termes = { perso = 0.8, perdues = 0.4, dernier = 0.9, gain = 0 } } } }
	Essayer("fiche lue", R.OuvrirFicheLue, lue) Avancer(2)
	Cliquer("fiche lue")
	for _, etat in ipairs({ "vote", "trancher", "attribue" }) do lue.etat, lue.attributaire = etat, "Seliane Dor" Essayer("fiche lue " .. etat, R.RafraichirFiche) end
	R.db.instantane = garde
end
print(#fichiers .. " fichiers chargés, " .. #cadres .. " cadres, " .. n .. " clics essayés, " .. #dits .. " lignes dites.")
local vus = {}
for _, e in ipairs(erreurs) do if not vus[e] then vus[e] = true print("  ERREUR " .. e) end end
print(#erreurs == 0 and "TOUT PASSE" or (#erreurs .. " ERREUR(S)"))
