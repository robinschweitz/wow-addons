-- FR-RL-070: BEUTE's first line says who gets loot by rule.
-- FR-RL-071: TELL THE RAID says it once in the group's chat.
-- (Owner decisions 2026-12-07.)
before_load(function()
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

local function line() return forge.english(forge.text("RaidLedgerRulesLine")) end

local function told(text)
    local found = 0
    for _, m in ipairs(forge.sent()) do
        if forge.english(m.message) == text then found = found + 1 end
    end
    return found
end

test("FR-RL-070 BEUTE's first line shows the collector, shard and blood players", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Heiler", "Tank", "Dps" })
    forge.masterLoot({ "Tester", "Heiler", "Tank", "Dps" })
    forge.click("RaidLedgerTabButtonLoot")
    expect("RaidLedgerRulesLine").toBeShown()
    expect(line()).toBe("Collector: off   Shards: off   Blood: off")
    forge.slash("/ledger collect on")
    expect(line()).toBe("Collector: Tester   Shards: off   Blood: off")
    forge.slash("/ledger collect Heiler")
    forge.slash("/ledger rule add 50274 Tank")
    forge.slash("/ledger rule on")
    expect(line()).toBe("Collector: Heiler   Shards: Tank   Blood: Tank")
    forge.slash("/ledger rule add 50231 Dps")
    expect(line()).toBe("Collector: Heiler   Shards: Tank   Blood: Dps")
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-070 a click on the line opens ITEM RULES, another one closes it", function()
    forge.click("RaidLedgerRulesOpen")
    expect("RaidLedgerRulesWindow").toBeShown()
    forge.click("RaidLedgerRulesOpen")
    expect(forge.shown("RaidLedgerRulesWindow")).toBe(false)
    forge.hover("RaidLedgerRulesOpen")
    local tip = forge.english(table.concat(forge.tooltip(), "\n"))
    for _, text in ipairs({ "MASTER LOOTER: (automatic)", "Collector: Heiler", "Shards: Tank", "Blood: Dps" }) do
        expect(tip).toContain(text)
    end
end)

test("FR-RL-071 TELL THE RAID says who gets the loot, once, on a click", function()
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    expect("RaidLedgerRulesTell").toBeShown()
    expect(told("[Loot] Master looter: Tester, collector: Heiler, shards: Tank, blood: Dps, rolls: enhanced.")).toBe(0)
    forge.click("RaidLedgerRulesTell")
    expect(told("[Loot] Master looter: Tester, collector: Heiler, shards: Tank, blood: Dps, rolls: enhanced.")).toBe(1)
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-071 with group loot and every rule off it says none and off", function()
    forge.slash("/ledger newraid confirm")      -- resets the item rules (FR-RL-069)
    forge.stub("GetLootMethod", function() return "group" end)
    forge.click("RaidLedgerRulesTell")
    expect(told("[Loot] Master looter: none, collector: off, shards: off, blood: off, rolls: enhanced.")).toBe(1)
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-070 the line and the loot list fit a full raid with long German-length names", function()
    local names = { "Tester" }
    for i = 2, 25 do names[i] = string.format("Langername%02d", i) end
    forge.raid(names)
    forge.slash("/ledger collect on")
    forge.slash("/ledger collect Langername02")
    forge.slash("/ledger rule add 50274 Langername03")
    forge.slash("/ledger rule add 50231 Langername04")
    forge.slash("/ledger rule on")
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    expect(#forge.errors()).toBe(0)
end)

-- Live run 8a230e8c581f: both windows sat in one strata, so ITEM RULES opened
-- behind the main window.
test("FR-RL-070 ITEM RULES opens in front of the main window", function()
    local order = { MEDIUM = 1, HIGH = 2, DIALOG = 3, FULLSCREEN = 4, FULLSCREEN_DIALOG = 5 }
    local main, window = forge.frame("RaidLedgerFrame"), forge.frame("RaidLedgerRulesWindow")
    expect(order[window:GetFrameStrata()] > order[main:GetFrameStrata()]).toBe(true)
end)
