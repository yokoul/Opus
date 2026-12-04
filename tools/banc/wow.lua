-- banc d'essai : une imitation minimale de l'API du jeu, pour exécuter Volet.lua hors du jeu
local temps = 1000
function GetTime () return temps end
local minuteries = {}
C_Timer = {
	After = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f } end,
	NewTicker = function (s, f) minuteries[#minuteries + 1] = { t = temps + s, f = f, tous = s } end,
}
cadres = {}
function Avancer (s)
	local fin = temps + s
	while true do
		table.sort(minuteries, function (a, b) return a.t < b.t end)
		local m = minuteries[1]
		if not m or m.t > fin then break end
		table.remove(minuteries, 1)
		temps = m.t
		m.f()
		if m.tous then m.t = temps + m.tous minuteries[#minuteries + 1] = m end
	end
	temps = fin
	for _, c in ipairs(cadres) do local f = c.scripts and c.scripts.OnUpdate if f and c.montre then f(c, 0.016) end end
end
local Mock = {}
Mock.__index = function (t, k)
	if type(k) ~= "string" or not k:match("^%u") then return nil end   -- un champ, pas une méthode du jeu
	if k:match("^Create") or k == "GetHighlightTexture" then return function (self) local m = setmetatable({ montre = true, scripts = {} }, Mock) cadres[#cadres + 1] = m return m end end
	if k == "Show" then return function (self) self.montre = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
	if k == "Hide" then return function (self) self.montre = false end end
	if k == "IsShown" or k == "IsVisible" then return function (self) return self.montre end end
	if k == "SetShown" then return function (self, v) if v then self:Show() else self:Hide() end end end
	if k == "SetScript" then return function (self, n, f) self.scripts[n] = f end end
	if k == "GetScript" then return function (self, n) return self.scripts[n] end end
	if k == "SetText" then return function (self, v) self.texte = v end end
	if k == "GetText" then return function (self) return self.texte end end
	if k == "IsMouseOver" or k == "IsEnabled" then return function () return false end end
	if k == "GetStringWidth" or k == "GetWidth" or k == "GetHeight" or k == "GetStringHeight" then return function () return 40 end end
	if k == "GetEffectiveScale" or k == "GetScale" then return function () return 1 end end
	if k == "GetFrameLevel" then return function () return 5 end end
	if k == "SetFont" then return function () return true end end
	return function () return nil end
end
function CreateFrame () local m = setmetatable({ montre = true, scripts = {} }, Mock) cadres[#cadres + 1] = m return m end
function CreateFont () return setmetatable({ scripts = {} }, Mock) end
UIParent = CreateFrame() GameTooltip = CreateFrame()
STANDARD_TEXT_FONT = "x"
function GameTooltip_Hide () end
function GetCursorPosition () return 0, 0 end
function GetItemIcon () return "icone" end
function GetItemInfo (id) return "Objet " .. id, nil, 4 end
function GetRealZoneText () return "Zone" end
function InCombatLockdown () return false end
function IsInRaid () return false end
function IsInGroup () return false end
function UnitInRaid () return nil end
function UnitInParty () return nil end
function UnitClass () return "Démoniste", "WARLOCK" end
function PlaySound () end
function SendChatMessage (m) print("[chat] " .. m) end
RAID_CLASS_COLORS = { WARLOCK = { colorStr = "ff8788ee" }, DRUID = { colorStr = "ffff7c0a" }, WARRIOR = { colorStr = "ffc69b6d" } }
ITEM_QUALITY_COLORS = { [4] = { r = 0.6, g = 0.2, b = 0.9 } }
SOUNDKIT = {}
function CreateColor () return {} end
function wipe (t) for k in pairs(t) do t[k] = nil end return t end
function strtrim (s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit (sep, s) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = p end return table.unpack(t) end
unpack = table.unpack
tinsert = table.insert
UISpecialFrames = {}
DEFAULT_CHAT_FRAME = { AddMessage = function (_, m) print("[chat] " .. m) end }
