-- Do I Get Scammed? : alertes « Besoin suspect » (son + toast) (Codeur 3). Voir SPEC.md, section Alerts.
-- Quand un AUTRE joueur fait Besoin de façon suspecte sur un jet encore ouvert (et que je n'ai pas encore
-- choisi, sauf réglage alertAfterChoice) : toast cliquable, son discret, onglet du jet qui clignote.
local ADDON, ns = ...
local L, D, Kit = ns.L, ns.D, ns.Kit
local A = {}
ns.A = A

local MAX_TOASTS = 2        -- au-delà, la plus ancienne part en fondu (la ligne orange reste dans la liste)
local TOAST_TIME = 6        -- secondes d'affichage
local FADE_TIME = 0.5       -- fondu à la fin
local SHOW_TIME = 0.2       -- fondu à l'arrivée (si les animations sont permises)
local SOUND_GAP = 2         -- au plus un son toutes les 2 s
local TOAST_W, TOAST_H, TOAST_GAP = 320, 40, 4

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
-- Son au début d'un jet : sons du jeu seulement, sur le même canal que l'alerte
---------------------------------------------------------------------------
local ROLL_GAP = 1          -- plusieurs jets d'un coup (boss) : un seul son
-- { nom dans SOUNDKIT (false = aucun), ID de repli }. Choisis parce que Forever ne les joue pas de lui-même
-- (archéologie, armures d'azérite, fief), sauf la cloche des villes de la Horde et l'appel de raid.
-- Pas de UI_BNET_TOAST (ami connecté), TELL_MESSAGE (chuchotement) ni MAP_PING (carte, déjà notre alerte).
local ROLL_KITS = {
    dice    = { "UI_BONUS_LOOT_ROLL_START", 31579 },
    soft    = { "UI_DIG_SITE_COMPLETION_TOAST", 38326 },
    clear   = { "UI_80_AZERITEARMOR_SELECTBUFF", 114993 },
    chime   = { "UI_80_AZERITEARMOR_ROTATIONENDS", 114995 },
    sparkle = { "UI_80_AZERITEARMOR_BUFFAVAILABLE", 116657 },
    bell    = { false, 6675 },
    deep    = { "UI_GARRISON_COMMAND_TABLE_FOLLOWER_LEVEL_UP", 46893 },
    loud    = { "READY_CHECK", 8960 },
}
A.ROLL_SOUNDS = { "dice", "soft", "clear", "chime", "sparkle", "bell", "deep", "loud" }
A.ROLL_SOUND_LABEL = { dice = "Dés", soft = "Doux", clear = "Clair", chime = "Carillon", sparkle = "Étincelle",
    bell = "Cloche", deep = "Grave", loud = "Fort" }
local lastRollSound, tryHandle

-- force = essai depuis les options : pas de délai, et l'essai précédent est coupé
function A:PlayRollSound(force)
    local now = GetTime()
    if not force and lastRollSound and now - lastRollSound < ROLL_GAP then return end
    lastRollSound = now
    if force and tryHandle and StopSound then pcall(StopSound, tryHandle) end
    local kit = ROLL_KITS[D.db.settings.rollSoundKit] or ROLL_KITS.dice
    local id = kit[1] and SOUNDKIT and SOUNDKIT[kit[1]] or kit[2]
    local ok, _, handle = pcall(PlaySound, id, Channel())
    tryHandle = force and ok and D.clean(handle) or nil
end

function A:OnRollStart()
    if D.db and D.db.settings.rollSound then self:PlayRollSound() end
end

---------------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------------
local stones = {}              -- fond de chaque toast créé (A:ApplyOpacity)
local active, pool = {}, {}   -- active[1] = le plus récent (en haut)

local function ClassHex(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return "ffffffff" end
    if c.colorStr then return c.colorStr end
    return string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

-- Les alertes se posent au-dessus de notre fenêtre (là où on regarde déjà), ou au-dessous si la place manque en haut.
-- Fenêtre fermée : en haut de l'écran, jamais au milieu.
local function Layout()
    local win = ns.UI and ns.UI.frame
    if win and not (win:IsShown() and win:GetTop()) then win = nil end
    local below = false
    if win then
        local need = (MAX_TOASTS + 1) * (TOAST_H + TOAST_GAP) + 12
        local free = UIParent:GetHeight() - win:GetTop() * win:GetEffectiveScale() / UIParent:GetEffectiveScale()
        below = free < need
    end
    for i, t in ipairs(active) do
        local off = (i - 1) * (TOAST_H + TOAST_GAP)
        t:ClearAllPoints()
        if not win then
            t:SetPoint("TOP", UIParent, "TOP", 0, -60 - off)
        elseif below then
            t:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 0, -6 - off)
        else
            t:SetPoint("BOTTOMLEFT", win, "TOPLEFT", 0, 12 + off)
        end
    end
end

A.Layout = Layout      -- rappelée par la fenêtre quand elle s'ouvre ou se ferme (UI.lua)

local function Remove(t)
    for i, x in ipairs(active) do
        if x == t then table.remove(active, i) break end
    end
    t:Hide()
    t.roll, t.leaving = nil, nil
    pool[#pool + 1] = t
    Layout()
end

local function OnUpdate(t)
    local now = GetTime()
    if not t.leaving and t:IsMouseOver() then t.expires = math.max(t.expires, now + 1) end   -- pas de disparition sous la souris
    local left = t.expires - now
    if left <= 0 then
        Remove(t)
    elseif left < FADE_TIME then
        t:SetAlpha(left / FADE_TIME)
    elseif Kit.AnimOn() and now - t.born < SHOW_TIME then
        t:SetAlpha((now - t.born) / SHOW_TIME)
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

-- même opacité que la fenêtre, à peine plus : un toast se lit seul sur le décor
local function StoneAlpha(o) return o > 0 and math.min(1, o + 0.05) or 0 end

function A:ApplyOpacity()
    local a = StoneAlpha(Kit.Opacity())
    for _, t in ipairs(stones) do t:SetVertexColor(1, 1, 1, a) end
end

local function NewToast()
    local t = table.remove(pool)
    if t then return t end
    t = CreateFrame("Button", nil, UIParent)
    t:SetSize(TOAST_W, TOAST_H)
    t:SetFrameStrata("DIALOG")
    t:SetClampedToScreen(true)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- même pierre sombre que la fenêtre ; un seul accent : le trait orange de l'alerte
    stones[#stones + 1] = Kit.Surface(t, StoneAlpha(Kit.Opacity()), 1)
    local stripe = t:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT", 3, -3)
    stripe:SetPoint("BOTTOMLEFT", 3, 3)
    stripe:SetWidth(2)
    Kit.Fill(stripe, Kit.C.warn)

    t.icon = Kit.Icon(t, 28)
    t.icon:SetPoint("LEFT", 10, 0)
    t.icon:EnableMouse(false)                  -- le clic va au toast entier

    t.title = Kit.Text(t, 12)
    t.title:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 0)
    t.title:SetPoint("RIGHT", -8, 0)

    t.reason = Kit.Text(t, 10, Kit.C.warn)
    t.reason:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, 1)
    t.reason:SetPoint("RIGHT", -8, 0)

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

-- place pour une alerte de plus : la plus ancienne part en fondu (aussitôt si les animations sont coupées) ;
-- une alerte qui partait déjà s'efface tout de suite, pour ne jamais empiler plus d'un départ
local function MakeRoom()
    for i = #active, 1, -1 do
        if active[i].leaving then Remove(active[i]) end
    end
    while #active > MAX_TOASTS do Remove(active[#active]) end
    local old = #active == MAX_TOASTS and active[#active]
    if not old then return end
    if not Kit.AnimOn() then Remove(old) return end
    old.leaving = true
    old.expires = math.min(old.expires, GetTime() + FADE_TIME)
end

-- data = { name, class, link, icon, reasons = {textes traduits}, roll }
function A:Toast(data)
    MakeRoom()
    local t = NewToast()
    local hex = ClassHex(data.class)
    t.icon:SetItem(data.icon or 134400, data.quality)   -- 134400 = point d'interrogation
    t.title:SetText(L["%s a choisi Besoin sur %s"]:format("|c" .. hex .. (data.name or "?") .. "|r",
        data.link or "?"))
    t.reasons = data.reasons
    t.reason:SetText(table.concat(data.reasons or {}, "  -  "))
    t.roll = data.roll
    t.expires = GetTime() + TOAST_TIME
    t.born = GetTime()
    t:SetAlpha(Kit.AnimOn() and 0 or 1)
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
            link = roll.link or roll.name, icon = roll.icon, quality = roll.quality,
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
        D:On("ROLL_START", function() A:OnRollStart() end)
        A.subscribed = true
    end
end)
