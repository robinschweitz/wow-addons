-- FR-RL-093: the REGELN tab holds everything that decides who may edit, who
-- gets the loot and which rolls count; EINSTELLUNGEN keeps the rest.
local NAMES = {
    "Tester", "Schattenherz", "Morgenröte", "Eisenfaust", "Lichtbringer", "Donnerhuf", "Nachtfalke",
    "Feuerherz", "Sturmwind", "Blutmond", "Grimmbart", "Silberpfeil", "Frostbeule", "Dunkelwald",
    "Kriegsschrei", "Heiligenlied", "Steinhaut", "Waldläuferin", "Zornesglut", "Mondsichel",
    "Knochenmann", "Seelenfänger", "Glutfaust", "Runenwächter", "Elfenstaub",
}
local RULES = { "RaidLedgerEditorName", "RaidLedgerMasterLooter", "RaidLedgerCollectToggle", "RaidLedgerCollectName",
    "RaidLedgerRulesToggle", "RaidLedgerRulesAnnounce", "RaidLedgerRuleName", "RaidLedgerRuleBlood", "RaidLedgerRollMode",
    "RaidLedgerRollSeconds", "RaidLedgerTieSeconds", "RaidLedgerApplyTimers", "RaidLedgerRulesTell" }
local OWN = { "RaidLedgerMinimapToggle", "RaidLedgerLootButtonOption", "RaidLedgerScaleUp", "RaidLedgerSync", "RaidLedgerDesign" }

local function visible(name) return forge.frame(name):IsVisible() and true or false end

test("FR-RL-093 AC-01 the tab sits before the settings and holds every rule", function()
    forge.raid({ { name = "Tester", rank = 2 }, "Alice" })
    forge.leader(true)
    forge.frame("RaidLedgerFrame"):Show()
    expect(forge.english(forge.text("RaidLedgerRulesButton"))).toBe("RULES")
    expect(RaidLedgerRulesButton:GetLeft() > RaidLedgerRaidButton:GetRight()).toBe(true)
    expect(RaidLedgerRulesButton:GetRight() < RaidLedgerSettingsButton:GetLeft()).toBe(true)
    expect(RaidLedgerSettingsButton:GetRight() < RaidLedgerFrame:GetRight() - 16).toBe(true)
    forge.click("RaidLedgerRulesButton")
    for _, name in ipairs(RULES) do expect({ name, visible(name) }).toEqual({ name, true }) end
    for _, name in ipairs(OWN) do expect({ name, visible(name) }).toEqual({ name, false }) end
end)

test("FR-RL-093 AC-02 the settings keep the window's options and who has the addon", function()
    forge.click("RaidLedgerSettingsButton")
    for _, name in ipairs(RULES) do expect({ name, visible(name) }).toEqual({ name, false }) end
    for _, name in ipairs(OWN) do expect({ name, visible(name) }).toEqual({ name, true }) end
    expect(visible("RaidLedgerGroupCell1_1")).toBe(true)
end)

test("FR-RL-093 AC-03 BEUTE's rules line and /ledger rules open the tab", function()
    forge.click("RaidLedgerTabButtonLoot")
    forge.click("RaidLedgerRulesOpen")
    expect(visible("RaidLedgerRulesWindow")).toBe(true)
    expect(visible("RaidLedgerRulesOpen")).toBe(false)
    RaidLedgerFrame:Hide()
    forge.slash("/ledger rules")
    expect(visible("RaidLedgerRulesWindow")).toBe(true)
end)

test("FR-RL-093 AC-04 a change made elsewhere shows on the open tab at once", function()
    forge.slash("/ledger collect Alice")
    forge.slash("/ledger collect on")
    forge.slash("/ledger rollmode focus")
    forge.slash("/ledger looter Alice")
    forge.slash("/ledger allow Bob")
    expect(forge.text("RaidLedgerCollectName")).toBe("Alice")
    expect(forge.english(forge.text("RaidLedgerCollectToggle"))).toBe("COLLECT: ON")
    expect(forge.english(forge.text("RaidLedgerRollMode"))).toBe("ROLLS: FOCUS")
    expect(forge.english(forge.text("RaidLedgerMasterLooter"))).toBe("MASTER LOOTER: Alice")
    expect(forge.text("RaidLedgerEditor2")).toBe("Bob")
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-093 AC-05 who may not edit sees the rules but cannot switch them", function()
    forge.stub("IsRaidLeader", function() return nil end)
    forge.raid({ { name = "Tester" }, { name = "Alice", rank = 2 } })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "E;" .. (time() + 100) .. ";Alice", "RAID", "Alice")
    forge.click("RaidLedgerRulesButton")
    for _, name in ipairs({ "RaidLedgerCollectToggle", "RaidLedgerRulesToggle", "RaidLedgerRulesAnnounce" }) do
        expect({ name, forge.frame(name):IsEnabled() and forge.frame(name):IsEnabled() ~= 0 or false }).toEqual({ name, false })
    end
    expect(forge.text("RaidLedgerCollectName")).toBe("Alice")
end)

test("FR-RL-093 AC-06 a full raid with long names and a full editor list fits, also in a wider window", function()
    local members = {}
    for i, name in ipairs(NAMES) do members[i] = { name = name, subgroup = math.ceil(i / 5), rank = i == 1 and 2 or 0 } end
    forge.raid(members)
    forge.leader(true)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "E;" .. (time() + 200) .. ";Tester", "RAID", "Alice")
    forge.slash("/ledger newraid confirm")
    for i = 2, 10 do forge.slash("/ledger allow " .. NAMES[i]) end
    forge.slash("/ledger collect Schattenherz")
    forge.slash("/ledger looter Schattenherz")
    forge.slash("/ledger rule add 50274 Waldläuferin")
    forge.slash("/ledger rule add 50231 Runenwächter")
    forge.click("RaidLedgerRulesButton")
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    forge.sketch("rules-tab-" .. GetLocale(), RaidLedgerFrame)
    RaidLedgerFrame:SetWidth(1000)
    forge.advance(0.1)
    expect(forge.layoutIssues(RaidLedgerFrame)).toEqual({})
    expect(#forge.errors()).toBe(0)
end)
