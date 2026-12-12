-- FR-RL-069 (owner decision 2026-12-07, review on PR #16): NEW RAID sets the
-- ITEM RULES window back to its defaults, so a collector left on does not hand
-- out the next raid's loot at once. Reopening a saved raid changes nothing.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Alice" }, editorsRaid = true })   -- this ledger's player and Alice, whose ledger sends, are editors (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function lastPopup()
    local popups = forge.popups()
    return popups[#popups]
end

local function setEverything()
    forge.slash("/ledger collect on")
    forge.slash("/ledger collect Heiler")
    forge.slash("/ledger rule add 50274 Tank")
    forge.slash("/ledger rule add 50231 Dps")
    forge.slash("/ledger rule on")
    forge.slash("/ledger rule announce off")
    local rules = db().rules
    expect(rules.collect).toBe(true)
    expect(forge.english(rules.collector)).toBe("Heiler")
    expect(rules.enabled).toBe(true)
    expect(rules.quiet).toBe(true)
    expect(forge.english(rules.items[50274].name)).toBe("Tank")
    expect(forge.english(rules.blood)).toBe("Dps")
end

-- award: one award in the current raid, so NEW RAID saves the raid under HISTORY.
local function award()
    table.insert(db().history, 1, { id = 900, item = CREST, itemID = 20513, recipient = "Alice", state = "given",
        spec = "ms", confirmed = true, at = time(), time = "20:00", rolls = 1 })
end

test("FR-RL-069 NEW RAID sets every item rule back to its default", function()
    forge.raid({ "Tester", "Alice", "Heiler", "Tank", "Dps" })
    forge.masterLoot({ "Tester", "Alice", "Heiler", "Tank", "Dps" })
    setEverything()
    local before = #forge.chat()
    forge.slash("/ledger newraid confirm")
    local rules = db().rules
    expect(rules.collect).toBeNil()
    expect(rules.collector).toBeNil()
    expect(rules.enabled).toBeNil()
    expect(rules.quiet).toBeNil()
    expect(rules.items[50274]).toBeNil()
    expect(rules.blood).toBeNil()
    local said = {}
    for i = before + 1, #forge.chat() do table.insert(said, forge.chat()[i]) end
    expect(forge.english(said)).toContain("RaidLedger: the item rules are back to their defaults (collector and shard rule off, no names).")
    expect(#forge.errors()).toBe(0)
end)

test("FR-RL-069 reopening a saved raid keeps the item rules", function()
    award()                                  -- this raid has an award, so NEW RAID saves it
    forge.slash("/ledger newraid confirm")
    expect(#db().raids).toBe(1)
    setEverything()
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonHistory")
    forge.click("RaidLedgerRaidRow1")
    forge.click("RaidLedgerRaidReopen")
    expect(forge.english(lastPopup().which)).toBe("RAIDLEDGER_REOPEN_RAID")
    StaticPopupDialogs["RAIDLEDGER_REOPEN_RAID"].OnAccept(nil, lastPopup().data)
    local rules = db().rules
    expect(rules.collect).toBe(true)
    expect(forge.english(rules.collector)).toBe("Heiler")
    expect(rules.enabled).toBe(true)
    expect(forge.english(rules.blood)).toBe("Dps")
    expect(#forge.errors()).toBe(0)
end)

-- Owner, 2026-12-08 (PR #23): before the first boss kill there is no loot, but
-- the master looter may already set the rules (collector on). Following
-- another ledger's raid then (its sync answer) keeps them; only NEW RAID
-- resets them.
test("FR-RL-069 following another ledger's raid after NEW RAID keeps the item rules", function()
    forge.slash("/ledger newraid confirm")
    setEverything()
    local newer = "Alice-" .. (time() + 60)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", table.concat({ "A", newer, "Alice", 1, 1, time(), 20513, "", "Alice",
        "given", 1, "ms", 50, 1, 100, "Alice", 1, "", "21:00" }, ";"), "RAID", "Alice")
    expect(db().session).toBe(newer)
    local rules = db().rules
    expect(rules.collect).toBe(true)
    expect(forge.english(rules.collector)).toBe("Heiler")
    expect(rules.enabled).toBe(true)
    expect(forge.english(rules.blood)).toBe("Dps")
    expect(#forge.errors()).toBe(0)
end)
