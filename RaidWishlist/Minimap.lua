-- SPDX-License-Identifier: GPL-2.0-only
-- RaidWishlist minimap button: click opens or closes the window, drag moves the
-- button around the minimap; /wish minimap on|off shows or hides it.
-- Moved from RaidWishlist.lua (#60); the other files reach it through ns.minimap.
local _, ns = ...
local L = ns.L
local wl = ns.wl
local Wishlist, close, ensureDatabase, refresh, say =
    wl.Wishlist, wl.close, wl.ensureDatabase, wl.refresh, wl.say

local MINIMAP_RADIUS = 80
local MinimapButton = CreateFrame("Button", "RaidWishlistMinimapButton", Minimap)
MinimapButton:SetWidth(31)
MinimapButton:SetHeight(31)
MinimapButton:SetFrameStrata("MEDIUM")
MinimapButton:SetFrameLevel(8)
MinimapButton:RegisterForClicks("LeftButtonUp")
MinimapButton:RegisterForDrag("LeftButton")
MinimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local minimapIcon = MinimapButton:CreateTexture(nil, "BACKGROUND")
minimapIcon:SetTexture("Interface\\Icons\\INV_Misc_Note_02")
minimapIcon:SetWidth(20)
minimapIcon:SetHeight(20)
minimapIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
minimapIcon:SetPoint("TOPLEFT", MinimapButton, "TOPLEFT", 7, -5)
local minimapBorder = MinimapButton:CreateTexture(nil, "OVERLAY")
minimapBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
minimapBorder:SetWidth(53)
minimapBorder:SetHeight(53)
minimapBorder:SetPoint("TOPLEFT", MinimapButton, "TOPLEFT", 0, 0)

local function placeMinimapButton()
    local db = ensureDatabase()
    local angle = math.rad(db.minimapAngle or 200)
    MinimapButton:ClearAllPoints()
    MinimapButton:SetPoint("CENTER", Minimap, "CENTER", MINIMAP_RADIUS * math.cos(angle), MINIMAP_RADIUS * math.sin(angle))
    if db.minimapHidden then MinimapButton:Hide() else MinimapButton:Show() end
end

local function toggleWindow()
    if Wishlist:IsShown() then
        Wishlist:Hide()
    else
        refresh()
        Wishlist:Show()
    end
end

MinimapButton:SetScript("OnClick", toggleWindow)
MinimapButton:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local centerX, centerY = Minimap:GetCenter()
        if not centerX then return end
        local cursorX, cursorY = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        ensureDatabase().minimapAngle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
        placeMinimapButton()
    end)
end)
MinimapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
MinimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("RaidWishlist")
    GameTooltip:AddLine(L["Click: open or close your wishlist"], 1, 1, 1)
    GameTooltip:AddLine(L["Drag: move this button"], 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
MinimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function setMinimapButton(show)
    ensureDatabase().minimapHidden = not show or nil
    placeMinimapButton()
    say(show and L["minimap button shown."] or L["minimap button hidden; /wish minimap on brings it back."])
end

ns.minimap = {
    MINIMAP_RADIUS = MINIMAP_RADIUS, MinimapButton = MinimapButton, minimapIcon = minimapIcon,
    minimapBorder = minimapBorder, placeMinimapButton = placeMinimapButton,
    toggleWindow = toggleWindow, setMinimapButton = setMinimapButton,
}
