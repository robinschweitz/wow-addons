-- FR-RL-092 AC-06: the look is saved for the account and is there after a login.
before_load(function() forge.setSaved("RaidLedgerDB", { look = "elvui" }) end)

test("FR-RL-092 AC-06 the saved look is drawn from the login on, and after a reload", function()
    forge.slash("/ledger settings")
    expect(forge.english(forge.text("RaidLedgerDesign"))).toBe("LOOK: ELVUI")
    expect(RaidLedgerFrame:GetBackdrop().edgeFile).toBe("Interface\\Buttons\\WHITE8X8")
    forge.slash("/ledger look classic")
    forge.reload()
    forge.slash("/ledger settings")
    expect(RaidLedgerFrame:GetBackdrop().edgeFile).toBe("Interface\\DialogFrame\\UI-DialogBox-Border")
    expect(forge.errors()).toEqual({})
end)
