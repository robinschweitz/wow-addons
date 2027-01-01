-- The item-rules window (FR-RL-038) and test mode (FR-RL-041) register their frames with Addon Forge's
-- test bridge, so live acceptance plans can click them and judge what they show. The bridge is a
-- stand-in here that records each registration; the addon registers only when the bridge is loaded.
local registered = {}

before_load(function()
    ForgeTestBridge = {
        RegisterFrame = function(_, name, frame) registered[name] = frame end,
    }
end)

local RULES = {
    RaidLedgerRulesButton = "RaidLedgerRulesButton", RaidLedgerRulesWindow = "RaidLedgerRulesWindow",
    RaidLedgerRulesToggle = "RaidLedgerRulesToggle", RaidLedgerRulesAnnounce = "RaidLedgerRulesAnnounce",
    RaidLedgerRuleName = "RaidLedgerRuleName",
    RaidLedgerCollectToggle = "RaidLedgerCollectToggle", RaidLedgerCollectName = "RaidLedgerCollectName",
}

-- Since 2026-12-02 the window holds the shard rule and the collector (FR-RL-038 change, FR-RL-065).
test("FR-RL-038 FR-RL-065 the item-rules window registers the shard and collector controls", function()
    for name, global in pairs(RULES) do
        expect(registered[name]).toBeTruthy()
        expect(registered[name] == _G[global]).toBeTruthy()
    end
end)

test("FR-RL-041 test mode registers its header label and its test-rolls button", function()
    expect(registered.RaidLedgerTestMode == _G.RaidLedgerTestMode).toBeTruthy()
    expect(registered.RaidLedgerTestRolls == _G.RaidLedgerTestRolls).toBeTruthy()
    expect(registered.RaidLedgerTestMode).toBeTruthy()
end)

test("FR-RL-091 FR-RL-092 the settings' drop-downs and a check box are registered for live plans", function()
    for _, name in ipairs({ "RaidLedgerDesign", "RaidLedgerRollMode", "RaidLedgerMinimapToggle", "RaidLedgerNameMenu3Text" }) do
        expect(registered[name]).toBeTruthy()
        expect(registered[name] == _G[name]).toBeTruthy()
    end
end)
