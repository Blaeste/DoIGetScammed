-- Do I Get Scammed? : la fenêtre (bandeau des objets, en-tête avec les boutons, liste du groupe).
local ADDON, ns = ...
local L, D, G = ns.L, ns.D, ns.G
local UI = {}
ns.UI = UI
local Kit = ns.Kit       -- v1.2.0 : habillage du jeu (Theme.lua)
local C = Kit.C

local W, ROW_H, MAX_TABS = 410, 18, 10
local FULL_H = 350       -- hauteur d'avant la 1.2.0 : sert à relire une position enregistrée par une ancienne version
local MIN_ROWS, MAX_ROWS = 5, 11   -- la fenêtre a la hauteur du groupe, puis la liste défile
local RM_W = 32          -- largeur ajoutée par la colonne RateMe (fenêtre 410 -> 442 px)
-- fonds posés PAR-DESSUS la pierre, en part de l'opacité choisie (plafonnés) : liste, bande de titre, zone de l'objet
local LIST_PART, TITLE_PART, ITEM_PART = 0.24, 0.70, 0.64
local TITLE_H = 20       -- bande de titre
local HEAD_Y = 104       -- haut de la liste : titre, onglets, objet ; puis 17 px de titres de colonnes
local PAD, EDGE = 6, 3   -- marge de la fenêtre, épaisseur du bord de la liste
local TAB, TAB_STEP = 24, 30
local FLASH_TIME = 5     -- durée du signal d'un onglet (s)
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
-- onglets signalés : [roll] = fin du signal (GetTime) ; clés faibles, les vieux jets disparaissent seuls
local flashUntil = setmetatable({}, { __mode = "k" })
local seen = setmetatable({}, { __mode = "k" })   -- choix déjà montrés (pour ne les faire apparaître qu'une fois)

---------------------------------------------------------------------------
-- Petits outils
---------------------------------------------------------------------------
local function ClassColor(class)
    local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

local function QualityHex(q)
    local r, g, b = Kit.Quality(q)
    return string.format("%02x%02x%02x", r * 255, g * 255, b * 255)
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

-- bouton-icône avec infobulle (lien d'objet ou texte) ; item = icône d'objet avec le bord du jeu (b:SetItem)
local function IconButton(parent, size, item, small)
    local b
    if item then
        b = Kit.Icon(parent, size, small)
    else
        b = CreateFrame("Button", nil, parent)
        b:SetSize(size, size)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
    end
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

-- lueur blanche de survol, en fondu ; à appeler après les SetScript du bouton
local function HoverLight(b)
    local hl = b:CreateTexture(nil, "OVERLAY")
    hl:SetAllPoints(b.icon)
    hl:SetColorTexture(1, 1, 1, 0.18)
    Kit.Glow(b, hl)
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
    f:SetSize(W, FULL_H)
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
    -- pierre sombre du jeu, un peu transparente, bord gris fin ; bande de titre à peine plus foncée
    local bg = { stone = Kit.Surface(f, 1, 1) }          -- opacité : UI:ApplyOpacity
    self.bg = bg
    local titleBar = f:CreateTexture(nil, "BACKGROUND", nil, -6)
    titleBar:SetPoint("TOPLEFT", 3, -3)
    titleBar:SetPoint("TOPRIGHT", -3, -3)
    titleBar:SetHeight(TITLE_H - 3)
    titleBar:SetColorTexture(0, 0, 0, 1)
    bg.title = titleBar
    f:Hide()

    -- à droite de la bande : croix rouge du jeu, engrenage (options) et « Vider » (efface les jets terminés, comme /digs clear)
    local close = Kit.Close(f, 16)
    close:SetPoint("RIGHT", f, "TOPRIGHT", -4, -TITLE_H / 2 - 1)
    close:SetScript("OnClick", function() UI:Close() end)
    local gear = Kit.Gear(f, 16)
    gear:SetPoint("RIGHT", close, "LEFT", -2, -1)
    gear:SetScript("OnClick", function() if ns.OpenOptions then ns.OpenOptions() end end)
    gear:HookScript("OnEnter", function(s) ShowTip(s, function(t) t:SetText(L["Options"], 1, 1, 1) end) end)
    gear:HookScript("OnLeave", GameTooltip_Hide)
    self.gear = gear
    local reset = Kit.Button(f, L["Vider"], nil, 15)
    reset:SetPoint("RIGHT", gear, "LEFT", -3, 1)
    reset:SetScript("OnClick", function() UI:ClearList() end)
    -- logo rond dans l'anneau du jeu, à cheval sur le coin ; il ne prend pas la souris (on peut glisser dessus)
    local logo = Kit.Portrait(f, 32)
    logo:SetPoint("CENTER", f, "TOPLEFT", 14, -10)
    local title = Kit.Title(f, 11)
    title:SetPoint("LEFT", f, "TOPLEFT", 34, -TITLE_H / 2 - 1)
    title:SetPoint("RIGHT", reset, "LEFT", -4, 0)     -- trop long : coupé avec « … » avant les boutons
    title:SetText("Do I Get Scammed?")
    reset:HookScript("OnEnter", function(s)
        ShowTip(s, function(t)
            t:SetText(L["Effacer la liste des jets"], 1, 1, 1)
            t:AddLine(L["Les jets encore en cours sont gardés."], 0.7, 0.7, 0.7, true)
        end)
    end)
    reset:HookScript("OnLeave", GameTooltip_Hide)

    -- bandeau des objets
    self.tabs = {}
    for i = 1, MAX_TABS do
        local b = IconButton(f, TAB, true)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * TAB_STEP, -27)
        -- onglet choisi : halo doré du jeu derrière l'icône
        b.sel = b:CreateTexture(nil, "BACKGROUND")
        b.sel:SetPoint("TOPLEFT", -9, 3)
        b.sel:SetPoint("BOTTOMRIGHT", 9, -3)
        if not Kit.AtlasCrop(b.sel, "options_list_active") then b.sel:SetColorTexture(1, 0.82, 0, 0.3) end
        -- alerte : cadre orange qui respire (UI:UpdateFlash)
        b.flash = Kit.Border(b, C.warn, 2, "OVERLAY")
        b.flash:Hide()
        b.mine = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.mine:SetSize(13, 13)
        b.mine:SetPoint("BOTTOMRIGHT", 3, -3)
        HoverLight(b)
        b:SetScript("OnClick", function(s) if s.roll then UI:Select(s.roll) end end)
        self.tabs[i] = b
    end

    -- en-tête de l'objet choisi
    local hdr = CreateFrame("Frame", nil, f)
    hdr:SetPoint("TOPLEFT", 8, -59)
    hdr:SetPoint("TOPRIGHT", -8, -59)
    hdr:SetHeight(42)
    self.header = hdr
    -- zone de l'objet un peu plus foncée : lisible même quand un nom de PNJ passe derrière
    local shade = hdr:CreateTexture(nil, "BACKGROUND")
    shade:SetPoint("TOPLEFT", -4, 3)
    shade:SetPoint("BOTTOMRIGHT", 4, -1)
    shade:SetColorTexture(0, 0, 0, 1)
    self.bg.item = shade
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
    self.itemName = Kit.Title(hdr, 12)
    self.itemName:SetPoint("TOPLEFT", 40, -1)
    self.itemInfo = Kit.Text(hdr, 10, C.mut)
    self.itemInfo:SetPoint("TOPLEFT", 40, -16)
    self.bar = Kit.TimerBar(hdr, 9)
    self.bar:SetPoint("TOPLEFT", 40, -30)

    self.buttons = {}
    for i, def in ipairs(BUTTONS) do
        -- case sombre du jeu avec l'icône du choix
        local b = Kit.Button(hdr, nil, 26, 26)
        b:SetPoint("TOPRIGHT", -(4 - i) * 28, 0)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(def.tex .. "-Up")
        b.icon:SetSize(20, 20)
        b.icon:SetPoint("CENTER")
        b:SetScript("OnMouseDown", function(s) if s:IsEnabled() then s.icon:SetPoint("CENTER", 1, -1) end end)
        b:SetScript("OnMouseUp", function(s) s.icon:SetPoint("CENTER", 0, 0) end)
        b.check = b:CreateTexture(nil, "OVERLAY")
        b.check:SetTexture(YES_TEX)
        b.check:SetSize(13, 13)
        b.check:SetPoint("BOTTOMRIGHT", 3, -3)
        b.choice = def.choice
        if def.choice == D.NEED then              -- objet inutilisable par ma classe : cadre orange
            b.warn = Kit.Border(b, C.warn, 1, "OVERLAY")
            b.warn:Hide()
        end
        b:SetScript("OnClick", function(s) D:Roll(UI.selected, s.choice) end)
        b:HookScript("OnEnter", function(s)
            ShowTip(s, function(t)
                t:SetText(L[D.CHOICE_LABEL[s.choice]], 1, 1, 1)
                local r = UI.selected
                local reason = r and r.reasons[s.choice]
                if r and not r.can[s.choice] and reason and _G["LOOT_ROLL_INELIGIBLE_REASON" .. reason] then
                    t:AddLine(_G["LOOT_ROLL_INELIGIBLE_REASON" .. reason], 1, 0.3, 0.3, true)
                elseif s.warn and s:IsEnabled() and D:UselessNeed(r) then
                    t:AddLine(L["Votre classe ne peut pas l'utiliser"], 1, 0.55, 0.1, true)
                    t:AddLine(L["Cliquez deux fois sur Besoin pour confirmer."], 0.7, 0.7, 0.7, true)
                end
            end)
        end)
        b:HookScript("OnLeave", GameTooltip_Hide)
        self.buttons[i] = b
    end
    self.status = Kit.Text(hdr, 10)
    self.status:SetPoint("TOPRIGHT", 0, -29)
    self.status:SetWidth(130)
    self.status:SetJustifyH("RIGHT")

    -- titres de colonnes : cases du jeu (positionnées par UI:Relayout)
    self.cols = {
        player = Kit.HeaderCell(f, L["Joueur"]),
        rateme = Kit.HeaderCell(f, "RateMe"),
        equip = Kit.HeaderCell(f, L["Équipé (écart)"]),
        choice = Kit.HeaderCell(f, L["Choix"]),
    }

    -- liste : panneau en creux, barre de défilement du jeu seulement s'il y a plus de monde que de place
    local panel = CreateFrame("Frame", nil, f)
    panel:SetPoint("TOPLEFT", PAD, -HEAD_Y - 16)
    panel:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    local _, listBg = Kit.Panel(panel)
    self.bg.list = listBg
    local scroll = CreateFrame("ScrollFrame", "DoIGetScammedScroll", panel)
    scroll:SetPoint("TOPLEFT", EDGE, -EDGE)
    scroll:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
    local sb = Kit.ScrollBar(panel, ROW_H)
    sb:SetPoint("TOPRIGHT", -5, -14)
    sb:SetPoint("BOTTOMRIGHT", -5, 14)
    sb:SetMinMaxValues(0, 0)
    sb:SetValueStep(1)
    sb:SetValue(0)
    sb:Hide()
    sb:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        if sb:IsShown() then sb:SetValue(sb:GetValue() - delta * ROW_H * 2) end
    end)
    self.scrollBar = sb
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 2 * (PAD + EDGE), 10)
    scroll:SetScrollChild(content)
    self.scroll, self.content, self.rows = scroll, content, {}

    -- v1.1.6 : plus de redimensionnement (taille fixe). Fin de déplacement garantie même si la fenêtre se cache :
    -- une fenêtre restée « en glisser » garde la souris et bloque la caméra au clic droit.
    f:HookScript("OnHide", function() UI:EndDrag() end)
    -- les alertes déjà affichées suivent la fenêtre quand elle s'ouvre ou se ferme
    local function moveAlerts() if ns.A and ns.A.Layout then ns.A.Layout() end end
    f:HookScript("OnShow", moveAlerts)
    f:HookScript("OnHide", moveAlerts)
    -- écran ou échelle d'interface changés : reposer la fenêtre (à l'image suivante, quand UIParent a sa nouvelle taille)
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("UI_SCALE_CHANGED")
    watch:RegisterEvent("DISPLAY_SIZE_CHANGED")
    watch:SetScript("OnEvent", function()
        C_Timer.After(0, function() if UI.frame and not UI.dragging then UI:Place() end end)
    end)
    -- la mise en page suit la taille ; Relayout ne change jamais la taille de la fenêtre (pas de boucle)
    f:SetScript("OnSizeChanged", function() UI:Relayout() end)

    self.empty = Kit.Text(panel, 11, C.mut)
    self.empty:SetPoint("CENTER")
    self.empty:SetJustifyH("CENTER")
    self.empty:SetWordWrap(true)
    self.empty:SetText(L["Aucun jet de dés pour l'instant.\n/digs test pour un essai."])

    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        if UI.dragging and not IsMouseButtonDown("LeftButton") then UI:EndDrag() end
        if UI.flashing then UI:UpdateFlash() end
        acc = acc + elapsed
        if acc < 0.1 then return end
        acc = 0
        UI:UpdateTimer()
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
    At(r.classIcon, 3)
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

-- largeur fixe : 410 px, + la colonne RateMe. Hauteur : celle du groupe (5 à 11 lignes), puis la liste défile.
-- Le bord HAUT ne bouge jamais (la fenêtre est ancrée par son coin en haut à gauche, voir UI:Place).
local function Height(rows)
    return HEAD_Y + 16 + 2 * EDGE + PAD + math.max(MIN_ROWS, math.min(MAX_ROWS, rows or 0)) * ROW_H
end

function UI:ApplySize()
    if not self.frame then return end
    if self.dragging then self.sizeLater = true return end     -- pas de changement de taille sous la souris : voir EndDrag
    D.db.settings.size = nil
    self.frame:SetSize(W + (self.rmOn and RM_W or 0), Height(self.count))
    self:Relayout()       -- au cas où la taille n'a pas changé (pas d'OnSizeChanged)
end

-- nombre de joueurs affichés : hauteur de la fenêtre et barre de défilement
function UI:FitRows(count)
    local max = math.max(0, count - MAX_ROWS) * ROW_H
    local sb = self.scrollBar
    if self.count ~= count then
        self.count = count
        sb:SetMinMaxValues(0, max)
        sb:SetShown(max > 0)
        if max == 0 or sb:GetValue() > max then sb:SetValue(max == 0 and 0 or max) end
        self:ApplySize()
    end
end

-- place tout selon la largeur actuelle (appelée par OnSizeChanged ; ne touche jamais à la taille)
function UI:Relayout()
    if not self.frame or not self.content then return end
    local w = self.frame:GetWidth()
    local dx = self.rmOn and RM_W or 0
    local cw = w - 2 * (PAD + EDGE) - (self.scrollBar:IsShown() and 13 or 0)
    self.content:SetWidth(cw)
    self.empty:SetWidth(w - 50)
    local textW = math.max(100, w - 16 - 40 - 4 * 28 - 8)
    self.itemName:SetWidth(textW)
    self.itemInfo:SetWidth(textW)
    self.bar:SetWidth(math.max(80, w - 16 - 40 - 140))
    local c = Columns(cw, dx)
    self.colX = c
    -- titres de colonnes : des cases jointives, du bord gauche au bord droit de la liste
    local x0 = PAD + EDGE
    local function Col(cell, from, to)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", from, -HEAD_Y)
        cell:SetWidth(to - from)
    end
    local eq, ch = x0 + c.gear1 - 4, x0 + c.warn - 1
    Col(self.cols.player, PAD, self.rmOn and x0 + c.rm - 4 or eq)
    Col(self.cols.rateme, x0 + c.rm - 4, eq)
    self.cols.rateme:SetShown(self.rmOn)
    Col(self.cols.equip, eq, ch)
    Col(self.cols.choice, ch, w - PAD)
    for _, row in ipairs(self.rows) do LayoutRow(row, dx, c) end
    -- onglets : autant que la largeur en permet (les plus récents)
    local n = math.max(1, math.min(MAX_TABS, math.floor((w - 16) / TAB_STEP)))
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
    if not self.dragging then self:Place() end     -- ancienne position au centre ou à droite : la largeur compte
end

-- bouton Reset de la fenêtre et /digs clear : repartir d'une liste vide (jets en cours gardés)
function UI:ClearList()
    local removed, kept = D:ClearRolls()
    if self.selected and not D:HasRoll(self.selected) then self.selected = nil end
    self:CancelAutoHide()
    self:Refresh()
    return removed, kept
end

-- opacité du fond (réglage en %) ; ne touche ni à la place ni à la taille de la fenêtre
function UI:ApplyOpacity()
    if not self.frame then return end
    local o, bg = Kit.Opacity(), self.bg
    bg.stone:SetVertexColor(1, 1, 1, o)
    bg.list:SetAlpha(o * LIST_PART)
    bg.title:SetAlpha(math.min(0.35, o * TITLE_PART))
    bg.item:SetAlpha(math.min(0.32, o * ITEM_PART))
end

function UI:ApplySettings()
    if not self.frame then return end
    self:ApplyOpacity()
    local s = D.db.settings
    self.frame:SetScale(s.scale or 1)
    self:ApplySize()
    self:Place()
end

-- Position : toujours ancrée par le coin en haut à gauche, pour que la hauteur suive le groupe sans bouger le haut.
-- Une position enregistrée avant la 1.2.0 (autre ancrage, fenêtre haute de 350 px) donne le même coin qu'avant.
local function AnchorTopLeft(f)
    local l, t = f:GetLeft(), f:GetTop()
    if not (l and t) then return end
    local y = t - UIParent:GetHeight() / (f:GetScale() or 1)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", l, y)
    return l, y
end

function UI:Place()
    local f, p = self.frame, D.db.settings.point
    f:ClearAllPoints()
    if p and p[1] == "TOPLEFT" and p[2] == "TOPLEFT" then
        -- déjà le bon coin : ne rien relire, sinon une fenêtre posée tout en bas (repoussée par le bord) remonterait
        f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", p[3], p[4])
        f:SetHeight(Height(self.count))
        return
    end
    f:SetHeight(FULL_H)
    if p then
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        f:SetPoint("LEFT", UIParent, "LEFT", 60, -110)     -- à gauche : jamais au milieu de l'écran
    end
    AnchorTopLeft(f)
    f:SetHeight(Height(self.count))
end

local function NewRow(parent, dx)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    Kit.RowLights(r)
    r.classIcon = r:CreateTexture(nil, "ARTWORK")
    r.classIcon:SetSize(15, 15)
    r.name = Kit.Text(r, 11)
    r.name:SetWidth(98)
    -- RateMe : tête de mort / étoile + note ; clic = marquer/retirer Ninja looter
    r.rm = IconButton(r, 13)
    r.rm:SetScript("OnEnter", RateMeTip)
    r.rm:SetScript("OnClick", RateMeClick)
    HoverLight(r.rm)
    r.rmText = Kit.Text(r, 11)
    r.rmText:SetWidth(18)
    r.canUse = r:CreateTexture(nil, "ARTWORK")
    r.canUse:SetSize(12, 12)
    r.gear = { IconButton(r, 15, true, true), IconButton(r, 15, true, true) }
    r.ilvl = Kit.Text(r, 11)
    r.ilvl:SetWidth(58)
    r.item = Kit.Text(r, 11)
    r.item:SetWidth(114)
    r.warn = IconButton(r, 13)
    r.warn.icon:SetTexture(WARN_TEX)
    r.choice = r:CreateTexture(nil, "ARTWORK")
    r.choice:SetSize(15, 15)
    r.rollText = Kit.Text(r, 11)
    r.rollText:SetWidth(30)
    LayoutRow(r, dx, UI.colX or Columns(W - 2 * (PAD + EDGE), dx))
    r:SetScript("OnEnter", function(s) if s.tipLines then ShowTip(s, function(t)
        for i, line in ipairs(s.tipLines) do
            if i == 1 then t:SetText(line[1], line[2], line[3], line[4]) else t:AddLine(line[1], line[2], line[3], line[4], true) end
        end
    end) end end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    Kit.Glow(r, r.hover, 0.6)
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
            b:SetItem(r.icon, r.quality, r.done)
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

-- signal des onglets demandé par UI:Flash : un cadre orange qui respire (fixe si les animations sont coupées)
function UI:UpdateFlash()
    if not self.frame or not self.frame:IsShown() then return end
    local now = GetTime()
    self.flashing = false
    for _, b in ipairs(self.tabs) do
        local r = b.roll
        local untilT = r and flashUntil[r]
        if untilT and (untilT <= now or r == self.selected) then
            flashUntil[r] = nil
            untilT = nil
        end
        if untilT then
            b.flash:SetAlpha(Kit.AnimOn() and 0.65 + 0.35 * math.cos(now * 4) or 1)
            self.flashing = true
        end
        b.flash:SetShown(untilT and true or false)
    end
end

function UI:UpdateHeader()
    local r = self.selected
    self.header:SetShown(r ~= nil)
    self.empty:SetShown(r == nil)
    if not r then return end
    self.itemIcon:SetItem(r.icon, r.quality)
    local name = "|cff" .. QualityHex(r.quality) .. (r.name or "?") .. "|r"
    if (r.count or 1) > 1 then name = name .. " x" .. r.count end
    if r.test then name = name .. "  |cffa6a29c(" .. L["test"] .. ")|r" end
    self.itemName:SetText(name)

    local info = {}
    if r.equipLoc and (_G[r.equipLoc] or "") ~= "" then info[#info + 1] = _G[r.equipLoc] end
    local lvl = G.ItemLevel(r.link)
    if lvl then info[#info + 1] = string.format(L["niv. %d"], lvl) end
    if r.bop and ITEM_BIND_ON_PICKUP then info[#info + 1] = ITEM_BIND_ON_PICKUP end

    local locked = r.done or r.myChoice ~= nil or r.confirming
    local useless = not locked and D:UselessNeed(r)
    local asking = useless and D:AskingNeed(r)
    if useless then        -- l'emplacement et le niveau restent dans l'infobulle de l'objet
        info = { "|cffff8040" .. (asking and L["Besoin quand même ?"] or L["Votre classe ne peut pas l'utiliser"]) .. "|r" }
    end
    self.itemInfo:SetText(table.concat(info, "  ·  "))
    for _, b in ipairs(self.buttons) do
        local ok = not locked and r.can[b.choice]
        b:SetEnabled(ok and true or false)
        b.icon:SetDesaturated(not ok and r.myChoice ~= b.choice)
        b:SetAlpha((ok or r.myChoice == b.choice) and 1 or 0.4)
        b.check:SetShown(r.myChoice == b.choice)
        if b.warn then b.warn:SetShown(useless and true or false) end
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
    elseif asking then
        st = "|cffff8040" .. L["Recliquez pour confirmer"] .. "|r"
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
    self:FitRows(#list)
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
                b:SetItem(EMPTY_TEX); b.link = nil; b.tip = L["Emplacement vide"]; b:Show()
                ilvls[#ilvls + 1] = "0"
                names[#names + 1] = "|cffa6a29c" .. L["vide"] .. "|r"
                minIlvl = 0
            else
                b:SetItem(select(5, G.GetItemInfoInstant(e.id)) or 134400)
                b.link, b.tip = e.link or ("item:" .. e.id), nil
                b:Show()
                ilvls[#ilvls + 1] = e.ilvl and tostring(e.ilvl) or "?"
                names[#names + 1] = ItemText(e.link or e.id) or "?"
                if e.ilvl then minIlvl = math.min(minIlvl or e.ilvl, e.ilvl) end
            end
        end
        if not known then
            row.gear[1]:Hide(); row.gear[2]:Hide()
            row.ilvl:SetText("|cffa6a29c?|r")
            row.item:SetText("|cffa6a29c" .. L["inconnu"] .. "|r")
            tip[#tip + 1] = { L["Équipement inconnu : hors de portée d'inspection et pas d'addon."], 0.6, 0.6, 0.6 }
        else
            local txt = table.concat(ilvls, "/")
            if dropIlvl and minIlvl then
                local d = dropIlvl - minIlvl
                if d > 0 then txt = txt .. " |cff40ff40(+" .. d .. ")|r"
                elseif d < 0 then txt = txt .. " |cffff5050(" .. d .. ")|r"
                else txt = txt .. " |cffa6a29c(=)|r" end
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
        row.item:SetText("|cffa6a29c—|r")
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
        row.rollText:SetText(r.done and "|cffa6a29c—|r" or "|cffa6a29c...|r")
    else
        row.rollText:SetText("")
    end

    -- un choix qui vient d'arriver apparaît en fondu (une seule fois par joueur et par jet)
    if p.choice ~= nil and not seen[p] then
        seen[p] = true
        Kit.FadeIn(row, "choice", 0.25, row.choice, row.rollText)
    end
    row:SetLights(index, p.winner, #reasons > 0)
    row.tipLines = tip
end

---------------------------------------------------------------------------
-- Ouverture / fermeture
---------------------------------------------------------------------------
-- termine un déplacement en cours et sauve la position (rien si aucun en cours)
function UI:EndDrag()
    local f = self.frame
    if not f or not self.dragging then return end
    self.dragging = nil
    f:StopMovingOrSizing()
    local x, y = AnchorTopLeft(f)           -- déplacer change l'ancrage : on revient au coin en haut à gauche
    if x then D.db.settings.point = { "TOPLEFT", "TOPLEFT", x, y } end
    if self.sizeLater then
        self.sizeLater = nil
        self:ApplySize()
    end
end

function UI:Show(auto)
    self:Build()
    if not self.frame:IsShown() then
        self.autoOpened = auto and true or false
        self.frame:Show()
        Kit.FadeIn(self.frame, "show", 0.18, self.frame)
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

-- l'onglet de ce jet est signalé en orange ~5 s, ou jusqu'à ce qu'on le sélectionne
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
