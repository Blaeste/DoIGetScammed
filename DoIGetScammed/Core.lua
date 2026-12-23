-- Do I Get Scammed? : coeur. Jets de dés, choix des autres (chat de butin), fenêtre du jeu, test, commandes.
local ADDON, ns = ...
local L = ns.L
local D = {}
ns.D = D
_G.DoIGetScammed = D

D.PASS, D.NEED, D.GREED, D.DE = 0, 1, 2, 3
D.MAX_HISTORY = 10
-- textes français (clés de ns.L), traduits à l'affichage
D.CHOICE_LABEL = { [0] = "Passer", [1] = "Besoin", [2] = "Cupidité", [3] = "Désenchantement" }

-- réglages (figés par SPEC.md v1.1) ; point = position de la fenêtre (nil = à gauche de l'écran)
local DEFAULTS = {
    replace = true, lang = "auto", autoHide = 15, scale = 1,
    opacity = 50,                                       -- opacité du fond, en % (textes, icônes et bords restent opaques)
    alertToast = true, alertSound = true, alertAfterChoice = false, soundChannel = "SFX",
    rollSound = true, rollSoundKit = "dice",             -- son au début d'un jet (Alerts.lua)
    warnNeed = true,                                    -- Besoin sur un objet inutilisable par ma classe : 2e clic demandé
    rateme = true, minimap = true, animations = true,   -- minimapAngle = position du bouton (nil = 220°)
}
D.DEFAULTS = DEFAULTS

local function isSecret(v) return issecretvalue and issecretvalue(v) or false end
local function clean(v) if v == nil or isSecret(v) then return nil end return v end
D.clean = clean

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffff9933DoIGetScammed|r: " .. msg) end
D.Print = Print

D.rolls, D.byID, D.released = {}, {}, {}

---------------------------------------------------------------------------
-- Événements internes entre modules (SPEC v1.1)
-- D:On("CHOICE", function(roll, p) ... end) : le rappel reçoit les arguments de Fire, SANS le nom de l'événement.
---------------------------------------------------------------------------
D.handlers = {}

function D:On(event, fn)
    if type(event) ~= "string" or type(fn) ~= "function" then return end
    local list = self.handlers[event]
    if not list then
        list = {}
        self.handlers[event] = list
    end
    list[#list + 1] = fn
end

-- chaque rappel dans un pcall : un module qui plante ne casse ni les autres ni le jet ; un seul message par session
function D:Fire(event, ...)
    local list = self.handlers[event]
    if not list then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok and not self.fireErrorShown then
            self.fireErrorShown = true
            Print(string.format(L["Erreur dans un module (%s) : "], event) .. tostring(err))
        end
    end
end

-- donne un choix à un joueur ; CHOICE n'est déclenché qu'une fois par joueur et par jet
function D:SetChoice(roll, p, choice)
    if not p or choice == nil then return end
    p.choice = choice
    if not p.choiceFired then
        p.choiceFired = true
        self:Fire("CHOICE", roll, p)
    end
end

---------------------------------------------------------------------------
-- Noms et groupe
---------------------------------------------------------------------------
-- Forever : pas de royaume (GetRealmName() vide) et des noms en deux parties « Prénom Nom ».
-- UnitName(unit) y renvoie « Prénom », « Nom » (le nom de famille à la place du royaume).
local function FamilyNames()
    local realm = GetRealmName and clean(GetRealmName())
    return type(realm) ~= "string" or realm == ""
end
D.FamilyNames = FamilyNames

-- forme unique d'un nom de joueur, clé de toutes nos tables :
--   Forever : "Prénom Nom" (depuis "Prénom", "Nom" de UnitName, "Prénom Nom", "Prénom-Nom", un lien |Hplayer:...)
--   serveur à royaumes : "Nom" ("Nom-Royaume" et "Nom", "Royaume" perdent le royaume, comme avant)
function D.Short(name, second)
    name = clean(name)
    if type(name) ~= "string" or name == "" then return nil end
    local linked = name:match("|Hplayer:([^:|]+)")
    if linked then name = linked end
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%[%]]", "")
    local family = FamilyNames()
    local first, rest = name:match("^([^%-]+)%-(.+)$")
    if first then name = family and (first .. " " .. rest) or first end
    second = clean(second)
    if family and type(second) == "string" and not name:find(" ", 1, true) then
        second = strtrim(second)
        if second ~= "" then name = name .. " " .. second end
    end
    name = strtrim((name:gsub("%s+", " ")))
    if name == "" then return nil end
    return name
end

-- "Prénom Nom" -> "Prénom" (nil s'il n'y a qu'une partie)
function D.FirstName(name)
    return type(name) == "string" and name:match("^(%S+) ") or nil
end

-- { {name, class, guid, unit}, ... } : moi + groupe ou raid
function D:Roster()
    local list = {}
    local function add(unit)
        if not UnitExists(unit) then return end
        local name = D.Short(UnitName(unit))   -- les deux valeurs de UnitName : prénom et nom de famille
        if not name then return end
        local _, class = UnitClass(unit)
        list[#list + 1] = { name = name, class = clean(class), guid = clean(UnitGUID(unit)), unit = unit }
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        add("player")
        for i = 1, GetNumSubgroupMembers() do add("party" .. i) end
    end
    return list
end

function D:UnitFor(name)
    for _, p in ipairs(self:Roster()) do
        if p.name == name then return p.unit, p end
    end
end

---------------------------------------------------------------------------
-- Jets
---------------------------------------------------------------------------
-- rafraîchissement groupé de la fenêtre
function D:Changed()
    if self.changeQueued then return end
    self.changeQueued = true
    C_Timer.After(0.05, function()
        self.changeQueued = nil
        if ns.UI then ns.UI:Refresh() end
    end)
end

function D:AddPlayer(roll, name, class, guid)
    local p = roll.players[name]
    if not p then
        if not class then
            local _, r = self:UnitFor(name)
            class = r and r.class
            guid = guid or (r and r.guid)
        end
        p = { name = name, class = class, guid = guid }
        roll.players[name] = p
        roll.order[#roll.order + 1] = name
    elseif class and not p.class then
        p.class = class
    end
    return p
end

-- emplacements + joueurs présents au début du jet
function D:InitRoll(roll)
    roll.slots, roll.equipLoc = ns.G.ItemSlots(roll.link)
    roll.players, roll.order = {}, {}
    for _, r in ipairs(self:Roster()) do self:AddPlayer(roll, r.name, r.class, r.guid) end
end

function D:AddRoll(roll)
    self.rolls[#self.rolls + 1] = roll
    self.byID[roll.id] = roll
    -- historique : on retire les plus vieux jets terminés
    while #self.rolls > self.MAX_HISTORY do
        local idx
        for i, r in ipairs(self.rolls) do
            if r.done then idx = i break end
        end
        if not idx then break end
        local old = table.remove(self.rolls, idx)
        self.byID[old.id] = nil
    end
    if ns.G then ns.G:OnRollStart(roll) end
    local ok, err = pcall(ns.UI.OnRollStart, ns.UI, roll)
    if not ok then
        -- notre fenêtre a planté : on rend la main à celle du jeu pour ne pas bloquer le jet.
        -- Différé : le START_LOOT_ROLL du jeu peut passer après le nôtre et ouvrir son cadre lui-même.
        Print(L["Erreur de la fenêtre, retour à celle du jeu : "] .. tostring(err))
        C_Timer.After(0, function() self:ReleaseBlizzard() end)
    elseif not roll.test then
        self:HideBlizzardFor(roll.id)
    end
    self:Fire("ROLL_START", roll)
end

function D:HasRoll(roll) return roll and self.byID[roll.id] == roll end

-- premier jet ouvert sur lequel je n'ai pas encore choisi
function D:NextPendingRoll()
    for _, r in ipairs(self.rolls) do
        if not r.done and r.myChoice == nil then return r end
    end
end

-- vide la liste de la fenêtre (bouton de la fenêtre, /digs clear) : retire tous les jets TERMINÉS.
-- Les jets encore en cours sont gardés (choix possible, fenêtre du jeu toujours cachée pour eux).
-- Renvoie le nombre de jets retirés et le nombre de jets gardés.
function D:ClearRolls()
    local kept, removed = {}, 0
    for _, r in ipairs(self.rolls) do
        if r.done then
            self.byID[r.id] = nil
            self.released[r.id] = nil
            removed = removed + 1
        else
            kept[#kept + 1] = r
        end
    end
    self.rolls = kept
    if ns.G and not next(kept) then ns.G.fake = nil end   -- faux joueurs de /digs test
    self:Changed()
    return removed, #kept
end

function D:AnyOpen()
    for _, r in ipairs(self.rolls) do
        if not r.done then return true end
    end
    return false
end

function D:OnStartRoll(id, rollTime)
    id = clean(id)
    if not id or self.byID[id] then return end
    local texture, name, count, quality, bop, canNeed, canGreed, canDE, rNeed, rGreed, rDE = GetLootRollItemInfo(id)
    local link = clean(GetLootRollItemLink(id))
    rollTime = clean(rollTime) or clean(GetLootRollTimeLeft(id)) or 60000
    -- infos illisibles (secrètes ou pas encore connues) : on ne grise rien (le serveur refusera un choix impossible)
    -- et on laisse aussi la fenêtre du jeu, qui, elle, connaît les vrais droits
    local function canFlag(v)
        if v == nil or isSecret(v) then return nil end
        return v and true or false
    end
    local cN, cG, cD = canFlag(canNeed), canFlag(canGreed), canFlag(canDE)
    if cN == nil or cG == nil or cD == nil or clean(name) == nil then
        self.released[id] = true
    end
    local roll = {
        id = id, link = link, itemID = link and tonumber(link:match("|Hitem:(%d+)")),
        icon = clean(texture) or 134400, name = clean(name) or "?", count = clean(count) or 1,
        quality = clean(quality) or 1, bop = clean(bop) and true or false,
        can = { [1] = cN ~= false, [2] = cG ~= false, [3] = cD ~= false, [0] = true },
        reasons = { [1] = clean(rNeed), [2] = clean(rGreed), [3] = clean(rDE) },
        rollTime = rollTime, startTime = GetTime(),
    }
    self:InitRoll(roll)
    self:AddRoll(roll)
end

function D:OnCancelRoll(id)
    local roll = self.byID[clean(id) or false]
    if not roll or roll.done then return end
    roll.done, roll.endTime, roll.confirming = true, GetTime(), nil
    self:Changed()
    if ns.UI then ns.UI:CheckAutoHide() end
    self:Fire("ROLL_END", roll)
end

function D:TimeLeft(roll)
    if roll.done then return 0 end
    if roll.test then return math.max(0, (roll.endAt - GetTime()) * 1000) end
    return clean(GetLootRollTimeLeft(roll.id)) or 0
end

-- Besoin sur un objet que MA classe ne peut pas utiliser (réglage warnNeed) : la fenêtre prévient
function D:UselessNeed(roll)
    if not roll or not self.db.settings.warnNeed or not roll.can[self.NEED] then return false end
    local _, class = UnitClass("player")
    local ok, usable = pcall(ns.G.CanIUse, clean(class), roll)
    return ok and usable == false
end

-- premier clic sur Besoin fait, on attend le second (ASK_TIME secondes)
local ASK_TIME, ASK_GAP = 6, 0.4
function D:AskingNeed(roll)
    return roll.needAsk ~= nil and GetTime() - roll.needAsk < ASK_TIME
end

-- true = le jet peut partir. Pas de fenêtre de confirmation du jeu : rien à protéger en combat.
function D:ConfirmNeed(roll)
    if not self:UselessNeed(roll) then return true end
    if self:AskingNeed(roll) then
        return GetTime() - roll.needAsk >= ASK_GAP      -- double-clic nerveux : pas une confirmation
    end
    roll.needAsk = GetTime()
    C_Timer.After(ASK_TIME + 0.1, function() self:Changed() end)   -- la question s'efface
    self:Changed()
    return false
end

-- mon clic sur un bouton
function D:Roll(roll, choice)
    if not roll or roll.done or roll.myChoice ~= nil or not roll.can[choice] then return end
    if choice == self.NEED and not self:ConfirmNeed(roll) then return end
    roll.needAsk = nil
    roll.myChoice = choice
    if not roll.test then
        RollOnLoot(roll.id, choice)   -- objet lié : CONFIRM_LOOT_ROLL arrive ensuite (voir plus bas)
    end
    self:SetChoice(roll, self:AddPlayer(roll, self.me), choice)
    if ns.UI then ns.UI:AfterMyRoll(roll) end
    self:Changed()
end

---------------------------------------------------------------------------
-- Objet lié quand ramassé : confirmation
---------------------------------------------------------------------------
StaticPopupDialogs["DIGS_CONFIRM_ROLL"] = {
    text = LOOT_NO_DROP or "%s",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) if data then ConfirmLootRoll(data.id, data.choice) end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function D:OnConfirmRoll(id, choice)
    local roll = self.byID[clean(id) or false]
    if not roll then return end
    roll.confirming, roll.confirmAt = clean(choice) or roll.myChoice, GetTime()
    self:Changed()
    -- normalement le jeu affiche sa propre confirmation ; sinon on affiche la nôtre
    C_Timer.After(0.4, function()
        if roll.confirming and not StaticPopup_Visible("CONFIRM_LOOT_ROLL") then
            local r, g, b = 1, 1, 1
            if ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[roll.quality] then
                local c = ITEM_QUALITY_COLORS[roll.quality]
                r, g, b = c.r, c.g, c.b
            end
            local text = string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, roll.name)
            self.asking = roll
            StaticPopup_Show("DIGS_CONFIRM_ROLL", text, nil, { id = roll.id, choice = roll.confirming })
        end
    end)
end

-- confirmation annulée (plus aucune fenêtre de confirmation) -> le choix n'a pas été fait
function D:CheckConfirms()
    -- jet terminé ou déjà confirmé ailleurs : notre question ne sert plus, on ne la laisse pas à l'écran
    if self.asking and not self.asking.confirming then
        self.asking = nil
        StaticPopup_Hide("DIGS_CONFIRM_ROLL")
    end
    for _, r in ipairs(self.rolls) do
        if r.confirming and GetTime() - (r.confirmAt or 0) > 0.8
            and not StaticPopup_Visible("CONFIRM_LOOT_ROLL") and not StaticPopup_Visible("DIGS_CONFIRM_ROLL") then
            r.confirming, r.myChoice = nil, nil
            -- choix annulé : un nouveau choix plus tard redéclenchera CHOICE
            if r.players[self.me] then r.players[self.me].choice, r.players[self.me].choiceFired = nil, nil end
            self:Changed()
        end
    end
end

-- choix fait dans la fenêtre du jeu (jet « rendu ») : on connaît l'id exact, mieux que de deviner par le chat
if RollOnLoot then
    hooksecurefunc("RollOnLoot", function(id, choice)
        local roll = D.byID[clean(id) or false]
        choice = clean(choice)
        if roll and not roll.done and roll.myChoice == nil and choice ~= nil and D.me then
            roll.myChoice = choice
            D:SetChoice(roll, D:AddPlayer(roll, D.me), choice)
            D:Changed()
        end
    end)
end

if ConfirmLootRoll then
    hooksecurefunc("ConfirmLootRoll", function(id, choice)
        local roll = D.byID[clean(id) or false]
        if roll then
            roll.confirming = nil
            roll.myChoice = clean(choice) or roll.myChoice
            -- confirmation passée par la fenêtre du jeu (jet « rendu ») : mon choix n'était peut-être pas encore noté
            if roll.myChoice ~= nil and D.me then
                D:SetChoice(roll, D:AddPlayer(roll, D.me), roll.myChoice)
            end
            D:Changed()
        end
    end)
end

---------------------------------------------------------------------------
-- Fenêtre du jeu (GroupLootFrame1..4) : cachée, ou rendue
---------------------------------------------------------------------------
-- on ne cache QUE les jets que notre fenêtre affiche (jet inconnu, id secret : la fenêtre du jeu reste)
function D:ShouldHideBlizzard(id)
    id = clean(id)
    return self.db and self.db.settings.replace and id ~= nil and self.byID[id] ~= nil and not self.released[id]
        and not self.byID[id].test
end

-- cadre du jeu qui porte ce jet (nil si aucun)
local function BlizzardFrameFor(id)
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local fr = _G["GroupLootFrame" .. i]
        if fr and clean(fr.rollID) == id then return fr end
    end
end

-- On ne fait JAMAIS :Hide() sur un cadre du jeu : il est rangé dans le conteneur géré du bas de l'écran
-- (GroupLootContainer). Le cacher depuis un addon relance la mise en page en code « contaminé » (taint) :
-- barre d'incantation qui apparaît, caméra au clic droit qui ne répond plus.
-- À la place : invisible (alpha 0) et transparent à la souris. Aucun changement de mise en page.
local function SetMouse(fr, on)
    if fr.EnableMouse then fr:EnableMouse(on) end
    for _, c in ipairs({ fr:GetChildren() }) do SetMouse(c, on) end
end

local function Mute(fr)
    if fr.digsMuted then return end
    fr.digsMuted = true
    fr:SetAlpha(0)
    SetMouse(fr, false)
end

local function Unmute(fr)
    if not fr.digsMuted then return end
    fr.digsMuted = nil
    fr:SetAlpha(1)
    SetMouse(fr, true)
end

-- applique l'état voulu au cadre du jeu (rendu muet si notre fenêtre affiche son jet, sinon normal)
local function Sync(fr)
    if D:ShouldHideBlizzard(fr.rollID) then Mute(fr) else Unmute(fr) end
end

-- la fenêtre du jeu a pu s'ouvrir avant que notre START_LOOT_ROLL n'enregistre le jet : on la rend muette après coup
function D:HideBlizzardFor(id)
    local fr = BlizzardFrameFor(id)
    if fr and fr:IsShown() then Sync(fr) end
end

-- jets déjà en cours à l'entrée en jeu (/reload, reconnexion) : START_LOOT_ROLL ne repartira pas
function D:ResumeActiveRolls()
    if not GetActiveLootRollIDs or not self.me then return end
    local ok, ids = pcall(GetActiveLootRollIDs)
    if not ok or type(ids) ~= "table" then return end
    for _, id in ipairs(ids) do
        id = clean(id)
        if id and not self.byID[id] then self:OnStartRoll(id, GetLootRollTimeLeft(id)) end
    end
end

function D:HookBlizzard()
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local fr = _G["GroupLootFrame" .. i]
        if fr then
            -- différé d'une image : rollID est posé pendant l'ouverture du cadre
            fr:HookScript("OnShow", function(s)
                Sync(s)
                C_Timer.After(0, function() if s:IsShown() then Sync(s) end end)
            end)
            -- cadre recyclé pour un autre jet : il repart visible
            fr:HookScript("OnHide", function(s) Unmute(s) end)
        end
    end
end

-- réaffiche la fenêtre du jeu pour les jets encore ouverts où je n'ai pas choisi
function D:ReleaseBlizzard()
    for _, r in ipairs(self.rolls) do
        if not r.test and not r.done and r.myChoice == nil and not self.released[r.id] then
            self.released[r.id] = true
            local fr = BlizzardFrameFor(r.id)
            if fr then
                -- un cadre du jeu porte déjà ce jet : le réafficher suffit (pas de 2e cadre)
                Unmute(fr)
                if not fr:IsShown() then fr:Show() end
            else
                local shown = false
                if GroupLootFrame_OpenNewFrame then
                    shown = pcall(GroupLootFrame_OpenNewFrame, r.id, self:TimeLeft(r))
                end
                if not shown then
                    fr = BlizzardFrameFor(r.id)
                    if fr then fr:Show() end
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Chat de butin : choix, dés, gagnant des autres
---------------------------------------------------------------------------
-- format Blizzard -> motif Lua ancré + type de chaque capture ("s" ou "d"), dans l'ordre du texte
local MAGIC = "[%%%(%)%.%+%-%*%?%[%]%^%$]"   -- caractères spéciaux des motifs, % compris
local function BuildPattern(fmt)
    local out, types, i = {}, {}, 1
    while i <= #fmt do
        local s, e, _, typ = fmt:find("^%%(%d*)%$?([sd])", i)
        if s then
            types[#types + 1] = typ
            out[#out + 1] = typ == "d" and "(%-?%d+)" or "(.-)"
            i = e + 1
        elseif fmt:sub(i, i + 1) == "%%" then
            out[#out + 1] = "%%"
            i = i + 2
        else
            local c = fmt:sub(i, i)
            out[#out + 1] = c:find(MAGIC) and ("%" .. c) or c
            i = i + 1
        end
    end
    return "^" .. table.concat(out) .. "$", types
end

local SPECS = {
    { "LOOT_ROLL_NEED", "choice", 1 }, { "LOOT_ROLL_GREED", "choice", 2 },
    { "LOOT_ROLL_DISENCHANT", "choice", 3 }, { "LOOT_ROLL_PASSED", "choice", 0 },
    { "LOOT_ROLL_PASSED_AUTO", "choice", 0 }, { "LOOT_ROLL_PASSED_AUTO_FEMALE", "choice", 0 },
    { "LOOT_ROLL_NEED_SELF", "choice", 1 }, { "LOOT_ROLL_GREED_SELF", "choice", 2 },
    { "LOOT_ROLL_DISENCHANT_SELF", "choice", 3 }, { "LOOT_ROLL_PASSED_SELF", "choice", 0 },
    { "LOOT_ROLL_PASSED_SELF_AUTO", "choice", 0 },
    { "LOOT_ROLL_ROLLED_NEED", "rolled", 1 }, { "LOOT_ROLL_ROLLED_GREED", "rolled", 2 },
    { "LOOT_ROLL_ROLLED_DE", "rolled", 3 },
    { "LOOT_ROLL_WON", "won" }, { "LOOT_ROLL_YOU_WON", "won" },
    { "LOOT_ROLL_ALL_PASSED", "allpassed" },
}
local PATTERNS = {}

function D:BuildPatterns()
    wipe(PATTERNS)
    for _, s in ipairs(SPECS) do
        local fmt = _G[s[1]]
        if type(fmt) == "string" and fmt ~= "" then
            local pat, types = BuildPattern(fmt)
            PATTERNS[#PATTERNS + 1] = { pat = pat, types = types, kind = s[2], choice = s[3], len = #fmt }
        end
    end
    -- le plus long d'abord : « X a passé automatiquement... » avant « X a passé... », « Vous avez gagné » avant « X a gagné »
    table.sort(PATTERNS, function(a, b) return a.len > b.len end)
end

-- premier jet du même objet (ouvert ou fini depuis < 2 min) qui accepte l'info
function D:FindRoll(itemID, accept)
    local now = GetTime()
    for _, r in ipairs(self.rolls) do
        if not r.test and r.itemID == itemID and (not r.done or now - (r.endTime or 0) < 120) and accept(r) then
            return r
        end
    end
end

function D:OnLootChat(msg)
    msg = clean(msg)
    if type(msg) ~= "string" or not msg:find("|Hitem:", 1, true) or #self.rolls == 0 then return end
    for _, pt in ipairs(PATTERNS) do
        local caps = { msg:match(pt.pat) }
        if caps[1] then
            local item, num, who
            for i, v in ipairs(caps) do
                if pt.types[i] == "d" then
                    num = tonumber(v)                    -- le dernier %d = le dé
                elseif v:find("|Hitem:", 1, true) then
                    item = item or v
                elseif not who then
                    who = v
                end
            end
            local itemID = item and tonumber(item:match("|Hitem:(%d+)"))
            if not itemID then return end
            who = who and D.Short(who) or self.me
            self:ApplyChat(pt, itemID, who, num)
            return
        end
    end
end

function D:ApplyChat(pt, itemID, who, num)
    local roll
    if pt.kind == "choice" and who == self.me then
        -- ma propre ligne : d'abord le jet où j'ai DÉJÀ fait ce choix et dont la ligne n'est pas encore venue
        -- (deux objets identiques : ne jamais marquer l'autre jet à ma place)
        roll = self:FindRoll(itemID, function(r) return r.myChoice == pt.choice and not r.selfChatSeen end)
        if not roll then
            -- choix fait hors de notre fenêtre (fenêtre du jeu, passer auto) : premier jet sans choix de ma part
            roll = self:FindRoll(itemID, function(r) return r.myChoice == nil and not r.selfChatSeen end)
            if not roll then return end
            roll.myChoice = pt.choice
        end
        roll.selfChatSeen, roll.confirming = true, nil
        self:SetChoice(roll, self:AddPlayer(roll, who), pt.choice)
    elseif pt.kind == "choice" then
        roll = self:FindRoll(itemID, function(r) local p = r.players[who]; return not p or p.choice == nil end)
        if not roll then return end
        self:SetChoice(roll, self:AddPlayer(roll, who), pt.choice)
    elseif pt.kind == "rolled" then
        roll = self:FindRoll(itemID, function(r)
            local p = r.players[who]
            -- mon dé : pas sur un jet identique où j'ai fait un autre choix
            if who == self.me and r.myChoice ~= nil and r.myChoice ~= pt.choice then return false end
            return not p or p.roll == nil
        end)
        if not roll then return end
        local p = self:AddPlayer(roll, who)
        p.roll = num
        if p.choice == nil then self:SetChoice(roll, p, pt.choice) end   -- ligne « a choisi » manquée
        self:Fire("ROLL_RESULT", roll, p)
    elseif pt.kind == "won" then
        roll = self:FindRoll(itemID, function(r) return not r.winner end)
        if not roll then return end
        roll.winner = who
        local p = self:AddPlayer(roll, who)
        p.winner = true
        self:Fire("WINNER", roll, p)
    elseif pt.kind == "allpassed" then
        roll = self:FindRoll(itemID, function(r) return not r.winner and not r.allPassed end)
        if not roll then return end
        roll.allPassed = true
    end
    self:Changed()
end

---------------------------------------------------------------------------
-- Mode test : faux jet de 20 s avec 4 faux joueurs
---------------------------------------------------------------------------
local TEST_PLAYERS = {
    { "Gromash", "WARRIOR", -6 }, { "Ilyana", "MAGE", 4 }, { "Nyx", "ROGUE", false }, { "Thalia", "PRIEST", -2 },
}

local TEST_MAT_ID = 2589   -- Étoffe de lin : 2e objet de test, pour l'alerte « Besoin sur un matériau »

-- faux jet de 20 s sur un lien donné (rien n'est envoyé au serveur)
local function NewTestRoll(id, link, fallbackName)
    local name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(link)
    return {
        id = id, test = true, link = link, itemID = tonumber(link:match("|Hitem:(%d+)")),
        icon = icon or select(5, GetItemInfoInstant(link)) or 134400, name = name or fallbackName or "?", count = 1,
        quality = quality or 1, bop = true,
        can = { [1] = true, [2] = true, [3] = true, [0] = true }, reasons = {},
        rollTime = 20000, startTime = GetTime(), endAt = GetTime() + 20,
    }
end

function D:StartTest()
    self.testN = (self.testN or 0) + 1
    local n = self.testN
    local G = ns.G

    -- objet 1 : une de mes pièces d'équipement
    local link
    for _, s in ipairs({ 5, 1, 3, 7, 10, 16 }) do
        link = GetInventoryItemLink("player", s)
        if link then break end
    end
    link = link or "|cffffffff|Hitem:25::::::::1:::::|h[Worn Shortsword]|h|r"
    local roll = NewTestRoll("test" .. n, link)

    -- objet 2 : un matériau d'artisanat (lien construit s'il n'est pas en cache)
    local matLink = select(2, GetItemInfo(TEST_MAT_ID))
    if not matLink then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, TEST_MAT_ID) end
        matLink = "|cffffffff|Hitem:" .. TEST_MAT_ID .. "::::::::1:::::|h[" .. L["Étoffe de lin"] .. "]|h|r"
    end
    local mat = NewTestRoll("test" .. n .. "mat", matLink, L["Étoffe de lin"])

    self:InitRoll(roll)
    self:InitRoll(mat)
    G.fake = G.fake or {}
    for _, t in ipairs(TEST_PLAYERS) do
        local pn, class, delta = t[1], t[2], t[3]
        self:AddPlayer(roll, pn, class)
        self:AddPlayer(mat, pn, class)
        local fake = {}
        if delta then    -- même objet que le mien, niveau décalé ; false = équipement inconnu
            for _, s in ipairs(roll.slots or {}) do
                local my = G:GetEquipped(self.me, s)
                if my and my.id ~= 0 then
                    fake[s] = { id = my.id, link = my.link, ilvl = math.max(1, (my.ilvl or 50) + delta) }
                else
                    fake[s] = { id = 0 }
                end
            end
        end
        G.fake[pn] = fake
    end
    -- les deux s'ouvrent ensemble
    self:AddRoll(roll)
    self:AddRoll(mat)

    local function choose(r, pn, c)
        if not self:HasRoll(r) or r.done then return end
        local p = r.players[pn]
        if p then self:SetChoice(r, p, c); self:Changed() end
    end
    C_Timer.After(2, function() choose(roll, "Gromash", D.NEED) end)
    C_Timer.After(3.5, function() choose(roll, "Ilyana", D.GREED) end)
    C_Timer.After(4, function() choose(mat, "Nyx", D.NEED) end)        -- Besoin suspect (matériau)
    C_Timer.After(5, function() choose(roll, "Nyx", D.NEED) end)
    C_Timer.After(6, function() choose(mat, "Thalia", D.GREED) end)
    C_Timer.After(7, function() choose(roll, "Thalia", D.PASS) end)
    C_Timer.After(8, function() choose(mat, "Gromash", D.PASS); choose(mat, "Ilyana", D.PASS) end)
    C_Timer.After(20, function() self:FinishTest(roll); self:FinishTest(mat) end)
    Print(L["Jets de test lancés (20 s, 2 objets). Les boutons ne lancent rien de réel."])
end

-- faux jet sur un objet que ma classe ne peut pas porter : essai de l'avertissement (/digs test besoin)
function D:StartNeedTest()
    local _, class = UnitClass("player")
    local plate = class ~= "WARRIOR" and class ~= "PALADIN"
    local id = plate and 12640 or 11287                 -- heaume de plaques, sinon une baguette
    local link = select(2, GetItemInfo(id))
    if not link then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        link = "|cffffffff|Hitem:" .. id .. "::::::::1:::::|h[" .. L["Objet d'essai"] .. "]|h|r"
    end
    self.needTests = (self.needTests or 0) + 1
    local roll = NewTestRoll("need" .. self.needTests, link, L["Objet d'essai"])
    self:InitRoll(roll)
    self:AddRoll(roll)
    C_Timer.After(20, function() self:FinishTest(roll) end)
    Print(L["Faux jet sur un objet que votre classe ne peut pas utiliser : cliquez sur Besoin."])
end

function D:FinishTest(roll)
    if roll.done then return end
    local best, bestRank, bestRoll
    local RANK = { [1] = 3, [2] = 2, [3] = 1 }
    for _, name in ipairs(roll.order) do
        local p = roll.players[name]
        if p.choice and p.choice ~= D.PASS then
            p.roll = math.random(1, 100)
            self:Fire("ROLL_RESULT", roll, p)
            local rk = RANK[p.choice] or 0
            if not best or rk > bestRank or (rk == bestRank and p.roll > bestRoll) then
                best, bestRank, bestRoll = p, rk, p.roll
            end
        end
    end
    roll.done, roll.endTime = true, GetTime()
    if best then
        roll.winner, best.winner = best.name, true
        self:Fire("WINNER", roll, best)
    else
        roll.allPassed = true
    end
    self:Changed()
    if ns.UI then ns.UI:CheckAutoHide() end
    self:Fire("ROLL_END", roll)
end

---------------------------------------------------------------------------
-- Besoin suspect (SPEC v1.1) : liste de clés françaises, à traduire avec L[] par l'appelant
---------------------------------------------------------------------------
function D:SuspectReasons(roll, p)
    local out = {}
    if not roll or not p or p.choice ~= D.NEED then return out end
    local G = ns.G
    local item = roll.link or roll.itemID
    local cat = item and G and G.ItemCategory(item)
    if cat == "mat" then
        out[#out + 1] = "Besoin sur un composant ou matériau d'artisanat"
    elseif cat == "recipe" then
        out[#out + 1] = "Besoin sur une recette"
    elseif cat == "gear" then
        local entry = self.db and self.db.gear[p.name]
        local class = p.class or (entry and entry.class)
        if G.CanUse(class, item) == false then
            out[#out + 1] = "Besoin sur un objet que sa classe ne peut pas utiliser"
        end
        -- niveau : tous les emplacements connus, aucun vide, objet < le plus faible des emplacements remplis
        local dropIlvl = G.ItemLevel(item)
        if dropIlvl and roll.slots then
            local known, empty, minIlvl = true, false, nil
            for _, slot in ipairs(roll.slots) do
                local e = G:GetEquipped(p.name, slot)
                if not e then
                    known = false
                elseif e.id == 0 then
                    empty = true
                elseif e.ilvl then
                    minIlvl = math.min(minIlvl or e.ilvl, e.ilvl)
                end
            end
            if known and not empty and minIlvl and dropIlvl < minIlvl then
                out[#out + 1] = "Besoin alors que son équipement actuel est de meilleur niveau"
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("START_LOOT_ROLL")
f:RegisterEvent("CANCEL_LOOT_ROLL")
f:RegisterEvent("CONFIRM_LOOT_ROLL")
f:RegisterEvent("CHAT_MSG_LOOT")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")

f:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "ADDON_LOADED" then
        if a1 ~= ADDON then return end
        DoIGetScammedDB = DoIGetScammedDB or {}
        local db = DoIGetScammedDB
        db.settings = db.settings or {}
        for k, v in pairs(DEFAULTS) do
            if db.settings[k] == nil then db.settings[k] = v end
        end
        db.gear = db.gear or {}
        D.db = db
        ns.SetLanguage(db.settings.lang)
    elseif event == "PLAYER_LOGIN" then
        D.me = D.Short(UnitName("player"))   -- "Prénom Nom" sur Forever
        D:BuildPatterns()
        D:HookBlizzard()
        ns.G:Init()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- après PLAYER_LOGIN : motifs construits, D.me connu
        D:ResumeActiveRolls()
    elseif event == "START_LOOT_ROLL" then
        D:OnStartRoll(a1, a2)
    elseif event == "CANCEL_LOOT_ROLL" then
        D:OnCancelRoll(a1)
    elseif event == "CONFIRM_LOOT_ROLL" then
        D:OnConfirmRoll(a1, a2)
    elseif event == "CHAT_MSG_LOOT" then
        D:OnLootChat(a1)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if #D.rolls > 0 then D:Changed() end
    end
end)

local acc = 0
f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.25 then return end
    acc = 0
    D:CheckConfirms()
end)
