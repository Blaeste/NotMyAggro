-- Not My Aggro : bouton de la minimap (nommé « ...MinimapButton » pour que MiniDock le range tout seul)
-- Ici « Minimap » est toujours la carte du jeu ; notre module est ns.Minimap.
local ADDON, ns = ...
local A, L = ns.A, ns.L

local M = {}
ns.Minimap = M

local NEXT_MODE = { visual = "numeric", numeric = "both", both = "visual" }

local function Position(b)
    local angle = math.rad(A.db.settings.minimapAngle)
    local r = Minimap:GetWidth() / 2 + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function ShowTooltip(b)
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine("|T" .. A.LOGO .. ":16|t " .. A.TITLE)
    GameTooltip:AddLine(string.format(L["Affichage : %s"], ns.Options:ModeLabel(A.db.settings.mode)), 1, 0.82, 0.35)
    local _, status, blocked = ns.Plates:Status()
    GameTooltip:AddLine(status, 1, blocked and 0.55 or 1, blocked and 0.25 or 1, true)
    GameTooltip:AddLine(L["Clic gauche : options"], 1, 1, 1)
    GameTooltip:AddLine(L["Clic droit : affichage suivant"], 1, 1, 1)
    GameTooltip:AddLine(L["Glisser : déplacer le bouton"], 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function FollowCursor(b)
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    A.db.settings.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
    Position(b)
end

function M:Init()
    if self.button then return end
    local b = CreateFrame("Button", "NotMyAggroMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(A.LOGO_ROUND)
    icon:SetSize(21, 21)
    icon:SetPoint("TOPLEFT", 6, -5)
    b.icon = icon                                -- MiniDock reprend cette icône dans sa liste
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            local s = A.db.settings
            s.mode = NEXT_MODE[s.mode] or "visual"
            A:SettingsChanged()                  -- met aussi l'infobulle à jour (Refresh)
            A.Print(string.format(L["Affichage : %s"], ns.Options:ModeLabel(s.mode)))
        else
            ns.Options:Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(s)
        GameTooltip:Hide()
        s:SetScript("OnUpdate", FollowCursor)
    end)
    b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
    b:SetScript("OnHide", function(s) s:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.button = b
    self:Refresh()
end

function M:Refresh()
    local b = self.button
    if not b then return end
    if A.db.settings.minimap then
        Position(b)
        b:Show()
        if GameTooltip:IsOwned(b) then ShowTooltip(b) end
    else
        b:Hide()
    end
end
