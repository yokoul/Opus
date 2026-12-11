-- PageHautsFaits.lua : l'onglet Hauts faits. Le catalogue de la guilde par catégorie : l'icône (en couleur si on l'a,
-- grisée sinon), le titre, la description, les points ; à droite, la date d'obtention ou combien de joueurs l'ont. La
-- bulle dit qui l'a. Les données viennent du site par le bridge (HautsFaits.lua).
local _, Opus = ...

local LIGNES, HAUTEUR = 8, 42
local lignes, decalage = {}, 0

-- les lignes : pour chaque catégorie, son titre puis ses hauts faits
local function Elements (obtenus)
	local elements, cat = {}, nil
	for _, hf in ipairs(Opus.HautsFaits()) do
		if hf.cat ~= cat then
			cat = hf.cat
			local n, total = 0, 0
			for _, h in ipairs(Opus.HautsFaits()) do
				if h.cat == cat then
					total = total + 1
					if obtenus[h.id] then n = n + 1 end
				end
			end
			elements[#elements + 1] = { titre = cat, compte = n .. " / " .. total }
		end
		elements[#elements + 1] = { hf = hf, obtenu = obtenus[hf.id] }
	end
	return elements
end

local function Rafraichir (cadre)
	local liste, points = Opus.HautsFaitsDe(Opus.MonNom())
	local obtenus, max, total = {}, 0, #Opus.HautsFaits()
	for _, o in ipairs(liste) do obtenus[o.hf.id] = o end
	for _, hf in ipairs(Opus.HautsFaits()) do max = max + hf.points end
	local elements = Elements(obtenus)

	cadre.resume:SetText(total == 0 and Opus.Gris("Aucun haut fait reçu du site")
		or (Opus.Blanc(points) .. " / " .. max .. " points · " .. #liste .. " sur " .. total))
	cadre.aide:SetText(total == 0 and "" or "Ils suivent ton compte : tous tes persos les portent")
	cadre.vide:SetShown(total == 0)

	decalage = math.max(0, math.min(decalage, #elements - LIGNES))
	for i = 1, LIGNES do
		local l, e = lignes[i], elements[i + decalage]
		l:SetShown(e ~= nil)
		if e then
			l.e = e
			local hf = e.hf
			l.categorie:SetShown(hf == nil)
			for _, w in ipairs { l.icone, l.titre, l.desc, l.points, l.etat } do w:SetShown(hf ~= nil) end
			l:EnableMouse(hf ~= nil)
			if hf then
				l.icone:SetTexture(hf.icone)
				l.icone:SetDesaturated(not e.obtenu)
				l.icone:SetAlpha(e.obtenu and 1 or 0.55)
				l.titre:SetText(e.obtenu and Opus.Normal(hf.titre) or (hf.secret and Opus.Gris(hf.titre) or Opus.Blanc(hf.titre)))
				l.desc:SetText(hf.desc ~= "" and hf.desc or (hf.secret and Opus.Gris("Il se dévoile à qui l'obtient.") or ""))
				l.points:SetText(e.obtenu and Opus.Normal(hf.points) or Opus.Gris(hf.points))
				l.etat:SetText(e.obtenu and Opus.Vert("obtenu le " .. (e.obtenu.le and date("%d/%m/%Y", e.obtenu.le) or "?"))
					or Opus.Gris(#hf.porteurs == 0 and "personne encore" or (#hf.porteurs .. " joueur" .. (#hf.porteurs > 1 and "s" or ""))))
			else
				l.categorie:SetText(Opus.Normal(e.titre) .. "  " .. Opus.Gris(e.compte))
			end
		end
	end
	cadre.ascenseur:SetHeight(math.min(#elements, LIGNES) * HAUTEUR)
	cadre.ascenseur:Recaler(decalage, #elements, LIGNES)
	return math.max(math.min(#elements, LIGNES) * HAUTEUR, total == 0 and 80 or 0)
end

local function Construire (cadre, barre)
	local largeur = Opus.LARGEUR - 30
	cadre.resume = barre:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	cadre.resume:SetPoint("LEFT", 0, 0)
	cadre.aide = barre:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	cadre.aide:SetPoint("RIGHT", 0, 0)
	cadre.vide = cadre:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	cadre.vide:SetPoint("TOPLEFT", 4, -10) cadre.vide:SetWidth(largeur - 8) cadre.vide:SetJustifyH("LEFT")
	cadre.vide:SetText("Les hauts faits de la guilde sont créés et accordés par les officiers sur le site (opus-guild.eu, Hauts faits). "
		.. "Ils arrivent ici par le client opus-bridge : sans lui, tu les trouves sur le site.")
	for i = 1, LIGNES do
		local l = CreateFrame("Frame", nil, cadre)
		l:SetSize(largeur, HAUTEUR)
		l:SetPoint("TOPLEFT", 0, -(i - 1) * HAUTEUR)
		Opus.Survol(l)
		l.categorie = l:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		l.categorie:SetPoint("BOTTOMLEFT", 2, 6) l.categorie:SetJustifyH("LEFT")
		l.icone = l:CreateTexture(nil, "ARTWORK")
		l.icone:SetSize(34, 34) l.icone:SetPoint("LEFT", 6, 0)
		l.icone:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		l.titre = l:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		l.titre:SetPoint("TOPLEFT", 50, -5) l.titre:SetPoint("RIGHT", -170, 0) l.titre:SetJustifyH("LEFT") l.titre:SetWordWrap(false)
		l.desc = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.desc:SetPoint("TOPLEFT", 50, -23) l.desc:SetPoint("RIGHT", -170, 0) l.desc:SetJustifyH("LEFT") l.desc:SetWordWrap(false)
		l.etat = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.etat:SetPoint("RIGHT", -62, 0) l.etat:SetWidth(110) l.etat:SetJustifyH("RIGHT")
		l.points = l:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		l.points:SetPoint("RIGHT", -20, 0) l.points:SetWidth(36) l.points:SetJustifyH("CENTER")
		l:SetScript("OnEnter", function (self) if self.e and self.e.hf then Opus.BulleHautFait(self, self.e.hf, self.e.obtenu) end end)
		l:SetScript("OnLeave", GameTooltip_Hide)
		lignes[i] = l
	end
	cadre.ascenseur = Opus.Ascenseur(cadre, function (d) decalage = d Opus.Rafraichir() end)
	cadre.ascenseur:SetPoint("TOPRIGHT", -2, 0)
end

function Opus.OuvrirHautsFaits ()
	decalage = 0
	Opus.db.page = "hautsfaits"
	Opus.Fenetre(true)
	if Opus.Afficher then Opus.Afficher("hautsfaits") end
end

Opus.Commande("hf", "hf", "les hauts faits de la guilde", function () Opus.OuvrirHautsFaits() end)

Opus.Page("hautsfaits", "Hauts faits", Construire, Rafraichir, function (_, d) decalage = decalage - d end)
