-- Do I Get Scammed? : commandes /digs et /scam, panneau d'options du jeu (Codeur 3).
local ADDON, ns = ...
local L, D, Kit = ns.L, ns.D, ns.Kit
local Print = D.Print

local TITLE = "Do I Get Scammed?"
local CHANNEL_ORDER = { "Master", "SFX", "Music", "Ambience", "Dialog" }
local LANG_ORDER = { "auto", "fr", "en" }
local LANG_LABEL = { auto = "Automatique (langue du jeu)", fr = "Français", en = "English" }

-- appels à la fenêtre / aux alertes, seulement s'ils existent (modules d'autres codeurs)
local function UIcall(method, ...)
    local UI = ns.UI
    if UI and UI[method] then return UI[method](UI, ...) end
end

local function NextIn(list, cur)
    for i, v in ipairs(list) do
        if v == cur then return list[i % #list + 1] end
    end
    return list[1]
end

-- applique un réglage modifié (panneau ou commande)
local function Apply(key)
    local s = D.db.settings
    if key == "replace" then
        if not s.replace and D.ReleaseBlizzard then D:ReleaseBlizzard() end
    elseif key == "scale" or key == "point" or key == "autoHide" then
        UIcall("ApplySettings")
    elseif key == "opacity" then
        UIcall("ApplyOpacity")
        if ns.A and ns.A.ApplyOpacity then ns.A:ApplyOpacity() end
    elseif key == "minimap" then
        if ns.Minimap then ns.Minimap:Update() end
    elseif key == "rateme" then
        UIcall("ApplySettings")
        UIcall("Refresh")
    end
end

---------------------------------------------------------------------------
-- Panneau d'options
---------------------------------------------------------------------------
local panel = CreateFrame("Frame")
panel.name = TITLE
panel:Hide()
local widgets = {}   -- rafraîchis à chaque ouverture (les commandes peuvent changer les réglages)

local function Label(parent, text, size, color)
    local fs = Kit.Text(parent, size or 12, color, "ARTWORK")
    fs:SetText(text)
    return fs
end

-- titre de partie : or du jeu, avec un filet qui s'efface
local function Header(text, y)
    local fs = Kit.Title(panel, 12)
    fs:SetText(text)
    fs:SetPoint("TOPLEFT", 16, y)
    local rule = Kit.Rule(panel)
    rule:SetPoint("TOPLEFT", 16, y - 16)
    rule:SetWidth(420)
    return fs
end

local function Check(key, text, y, tip)
    local cb = Kit.Check(panel, text)
    cb:SetPoint("TOPLEFT", 28, y - 3)
    cb:SetScript("OnClick", function(self)
        D.db.settings[key] = self:GetChecked() and true or false
        Apply(key)
    end)
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    Kit.Glow(cb, cb.hover)
    cb.Refresh = function(self) self:SetChecked(D.db.settings[key] and true or false) end
    widgets[#widgets + 1] = cb
    return cb
end

local function Button(parent, text, w)
    local b = Kit.Button(parent, text, w or 120, 20)
    b.SetText = function(self, t) self:SetLabel(t) end
    return b
end

-- ligne « libellé : valeur [-] [+] » (pas de curseur : les modèles de curseur changent d'un client à l'autre)
local function Stepper(text, y, get, step)
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(400, 24)
    row:SetPoint("TOPLEFT", 28, y)
    row.label = Label(row, "")
    row.label:SetPoint("LEFT", 0, 0)
    row.label:SetWidth(230)
    local minus = Button(row, "-", 26)
    minus:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
    local plus = Button(row, "+", 26)
    plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    row.Refresh = function(self) self.label:SetText(text .. get()) end
    minus:SetScript("OnClick", function() step(-1) row:Refresh() end)
    plus:SetScript("OnClick", function() step(1) row:Refresh() end)
    widgets[#widgets + 1] = row
    return row
end

-- aperçu : régler l'opacité ouvre la fenêtre si elle est fermée ; elle se referme avec les options (sauf jet en cours)
local preview, hooked = false, false
local function Preview()
    local UI = ns.UI
    if UI and not (UI.frame and UI.frame:IsShown()) then
        UI:Show(true)
        preview = true
        if not hooked then                 -- fermée entre-temps (croix, Échap) : ce n'est plus un aperçu
            hooked = true
            UI.frame:HookScript("OnHide", function() preview = false end)
        end
    end
end

local function EndPreview()
    if not preview then return end
    preview = false
    if not D:AnyOpen() then UIcall("Close") end
end

local function Build()
    local logo = Kit.Portrait(panel, 38)
    logo:SetPoint("TOPLEFT", 12, -10)
    local title = Kit.Title(panel, 14)
    title:SetText(TITLE)
    title:SetPoint("TOPLEFT", 58, -14)
    local sub = Label(panel, L["Remplace la fenêtre de jet de dés et montre les choix de tout le groupe."],
        11, Kit.C.mut)
    sub:SetPoint("TOPLEFT", 58, -32)

    local y = -64
    Header(L["Fenêtre de jet"], y); y = y - 24
    Check("replace", L["Remplacer la fenêtre de jet du jeu"], y,
        L["Décoché : la fenêtre du jeu revient (celle-ci reste disponible avec /digs)."]); y = y - 26
    Check("minimap", L["Bouton sur la minimap"], y,
        L["Clic gauche : ouvrir/fermer la fenêtre. Clic droit : options. Glisser pour le déplacer."]); y = y - 26
    Check("animations", L["Animations douces"], y,
        L["Fondus courts à l'ouverture, au survol et à l'arrivée d'une alerte."]); y = y - 26
    Check("warnNeed", L["Prévenir avant un Besoin inutile"], y,
        L["Objet que votre classe ne peut pas utiliser : Besoin demande un second clic. Rien n'est jamais choisi à votre place."]); y = y - 26
    Check("rollSound", L["Son au début d'un jet"], y,
        L["Un seul son si plusieurs jets démarrent ensemble. Même canal que l'alerte."])
    -- à droite : choix du son, joué à chaque clic
    local kitBtn = Button(panel, "", 150)
    kitBtn:SetPoint("TOPLEFT", 336, y - 2)
    kitBtn:SetScript("OnClick", function(self)
        local s = D.db.settings
        s.rollSoundKit = NextIn(ns.A.ROLL_SOUNDS, s.rollSoundKit)
        self:Refresh()
        ns.A:PlayRollSound(true)
    end)
    kitBtn.Refresh = function(self)
        self:SetText(L["Son : "] .. L[ns.A.ROLL_SOUND_LABEL[D.db.settings.rollSoundKit] or ns.A.ROLL_SOUND_LABEL.dice])
    end
    widgets[#widgets + 1] = kitBtn
    y = y - 30

    Stepper(L["Échelle : "], y,
        function() return string.format("%.2f", D.db.settings.scale or 1) end,
        function(dir)
            local s = D.db.settings
            s.scale = math.min(1.5, math.max(0.6, math.floor(((s.scale or 1) + dir * 0.05) * 100 + 0.5) / 100))
            Apply("scale")
        end)
    -- à droite de l'échelle : une ligne de moins dans le panneau
    local reset = Button(panel, L["Position par défaut"], 150)
    reset:SetPoint("TOPLEFT", 336, y - 2)
    reset:SetScript("OnClick", function()
        D.db.settings.point, D.db.settings.size = nil, nil
        Apply("point")
    end)
    y = y - 28

    Stepper(L["Opacité du fond : "], y,
        function() return string.format("%d %%", Kit.Opacity() * 100 + 0.5) end,
        function(dir)
            local s = D.db.settings
            -- dizaine du dessus ou du dessous, même depuis une valeur comme 55 (/digs opacity)
            local o = math.floor(Kit.Opacity() * 100 + 0.5) / 10
            o = dir > 0 and math.floor(o) + 1 or math.ceil(o) - 1
            s.opacity = math.min(100, math.max(0, o * 10))
            Apply("opacity")
            Preview()
        end); y = y - 28

    Stepper(L["Fermeture auto après la fin : "], y,
        function()
            local v = D.db.settings.autoHide or 0
            return v == 0 and L["jamais"] or (v .. " s")
        end,
        function(dir)
            local s = D.db.settings
            s.autoHide = math.min(300, math.max(0, (s.autoHide or 0) + dir * 5))
            Apply("autoHide")
        end); y = y - 28

    -- langue : bouton qui fait défiler auto / fr / en
    local langRow = CreateFrame("Frame", nil, panel)
    langRow:SetSize(400, 24)
    langRow:SetPoint("TOPLEFT", 28, y)
    local langLabel = Label(langRow, L["Langue (après /reload) : "])
    langLabel:SetPoint("LEFT", 0, 0)
    local langBtn = Button(langRow, "", 200)
    langBtn:SetPoint("LEFT", langLabel, "RIGHT", 8, 0)
    langBtn:SetScript("OnClick", function(self)
        local s = D.db.settings
        s.lang = NextIn(LANG_ORDER, s.lang)
        langRow:Refresh()
        Print(L["Langue enregistrée : tape /reload pour l'appliquer."])
    end)
    langRow.Refresh = function() langBtn:SetText(L[LANG_LABEL[D.db.settings.lang] or LANG_LABEL.auto]) end
    widgets[#widgets + 1] = langRow
    y = y - 40

    Header(L["Alerte « Besoin suspect »"], y); y = y - 24
    Check("alertToast", L["Afficher un toast"], y,
        L["Petit message cliquable au-dessus de la fenêtre (en haut de l'écran si elle est fermée) : clic = voir le jet."]); y = y - 26
    Check("alertSound", L["Jouer un son discret"], y,
        L["Au plus un son toutes les 2 secondes. Aucun réglage de volume du jeu n'est modifié."]); y = y - 26
    Check("alertAfterChoice", L["Alerter aussi quand j'ai déjà choisi"], y,
        L["Par défaut, l'alerte ne sert qu'à adapter votre choix tant qu'il n'est pas fait."]); y = y - 30

    local chRow = CreateFrame("Frame", nil, panel)
    chRow:SetSize(500, 24)
    chRow:SetPoint("TOPLEFT", 28, y)
    local chLabel = Label(chRow, L["Canal du son : "])
    chLabel:SetPoint("LEFT", 0, 0)
    local chBtn = Button(chRow, "", 140)
    chBtn:SetPoint("LEFT", chLabel, "RIGHT", 8, 0)
    chBtn:SetScript("OnClick", function()
        local s = D.db.settings
        s.soundChannel = NextIn(CHANNEL_ORDER, s.soundChannel)
        chRow:Refresh()
    end)
    local testBtn = Button(chRow, L["Tester l'alerte"], 140)
    testBtn:SetPoint("LEFT", chBtn, "RIGHT", 8, 0)
    testBtn:SetScript("OnClick", function()
        if ns.A and ns.A.Test then ns.A:Test() end
    end)
    chRow.Refresh = function()
        local c = D.db.settings.soundChannel or "SFX"
        local labels = ns.A and ns.A.CHANNEL_LABEL
        chBtn:SetText(labels and labels[c] and L[labels[c]] or c)
    end
    widgets[#widgets + 1] = chRow
    y = y - 40

    Header("RateMe", y); y = y - 24
    local rm = Check("rateme", L["Colonne RateMe (étoiles, tête de mort, clic = Ninja looter)"], y,
        L["Montre la note RateMe de chaque joueur ; un clic sur l'icône le marque ou le retire des Ninja looters."])
    y = y - 24
    local rmNote = Label(panel, "", 10, Kit.C.mut)
    rmNote:SetPoint("TOPLEFT", 56, y)
    -- grisée si RateMe est absent (vérifié à chaque ouverture : RateMe a pu être activé entre-temps)
    local baseRefresh = rm.Refresh
    rm.Refresh = function(self)
        baseRefresh(self)
        local ok = ns.RM and ns.RM.Available and ns.RM:Available()
        if ok then
            self:Enable()
            self.label:SetTextColor(1, 1, 1)
            rmNote:SetText("")
        else
            self:Disable()
            self.label:SetTextColor(0.5, 0.5, 0.5)
            rmNote:SetText(L["RateMe n'est pas installé ou pas activé."])
        end
    end
end

-- appelées par certains clients modernes sur les pages d'options d'addon : réglages appliqués tout de suite
function panel.OnCommit() end
function panel.OnDefault() end
function panel.OnRefresh() end

panel:SetScript("OnShow", function(self)
    if not D.db then return end
    if not self.built then
        self.built = true
        Build()
    end
    for _, w in ipairs(widgets) do w:Refresh() end
end)

panel:SetScript("OnHide", EndPreview)

-- inscription dans les options du jeu (nouveau système, sinon l'ancien)
local category
do
    local ok = false
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        ok = pcall(function()
            category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
            Settings.RegisterAddOnCategory(category)
        end)
    end
    if not ok and InterfaceOptions_AddCategory then
        category = nil
        pcall(InterfaceOptions_AddCategory, panel)
    end
end

-- en combat, le jeu bloque l'ouverture de ses options par un addon : elles s'ouvrent à la fin du combat
local waiter
local function OpenOptions()
    if InCombatLockdown and InCombatLockdown() then
        if not waiter then
            waiter = CreateFrame("Frame")
            waiter:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                ns.OpenOptions()
            end)
        end
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        Print(L["En combat, le jeu bloque les options : elles s'ouvriront à la fin du combat."])
        return
    end
    if category and Settings and Settings.OpenToCategory then
        local id = (category.GetID and category:GetID()) or category.ID
        if pcall(Settings.OpenToCategory, id) then return end
    end
    if InterfaceOptionsFrame_OpenToCategory then
        -- appelé deux fois : bug connu de l'ancien panneau au premier appel
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
        return
    end
    Print(L["Panneau d'options introuvable sur ce client."])
end
ns.OpenOptions = OpenOptions

---------------------------------------------------------------------------
-- Commandes
---------------------------------------------------------------------------
local function Help()
    Print(L["/digs : ouvrir/fermer la fenêtre"])
    Print(L["/digs test : faux jet de dés pour essayer"])
    Print(L["/digs test besoin : essayer l'avertissement « Besoin inutile »"])
    Print(L["/digs alerte : alerte « Besoin suspect » d'essai (toast + son)"])
    Print(L["/digs options : panneau d'options"])
    Print(L["/digs jeu : remettre ou cacher la fenêtre de jet du jeu"])
    Print(L["/digs minimap : afficher ou cacher le bouton de la minimap"])
    Print(L["/digs lang auto|fr|en  -  /digs scale 0.6-1.5  -  /digs opacity 0-100  -  /digs autohide <secondes> (0 = jamais)  -  /digs reset"])
    Print(L["/digs reset : position par défaut de la fenêtre"])
    Print(L["/digs clear : effacer la liste des jets (comme le bouton à côté de la croix)"])
    Print(L["/scam fait la même chose que /digs."])
end

SLASH_DOIGETSCAMMED1 = "/digs"
SLASH_DOIGETSCAMMED2 = "/doigetscammed"
SLASH_DOIGETSCAMMED3 = "/scam"
SlashCmdList.DOIGETSCAMMED = function(msg)
    local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
    if not D.db then return end
    local s = D.db.settings
    if cmd == "" then
        UIcall("Toggle")
    elseif cmd == "test" and (arg == "besoin" or arg == "need") then
        D:StartNeedTest()
    elseif cmd == "test" then
        D:StartTest()
    elseif cmd == "options" or cmd == "option" or cmd == "config" or cmd == "opt" then
        OpenOptions()
    elseif cmd == "alerte" or cmd == "alert" then
        if ns.A and ns.A.Test then ns.A:Test() end
    elseif cmd == "jeu" or cmd == "game" or cmd == "blizzard" then
        s.replace = not s.replace
        Apply("replace")
        if s.replace then
            Print(L["La fenêtre de jet du jeu est cachée (remplacée par celle-ci)."])
        else
            Print(L["La fenêtre de jet du jeu est de retour."])
        end
    elseif cmd == "minimap" or cmd == "mm" then
        s.minimap = not s.minimap
        Apply("minimap")
        Print(s.minimap and L["Bouton de la minimap affiché."] or L["Bouton de la minimap caché (/digs minimap pour le remettre)."])
    elseif cmd == "lang" and (arg == "auto" or arg == "fr" or arg == "en") then
        s.lang = arg
        Print(L["Langue enregistrée : tape /reload pour l'appliquer."])
    elseif cmd == "scale" and tonumber(arg) then
        s.scale = math.min(1.5, math.max(0.6, tonumber(arg)))
        Apply("scale")
    elseif (cmd == "opacity" or cmd == "opacite") and tonumber(arg) then
        s.opacity = math.min(100, math.max(0, math.floor(tonumber(arg) + 0.5)))
        Apply("opacity")
    elseif cmd == "autohide" and tonumber(arg) then
        s.autoHide = math.max(0, math.floor(tonumber(arg)))
        Apply("autoHide")
        Print(L["Fermeture automatique : "] .. (s.autoHide == 0 and L["jamais"] or (s.autoHide .. " s")))
    elseif cmd == "clear" or cmd == "effacer" then
        local removed, kept = 0, 0
        if ns.UI and ns.UI.ClearList then removed, kept = ns.UI:ClearList() end
        Print(string.format(L["Liste effacée : %d jet(s) retiré(s), %d en cours gardé(s)."], removed or 0, kept or 0))
    elseif cmd == "reset" then
        s.point, s.size = nil, nil
        Apply("point")
    else
        Help()
    end
end

function DoIGetScammed_OnCompartmentClick()
    UIcall("Toggle")
end
