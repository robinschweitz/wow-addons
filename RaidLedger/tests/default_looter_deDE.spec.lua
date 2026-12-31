-- FR-RL-086 AC-12: the German line with a 12-letter name fits, and its menu too.
before_load(function() forge.locale("deDE", {}) end)

test("FR-RL-086 AC-12 the German RAID tab fits a 12-letter name", function()
    local names = { { name = "Tester", rank = 2 }, "Schattenherz" }
    for i = 1, 23 do names[#names + 1] = "Waldläufer" .. string.char(96 + i) end
    forge.raid(names)
    forge.leader(true)
    forge.fire("RAID_ROSTER_UPDATE")
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerRaidButton")
    expect(forge.text("RaidLedgerMasterLooter")).toBe("PLÜNDERMEISTER: (automatisch)")
    forge.slash("/ledger looter Schattenherz")
    expect(forge.text("RaidLedgerMasterLooter")).toBe("PLÜNDERMEISTER: Schattenherz")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    local sort = forge.rect(forge.findText("GRUPPEN SORTIEREN"))
    expect(forge.rect("RaidLedgerMasterLooter").bottom).toBe(sort.bottom)
    expect(forge.rect("RaidLedgerMasterLooter").top).toBe(sort.top)
    forge.sketch("raid-master-looter", "RaidLedgerFrame")
    forge.click("RaidLedgerMasterLooter")
    expect(forge.layoutIssues("RaidLedgerNameMenu")).toEqual({})
    expect(forge.rect("RaidLedgerNameMenu").top <= forge.rect(UIParent).top).toBe(true)
    forge.sketch("raid-master-looter-menu", "RaidLedgerNameMenu")
end)
