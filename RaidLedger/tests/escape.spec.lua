-- FR-RL-096 (wow-addons#48, point 7): ESC closes every window and menu of the ledger.
-- The client's ESC (TOGGLEGAMEMENU) calls CloseSpecialWindows, which hides each shown
-- frame named in UISpecialFrames and returns whether it closed any.
local function escape()
    local closed = false
    for _, name in ipairs(UISpecialFrames) do
        local frame = _G[name]
        if frame and frame:IsShown() then frame:Hide() closed = true end
    end
    return closed
end

test("FR-RL-096 ESC closes the window, and a second ESC is free for the game menu", function()
    forge.slash("/ledger")
    expect(RaidLedgerFrame:IsShown()).toBeTruthy()
    expect(escape()).toBe(true)
    expect(RaidLedgerFrame:IsShown()).toBeFalsy()
    expect(escape()).toBe(false)
    forge.slash("/ledger")
    expect(RaidLedgerFrame:IsShown()).toBeTruthy()
end)

test("FR-RL-096 ESC closes an open menu too", function()
    forge.click("RaidLedgerRaidButton")
    forge.click("RaidLedgerWhisperInvites")
    expect(RaidLedgerNameMenu:IsShown()).toBeTruthy()
    escape()
    expect(RaidLedgerNameMenu:IsShown()).toBeFalsy()
end)

test("FR-RL-096 every window and menu of the ledger on the screen is listed", function()
    local listed = {}
    for _, name in ipairs(UISpecialFrames) do
        expect(_G[name]).toBeTruthy()
        listed[name] = true
    end
    for _, frame in ipairs({ UIParent:GetChildren() }) do
        local name = frame:GetName()
        -- The loot method reminder and the minimap button are buttons, not windows.
        if name and string.find(name, "^RaidLedger") and frame:GetObjectType() ~= "Button" and frame:IsMouseEnabled() then
            expect(listed[name] and name).toBe(name)
        end
    end
    expect(#forge.errors()).toBe(0)
end)
