-- RaidRemise.lua : le maître du butin remet chaque objet attribué par échange, et l'addon note les écarts
-- À l'ouverture d'un échange avec un attributaire, l'objet qu'il doit recevoir est posé tout seul dans l'échange.
-- Quand le jeu annonce l'échange terminé, la remise est notée (événement M) ; un objet attribué qui part à quelqu'un
-- d'autre est un écart (K « autre_destinataire »). Chaque minute, l'addon lit le temps d'échange restant des objets
-- pas encore remis (l'infobulle du jeu) et prévient sous 20 minutes (K « delai_proche »).
-- Un objet attribué au maître du butin lui-même est remis d'office (mode « ramasse ») ; un objet donné depuis le corps
-- par le menu du maître du butin (« Donner », RaidButin.lua) l'est en mode « maitre ».
local _, Opus = ...
local Raid = Opus.Raid
local Msg = Raid.Msg

local ALERTE = 20 * 60              -- secondes d'échange restantes sous lesquelles on prévient

local function IdDe (lien) return tonumber((lien or ""):match("item:(%d+)")) end

-- les attributions qui attendent leur remise (attribuées, au désenchantement, ou au banquier, pas encore remises)
function Raid.ARemettre ()
	local liste = {}
	for _, a in ipairs(Raid.attributions) do
		if (a.etat == "attribue" or a.etat == "de" or a.etat == "banque") and a.attributaire and not a.remis then liste[#liste + 1] = a end
	end
	return liste
end

local function Remettre (a, dest, mode)
	a.remis = dest
	Raid.Noter("M", { attribution = a.evenementA, destinataire = dest, mode = mode })
	if Raid.RafraichirButin then Raid.RafraichirButin() end
end

Raid.Remettre = Remettre

-- appelé à chaque attribution (Attribution.lua, SuicideKing.lua)
function Raid.ApresAttribution (a)
	-- encore sur le corps : la remise est notée quand il le quitte (RaidButin.lua)
	if a.attributaire and a.attributaire == Raid.MonNom() and not (Raid.SurCorps and Raid.SurCorps(a)) then Remettre(a, a.attributaire, "ramasse") end
end

------------------------------------------------------------------------
-- les sacs
------------------------------------------------------------------------

local Slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local ItemId = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
local Prendre = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem

-- les emplacements des sacs qui contiennent cet objet
local function Trouver (id)
	local ou = {}
	for sac = 0, (NUM_BAG_SLOTS or 4) do
		for slot = 1, Slots(sac) or 0 do
			if ItemId(sac, slot) == id then ou[#ou + 1] = { sac, slot } end
		end
	end
	return ou
end

-- Le temps d'échange restant d'un objet des sacs, en secondes, d'après son infobulle ; nil s'il n'en a pas.
local MOTIF = BIND_TRADE_TIME_REMAINING and BIND_TRADE_TIME_REMAINING:gsub("([%(%)%.%-%+%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)")
local function TempsRestant (sac, slot)
	if not MOTIF or not C_TooltipInfo or not C_TooltipInfo.GetBagItem then return nil end
	local ok, info = pcall(C_TooltipInfo.GetBagItem, sac, slot)
	if not ok or not info or not info.lines then return nil end
	for _, ligne in ipairs(info.lines) do
		local duree = ligne.leftText and ligne.leftText:match(MOTIF)
		if duree then
			local h = tonumber(duree:match("(%d+)%s*[hH]")) or 0
			local m = tonumber(duree:match("(%d+)%s*[mM]")) or 0
			return h * 3600 + m * 60
		end
	end
	return nil
end

-- Lié sans temps d'échange restant (la pierre de foyer, un objet déjà équipé) : le jeu refuserait de le poser.
local function Echangeable (sac, slot)
	if not MOTIF or not ItemLocation or not (C_Item and C_Item.IsBound) then return true end
	local ok, lie = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(sac, slot))
	if not ok or not lie then return true end
	return TempsRestant(sac, slot) ~= nil
end

------------------------------------------------------------------------
-- l'échange
------------------------------------------------------------------------

local echange                       -- { dest, objets = { itemID… } }, relevé à chaque acceptation

-- le jeu d'abord (l'unité « NPC » est le partenaire de l'échange) : à l'ouverture, le texte de la fenêtre peut être
-- encore vide, ou celui de l'échange d'avant
local function Partenaire ()
	local nom = UnitName("NPC")
	if not nom or nom == "" then nom = TradeFrameRecipientNameText and TradeFrameRecipientNameText:GetText() end
	if nom == "" then nom = nil end
	local m = nom and Raid.Identifier(nom, true)
	return m and m.nom or (nom and Raid.Court(nom))
end

Raid.Ecoute("TRADE_SHOW", function ()
	echange = nil
	if Raid.db.reglages.echangeAuto == false then return end
	-- les objets dus à ce partenaire, posés dans les cases libres de l'échange
	C_Timer.After(0.3, function ()
		local dest = Partenaire()
		if not dest or not (TradeFrame and TradeFrame:IsShown()) then return end
		local dus, pris = {}, {}
		for _, a in ipairs(Raid.ARemettre()) do
			if a.attributaire == dest then dus[#dus + 1] = a end
		end
		-- un objet à la fois : posé dans la foulée du précédent, le jeu peut refuser le suivant ; deux exemplaires du
		-- même objet prennent chacun leur emplacement des sacs
		local k = 0
		local function Poser ()
			k = k + 1
			local a = dus[k]
			if not a or not TradeFrame:IsShown() then return end
			local ou, lie
			for _, e in ipairs(Trouver(a.id)) do
				local cle = e[1] * 100 + e[2]
				if not pris[cle] then
					if Echangeable(e[1], e[2]) then ou = e pris[cle] = true break end
					lie = true
				end
			end
			if not ou then
				Msg(a.lien .. " pour " .. dest .. (lie and " est lié : il ne s'échange pas." or " n'est pas dans tes sacs."))
				return Poser()
			end
			local case = 1
			while case <= 6 and GetTradePlayerItemLink(case) do case = case + 1 end
			if case > 6 then return end
			ClearCursor()
			Prendre(ou[1], ou[2])
			ClickTradeButton(case)
			ClearCursor()
			C_Timer.After(0.5, Poser)
		end
		Poser()
	end)
end)

Raid.Ecoute("TRADE_ACCEPT_UPDATE", function (moi)
	if moi ~= 1 and moi ~= true then return end
	local objets = {}
	for i = 1, MAX_TRADABLE_ITEMS or 6 do
		local id = IdDe(GetTradePlayerItemLink(i))
		if id then objets[#objets + 1] = id end
	end
	echange = { dest = Partenaire(), objets = objets }
end)

Raid.Ecoute("UI_INFO_MESSAGE", function (_, message)
	if (issecretvalue and issecretvalue(message)) or message ~= ERR_TRADE_COMPLETE or not echange then return end
	local e = echange
	echange = nil
	if not e.dest then return end
	for _, id in ipairs(e.objets) do
		-- l'attribution de cet objet pour ce destinataire, sinon la première de cet objet : un écart
		local voulue, autre
		for _, a in ipairs(Raid.ARemettre()) do
			if a.id == id then
				if a.attributaire == e.dest then voulue = voulue or a else autre = autre or a end
			end
		end
		if voulue then
			Remettre(voulue, e.dest, "echange")
		elseif autre then
			Remettre(autre, e.dest, "echange")
			Raid.Noter("K", { attribution = autre.evenementA, nature = "autre_destinataire", detail = e.dest })
			Msg("|cffff5555écart|r : " .. autre.lien .. " était attribué à " .. autre.attributaire .. ", remis à " .. e.dest .. ". À corriger sur le site si c'était voulu.")
		end
	end
end)

-- donné par le menu du maître du butin du jeu (pas par « Donner » d'Opus, qui note la remise lui-même) : le jeu dit
-- « X reçoit le butin : [objet] ». Ce que le maître du butin ramasse pour lui-même suit par échange : pas une remise.
-- La soirée suivie (Raid.Suivre) : ce qu'un membre de la guilde reçoit est noté, objet tombé (T) puis attribution (A,
-- voie « suivi »), sans tour ni remise. Les objets épiques et au-dessus, et ceux d'une liste de l'instantané importé.
local QUALITES = { a335ee = 4, ff8000 = 5, e6cc80 = 6 }
local function Qualite (message, id)
	local q = tonumber(message:match("|cnIQ(%d)"))
	if q then return q end
	-- la couleur du lien dit la qualité ; une couleur qui n'est pas celle d'un épique, c'est moins
	local couleur = message:match("|c%x%x(%x%x%x%x%x%x)|Hitem:")
	if couleur then return QUALITES[couleur:lower()] or 0 end
	local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	return info and select(3, info(id)) or nil
end
-- le membre de la guilde que désigne ce nom du chat de butin, ou nil : un joueur d'une autre guilde qui porterait le
-- même prénom n'est pas des nôtres (sa guilde se lit sur son unité, quand il est à portée)
local function DeLaGuilde (nom)
	local m = Raid.Identifier(nom)
	if not m then return nil end
	local maGuilde = GetGuildInfo("player")
	local prenom = nom:match("^(%S+)")
	-- il faut le trouver dans le raid : sous son nom complet, ou sous ce prénom avec notre guilde
	for _, u in ipairs(Raid.Unites and Raid.Unites() or {}) do
		if u.unite ~= "player" and u.nom then
			local sienne = GetGuildInfo(u.unite)
			if u.nom == m.nom and (not sienne or not maGuilde or sienne == maGuilde) then return m.nom end
			if u.nom:match("^(%S+)") == prenom and sienne and sienne == maGuilde then return m.nom end
		end
	end
	return nil
end
local function NoterSuivi (l, message)
	local i = Raid.db.instantane
	local q = Qualite(message, l.id)
	if not ((q and q >= 4) or (i and i.souhaits and i.souhaits[l.id])) then return end
	local qui = l.nom == Raid.MonNom() and l.nom or DeLaGuilde(l.nom)
	if not qui then return end
	Raid.Soiree(true)
	local presents = {}
	for _, m in ipairs(Raid.MembresDuRaid()) do if m.sur then presents[#presents + 1] = m.nom end end
	table.sort(presents)
	local tombe = Raid.Noter("T", { boss = Raid.dernierBoss or "", item = l.id, presents = presents })
	Raid.Noter("A", { tombe = tombe, attributaire = qui, voie = "suivi" })
	Msg("suivi : " .. (message:match("|c.-|Hitem:.-|h.-|h|r") or Raid.LienDe(l.id)) .. " » " .. qui .. ".")
	if Opus.Pupitre then Opus.Pupitre.Rafraichir() end
end

Raid.Ecoute("CHAT_MSG_LOOT", function (message)
	if type(message) ~= "string" or (issecretvalue and issecretvalue(message)) or not Opus.ButinGroupeLire then return end
	local l = Opus.ButinGroupeLire(message)
	if not l or l.quoi ~= "recoit" or not l.id or not l.nom then return end
	if Raid.db.suivi and not Raid.db.ouverte then NoterSuivi(l, message) return end
	-- la phrase du jeu peut ne porter que le prénom : le nom de la guilde, comme les attributions
	l.nom = Raid.Nomme(l.nom) or l.nom
	local voulue, autre
	for _, a in ipairs(Raid.ARemettre()) do
		if a.id == l.id then
			if a.attributaire == l.nom then voulue = voulue or a else autre = autre or a end
		end
	end
	if voulue then
		Remettre(voulue, l.nom, "maitre")
	elseif autre and l.nom ~= Raid.MonNom() then
		Remettre(autre, l.nom, "maitre")
		Raid.Noter("K", { attribution = autre.evenementA, nature = "autre_destinataire", detail = l.nom })
		Msg("|cffff5555écart|r : " .. autre.lien .. " était attribué à " .. autre.attributaire .. ", donné à " .. l.nom .. ". À corriger sur le site si c'était voulu.")
	end
end)

------------------------------------------------------------------------
-- le temps d'échange
------------------------------------------------------------------------

C_Timer.NewTicker(60, function ()
	local moi = Raid.MonNom()
	for _, a in ipairs(Raid.ARemettre()) do
		-- le sien, resté « à remettre » (attribué sur le corps, puis ramassé sans qu'on le voie partir) : il est dans ses sacs
		if a.attributaire == moi and not (Raid.CorpsOuvert and Raid.CorpsOuvert()) and #Trouver(a.id) > 0 then Remettre(a, moi, "ramasse") end
	end
	for _, a in ipairs(Raid.ARemettre()) do
		if not a.alerte then
			for _, ou in ipairs(Trouver(a.id)) do
				local reste = TempsRestant(ou[1], ou[2])
				if reste and reste < ALERTE then
					a.alerte = true
					Raid.Noter("K", { attribution = a.evenementA, nature = "delai_proche", detail = tostring(reste) })
					Msg(string.format("|cffff5555plus que %d min|r pour remettre %s à %s (#%d) : passé ce délai, l'objet ne s'échange plus.",
						math.floor(reste / 60), a.lien, a.attributaire, a.n))
					if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING) end
					break
				end
			end
		end
	end
end)

Raid.Commande("remises", "remises", "les objets attribués pas encore remis", function ()
	local liste = Raid.ARemettre()
	if #liste == 0 then Msg("rien à remettre.") return end
	Msg("à remettre :")
	for _, a in ipairs(liste) do DEFAULT_CHAT_FRAME:AddMessage(string.format("  #%d %s à %s", a.n, a.lien, a.attributaire)) end
end)

Raid.Commande("echangeauto", "echangeauto on|off", "poser tout seul l'objet dû dans l'échange avec son attributaire", function (texte)
	local v = (texte or ""):lower()
	if v == "on" or v == "off" then Raid.db.reglages.echangeAuto = v == "on" end
	Msg("échange automatique : " .. (Raid.db.reglages.echangeAuto == false and "off" or "on") .. ".")
end)
