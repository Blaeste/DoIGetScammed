-- Do I Get Scammed? : habillage commun (ns.Kit), v1.2.0. Repris et allégé de Hammer & Dust (même auteur).
-- Surfaces du jeu lui-même : pierre, panneaux en creux, en-têtes de colonnes, cases, croix rouge, barre d'incantation.
-- DISCRET : DIGS s'affiche pendant le jeu. Bord gris fin, fond sombre un peu transparent, pas de grand cadre doré.
-- Atlas vérifiés dans le client 1.60.1 ; s'il en manque un, repli SOMBRE (jamais d'erreur).
local ADDON, ns = ...

local Kit = {}
ns.Kit = Kit

local max, min, ceil = math.max, math.min, math.ceil

Kit.FONT = "Fonts\\ARIALN.TTF"                -- chiffres et textes
Kit.WHITE = "Interface\\Buttons\\WHITE8X8"
Kit.ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
Kit.CROP = 0.08                                -- rogne le bord des icônes du jeu
Kit.LOGO = "Interface\\AddOns\\DoIGetScammed\\Logo"
Kit.LOGO_ROUND = Kit.LOGO .. "Round"

-- palette (0-1). Les couleurs vives servent seulement à l'information : qualité, gagnant, alerte.
local C = {
    well = { 0.04, 0.04, 0.035 }, edge = { 0, 0, 0 },
    gold = { 1, 0.82, 0 }, ink = { 1, 1, 1 }, mut = { 0.76, 0.72, 0.67 }, off = { 0.42, 0.40, 0.36 },
    ok = { 0.31, 0.86, 0.36 }, bad = { 1, 0.40, 0.33 }, warn = { 1, 0.55, 0.12 },
}
Kit.C = C

local function fill(tex, c, a) tex:SetColorTexture(c[1], c[2], c[3], a or 1) end
Kit.Fill = fill

---------------------------------------------------------------------------
-- Animations : sobres, coupées par l'option « Animations douces »
---------------------------------------------------------------------------
function Kit.AnimOn()
    local D = ns.D
    return not (D and D.db and D.db.settings and D.db.settings.animations == false)
end

-- joue fn(0 -> 1) pendant dur secondes ; fn(1) est TOUJOURS appelé à la fin (option coupée, cadre caché...)
function Kit.Tween(owner, key, dur, fn)
    owner.kitTweens = owner.kitTweens or {}
    local tw = owner.kitTweens[key]
    if not tw then
        if not owner.CreateAnimationGroup then fn(1) return end
        tw = {}
        owner.kitTweens[key] = tw
        tw.group = owner:CreateAnimationGroup()
        tw.anim = tw.group:CreateAnimation("Animation")
        function tw.finish()
            local f = tw.fn
            tw.fn = nil
            if f then f(1) end
        end
        tw.group:SetScript("OnUpdate", function()
            if tw.fn then tw.fn(min(1, max(0, tw.anim:GetSmoothProgress() or 1))) end
        end)
        tw.group:SetScript("OnFinished", tw.finish)
        owner:HookScript("OnHide", function()
            if not tw.fn then return end
            tw.group:Stop()
            tw.finish()
        end)
    end
    tw.fn = nil
    tw.group:Stop()
    if not Kit.AnimOn() or not owner:IsVisible() then fn(1) return end
    tw.fn = fn
    tw.anim:SetDuration(dur)
    if tw.anim.SetSmoothing then tw.anim:SetSmoothing("OUT") end
    fn(0)
    tw.group:Play()
end

-- apparition en fondu (owner : le cadre qui porte l'animation)
function Kit.FadeIn(owner, key, dur, ...)
    local list = { ... }
    Kit.Tween(owner, key, dur, function(p)
        for i = 1, #list do list[i]:SetAlpha(p) end
    end)
end

-- lueur de survol en fondu ; à appeler APRÈS les SetScript("OnEnter"/"OnLeave") du bouton
function Kit.Glow(b, tex, peak)
    peak = peak or 1
    tex:SetAlpha(0)
    local now = 0
    local function to(v, dur)
        local from = now
        Kit.Tween(b, "glow", dur, function(p)
            now = from + (v - from) * p
            tex:SetAlpha(now)
        end)
    end
    b:HookScript("OnEnter", function() if not b.IsEnabled or b:IsEnabled() then to(peak, 0.1) end end)
    b:HookScript("OnLeave", function() to(0, 0.2) end)
    b:HookScript("OnHide", function() to(0, 0.01) end)
    if b.IsEnabled then b:HookScript("OnDisable", function() to(0, 0.2) end) end
end

---------------------------------------------------------------------------
-- Textes
---------------------------------------------------------------------------
-- texte courant : Arial Narrow, blanc, ombre du jeu, une ligne
function Kit.Text(parent, size, c, layer)
    c = c or C.ink
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(Kit.FONT, size or 11, "")
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- titre : police des titres du jeu (celle de la langue du client), or du jeu par défaut
function Kit.Title(parent, size, c, layer)
    local fs = Kit.Text(parent, size, c or C.gold, layer)
    local f = GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()
    fs:SetFont(f or "Fonts\\FRIZQT__.TTF", size or 11, "")
    return fs
end

-- largeur du texte ENTIER : GetStringWidth mesure le texte déjà coupé par sa zone
function Kit.TextWidth(fs)
    return (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()) or 0
end

---------------------------------------------------------------------------
-- Images du jeu
---------------------------------------------------------------------------
-- images sans atlas : { fichier, gauche, droite, haut, bas }
local FILES = {
    ["digs-column"] = { "Interface\\FriendsFrame\\WhoFrame-ColumnTabs", 0, 0.96875, 0, 0.75 },   -- en-têtes de colonnes
}
-- pose le morceau (fractions de l'atlas) sur tex ; false si l'atlas n'existe pas
local function crop(tex, name, x1, x2, y1, y2)
    x1, x2, y1, y2 = x1 or 0, x2 or 1, y1 or 0, y2 or 1
    local own = FILES[name]
    if own then
        local w, h = own[3] - own[2], own[5] - own[4]
        tex:SetTexture(own[1])
        tex:SetTexCoord(own[2] + w * x1, own[2] + w * x2, own[4] + h * y1, own[4] + h * y2)
        return true
    end
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    local file = info and (info.file or info.filename)
    if not (file and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord) then
        return false
    end
    local l, t = info.leftTexCoord, info.topTexCoord
    local w, h = info.rightTexCoord - l, info.bottomTexCoord - t
    tex:SetTexture(file)
    tex:SetTexCoord(l + w * x1, l + w * x2, t + h * y1, t + h * y2)
    return true
end
Kit.AtlasCrop = crop

-- groupe de textures manipulées ensemble
local Group = {}
Group.__index = Group
function Group:SetAlpha(a) for i = 1, #self do self[i]:SetAlpha(a) end end
function Group:SetShown(v) for i = 1, #self do self[i]:SetShown(v) end end
function Group:Show() self:SetShown(true) end
function Group:Hide() self:SetShown(false) end
function Group:SetVertexColor(...) for i = 1, #self do self[i]:SetVertexColor(...) end end
function Group:SetBlendMode(m) for i = 1, #self do self[i]:SetBlendMode(m) end end

-- atlas en 9 morceaux : les coins gardent leur taille, bords et centre s'étirent.
-- s = { atlas, x = {gauche, droite}, y = {haut, bas} (zone utile, fractions), m = marge (fraction), my, d = marge à l'écran }
function Kit.Nine(frame, s, layer, sub)
    local g = setmetatable({}, Group)
    local x1, x2 = s.x and s.x[1] or 0, s.x and s.x[2] or 1
    local y1, y2 = s.y and s.y[1] or 0, s.y and s.y[2] or 1
    local m, my, d = s.m, s.my or s.m, s.d
    local X, Y = { x1, x1 + m, x2 - m, x2 }, { y1, y1 + my, y2 - my, y2 }
    for row = 1, 3 do
        for col = 1, 3 do
            local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
            if not crop(t, s.atlas, X[col], X[col + 1], Y[row], Y[row + 1]) then
                t:Hide()
                g:Hide()
                return nil
            end
            local function at(c, r)              -- coin (c, r) de la grille : ancre et décalage
                local px = (c == 2 and d) or (c == 3 and -d) or 0
                local py = (r == 2 and -d) or (r == 3 and d) or 0
                return (r <= 2 and "TOP" or "BOTTOM") .. (c <= 2 and "LEFT" or "RIGHT"), px, py
            end
            local p, px, py = at(col, row)
            t:SetPoint("TOPLEFT", frame, p, px, py)
            p, px, py = at(col + 1, row + 1)
            t:SetPoint("BOTTOMRIGHT", frame, p, px, py)
            g[#g + 1] = t
        end
    end
    return g
end

-- atlas en 3 morceaux (gauche, milieu étiré, droite) ; parts = { {atlas, x1, x2, largeur}, {atlas, x1, x2}, {atlas, x1, x2, largeur} }
function Kit.Three(frame, parts, layer, sub)
    local g = setmetatable({}, Group)
    for i = 1, 3 do
        local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        g[i] = t
        if not crop(t, parts[i][1], parts[i][2], parts[i][3]) then
            g:Hide()
            return nil
        end
    end
    g[1]:SetPoint("TOPLEFT")
    g[1]:SetPoint("BOTTOMLEFT")
    g[1]:SetWidth(parts[1][4])
    g[3]:SetPoint("TOPRIGHT")
    g[3]:SetPoint("BOTTOMRIGHT")
    g[3]:SetWidth(parts[3][4])
    g[2]:SetPoint("TOPLEFT", g[1], "TOPRIGHT")
    g[2]:SetPoint("BOTTOMRIGHT", g[3], "BOTTOMLEFT")
    return g
end

-- cadre plein de t pixels autour d'une région
function Kit.Border(frame, c, t, layer, a)
    t = t or 1
    local e = setmetatable({}, Group)
    for i = 1, 4 do e[i] = frame:CreateTexture(nil, layer or "BORDER"); fill(e[i], c or C.edge, a) end
    e[1]:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -t, 0)
    e[1]:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", t, 0)
    e[1]:SetHeight(t)
    e[2]:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -t, 0)
    e[2]:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", t, 0)
    e[2]:SetHeight(t)
    e[3]:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
    e[3]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
    e[3]:SetWidth(t)
    e[4]:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
    e[4]:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
    e[4]:SetWidth(t)
    return e
end

-- fine bordure grise en creux des panneaux du jeu (modèle InsetFrame)
function Kit.Inset(frame, layer, sub)
    local g = setmetatable({}, Group)
    local function tex(atlas, w, h)
        local t = frame:CreateTexture(nil, layer or "BORDER", nil, sub or 2)
        g[#g + 1] = t
        if not crop(t, atlas) then return nil end
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        return t
    end
    local tl, tr = tex("UI-Frame-InnerTopLeft", 6, 6), tex("UI-Frame-InnerTopRight", 6, 6)
    local bl, br = tex("UI-Frame-InnerBotLeftCorner", 6, 6), tex("UI-Frame-InnerBotRight", 6, 6)
    local t, b = tex("_UI-Frame-InnerTopTile", nil, 3), tex("_UI-Frame-InnerBotTile", nil, 3)
    local l, r = tex("!UI-Frame-InnerLeftTile", 3), tex("!UI-Frame-InnerRightTile", 3)
    if not (tl and tr and bl and br and t and b and l and r) then
        g:Hide()
        return Kit.Border(frame, { 0.30, 0.30, 0.30 }, 1, layer)
    end
    tl:SetPoint("TOPLEFT")
    tr:SetPoint("TOPRIGHT")
    bl:SetPoint("BOTTOMLEFT")
    br:SetPoint("BOTTOMRIGHT")
    t:SetPoint("TOPLEFT", tl, "TOPRIGHT")
    t:SetPoint("TOPRIGHT", tr, "TOPLEFT")
    b:SetPoint("BOTTOMLEFT", bl, "BOTTOMRIGHT")
    b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
    l:SetPoint("BOTTOMLEFT", bl, "TOPLEFT")
    r:SetPoint("TOPRIGHT", tr, "BOTTOMRIGHT")
    r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    return g
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------
-- opacité choisie par l'utilisateur, de 0 à 1
function Kit.Opacity()
    local s = ns.D and ns.D.db and ns.D.db.settings
    local v = s and tonumber(s.opacity) or 50
    return min(100, max(0, v)) / 100
end

-- pierre sombre du jeu, à l'échelle 1 (jamais étirée), un peu transparente, bord gris fin et filet noir autour
function Kit.Surface(frame, alpha, tint)
    local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetPoint("TOPLEFT", 1, -1)
    t:SetPoint("BOTTOMRIGHT", -1, 1)           -- 1 px à l'intérieur : rien ne dépasse du bord
    t:SetTexture(Kit.ROCK)
    tint = tint or 0.6
    t:SetVertexColor(tint, tint, tint, alpha or 1)
    local function fit()
        local w, h = frame:GetWidth() or 0, frame:GetHeight() or 0
        t:SetTexCoord(0, min(1, max(0.01, w / 1024)), 0, min(1, max(0.01, h / 1024)))
    end
    frame:HookScript("OnSizeChanged", fit)
    fit()
    Kit.Inset(frame)
    Kit.Border(frame, C.edge, 1, "BACKGROUND", 0.75)
    return t
end

-- panneau intérieur (liste) : fond de liste du jeu, bord en creux
function Kit.Panel(frame, alpha)
    local bg = Kit.Nine(frame, { atlas = "auctionhouse-background-index", m = 0.06, my = 0.08, d = 20 }, "BACKGROUND", -7)
    if bg then
        bg:SetAlpha(alpha or 1)
    else
        local t = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        t:SetAllPoints()
        fill(t, C.well, 0.8)
        t:SetAlpha(alpha or 1)
        bg = t
    end
    Kit.Inset(frame)
    return frame, bg
end

-- case d'en-tête de colonne du jeu, avec son titre
function Kit.HeaderCell(parent, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(17)
    Kit.Three(f, { { "digs-column", 0, 0.08, 5 }, { "digs-column", 0.08, 0.935 }, { "digs-column", 0.935, 1, 4 } }, "BACKGROUND")
    f.text = Kit.Text(f, 10, { 0.85, 0.82, 0.76 })
    f.text:SetPoint("LEFT", 6, 0)
    f.text:SetPoint("RIGHT", -4, 0)
    f.text:SetText(text)
    return f
end

-- filet horizontal qui s'efface vers la droite (titres d'options)
function Kit.Rule(parent)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetHeight(1)
    t:SetTexture(Kit.WHITE)
    if t.SetGradient and CreateColor then
        t:SetGradient("HORIZONTAL", CreateColor(0.45, 0.33, 0.18, 0.95), CreateColor(0.45, 0.33, 0.18, 0))
    else
        t:SetVertexColor(0.45, 0.33, 0.18, 0.6)
    end
    return t
end

-- logo rond dans l'anneau du jeu (celui des boutons de la minimap) ; size = diamètre de l'anneau
function Kit.Portrait(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Kit.LOGO_ROUND)
    logo:SetSize(size * 0.76, size * 0.76)
    logo:SetPoint("CENTER")
    local ring = f:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetTexCoord(0, 0.6, 0, 0.6)
    ring:SetAllPoints()
    return f
end

---------------------------------------------------------------------------
-- Boutons, cases, défilement
---------------------------------------------------------------------------
-- croix rouge du jeu
function Kit.Close(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    local function tex(atlas, layer)
        local t = b:CreateTexture(nil, layer)
        t:SetAllPoints()
        return crop(t, atlas) and t or nil
    end
    local up = tex("128-RedButton-Exit", "ARTWORK")
    if up then
        local down, hl = tex("128-RedButton-Exit-Pressed", "ARTWORK"), tex("128-RedButton-Exit", "OVERLAY")
        hl:SetBlendMode("ADD")
        if down then
            down:Hide()
            b:SetScript("OnMouseDown", function() up:Hide(); down:Show() end)
            b:SetScript("OnMouseUp", function() down:Hide(); up:Show() end)
            b:SetScript("OnHide", function() down:Hide(); up:Show() end)
        end
        Kit.Glow(b, hl, 0.35)
    else
        local fs = Kit.Text(b, 12, C.gold)
        fs:SetPoint("CENTER")
        fs:SetText("x")
    end
    return b
end

-- engrenage doré du jeu dans son cadre sombre (ouvre les options) ; l'image a une marge vide, rognée ici
function Kit.Gear(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    local function tex(state, layer)
        local t = b:CreateTexture(nil, layer)
        t:SetAllPoints()
        return crop(t, "common-dropdown-a-button-settings" .. state .. "-shadowless", 0.10, 0.90, 0.03, 0.87) and t or nil
    end
    local up = tex("", "ARTWORK")
    local hl = tex("", "OVERLAY")
    if not up then
        up = b:CreateTexture(nil, "ARTWORK")
        up:SetAllPoints()
        up:SetTexture("Interface\\Buttons\\UI-OptionsButton")
        hl = b:CreateTexture(nil, "OVERLAY")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    end
    hl:SetBlendMode("ADD")
    Kit.Glow(b, hl, 0.35)
    -- appui : l'image s'assombrit
    local function Lit(v) return function() up:SetVertexColor(v, v, v) end end
    b:SetScript("OnMouseDown", Lit(0.6))
    b:SetScript("OnMouseUp", Lit(1))
    b:HookScript("OnHide", Lit(1))
    return b
end

local DARK = { atlas = "common-dropdown-c-button", x = { 0.17, 0.83 }, y = { 0.17, 0.83 }, m = 0.17, d = 6 }
-- bouton sombre du jeu ; text ou icône posée par l'appelant ; largeur absente : ajustée au texte
function Kit.Button(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 40, height or 18)
    local up = Kit.Nine(b, DARK, "BACKGROUND")
    local hl = up and Kit.Nine(b, DARK, "BORDER")
    if hl then
        hl:SetBlendMode("ADD")
    else
        local back = b:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        fill(back, { 0.10, 0.09, 0.08 })
        Kit.Border(b, { 0.30, 0.26, 0.20 }, 1)
        hl = b:CreateTexture(nil, "BORDER")
        hl:SetAllPoints()
        fill(hl, C.ink, 0.12)
    end
    Kit.Glow(b, hl, 0.5)
    local fs = Kit.Text(b, 10, C.gold)
    fs:SetPoint("LEFT", 5, 0)
    fs:SetPoint("RIGHT", -5, 0)
    fs:SetJustifyH("CENTER")
    b.label = fs
    function b:SetLabel(t) fs:SetText(t or "") end
    b:SetLabel(text)
    if text and not width then b:SetWidth(ceil(Kit.TextWidth(fs)) + 14) end
    b:HookScript("OnEnable", function() fs:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end)
    b:HookScript("OnDisable", function() fs:SetTextColor(C.off[1], C.off[2], C.off[3]) end)
    return b
end

-- case à cocher du jeu ; le libellé est cliquable
function Kit.Check(parent, label)
    local c = CreateFrame("CheckButton", nil, parent)
    c:SetSize(17, 17)
    local back = c:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    if not crop(back, "checkbox-minimal") then
        fill(back, C.well)
        Kit.Border(c, { 0.45, 0.33, 0.18 }, 1)
    end
    c:SetCheckedTexture(Kit.WHITE)
    local ck = c:GetCheckedTexture()
    if ck then
        ck:ClearAllPoints()
        if crop(ck, "checkmark-minimal") then
            ck:SetAllPoints()
        else
            ck:SetPoint("TOPLEFT", 4, -4)
            ck:SetPoint("BOTTOMRIGHT", -4, 4)
            ck:SetVertexColor(1, 0.82, 0, 1)
        end
    end
    local fs = Kit.Text(c, 12)
    fs:SetPoint("LEFT", c, "RIGHT", 6, 0)
    fs:SetText(label or "")
    c.label = fs
    local w = ceil(Kit.TextWidth(fs)) + 12
    local hl = c:CreateTexture(nil, "BORDER")
    hl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    hl:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", w + 20, 0)
    if not crop(hl, "options_list_hover") then hl:SetColorTexture(1, 1, 1, 0.07) end
    c:SetHitRectInsets(0, -w, -2, -2)
    c.hover = hl                                  -- Kit.Glow(c, c.hover) : après les SetScript de l'appelant
    return c
end

-- barre de défilement du jeu (rail et curseur gris, chevrons aux deux bouts) ; step = pas des chevrons
function Kit.ScrollBar(parent, step)
    local sb = CreateFrame("Slider", nil, parent)
    sb:SetOrientation("VERTICAL")
    sb:EnableMouse(true)
    sb:SetWidth(8)
    local track = sb:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    if not crop(track, "!minimal-scrollbar-small-track-middle") then track:SetColorTexture(1, 1, 1, 0.08) end
    sb:SetThumbTexture(Kit.WHITE)
    local thumb = sb:GetThumbTexture()
    if thumb then
        thumb:SetSize(8, 34)
        if not crop(thumb, "minimal-scrollbar-small-thumb-middle", 0, 1, 0.1, 0.16) then
            thumb:SetVertexColor(0.4, 0.4, 0.4, 1)
        end
        if thumb.SetDesaturated then thumb:SetDesaturated(true) end
    end
    for i = 1, 2 do
        local b = CreateFrame("Button", nil, sb)
        b:SetSize(14, 9)
        b:SetPoint(i == 1 and "BOTTOM" or "TOP", sb, i == 1 and "TOP" or "BOTTOM", 0, i == 1 and 2 or -2)
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        if crop(t, i == 1 and "minimal-scrollbar-arrow-top" or "minimal-scrollbar-arrow-bottom") then
            if t.SetDesaturated then t:SetDesaturated(true) end
        else
            t:Hide()
        end
        b:SetScript("OnClick", function() sb:SetValue((sb:GetValue() or 0) + (i == 1 and -step or step)) end)
    end
    return sb
end

---------------------------------------------------------------------------
-- Lignes, icônes, barre de temps
---------------------------------------------------------------------------
-- couches d'une ligne de liste : bande alternée du jeu, gagnant (doré du jeu), alerte (orange qui s'efface), survol
function Kit.RowLights(row)
    local function tex(atlas, sub, c)
        local t = row:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:SetAllPoints()
        if not atlas or not crop(t, atlas) then t:SetColorTexture(c[1], c[2], c[3], c[4]) end
        return t
    end
    local stripe = { tex("auctionhouse-rowstripe-1", 0, { 1, 1, 1, 0.03 }), tex("auctionhouse-rowstripe-2", 0, { 0, 0, 0, 0 }) }
    local win = tex("auctionhouse-ui-row-select", 2, { 0.5, 0.38, 0, 0.3 })
    win:SetBlendMode("ADD")
    win:SetAlpha(0.6)
    local alert = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    alert:SetAllPoints()
    alert:SetTexture(Kit.WHITE)
    local w = C.warn
    if alert.SetGradient and CreateColor then
        alert:SetGradient("HORIZONTAL", CreateColor(w[1], w[2], w[3], 0.34), CreateColor(w[1], w[2], w[3], 0.06))
    else
        alert:SetVertexColor(w[1], w[2], w[3], 0.18)
    end
    local bar = row:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    bar:SetWidth(2)
    fill(bar, w)
    local hover = tex("auctionhouse-ui-row-highlight", 3, { 0.1, 0.2, 0.6, 0.3 })
    hover:SetBlendMode("ADD")
    row.hover = hover                             -- Kit.Glow(row, row.hover) : après les SetScript de l'appelant
    function row:SetLights(index, winner, suspect)
        stripe[1]:SetShown(index % 2 == 1)
        stripe[2]:SetShown(index % 2 == 0)
        win:SetShown(winner and true or false)
        alert:SetShown(suspect and not winner and true or false)
        bar:SetShown(suspect and true or false)
    end
end

-- couleur de qualité du jeu ; bleu et violet à peine éclaircis : nos noms sont petits
function Kit.Quality(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if not c then return 1, 1, 1 end
    local k = (q == 3 or q == 4) and 0.18 or 0
    return c.r + (1 - c.r) * k, c.g + (1 - c.g) * k, c.b + (1 - c.b) * k
end

-- icône d'objet : image du jeu + bord du jeu à la couleur de la qualité ; f:SetItem(texture, qualité, terminé)
-- small : fin bord gris des listes du jeu, sans couleur
local EDGE = { [0] = "gray", "white", "green", "blue", "purple", "orange", "artifact", "account" }
function Kit.Icon(parent, size, small)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(size, size)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
    local edge = f:CreateTexture(nil, "OVERLAY")
    local o = size * 0.06
    edge:SetPoint("TOPLEFT", -o, o)
    edge:SetPoint("BOTTOMRIGHT", o, -o)
    local plain
    function f:SetItem(texture, quality, faded)
        self.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.icon:SetDesaturated(faded and true or false)
        self.icon:SetAlpha(faded and 0.6 or 1)
        local ok = crop(edge, small and "auctionhouse-itemicon-small-border"
            or "dressingroom-itemborder-small-" .. (EDGE[quality or 1] or "white"))
        edge:SetShown(ok)
        edge:SetAlpha(faded and 0.45 or 0.9)
        if plain then plain:SetShown(not ok) end
        if not ok then
            plain = plain or Kit.Border(f, C.mut, 1)
            local r, g, b = Kit.Quality(quality)
            for i = 1, 4 do plain[i]:SetColorTexture(r, g, b, faded and 0.4 or 0.9) end
        end
    end
    return f
end

-- temps restant : barre d'incantation du jeu, fine et assombrie ; b:SetValue(0-1)
function Kit.TimerBar(parent, height)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(height)
    local function parts(a) return { { a, 0, 0.03, 5 }, { a, 0.03, 0.97 }, { a, 0.97, 1, 5 } } end
    local rail = Kit.Three(b, parts("ui-castingbar-background"), "BACKGROUND")
    if rail then
        rail:SetVertexColor(0.35, 0.35, 0.35, 1)
    else
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        fill(bg, C.well)
    end
    local bar = b:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT", 2, -2)               -- 2 px à l'intérieur : ne dépasse pas du bord
    bar:SetPoint("BOTTOMLEFT", 2, 2)
    local has = crop(bar, "ui-castingbar-filling-standard")
    if has then bar:SetVertexColor(0.80, 0.68, 0.50) else fill(bar, { 0.62, 0.46, 0.12 }) end
    local frame = Kit.Three(b, parts("ui-castingbar-frame"), "ARTWORK")
    if frame then frame:SetAlpha(0.8) end
    local now = 0
    local function draw()
        local w = max(0, (b:GetWidth() or 0) - 4) * now
        bar:SetShown(w >= 1)
        if w < 1 then return end
        bar:SetWidth(w)
        if has then crop(bar, "ui-castingbar-filling-standard", 0, now, 0, 1) end
    end
    function b:SetValue(v)
        now = min(1, max(0, v or 0))
        draw()
    end
    b:SetScript("OnSizeChanged", draw)
    draw()
    return b
end
