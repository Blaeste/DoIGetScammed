-- Do I Get Scammed? : bouton rond autour de la minimap (sur le modèle de RateMe).
-- Clic gauche = fenêtre, clic droit = options, glisser = déplacer. Nommé DoIGetScammedMinimapButton (repéré par MiniDock).
local ADDON, ns = ...
local L, D = ns.L, ns.D
local M = {}
ns.Minimap = M

local LOGO = "Interface\\AddOns\\DoIGetScammed\\Logo"   -- logo carré (infobulle)
local LOGO_ROUND = LOGO .. "Round"                        -- LogoRound.tga : version ronde, pour ce bouton

local function Position(b)
    local angle = math.rad(D.db.settings.minimapAngle or 220)
    local radius = (Minimap:GetWidth() / 2) + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function M:Create()
    if self.button then return end
    local b = CreateFrame("Button", "DoIGetScammedMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(LOGO_ROUND)     -- image entière, sans recadrage : elle est déjà ronde
    icon:SetSize(21, 21)
    icon:SetPoint("TOPLEFT", 6, -5)
    b.icon = icon                   -- lu par MiniDock

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            if ns.OpenOptions then ns.OpenOptions() end
        elseif ns.UI then
            ns.UI:Toggle()
        end
    end)

    b:SetScript("OnDragStart", function(s)
        s:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            D.db.settings.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
            Position(s)
        end)
    end)
    b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)

    b:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
        GameTooltip:AddLine("|T" .. LOGO .. ":16|t Do I Get Scammed?")
        GameTooltip:AddLine(L["Clic gauche : ouvrir/fermer la fenêtre"], 1, 1, 1)
        GameTooltip:AddLine(L["Clic droit : options"], 1, 1, 1)
        GameTooltip:AddLine(L["Glisser : déplacer le bouton"], 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.button = b
end

-- appelée au chargement et quand le réglage « minimap » change
function M:Update()
    if not D.db then return end
    self:Create()
    if D.db.settings.minimap then
        Position(self.button)
        self.button:Show()
    else
        self.button:Hide()
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() M:Update() end)
