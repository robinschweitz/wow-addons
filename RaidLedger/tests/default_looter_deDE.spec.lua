-- FR-RL-086 AC-12: the German line with a 12-letter name fits, and its menu too.
before_load(function() forge.locale("deDE", {}) end)

test("FR-RL-086 AC-12 the German ITEM RULES window fits a 12-letter name", function()
    local names = { { name = "Tester", rank = 2 }, "Schattenherz" }
    for i = 1, 23 do names[#names + 1] = "Waldläufer" .. string.char(96 + i) end
    forge.raid(names)
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.frame("RaidLedgerFrame"):Show()
    forge.slash("/ledger settings")
    forge.click("RaidLedgerRulesButton")
    expect(forge.text("RaidLedgerMasterLooter")).toBe("PLÜNDERMEISTER: (automatisch)")
    forge.slash("/ledger looter Schattenherz")
    expect(forge.text("RaidLedgerMasterLooter")).toBe("PLÜNDERMEISTER: Schattenherz")
    expect(forge.layoutIssues("RaidLedgerRulesWindow")).toEqual({})
    forge.sketch("rules-master-looter", "RaidLedgerRulesWindow")
    forge.click("RaidLedgerMasterLooter")
    expect(forge.layoutIssues("RaidLedgerNameMenu")).toEqual({})
    expect(forge.rect("RaidLedgerNameMenu").top <= forge.rect(UIParent).top).toBe(true)
    forge.sketch("rules-master-looter-menu", "RaidLedgerNameMenu")
end)
