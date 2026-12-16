-- Do I Get Scammed? : passerelle optionnelle vers l'addon RateMe (Codeur 3). Voir SPEC.md, section RM.
-- Tout doit marcher sans RateMe : chaque fonction renvoie nil/false s'il n'est pas chargé.
-- RateMe est lu à l'exécution (jamais au chargement) : _G.RateMe peut arriver après nous.
local ADDON, ns = ...
local L, D = ns.L, ns.D
local RM = {}
ns.RM = RM

-- table RateMe prête (chargée + base de données), sinon nil
local function GetR()
    local r = _G.RateMe
    if type(r) == "table" and type(r.db) == "table" and type(r.db.players) == "table" then return r end
end

-- appel protégé d'une méthode de RateMe : une erreur chez lui ne casse rien chez nous
local function call(r, method, ...)
    local fn = r[method]
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, r, ...)
    if ok then return a end
end

local function UnitOf(name)
    if not D.UnitFor then return nil end
    return (D:UnitFor(D.Short(name) or name))
end

function RM:Available()
    return GetR() ~= nil
end

-- guid connu d'un joueur des jets en cours/récents (le plus récent d'abord)
local function GuidFromRolls(short)
    local rolls = D.rolls or {}
    for i = #rolls, 1, -1 do
        local p = rolls[i].players and rolls[i].players[short]
        local guid = p and D.clean(p.guid)
        if guid then return guid end
    end
end

-- "Nom" -> "Nom-Royaume", "Prénom Nom" -> "Prénom-Nom" (clé RateMe). Ordre : unité du groupe, nom complet, sinon guid (GetPlayerInfoByGUID donne le royaume),
-- sinon (lecture seulement, strict = false) R:FullName(name) qui suppose MON royaume.
-- nil pour moi, pour les faux joueurs de /digs test, ou si impossible.
local function KeyFor(r, name, guid, strict)
    name = D.clean(name)
    if type(name) ~= "string" or name == "" then return nil end
    local short = D.Short(name) or name
    if D.me and short == D.me then return nil end
    -- faux joueurs du test : ne jamais créer/lire de fiche RateMe à leur nom
    if ns.G and type(ns.G.fake) == "table" and ns.G.fake[short] then return nil end
    local key
    local unit = UnitOf(name)
    if unit then key = call(r, "UnitKey", unit) end
    -- Forever : "Prénom Nom" est déjà complet, R:FullName en fait "Prénom-Nom" sans rien deviner
    if not key and D.FirstName(short) then key = call(r, "FullName", short) end
    if not key then
        guid = D.clean(guid) or GuidFromRolls(short)
        if guid and GetPlayerInfoByGUID then
            -- retours : classe, classe EN, race, race EN, sexe, nom, royaume ("" = le mien)
            local ok, _, _, _, _, _, gname, realm = pcall(GetPlayerInfoByGUID, guid)
            if ok then
                gname, realm = D.clean(gname), D.clean(realm)
                if type(gname) == "string" and gname ~= "" then key = call(r, "FullName", gname, realm) end
            end
        end
    end
    if not key and not strict then key = call(r, "FullName", name) end
    if not key or call(r, "IsMe", key) then return nil end
    return key
end

-- guid facultatif (p.guid) : sert quand le joueur n'est plus dans le groupe
function RM:Key(name, guid)
    local r = GetR()
    if not r then return nil end
    return KeyFor(r, name, guid, false)
end

-- fiche RateMe du joueur, nil s'il n'en a pas
local function Player(r, name, guid)
    local key = KeyFor(r, name, guid, false)
    local p = key and r.db.players[key]
    if type(p) == "table" then return p, key end
end

function RM:Info(name, guid)
    local r = GetR()
    if not r then return nil end
    local p = Player(r, name, guid)
    if not p then return nil end
    local rating = tonumber(p.rating)
    if rating and rating <= 0 then rating = nil end
    return {
        rating = rating,
        stars = (rating and call(r, "Stars", rating)) or "",
        avoid = p.avoid and true or false,
        bad = call(r, "HasBadFlag", p) and true or false,
        ninja = (type(p.flags) == "table" and p.flags.ninja) and true or false,
        flags = call(r, "FlagsText", p) or "",
        note = (type(p.note) == "string" and p.note ~= "") and p.note or nil,
    }
end

local function NinjaOf(p)
    return (type(p) == "table" and type(p.flags) == "table" and p.flags.ninja) and true or false
end

function RM:IsNinja(name, guid)
    local r = GetR()
    if not r then return false end
    return NinjaOf((Player(r, name, guid)))
end

-- la clé "ninja" existe-t-elle encore dans les étiquettes de RateMe ?
local function HasNinjaFlag(r)
    if type(r.FLAGS) ~= "table" then return false end
    for _, f in ipairs(r.FLAGS) do
        if type(f) == "table" and f.key == "ninja" then return true end
    end
    return false
end

-- bascule l'étiquette « Ninja loot » ; renvoie le nouvel état, nil si impossible.
-- Clé stricte : sans unité de groupe ni guid on ne devine pas le royaume (on créerait peut-être une fausse fiche).
function RM:ToggleNinja(name, guid)
    local r = GetR()
    if not r or not HasNinjaFlag(r) or type(r.SetFlag) ~= "function" then return nil end
    local key = KeyFor(r, name, guid, true)
    if not key then return nil end
    local on = not NinjaOf(r.db.players[key])
    if not pcall(r.SetFlag, r, key, "ninja", on) then return nil end
    -- fiche toute neuve : on complète classe/race depuis l'unité si elle est dans le groupe
    local unit = UnitOf(name)
    local p = r.db.players[key]
    if unit and type(p) == "table" and not p.class then call(r, "FillFromUnit", p, unit, key) end
    local short = D.Short(name) or name
    if on then
        D.Print(L["%s marqué Ninja looter dans RateMe"]:format(short))
    else
        D.Print(L["%s retiré des Ninja looters dans RateMe"]:format(short))
    end
    return on
end
