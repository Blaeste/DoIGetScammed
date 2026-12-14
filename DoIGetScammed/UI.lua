-- Do I Get Scammed? : la fenêtre (bandeau des objets, en-tête avec les boutons, liste du groupe).
local ADDON, ns = ...
local L, D, G = ns.L, ns.D, ns.G
local UI = {}
ns.UI = UI
ns.LOGO = "Interface\\AddOns\\DoIGetScammed\\Logo"   -- logo carré (fenêtre, options, infobulle de la minimap)

local W, H, ROW_H, MAX_TABS = 410, 350, 18, 10     -- v1.1.4 : tout réduit d'environ 20 %
local RM_W = 32          -- largeur ajoutée par la colonne RateMe (fenêtre 410 -> 442 px)
local BG_ALPHA = 0.72     -- v1.1.6 : fond légèrement transparent
-- v1.1.7 : style de MiniMeter (fond plat, bande de titre, boutons plats, une seule police)
local TITLE_H = 20       -- bande de titre
local BAR_ALPHA = 0.8    -- accents (classe, qualité) : laissent passer un peu le fond
local CROP = 0.08        -- icônes d'objet : on rogne leur bordure (8 % de chaque côté)
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FLASH_TIME = 5     -- durée du clignotement d'un onglet (s)
local SKULL_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
local STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local CLASS_TEX = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local EMPTY_TEX = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local WARN_TEX = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
local YES_TEX = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NO_TEX = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local BUTTONS = {
    { choice = 1, tex = "Interface\\Buttons\\UI-GroupLoot-Dice" },
    { choice = 2, tex = "Interface\\Buttons\\UI-GroupLoot-Coin" },
    { choice = 3, tex = "Interface\\Buttons\\UI-GroupLoot-DE" },
    { choice = 0, tex = "Interface\\Buttons\\UI-GroupLoot-Pass" },
}
local CHOICE_TEX = {}
for _, b in ipairs(BUTTONS) do CHOICE_TEX[b.choice] = b.tex .. "-Up" end
-- tri : Besoin, Cupidité, Désench., Passer, en attente
local RANK = { [1] = 1, [2] = 2, [3] = 3, [0] = 4 }
-- onglets qui clignotent : [roll] = fin du clignotement (GetTime) ; clés faibles, les vieux jets disparaissent seuls
local flashUntil = setmetatable({}, { __mode = "k" })

---------------------------------------------------------------------------
-- Polices : une seule (Arial Narrow 11, blanc, ombre noire), plus des variantes de la même famille
-- pour la hiérarchie. Aussi utilisées par Alerts.lua (toasts) par leur nom.
---------------------------------------------------------------------------
local function MakeFont(name, size, r, g, b)
    local fo = CreateFont(name)
    fo:SetFont("Fonts\\ARIALN.TTF", size, "")
    fo:SetTextColor(r or 1, g or 1, b or 1)
    fo:SetShadowOffset(1, -1)
    fo:SetShadowColor(0, 0, 0, 1)
    return fo
end
local FONT = MakeFont("DoIGetScammedFont", 11)                     -- texte courant
MakeFont("DoIGetScammedFontLarge", 13)                             -- nom de l'objet en jeu
MakeFont("DoIGetScammedFontSmall", 10)                             -- infos secondaires
local FONT_DIM = MakeFont("DoIGetScammedFontDim", 10, 0.6, 0.6, 0.62)   -- titres de colonnes, boutons grisés

---------------------------------------------------------------------------
-- Petits outils
---------------------------------------------------------------------------
local function ClassColor(class)
    local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

local function QualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
    return "ffffff"
end

local function Ago(t)
    local s = math.max(0, time() - (t or 0))
    if s < 60 then return s .. " s" end
    if s < 3600 then return math.floor(s / 60) .. " min" end
    return math.floor(s / 3600) .. " h"
end

local function ItemText(item)
    if not item then return nil end
    local name, _, q = G.GetItemInfo(item)
    if not name then return nil end
    return "|cff" .. QualityHex(q) .. name .. "|r"
end

local function ShowTip(owner, fill)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    fill(GameTooltip)
    GameTooltip:Show()
end

-- bouton-icône avec infobulle (lien d'objet ou texte) ; crop = rogner la bordure des icônes d'objet
local function IconButton(parent, size, crop)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    if crop then b.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) end
    b:SetScript("OnEnter", function(s)
        if s.link then
            ShowTip(s, function(t) t:SetHyperlink(s.link) end)
        elseif s.tip then
            ShowTip(s, function(t) t:SetText(s.tip, 1, 1, 1, 1, true) end)
        end
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- cadre d'un onglet à la couleur de qualité de l'objet (accent plat, alpha 0.8)
local function QualityBorder(b, r)
    local c = ITEM_QUALITY_COLORS and r and ITEM_QUALITY_COLORS[r.quality]
    if c then b.border:SetColorTexture(c.r, c.g, c.b, BAR_ALPHA) else b.border:SetColorTexture(0.14, 0.14, 0.16, 1) end
end

-- petit bouton plat : carré sombre + texte, survol blanc 0.15 (comme MiniMeter)
local function FlatButton(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent)
    -- largeur absente (bouton texte) : provisoire, ajustée au texte plus bas. SetSize(nil, …) plante.
    b:SetSize(width or 40, height or 14)
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.14, 0.14, 0.16, 1)
    b.back = back
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    if text then
        b:SetNormalFontObject(FONT)
        b:SetDisabledFontObject(FONT_DIM)
        b:SetText(text)
        local fs = b:GetFontString()
        if fs and not width then b:SetWidth(math.ceil(fs:GetStringWidth()) + 10) end
    end
    return b
end

-- raisons « Besoin suspect », calculées par Core (D:SuspectReasons), traduites ici
local function SuspectReasons(r, p)
    local out = {}
    if not D.SuspectReasons then return out end
    local ok, keys = pcall(D.SuspectReasons, D, r, p)
    if not ok or type(keys) ~= "table" then return out end
    for _, k in ipairs(keys) do out[#out + 1] = L[k] end
    return out
end

-- RateMe utilisable ? (module du Codeur 3, appelé seulement à l'exécution, protégé)
local function RateMeOn()
    if not (D.db and D.db.settings and D.db.settings.rateme) then return false end
    local RM = ns.RM
    if not (RM and RM.Available and RM.Info) then return false end
    local ok, avail = pcall(RM.Available, RM)
    return ok and avail and true or false
end

local function RateMeInfo(name)
    if not (name and ns.RM and ns.RM.Info) then return nil end
    local ok, info = pcall(ns.RM.Info, ns.RM, name)
    if ok and type(info) == "table" then return info end
    return nil
end

local function RatingText(n)
    if type(n) ~= "number" then return "" end
    if n == math.floor(n) then return tostring(n) end
    return string.format("%.1f", n)
end

-- infobulle du bouton RateMe d'une ligne
local function RateMeTip(s)
    if not s.name then return end
    local info = RateMeInfo(s.name)
    ShowTip(s, function(t)
        t:SetText(string.format(L["RateMe : %s"], s.name), 1, 0.82, 0)
        if not info then
            t:AddLine(L["Pas de fiche RateMe"], 0.6, 0.6, 0.6)
        else
            if info.stars or info.rating then
                t:AddLine((info.stars or "") .. "  " .. RatingText(info.rating), 1, 1, 1)
            end
            if info.avoid then t:AddLine(L["À éviter"], 1, 0.3, 0.3) end
            if info.ninja then t:AddLine(L["Marqué Ninja looter"], 1, 0.3, 0.3) end
            if type(info.flags) == "string" and info.flags ~= "" then t:AddLine(info.flags, 1, 0.5, 0.1, true) end
            if type(info.note) == "string" and info.note ~= "" then t:AddLine(info.note, 0.9, 0.9, 0.9, true) end
        end
        t:AddLine(info and info.ninja and L["Clic : retirer Ninja looter"] or L["Clic : marquer Ninja looter"], 0.5, 0.8, 1)
    end)
end

local function RateMeClick(s)
    local RM = ns.RM
    if s.name and RM and RM.ToggleNinja then pcall(RM.ToggleNinja, RM, s.name) end
    UI:Refresh()
    if GameTooltip:IsOwned(s) then RateMeTip(s) end
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
-- construit la fenêtre une seule fois. Si la construction plante, on n'en garde rien (sinon une fenêtre
-- à moitié faite resterait dans self.frame et tout casserait jusqu'au /reload) et l'erreur remonte.
local BuildFrame
function UI:Build()
    if self.frame then return end
    local ok, err = pcall(BuildFrame, self)
    if not ok then
        if self.frame then self.frame:Hide() end
        self.frame = nil
        error(err, 0)
    end
end

BuildFrame = function(self)
    local f = CreateFrame("Frame", nil, UIParent)
    _G.DoIGetScammedFrame = f
    self.frame = f
    f:SetSize(W, H)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s)
        s:StartMoving()
        UI.dragging = "move"
    end)
    f:SetScript("OnDragStop", function() UI:EndDrag() end)
    -- fond sombre à moitié transparent + bande de titre plus foncée (style MiniMeter)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.03, 0.04, BG_ALPHA)
    local titleBar = f:CreateTexture(nil, "BORDER")
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT")
    titleBar:SetHeight(TITLE_H)
    titleBar:SetColorTexture(0.08, 0.08, 0.09, 1)
    f:Hide()

    -- boutons plats à droite de la bande : « x » (fermer) et « Vider » (efface la liste), 2 px d'écart
    local close = FlatButton(f, "x", 16)
    close:SetPoint("RIGHT", f, "TOPRIGHT", -3, -TITLE_H / 2)
    close:SetScript("OnClick", function() UI:Close() end)
    -- bouton Vider : efface la liste des jets terminés (comme /digs clear) ; les jets en cours restent
    local reset = FlatButton(f, L["Vider"])
    reset:SetPoint("RIGHT", close, "LEFT", -2, 0)
    reset:SetScript("OnClick", function() UI:ClearList() end)
    local title = f:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    -- logo à gauche du titre : simple texture, elle ne prend pas la souris (le glisser marche aussi dessus)
    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(ns.LOGO)
    logo:SetSize(18, 18)
    logo:SetPoint("LEFT", f, "TOPLEFT", 4, -TITLE_H / 2)
    title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
    title:SetPoint("RIGHT", reset, "LEFT", -4, 0)     -- trop long : coupé avec « … » avant les boutons
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText("Do I Get Scammed?")
    reset:SetScript("OnEnter", function(s)
        ShowTip(s, function(t)
            t:SetText(L["Effacer la liste des jets"], 1, 1, 1)
            t:AddLine(L["Les jets encore en cours sont gardés."], 0.7, 0.7, 0.7, true)
        end)
    end)
    reset:SetScript("OnLeave", GameTooltip_Hide)

    -- bandeau des objets
    self.tabs = {}
    for i = 1, MAX_TABS do
        local b = IconButton(f, 26, true)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 30, -26)
        -- cadre plat de 1 px à la couleur de qualité (rouge quand il clignote)
        b.border = b:CreateTexture(nil, "BACKGROUND")
        b.border:SetPoint("TOPLEFT", -1, 1)
        b.border:SetPoint("BOTTOMRIGHT", 1, -1)
        b.border:SetColorTexture(0.14, 0.14, 0.16, 1)
        -- onglet choisi : trait blanc sous l'icône
        b.sel = b:CreateTexture(nil, "OVERLAY")
        b.sel:SetPoint("TOPLEFT", b, "BOTTOMLEFT", -1, -2)
        b.sel:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 1, -2)
        b.sel:SetHeight(2)
        b.sel:SetColorTexture(1, 1, 1, 0.9)
        b.mine = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.mine:SetSize(13, 13)
        b.mine:SetPoint("BOTTOMRIGHT", 3, -3)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        b:SetScript("OnClick", function(s) if s.roll then UI:Select(s.roll) end end)
        self.tabs[i] = b
    end

    -- en-tête de l'objet choisi
    local hdr = CreateFrame("Frame", nil, f)
    hdr:SetPoint("TOPLEFT", 8, -58)
    hdr:SetPoint("TOPRIGHT", -8, -58)
    hdr:SetHeight(46)
    self.header = hdr
    self.itemIcon = IconButton(hdr, 32, true)
    self.itemIcon:SetPoint("TOPLEFT", 2, -2)
    self.itemIcon:SetScript("OnEnter", function(s)
        local r = UI.selected
        if not r then return end
        ShowTip(s, function(t)
            if not r.test and not r.done and t.SetLootRollItem then t:SetLootRollItem(r.id)
            elseif r.link then t:SetHyperlink(r.link) end
        end)
    end)
    self.itemName = hdr:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontLarge")
    self.itemName:SetPoint("TOPLEFT", 40, -2)
    self.itemName:SetJustifyH("LEFT")
    self.itemName:SetWordWrap(false)
    self.itemInfo = hdr:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontSmall")
    self.itemInfo:SetPoint("TOPLEFT", 40, -17)
    self.itemInfo:SetJustifyH("LEFT")
    self.itemInfo:SetWordWrap(false)
    local bar = CreateFrame("StatusBar", nil, hdr)
    bar:SetPoint("TOPLEFT", 40, -31)
    bar:SetHeight(8)
    bar:SetStatusBarTexture(WHITE)
    bar:SetStatusBarColor(1, 0.8, 0.1, BAR_ALPHA)
    bar:SetMinMaxValues(0, 1)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(1, 1, 1, 0.05)
    self.bar = bar

    self.buttons = {}
    for i, def in ipairs(BUTTONS) do
        -- bouton de choix plat : carré sombre, icône du choix au centre, survol blanc 0.15
        local b = FlatButton(hdr, nil, 26, 26)
        b:SetPoint("TOPRIGHT", -(4 - i) * 29, 0)
        b:SetNormalTexture(def.tex .. "-Up")
        b:SetPushedTexture(def.tex .. "-Down")
        for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture() }) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", 3, -3)
            t:SetPoint("BOTTOMRIGHT", -3, 3)
        end
        b.check = b:CreateTexture(nil, "OVERLAY")
        b.check:SetTexture(YES_TEX)
        b.check:SetSize(13, 13)
        b.check:SetPoint("BOTTOMRIGHT", 3, -3)
        b.choice = def.choice
        b:SetScript("OnClick", function(s) D:Roll(UI.selected, s.choice) end)
        b:SetScript("OnEnter", function(s)
            ShowTip(s, function(t)
                t:SetText(L[D.CHOICE_LABEL[s.choice]], 1, 1, 1)
                local r = UI.selected
                local reason = r and r.reasons[s.choice]
                if r and not r.can[s.choice] and reason and _G["LOOT_ROLL_INELIGIBLE_REASON" .. reason] then
                    t:AddLine(_G["LOOT_ROLL_INELIGIBLE_REASON" .. reason], 1, 0.3, 0.3, true)
                end
            end)
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        self.buttons[i] = b
    end
    self.status = hdr:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontSmall")
    self.status:SetPoint("TOPRIGHT", 0, -30)
    self.status:SetWidth(130)
    self.status:SetJustifyH("RIGHT")
    self.status:SetWordWrap(false)

    -- titres de colonnes (positionnés par UI:ApplyLayout)
    local function Col(text)
        local fs = f:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontDim")
        fs:SetText(text)
        return fs
    end
    self.cols = {
        player = Col(L["Joueur"]),
        rateme = Col("RateMe"),
        equip = Col(L["Équipé (écart)"]),
        choice = Col(L["Choix"]),
    }

    -- liste
    local scroll = CreateFrame("ScrollFrame", "DoIGetScammedScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -120)
    scroll:SetPoint("BOTTOMRIGHT", -28, 18)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 36, 10)
    scroll:SetScrollChild(content)
    self.scroll, self.content, self.rows = scroll, content, {}

    -- v1.1.6 : plus de redimensionnement (taille fixe). Fin de déplacement garantie même si la fenêtre se cache :
    -- une fenêtre restée « en glisser » garde la souris et bloque la caméra au clic droit.
    f:HookScript("OnHide", function() UI:EndDrag() end)
    -- la mise en page suit la taille ; Relayout ne change jamais la taille de la fenêtre (pas de boucle)
    f:SetScript("OnSizeChanged", function() UI:Relayout() end)

    self.empty = f:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontDim")
    self.empty:SetPoint("CENTER", 0, 20)
    self.empty:SetText(L["Aucun jet de dés pour l'instant.\n/digs test pour un essai."])

    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        if UI.dragging and not IsMouseButtonDown("LeftButton") then UI:EndDrag() end
        acc = acc + elapsed
        if acc < 0.1 then return end
        acc = 0
        UI:UpdateTimer()
        UI:UpdateFlash()
    end)

    self:ApplyLayout(RateMeOn())
    self:ApplySettings()
end

-- positions des colonnes pour une largeur de liste cw : nom et objet se partagent la place libre
-- (gauche : icône 3, nom 21 ; puis RateMe, ✓/✗, 2 icônes d'équipement, niveau 58 px, objet ; puis ⚠, choix, dé 30 px)
local function Columns(cw, dx)
    local fixed = 21 + 2 + dx + 112 + 3 + 64
    local flex = math.max(120, cw - fixed)
    local nameW = math.max(70, math.min(150, math.floor(flex * 0.4)))
    local itemW = math.max(50, flex - nameW)
    local c = { nameW = nameW, itemW = itemW }
    c.rm = 21 + nameW + 2
    c.canUse = c.rm + dx
    c.gear1, c.gear2, c.ilvl, c.item = c.canUse + 16, c.canUse + 33, c.canUse + 52, c.canUse + 112
    c.warn = c.item + itemW + 3
    c.choice, c.roll = c.warn + 16, c.warn + 34
    return c
end

-- place les éléments d'une ligne ; dx = décalage dû à la colonne RateMe (0 ou RM_W)
local function LayoutRow(r, dx, c)
    local function At(obj, x) obj:ClearAllPoints(); obj:SetPoint("LEFT", x, 0) end
    At(r.classIcon, 0)
    At(r.accent, ROW_H - 1)
    At(r.name, 21)
    r.name:SetWidth(c.nameW)
    At(r.rm, c.rm)
    At(r.rmText, c.rm + 15)
    r.rm:SetShown(dx > 0 and r.rm.name ~= nil)
    r.rmText:SetShown(dx > 0)
    At(r.canUse, c.canUse)
    At(r.gear[1], c.gear1)
    At(r.gear[2], c.gear2)
    At(r.ilvl, c.ilvl)
    At(r.item, c.item)
    r.item:SetWidth(c.itemW)
    At(r.warn, c.warn)
    At(r.choice, c.choice)
    At(r.rollText, c.roll)
end

-- taille fixe : 410 x 350, + la colonne RateMe (v1.1.6 : plus de redimensionnement, l'ancienne taille sauvée est oubliée)
function UI:ApplySize()
    if not self.frame then return end
    local dx = self.rmOn and RM_W or 0
    D.db.settings.size = nil
    self.frame:SetSize(W + dx, H)
    self:Relayout()       -- au cas où la taille n'a pas changé (pas d'OnSizeChanged)
end

-- place tout selon la largeur actuelle (appelée par OnSizeChanged ; ne touche jamais à la taille)
function UI:Relayout()
    if not self.frame or not self.content then return end
    local w = self.frame:GetWidth()
    local dx = self.rmOn and RM_W or 0
    local cw = w - 36
    self.content:SetWidth(cw)
    self.empty:SetWidth(w - 50)
    local textW = math.max(100, w - 16 - 40 - 4 * 29 - 8)
    self.itemName:SetWidth(textW)
    self.itemInfo:SetWidth(textW)
    self.bar:SetWidth(math.max(80, w - 16 - 40 - 140))
    local c = Columns(cw, dx)
    self.colX = c
    local function Col(fs, x) fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 8 + x, -108) end
    Col(self.cols.player, 21)
    Col(self.cols.rateme, c.rm)
    self.cols.rateme:SetShown(self.rmOn)
    Col(self.cols.equip, c.gear1)
    Col(self.cols.choice, c.choice)
    for _, row in ipairs(self.rows) do LayoutRow(row, dx, c) end
    -- onglets : autant que la largeur en permet (les plus récents)
    local n = math.max(1, math.min(MAX_TABS, math.floor((w - 16) / 30)))
    if n ~= self.maxTabs then
        self.maxTabs = n
        if self.frame:IsShown() and self.tabs then self:UpdateTabs() end
    end
end

-- colonne RateMe affichée ou non
function UI:ApplyLayout(rmOn)
    if not self.frame then return end
    self.rmOn = rmOn and true or false
    self:ApplySize()
end

-- bouton Reset de la fenêtre et /digs clear : repartir d'une liste vide (jets en cours gardés)
function UI:ClearList()
    local removed, kept = D:ClearRolls()
    if self.selected and not D:HasRoll(self.selected) then self.selected = nil end
    self:CancelAutoHide()
    self:Refresh()
    return removed, kept
end

function UI:ApplySettings()
    if not self.frame then return end
    local s = D.db.settings
    self.frame:SetScale(s.scale or 1)
    self:ApplySize()
    self.frame:ClearAllPoints()
    local p = s.point
    if p then
        self.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
end

local function NewRow(parent, dx)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    -- icône carrée à gauche (aussi haute que la ligne) + trait vertical à la couleur de classe (alpha 0.8)
    r.classIcon = r:CreateTexture(nil, "ARTWORK")
    r.classIcon:SetSize(ROW_H - 1, ROW_H - 1)
    r.accent = r:CreateTexture(nil, "BORDER")
    r.accent:SetSize(2, ROW_H - 1)
    r.name = r:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    r.name:SetWidth(98)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    -- RateMe : tête de mort / étoile + note ; clic = marquer/retirer Ninja looter
    r.rm = IconButton(r, 13)
    local rmhl = r.rm:CreateTexture(nil, "HIGHLIGHT")
    rmhl:SetAllPoints()
    rmhl:SetColorTexture(1, 1, 1, 0.15)
    r.rm:SetScript("OnEnter", RateMeTip)
    r.rm:SetScript("OnClick", RateMeClick)
    r.rmText = r:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    r.rmText:SetWidth(18)
    r.rmText:SetJustifyH("LEFT")
    r.rmText:SetWordWrap(false)
    r.canUse = r:CreateTexture(nil, "ARTWORK")
    r.canUse:SetSize(12, 12)
    r.gear = { IconButton(r, 15, true), IconButton(r, 15, true) }
    r.ilvl = r:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    r.ilvl:SetWidth(58)
    r.ilvl:SetJustifyH("LEFT")
    r.ilvl:SetWordWrap(false)
    r.item = r:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    r.item:SetWidth(114)
    r.item:SetJustifyH("LEFT")
    r.item:SetWordWrap(false)
    r.warn = IconButton(r, 13)
    r.warn.icon:SetTexture(WARN_TEX)
    r.choice = r:CreateTexture(nil, "ARTWORK")
    r.choice:SetSize(15, 15)
    r.rollText = r:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    r.rollText:SetWidth(30)
    r.rollText:SetJustifyH("LEFT")
    LayoutRow(r, dx, UI.colX or Columns(W - 36, dx))
    r:SetScript("OnEnter", function(s) if s.tipLines then ShowTip(s, function(t)
        for i, line in ipairs(s.tipLines) do
            if i == 1 then t:SetText(line[1], line[2], line[3], line[4]) else t:AddLine(line[1], line[2], line[3], line[4], true) end
        end
    end) end end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

---------------------------------------------------------------------------
-- Affichage
---------------------------------------------------------------------------
function UI:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    if self.selected and not D:HasRoll(self.selected) then self.selected = nil end
    if not self.selected then self.selected = D:NextPendingRoll() or D.rolls[#D.rolls] end
    local rmOn = RateMeOn()
    if rmOn ~= self.rmOn then self:ApplyLayout(rmOn) end
    self:UpdateTabs()
    self:UpdateHeader()
    self:UpdateList()
end

function UI:UpdateTabs()
    local n = self.maxTabs or MAX_TABS
    local first = math.max(1, #D.rolls - n + 1)
    for i, b in ipairs(self.tabs) do
        local r = i <= n and D.rolls[first + i - 1] or nil
        b.roll = r
        if r then
            b.icon:SetTexture(r.icon)
            b.icon:SetDesaturated(r.done and true or false)
            QualityBorder(b, r)
            b.flashing = nil
            b.sel:SetShown(r == self.selected)
            if r.myChoice ~= nil then
                b.mine:SetTexture(CHOICE_TEX[r.myChoice])
                b.mine:Show()
            else
                b.mine:Hide()
            end
            b.link = r.link
            b:Show()
        else
            b:Hide()
        end
    end
    self:UpdateFlash()
end

-- clignotement rouge des onglets signalés par UI:Flash (appelé toutes les 0,1 s quand la fenêtre est visible)
function UI:UpdateFlash()
    if not self.frame or not self.frame:IsShown() then return end
    local now = GetTime()
    for _, b in ipairs(self.tabs) do
        local r = b.roll
        local untilT = r and flashUntil[r]
        if untilT and (untilT <= now or r == self.selected) then
            flashUntil[r] = nil
            untilT = nil
        end
        if untilT then
            if math.floor(now * 4) % 2 == 0 then
                b.border:SetColorTexture(1, 0.1, 0.1)
            else
                QualityBorder(b, r)
            end
            b.flashing = true
        elseif b.flashing then
            QualityBorder(b, r)
            b.flashing = nil
        end
    end
end

function UI:UpdateHeader()
    local r = self.selected
    self.header:SetShown(r ~= nil)
    self.empty:SetShown(r == nil)
    if not r then return end
    self.itemIcon.icon:SetTexture(r.icon)
    local name = "|cff" .. QualityHex(r.quality) .. (r.name or "?") .. "|r"
    if (r.count or 1) > 1 then name = name .. " x" .. r.count end
    if r.test then name = name .. "  |cff888888(" .. L["test"] .. ")|r" end
    self.itemName:SetText(name)

    local info = {}
    if r.equipLoc and _G[r.equipLoc] then info[#info + 1] = _G[r.equipLoc] end
    local lvl = G.ItemLevel(r.link)
    if lvl then info[#info + 1] = string.format(L["niv. %d"], lvl) end
    if r.bop and ITEM_BIND_ON_PICKUP then info[#info + 1] = ITEM_BIND_ON_PICKUP end
    self.itemInfo:SetText(table.concat(info, "  ·  "))

    local locked = r.done or r.myChoice ~= nil or r.confirming
    for _, b in ipairs(self.buttons) do
        local ok = not locked and r.can[b.choice]
        b:SetEnabled(ok and true or false)
        local tex = b:GetNormalTexture()
        if tex then tex:SetDesaturated(not ok and r.myChoice ~= b.choice) end
        b:SetAlpha((ok or r.myChoice == b.choice) and 1 or 0.4)
        b.check:SetShown(r.myChoice == b.choice)
    end

    local st
    if r.winner then
        local w = r.players[r.winner]
        local wr, wg, wb = ClassColor(w and w.class)
        st = string.format(L["Gagnant : %s"], string.format("|cff%02x%02x%02x%s|r", wr * 255, wg * 255, wb * 255, r.winner))
        if w and w.roll then st = st .. " (" .. w.roll .. ")" end
    elseif r.allPassed then
        st = L["Tout le monde a passé"]
    elseif r.done then
        st = L["Terminé"]
    elseif r.confirming then
        st = "|cffff8040" .. L["Confirmez dans la fenêtre du jeu"] .. "|r"
    elseif r.myChoice ~= nil then
        st = string.format(L["Votre choix : %s"], L[D.CHOICE_LABEL[r.myChoice]])
    else
        st = "|cff40ff40" .. L["À vous de choisir"] .. "|r"
    end
    self.status:SetText(st)
    self.bar:SetShown(not r.done)
    self:UpdateTimer()
end

function UI:UpdateTimer()
    local r = self.selected
    if not r or r.done or not self.bar:IsShown() then return end
    local left = D:TimeLeft(r)
    self.bar:SetValue(math.min(1, left / math.max(1, r.rollTime)))
end

local function SortPlayers(a, b)
    if (a.winner and true or false) ~= (b.winner and true or false) then return a.winner and true or false end
    local ra = a.choice ~= nil and RANK[a.choice] or 5
    local rb = b.choice ~= nil and RANK[b.choice] or 5
    if ra ~= rb then return ra < rb end
    local xa, xb = a.roll or -1, b.roll or -1
    if xa ~= xb then return xa > xb end
    return a.name < b.name
end

function UI:UpdateList()
    local r = self.selected
    local list = {}
    if r then
        for _, name in ipairs(r.order) do list[#list + 1] = r.players[name] end
        table.sort(list, SortPlayers)
    end
    local dropIlvl = r and G.ItemLevel(r.link)
    for i, p in ipairs(list) do
        local row = self.rows[i]
        if not row then
            row = NewRow(self.content, self.rmOn and RM_W or 0)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            row:SetPoint("RIGHT", self.content, "RIGHT")
            self.rows[i] = row
        end
        self:UpdateRow(row, r, p, dropIlvl, i)
        row:Show()
    end
    for i = #list + 1, #self.rows do self.rows[i]:Hide() end
    self.content:SetHeight(math.max(10, #list * ROW_H))
end

function UI:UpdateRow(row, r, p, dropIlvl, index)
    local entry = D.db.gear[p.name]
    local class = p.class or (entry and entry.class)
    local tc = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if tc then
        row.classIcon:SetTexture(CLASS_TEX)
        row.classIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
    else
        row.classIcon:SetColorTexture(0.3, 0.3, 0.3)     -- classe inconnue : carré gris (comme MiniMeter)
    end
    local cr, cg, cb = ClassColor(class)
    row.accent:SetColorTexture(cr, cg, cb, BAR_ALPHA)
    row.name:SetText(p.name == D.me and (p.name .. " *") or p.name)
    row.name:SetTextColor(cr, cg, cb)

    -- RateMe (pas pour moi, ni pour les faux joueurs du mode test : un clic créerait une vraie fiche)
    local fake = r.test or (G.fake and G.fake[p.name])
    if self.rmOn and p.name ~= D.me and not fake then
        local info = RateMeInfo(p.name)
        row.rm.name = p.name
        if info and (info.avoid or info.bad) then
            row.rm.icon:SetTexture(SKULL_TEX)
            row.rmText:SetText("")
        elseif info and info.rating then
            row.rm.icon:SetTexture(STAR_TEX)
            row.rmText:SetText(RatingText(info.rating))
        else
            row.rm.icon:SetTexture(nil)   -- rien d'affiché, mais le clic reste possible
            row.rmText:SetText("")
        end
        row.rm:Show()
    else
        row.rm.name = nil
        row.rm:Hide()
        row.rmText:SetText("")
    end

    local tip = { { p.name, cr, cg, cb } }
    if class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] then
        tip[#tip + 1] = { LOCALIZED_CLASS_NAMES_MALE[class], cr, cg, cb }
    end

    -- peut le porter ?
    local slots = r.slots
    local canUse = slots and G.CanUse(class, r.link)
    if canUse == true then
        row.canUse:SetTexture(YES_TEX); row.canUse:Show()
    elseif canUse == false then
        row.canUse:SetTexture(NO_TEX); row.canUse:Show()
        tip[#tip + 1] = { L["Sa classe ne peut pas utiliser cet objet"], 1, 0.3, 0.3 }
    else
        row.canUse:Hide()
    end

    -- équipement actuel
    local known, minIlvl, ilvls, names, src, t = true, nil, {}, {}, nil, nil
    row.gear[1]:Hide(); row.gear[2]:Hide()
    if slots then
        for i, slot in ipairs(slots) do
            local e, s, tt = G:GetEquipped(p.name, slot)
            src, t = s or src, tt or t
            local b = row.gear[i]
            if not e then
                known = false
            elseif e.id == 0 then
                b.icon:SetTexture(EMPTY_TEX); b.link = nil; b.tip = L["Emplacement vide"]; b:Show()
                ilvls[#ilvls + 1] = "0"
                names[#names + 1] = "|cff808080" .. L["vide"] .. "|r"
                minIlvl = 0
            else
                b.icon:SetTexture(select(5, G.GetItemInfoInstant(e.id)) or 134400)
                b.link, b.tip = e.link or ("item:" .. e.id), nil
                b:Show()
                ilvls[#ilvls + 1] = e.ilvl and tostring(e.ilvl) or "?"
                names[#names + 1] = ItemText(e.link or e.id) or "?"
                if e.ilvl then minIlvl = math.min(minIlvl or e.ilvl, e.ilvl) end
            end
        end
        if not known then
            row.gear[1]:Hide(); row.gear[2]:Hide()
            row.ilvl:SetText("|cff808080?|r")
            row.item:SetText("|cff808080" .. L["inconnu"] .. "|r")
            tip[#tip + 1] = { L["Équipement inconnu : hors de portée d'inspection et pas d'addon."], 0.6, 0.6, 0.6 }
        else
            local txt = table.concat(ilvls, "/")
            if dropIlvl and minIlvl then
                local d = dropIlvl - minIlvl
                if d > 0 then txt = txt .. " |cff40ff40(+" .. d .. ")|r"
                elseif d < 0 then txt = txt .. " |cffff5050(" .. d .. ")|r"
                else txt = txt .. " |cff999999(=)|r" end
            end
            row.ilvl:SetText(txt)
            row.item:SetText(table.concat(names, " / "))
            if src == "addon" then
                tip[#tip + 1] = { string.format(L["Équipement partagé par son addon (il y a %s)"], Ago(t)), 0.6, 0.8, 1 }
            elseif src == "inspect" then
                tip[#tip + 1] = { string.format(L["Équipement inspecté il y a %s"], Ago(t)), 0.6, 0.8, 1 }
            end
        end
    else
        row.ilvl:SetText("")
        row.item:SetText("|cff808080—|r")
    end
    if entry and entry.addon then tip[#tip + 1] = { L["Utilise aussi l'addon"], 0.6, 0.8, 1 } end

    -- suspect ? (calcul dans Core : D:SuspectReasons)
    local reasons = SuspectReasons(r, p)
    if #reasons > 0 then
        row.warn.tip = table.concat(reasons, "\n")
        row.warn:Show()
        for _, why in ipairs(reasons) do tip[#tip + 1] = { why, 1, 0.5, 0.1 } end
    else
        row.warn:Hide()
    end

    -- choix et dé
    if p.choice ~= nil then
        row.choice:SetTexture(CHOICE_TEX[p.choice]); row.choice:Show()
        tip[#tip + 1] = { L[D.CHOICE_LABEL[p.choice]] .. (p.roll and (" : " .. p.roll) or ""), 1, 0.82, 0 }
    else
        row.choice:Hide()
    end
    if p.roll then
        row.rollText:SetText(tostring(p.roll))
    elseif p.choice == nil then
        row.rollText:SetText(r.done and "|cff808080—|r" or "|cff808080...|r")
    else
        row.rollText:SetText("")
    end

    if p.winner then
        row.bg:SetColorTexture(1, 0.82, 0, 0.25)
    elseif #reasons > 0 then
        row.bg:SetColorTexture(1, 0.4, 0, 0.18)
    else
        row.bg:SetColorTexture(1, 1, 1, 0.05)     -- fond de ligne léger (style MiniMeter)
    end
    row.tipLines = tip
end

---------------------------------------------------------------------------
-- Ouverture / fermeture
---------------------------------------------------------------------------
-- termine un déplacement / redimensionnement en cours et sauve taille et position (rien si aucun en cours)
function UI:EndDrag()
    local f = self.frame
    if not f or not self.dragging then return end
    self.dragging = nil
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()     -- déplacer ou redimensionner peut changer l'ancrage
    if p then D.db.settings.point = { p, rp, x, y } end
end

function UI:Show(auto)
    self:Build()
    if not self.frame:IsShown() then
        self.autoOpened = auto and true or false
        self.frame:Show()
    end
    self:CancelAutoHide()
    self:Refresh()
end

-- fermer pendant un jet où je n'ai pas choisi : la fenêtre du jeu revient
function UI:Close()
    if self.frame then self.frame:Hide() end
    self:CancelAutoHide()
    D:ReleaseBlizzard()
end

-- ouvre la fenêtre (comme Show(false) si elle était fermée) sur ce jet
function UI:Select(roll)
    self:Build()
    if roll and D:HasRoll(roll) then
        self.selected = roll
        flashUntil[roll] = nil
    end
    self:Show(false)
end

-- l'onglet de ce jet clignote en rouge ~5 s, ou jusqu'à ce qu'on le sélectionne
function UI:Flash(roll)
    if not roll then return end
    if roll == self.selected and self.frame and self.frame:IsShown() then return end
    flashUntil[roll] = GetTime() + FLASH_TIME
    self:UpdateFlash()
end

function UI:Toggle()
    if self.frame and self.frame:IsShown() then self:Close() else self:Show(false) end
end

function UI:OnRollStart(roll)
    local cur = self.selected
    if not cur or not D:HasRoll(cur) or cur.done or cur.myChoice ~= nil then self.selected = roll end
    self:Show(true)
end

function UI:AfterMyRoll(roll)
    if self.selected == roll then self.selected = D:NextPendingRoll() or roll end
    self:Refresh()
end

function UI:CancelAutoHide()
    if self.hideTimer then
        self.hideTimer:Cancel()
        self.hideTimer = nil
    end
end

-- tous les jets finis -> on referme après autoHide secondes (si on s'était ouvert tout seul)
function UI:CheckAutoHide()
    local delay = D.db.settings.autoHide or 0
    if not self.frame or not self.frame:IsShown() or not self.autoOpened or delay <= 0 or D:AnyOpen() then return end
    self:CancelAutoHide()
    self.hideTimer = C_Timer.NewTimer(delay, function()
        self.hideTimer = nil
        if D:AnyOpen() then return end
        if self.frame:IsMouseOver() then self:CheckAutoHide() return end
        self.frame:Hide()
    end)
end
