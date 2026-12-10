-- Do I Get Scammed? : alertes « Besoin suspect » (son + toast) (Codeur 3). Voir SPEC.md, section Alerts.
-- Quand un AUTRE joueur fait Besoin de façon suspecte sur un jet encore ouvert (et que je n'ai pas encore
-- choisi, sauf réglage alertAfterChoice) : toast cliquable, son discret, onglet du jet qui clignote.
local ADDON, ns = ...
local L, D = ns.L, ns.D
local A = {}
ns.A = A

local MAX_TOASTS = 3
local TOAST_TIME = 6        -- secondes d'affichage
local FADE_TIME = 0.5       -- fondu à la fin
local SOUND_GAP = 2         -- au plus un son toutes les 2 s
local TOAST_W, TOAST_H, TOAST_GAP = 340, 46, 4

-- canaux acceptés par PlaySound -> libellé français (clé de ns.L) ; aussi utilisé par Options.lua
local CHANNELS = { Master = "Général", SFX = "Effets sonores", Music = "Musique", Ambience = "Ambiance",
    Dialog = "Dialogues" }
A.CHANNEL_LABEL = CHANNELS

---------------------------------------------------------------------------
-- Son (aucune CVar touchée : le canal est seulement passé à PlaySound)
---------------------------------------------------------------------------
local lastSound = 0

local function Channel()
    local c = D.db and D.db.settings.soundChannel
    return CHANNELS[c] and c or "SFX"
end

function A:PlaySound(force)
    local now = GetTime()
    if not force and now - lastSound < SOUND_GAP then return end
    lastSound = now
    local kit = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175
    pcall(PlaySound, kit, Channel())
end

---------------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------------
local active, pool = {}, {}   -- active[1] = le plus récent (en haut)

local function ClassHex(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return "ffffffff" end
    if c.colorStr then return c.colorStr end
    return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

local function Layout()
    for i, t in ipairs(active) do
        t:ClearAllPoints()
        t:SetPoint("TOP", UIParent, "TOP", 0, -140 - (i - 1) * (TOAST_H + TOAST_GAP))
    end
end

local function Remove(t)
    for i, x in ipairs(active) do
        if x == t then table.remove(active, i) break end
    end
    t:Hide()
    t.roll = nil
    pool[#pool + 1] = t
    Layout()
end

local function OnUpdate(t)
    local now = GetTime()
    if t:IsMouseOver() then t.expires = math.max(t.expires, now + 1) end   -- pas de disparition sous la souris
    local left = t.expires - now
    if left <= 0 then
        Remove(t)
    elseif left < FADE_TIME then
        t:SetAlpha(left / FADE_TIME)
    else
        t:SetAlpha(1)
    end
end

local function OnClick(t, button)
    local roll = t.roll
    Remove(t)
    if button ~= "LeftButton" or not roll then return end
    if D.HasRoll and not D:HasRoll(roll) then return end   -- jet déjà sorti de l'historique
    if ns.UI and ns.UI.Select then ns.UI:Select(roll) end
end

local function NewToast()
    local t = table.remove(pool)
    if t then return t end
    t = CreateFrame("Button", nil, UIParent)
    t:SetSize(TOAST_W, TOAST_H)
    t:SetFrameStrata("DIALOG")
    t:SetClampedToScreen(true)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local bg = t:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.03, 0.04, 0.72)   -- v1.1.7 : fond de MiniMeter

    t.stripe = t:CreateTexture(nil, "BORDER")
    t.stripe:SetPoint("TOPLEFT")
    t.stripe:SetPoint("BOTTOMLEFT")
    t.stripe:SetWidth(4)

    local hl = t:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)

    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(36, 36)
    t.icon:SetPoint("LEFT", 9, 0)
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- rognage de la bordure, comme dans la fenêtre

    t.title = t:CreateFontString(nil, "OVERLAY", "DoIGetScammedFontLarge")
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, -2)
    t.title:SetPoint("RIGHT", -8, 0)
    t.title:SetJustifyH("LEFT")
    t.title:SetWordWrap(false)

    t.reason = t:CreateFontString(nil, "OVERLAY", "DoIGetScammedFont")
    t.reason:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, 2)
    t.reason:SetPoint("RIGHT", -8, 0)
    t.reason:SetJustifyH("LEFT")
    t.reason:SetWordWrap(false)
    t.reason:SetTextColor(1, 0.55, 0.1)

    t:SetScript("OnUpdate", OnUpdate)
    t:SetScript("OnClick", OnClick)
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(self.title:GetText() or "", 1, 1, 1, true)
        for _, r in ipairs(self.reasons or {}) do GameTooltip:AddLine(r, 1, 0.55, 0.1, true) end
        GameTooltip:AddLine(L["Clic : voir le jet  -  clic droit : fermer"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return t
end

-- data = { name, class, link, icon, reasons = {textes traduits}, roll }
function A:Toast(data)
    while #active >= MAX_TOASTS do Remove(active[#active]) end
    local t = NewToast()
    local hex = ClassHex(data.class)
    t.stripe:SetColorTexture(tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255,
        tonumber(hex:sub(7, 8), 16) / 255, 1)
    t.icon:SetTexture(data.icon or 134400)   -- 134400 = point d'interrogation
    t.title:SetText(L["%s a choisi Besoin sur %s"]:format("|c" .. hex .. (data.name or "?") .. "|r",
        data.link or "?"))
    t.reasons = data.reasons
    t.reason:SetText(table.concat(data.reasons or {}, "  -  "))
    t.roll = data.roll
    t.expires = GetTime() + TOAST_TIME
    t:SetAlpha(1)
    table.insert(active, 1, t)
    Layout()
    t:Show()
end

---------------------------------------------------------------------------
-- Événement "CHOICE" (Core.lua)
---------------------------------------------------------------------------
local function Translate(keys)
    local out = {}
    for i, k in ipairs(keys) do out[i] = L[k] end
    return out
end

function A:OnChoice(roll, p)
    if type(roll) ~= "table" or type(p) ~= "table" or not D.db then return end
    if p.choice ~= D.NEED or not p.name or p.name == D.me or roll.done then return end
    local s = D.db.settings
    if roll.myChoice ~= nil and not s.alertAfterChoice then return end
    if not D.SuspectReasons then return end
    local keys = D:SuspectReasons(roll, p)
    if type(keys) ~= "table" or #keys == 0 then return end

    if s.alertToast then
        self:Toast({
            name = p.name, class = p.class, roll = roll,
            link = roll.link or roll.name, icon = roll.icon,
            reasons = Translate(keys),
        })
    end
    if s.alertSound then self:PlaySound() end
    if ns.UI and ns.UI.Flash then ns.UI:Flash(roll) end
end

-- toast + son d'essai, quels que soient les réglages (bouton « tester l'alerte », /digs alerte)
function A:Test()
    local G = ns.G
    local name, link, icon
    if G and G.GetItemInfo then
        name, link = G.GetItemInfo(2589)   -- Étoffe de lin
        name, link = D.clean(name), D.clean(link)
    end
    if G and G.GetItemInfoInstant then icon = D.clean(select(5, G.GetItemInfoInstant(2589))) end
    self:Toast({
        name = L["Exemple"], class = "ROGUE", roll = nil,
        link = link or ("[" .. (name or L["Étoffe de lin"]) .. "]"), icon = icon,
        reasons = { L["Besoin sur un composant ou matériau d'artisanat"], L["(alerte d'essai)"] },
    })
    self:PlaySound(true)
    D.Print(L["Alerte d'essai jouée sur le canal : "] .. L[CHANNELS[Channel()]])
end

---------------------------------------------------------------------------
-- Abonnement au chargement de la session (pas au chargement du fichier)
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if A.subscribed then return end
    if D.On then
        D:On("CHOICE", function(roll, p) A:OnChoice(roll, p) end)
        A.subscribed = true
    end
end)
