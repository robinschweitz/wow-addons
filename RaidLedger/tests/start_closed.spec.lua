-- FR-RL-067: the ledger window starts closed at login, even if it was open
-- when the player logged out; a /reload keeps it as it was.
before_load(function()
    forge.setSaved("RaidLedgerDB", { window = { open = true } })   -- open at the last logout
end)

test("FR-RL-067 at login the window is closed; /ledger opens it", function()
    expect("RaidLedgerFrame").toBeHidden()
    forge.slash("/ledger")
    expect("RaidLedgerFrame").toBeShown()
end)

test("FR-RL-067 a /reload keeps the open window open", function()
    forge.reload()
    expect("RaidLedgerFrame").toBeShown()
end)

test("FR-RL-067 a /reload keeps the closed window closed", function()
    forge.slash("/ledger")                -- closes it again
    expect("RaidLedgerFrame").toBeHidden()
    forge.reload()
    expect("RaidLedgerFrame").toBeHidden()
    expect(#forge.errors()).toBe(0)
end)
