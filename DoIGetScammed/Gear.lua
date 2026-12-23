-- Do I Get Scammed? : équipement des joueurs (emplacements, niveau d'objet, « peut porter »,
-- inspection automatique, partage entre joueurs qui ont l'addon).
local ADDON, ns = ...
local D = ns.D
local G = {}
ns.G = G

local clean = D.clean
local PREFIX = "DIGS"
local STALE_INSPECT = 600      -- 10 min : on réinspecte
local STALE_ADDON = 1800       -- 30 min si l'info vient de son addon (renvoyée à chaque jet)
local KEEP = 2 * 86400         -- cache gardé 2 jours

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetDetailedItemLevelInfo = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
local RegisterPrefix = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
local SendAddon = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
G.GetItemInfo, G.GetItemInfoInstant = GetItemInfo, GetItemInfoInstant

---------------------------------------------------------------------------
-- Objets
---------------------------------------------------------------------------
local RANGED = INVSLOT_RANGED or 18
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { RANGED },
    INVTYPE_THROWN = { RANGED }, INVTYPE_RANGEDRIGHT = { RANGED }, INVTYPE_RELIC = { RANGED },
    INVTYPE_TABARD = { 19 },
}

-- emplacements où l'objet s'équipe (nil si non équipable), + son INVTYPE
function G.ItemSlots(item)
    if not item then return nil end
    local _, _, _, equipLoc = GetItemInfoInstant(item)
    equipLoc = clean(equipLoc)
    if not equipLoc or equipLoc == "" then return nil end
    return SLOTS[equipLoc], equipLoc
end

-- "gear" (équipable) | "mat" (artisanat 7 ou composant 5) | "recipe" (9) | "other" ; marche sans cache (GetItemInfoInstant)
function G.ItemCategory(item)
    if not item then return "other" end
    local _, _, _, equipLoc, _, classID = GetItemInfoInstant(item)
    equipLoc, classID = clean(equipLoc), clean(classID)
    if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" then
        return "gear"
    end
    if classID == 7 or classID == 5 then return "mat" end
    if classID == 9 then return "recipe" end
    return "other"
end

function G.ItemLevel(item)
    if not item then return nil end
    if GetDetailedItemLevelInfo then
        local ok, lvl = pcall(GetDetailedItemLevelInfo, item)
        lvl = ok and clean(lvl)
        if lvl and lvl > 0 then return lvl end
    end
    local lvl = clean((select(4, GetItemInfo(item))))
    if lvl and lvl > 0 then return lvl end
end

---------------------------------------------------------------------------
-- « Peut le porter ? » (classes classiques, niveau 60)
---------------------------------------------------------------------------
-- type d'armure le plus lourd : 1 tissu, 2 cuir, 3 mailles, 4 plaques
local ARMOR_MAX = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2,
                    MAGE = 1, PRIEST = 1, WARLOCK = 1 }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELIC = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }   -- libram, idole, totem

local function Set(...)
    local t = {}
    for i = 1, select("#", ...) do t[select(i, ...)] = true end
    return t
end
-- sous-classes d'armes (classID 2)
local WEAPON = {
    [0]  = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "SHAMAN"),                        -- hache 1M
    [1]  = Set("WARRIOR", "PALADIN", "HUNTER", "SHAMAN"),                                 -- hache 2M
    [2]  = Set("WARRIOR", "HUNTER", "ROGUE"),                                             -- arc
    [3]  = Set("WARRIOR", "HUNTER", "ROGUE"),                                             -- arme à feu
    [4]  = Set("WARRIOR", "PALADIN", "ROGUE", "SHAMAN", "DRUID", "PRIEST"),               -- masse 1M
    [5]  = Set("WARRIOR", "PALADIN", "SHAMAN", "DRUID"),                                  -- masse 2M
    [6]  = Set("WARRIOR", "PALADIN", "HUNTER"),                                           -- arme d'hast
    [7]  = Set("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "MAGE", "WARLOCK"),               -- épée 1M
    [8]  = Set("WARRIOR", "PALADIN", "HUNTER"),                                           -- épée 2M
    [10] = Set("WARRIOR", "HUNTER", "SHAMAN", "DRUID", "MAGE", "PRIEST", "WARLOCK"),      -- bâton
    [13] = Set("WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "DRUID"),                          -- arme de pugilat
    [15] = Set("WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "DRUID", "MAGE", "PRIEST", "WARLOCK"), -- dague
    [16] = Set("WARRIOR", "HUNTER", "ROGUE"),                                             -- armes de jet
    [18] = Set("WARRIOR", "HUNTER", "ROGUE"),                                             -- arbalète
    [19] = Set("MAGE", "PRIEST", "WARLOCK"),                                              -- baguette
}

-- true / false ; nil = pas d'avis (classe inconnue, objet non équipable...)
function G.CanUse(class, item)
    if not class or not item or not ARMOR_MAX[class] then return nil end
    local _, _, _, equipLoc, _, classID, subID = GetItemInfoInstant(item)
    equipLoc, classID, subID = clean(equipLoc), clean(classID), clean(subID)
    if not classID or not subID then return nil end
    if classID == 4 then
        if equipLoc == "INVTYPE_CLOAK" then return true end
        if subID >= 1 and subID <= 4 then return subID <= ARMOR_MAX[class] end
        if subID == 6 then return SHIELD[class] == true end
        if RELIC[subID] then return RELIC[subID] == class end
        return true
    elseif classID == 2 then
        local set = WEAPON[subID]
        if not set then return true end
        return set[class] == true
    end
    return nil
end

-- Lecture de l'infobulle, qui connaît les vraies règles du serveur (couleur rouge = je ne peux pas).
-- Renvoie : ligne « Classes : ... » rouge ?, type d'objet (Plaques, Épée...) lisible et PAS rouge ?
local LINE_SLOT = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.EquipSlot or 21

local function IsRed(c)
    if type(c) ~= "table" then return false end
    local r, g, b = clean(c.r), clean(c.g), clean(c.b)
    return r and g and b and r > 0.9 and g < 0.3 and b < 0.3 or false
end

local function ReadTooltip(roll)
    local T = C_TooltipInfo
    if not T then return false, false end
    local ok, data
    if not roll.test and T.GetLootRollItem then ok, data = pcall(T.GetLootRollItem, roll.id) end
    if not (ok and type(data) == "table") and roll.link and T.GetHyperlink then
        ok, data = pcall(T.GetHyperlink, roll.link)
    end
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false, false end
    local classRed, typeOK = false, false
    local CLASSES = ITEM_CLASSES_ALLOWED and ITEM_CLASSES_ALLOWED:match("^(.-)%%s")
    for _, line in ipairs(data.lines) do
        local left, right = clean(line.leftText), clean(line.rightText)
        if CLASSES and CLASSES ~= "" and type(left) == "string" and left:sub(1, #CLASSES) == CLASSES then
            classRed = classRed or IsRed(line.leftColor)
        elseif clean(line.type) == LINE_SLOT and type(right) == "string" and right ~= "" then
            typeOK = type(line.rightColor) == "table" and clean(line.rightColor.r) ~= nil and not IsRed(line.rightColor)
        end
    end
    return classRed, typeOK
end

-- MA classe peut-elle utiliser l'objet de ce jet ? false seulement si c'est sûr ; nil = pas d'avis.
-- Le reste du rouge (niveau trop bas, arme pas encore apprise...) est provisoire : on ne dit rien.
function G.CanIUse(class, roll)
    if not roll or not (roll.link or roll.itemID) then return nil end
    local usable = G.CanUse(class, roll.link or roll.itemID)
    local classRed, typeOK = ReadTooltip(roll)
    if classRed then return false end
    if usable == false and typeOK then return true end    -- le jeu l'accepte : il a raison contre notre table
    return usable
end

---------------------------------------------------------------------------
-- Cache d'équipement
---------------------------------------------------------------------------
-- renvoie { id, link, ilvl } (id 0 = vide) ou nil (inconnu), + source, + heure
function G:GetEquipped(name, slot)
    if name == D.me then
        local link = GetInventoryItemLink("player", slot)
        if not link then return { id = 0 }, "self" end
        return { id = GetInventoryItemID("player", slot) or 0, link = link, ilvl = G.ItemLevel(link) }, "self"
    end
    local fake = self.fake and self.fake[name]
    if fake then return fake[slot], "test" end
    local e = D.db.gear[name]
    local s = e and e.slots[slot]
    if not s then return nil end
    if s.id ~= 0 then
        if not s.link then s.link = select(2, GetItemInfo(s.id)) end
        if not s.ilvl then s.ilvl = G.ItemLevel(s.link or s.id) end
    end
    return s, e.src, e.t
end

-- deux entrées du même joueur -> une seule : la plus récente, complétée par l'autre (rien n'est perdu)
local function MergeEntries(a, b)
    local new, old = a, b
    if (b.t or 0) > (a.t or 0) then new, old = b, a end
    local out = {}
    for k, v in pairs(old) do out[k] = v end
    for k, v in pairs(new) do out[k] = v end
    out.addon = (a.addon or b.addon) or nil
    out.class = new.class or old.class
    out.slots = {}
    for s, v in pairs(old.slots) do out.slots[s] = v end
    for s, v in pairs(new.slots) do out.slots[s] = v end
    return out
end

local function IsEntry(e) return type(e) == "table" and type(e.slots) == "table" end

-- DIGS 1.2.0 et avant gardaient parfois le prénom seul ("Titi") à côté de "Titi Longcanon".
-- Le prénom seul rejoint "Prénom Nom" s'il n'y a qu'un seul candidat ; sinon on ne devine pas.
function G:AdoptShort(full)
    if not D.FamilyNames() then return end
    local first = D.FirstName(full)
    local gear = D.db.gear
    if not first or not IsEntry(gear[first]) or not IsEntry(gear[full]) then return end
    local prefix = first .. " "
    for k in pairs(gear) do
        if k ~= full and type(k) == "string" and k:sub(1, #prefix) == prefix then return end
    end
    gear[full] = MergeEntries(gear[full], gear[first])
    gear[first] = nil
end

-- au chargement ; un 2e passage ne change rien
function G:MergeShortNames()
    if not D.FamilyNames() then return end
    local fulls = {}
    for k in pairs(D.db.gear) do
        if D.FirstName(k) then fulls[#fulls + 1] = k end
    end
    for _, k in ipairs(fulls) do self:AdoptShort(k) end
end

-- lit l'équipement d'une unité inspectée
local function ReadUnit(unit, name)
    local slots, count = {}, 0
    for slot = 1, 18 do
        if slot ~= 4 then
            local id = clean(GetInventoryItemID(unit, slot))
            if id then
                local link = clean(GetInventoryItemLink(unit, slot))
                slots[slot] = { id = id, link = link, ilvl = link and G.ItemLevel(link) or nil }
                count = count + 1
            else
                slots[slot] = { id = 0 }
            end
        end
    end
    if count == 0 then return end   -- données pas prêtes : on n'écrase pas le cache
    local _, class = UnitClass(unit)
    local old = D.db.gear[name]
    D.db.gear[name] = { t = time(), src = "inspect", addon = old and old.addon, class = clean(class), slots = slots }
    if not old then G:AdoptShort(name) end
    D:Changed()
end

---------------------------------------------------------------------------
-- Inspection automatique (une personne par seconde, à portée)
---------------------------------------------------------------------------
G.queue = {}

function G:NeedsInspect(name)
    local e = D.db.gear[name]
    if not e then return true end
    local age = time() - (e.t or 0)
    return age > (e.src == "addon" and STALE_ADDON or STALE_INSPECT)
end

function G:Enqueue(name)
    for _, q in ipairs(self.queue) do
        if q.name == name then q.exp = GetTime() + 120 return end
    end
    self.queue[#self.queue + 1] = { name = name, exp = GetTime() + 120 }
end

function G:QueueGroup()
    for _, p in ipairs(D:Roster()) do
        if p.name ~= D.me and self:NeedsInspect(p.name) then self:Enqueue(p.name) end
    end
    if #self.queue > 0 and not self.ticker then
        self.ticker = C_Timer.NewTicker(1, function() G:InspectStep() end)
    end
end

function G:InspectStep()
    if self.pending then
        if GetTime() - self.pending.t < 3 then return end
        self.pending = nil           -- pas de réponse : la personne reste dans la file jusqu'à expiration
    end
    if InspectFrame and InspectFrame:IsShown() then return end   -- le joueur inspecte lui-même
    local now = GetTime()
    for _ = 1, #self.queue do
        local q = table.remove(self.queue, 1)
        if now < q.exp and self:NeedsInspect(q.name) then
            local unit = D:UnitFor(q.name)
            if unit then
                local inRange = true
                if not InCombatLockdown() and CheckInteractDistance then
                    local ok, v = pcall(CheckInteractDistance, unit, 1)
                    inRange = not ok or (clean(v) and true or false)   -- fonction refusée : on tente quand même
                end
                if inRange and UnitIsConnected(unit) and CanInspect(unit) then
                    self.pending = { name = q.name, guid = clean(UnitGUID(unit)), t = now }
                    self.queue[#self.queue + 1] = q   -- reste dans la file tant que l'info n'est pas arrivée
                    NotifyInspect(unit)
                    return
                end
                self.queue[#self.queue + 1] = q       -- hors de portée : on réessaiera
            end
        end
    end
    if #self.queue == 0 and self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

-- toute inspection (la nôtre, celle du joueur, celle d'un autre addon) remplit le cache
function G:OnInspectReady(guid)
    guid = clean(guid)
    if not guid then return end
    for _, r in ipairs(D:Roster()) do
        if r.guid == guid and r.name ~= D.me then
            ReadUnit(r.unit, r.name)
            break
        end
    end
    if self.pending and self.pending.guid == guid then
        self.pending = nil
        if not (InspectFrame and InspectFrame:IsShown()) and ClearInspectPlayer then ClearInspectPlayer() end
    end
end

---------------------------------------------------------------------------
-- Partage entre addons : "G;1=12345:58;2=0:0;..."  et  "R" (demande)
---------------------------------------------------------------------------
local function Channel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
        and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local function Send(msg)
    local ch = Channel()
    if ch and SendAddon then pcall(SendAddon, PREFIX, msg, ch) end
end

function G:DoSendGear()
    local parts = {}
    for slot = 1, 18 do
        if slot ~= 4 then
            local e = self:GetEquipped(D.me, slot)
            parts[#parts + 1] = string.format("%d=%d:%d", slot, e.id or 0, e.ilvl or 0)
        end
    end
    local msg = "G"
    for _, p in ipairs(parts) do
        if #msg + #p + 1 > 240 then
            Send(msg)
            msg = "G"
        end
        msg = msg .. ";" .. p
    end
    Send(msg)
end

-- au plus un envoi toutes les 3 s (les demandes rapprochées sont regroupées)
function G:SendMyGear()
    if self.sendQueued or not Channel() then return end
    local wait = 0
    if self.lastSend then wait = math.max(0, 3 - (GetTime() - self.lastSend)) end
    self.sendQueued = true
    C_Timer.After(wait, function()
        self.sendQueued = nil
        self.lastSend = GetTime()
        self:DoSendGear()
    end)
end

function G:OnAddonMessage(prefix, msg, sender)
    if prefix ~= PREFIX then return end
    msg, sender = clean(msg), clean(sender)
    if type(msg) ~= "string" or not sender then return end
    local name = D.Short(sender)
    if not name or name == D.me then return end
    local cmd = msg:sub(1, 1)
    if cmd == "G" then
        local e = D.db.gear[name]
        if not e then
            e = { slots = {} }
            D.db.gear[name] = e
        end
        e.t, e.src, e.addon = time(), "addon", true
        for slot, id, ilvl in msg:gmatch("(%d+)=(%d+):(%d*)") do
            slot, id, ilvl = tonumber(slot), tonumber(id), tonumber(ilvl)
            if slot and id and slot >= 1 and slot <= 19 then
                local old = e.slots[slot]
                e.slots[slot] = { id = id, ilvl = (ilvl and ilvl > 0) and ilvl or nil,
                                  link = (old and old.id == id) and old.link or nil }
            end
        end
        if not e.class then
            local _, r = D:UnitFor(name)
            e.class = r and r.class
        end
        G:AdoptShort(name)
        D:Changed()
    elseif cmd == "R" then
        self:SendMyGear()
    end
end

---------------------------------------------------------------------------
-- Branchements
---------------------------------------------------------------------------
function G:OnRollStart()
    self:SendMyGear()
    self:QueueGroup()
end

function G:OnRosterChanged()
    local inGroup = IsInGroup()
    if inGroup and not self.wasInGroup then
        self:SendMyGear()
        Send("R")
    end
    self.wasInGroup = inGroup
    if inGroup then self:QueueGroup() end
end

function G:Init()
    if RegisterPrefix then RegisterPrefix(PREFIX) end
    self:MergeShortNames()
    local now = time()
    for name, e in pairs(D.db.gear) do
        if type(e) ~= "table" or type(e.slots) ~= "table" or now - (e.t or 0) > KEEP then
            D.db.gear[name] = nil
        end
    end
    self.wasInGroup = false
    C_Timer.After(5, function() G:OnRosterChanged() end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("INSPECT_READY")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
local rosterQueued = false
f:SetScript("OnEvent", function(_, event, a1, a2, _, a4)
    if not D.db or not D.me then return end
    if event == "INSPECT_READY" then
        G:OnInspectReady(a1)
    elseif event == "CHAT_MSG_ADDON" then
        G:OnAddonMessage(a1, a2, a4)
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        G:SendMyGear()
        if #D.rolls > 0 then D:Changed() end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if rosterQueued then return end
        rosterQueued = true
        C_Timer.After(2, function() rosterQueued = false; G:OnRosterChanged() end)
    end
end)
