-- FR-RL-092 AC-06: a look of a newer version falls back to the default.
before_load(function() forge.setSaved("RaidLedgerDB", { look = "neon" }) end)

test("FR-RL-092 AC-06 an unknown saved look shows the default", function()
    forge.slash("/ledger settings")
    expect(forge.english(forge.text("RaidLedgerDesign"))).toBe("LOOK: BLUE")
    expect(forge.saved("RaidLedgerDB").look).toBeNil()
    expect(forge.errors()).toEqual({})
end)
