-- FR-RL-088 (wow-addons#64, AC-08): the raid the player closed alone is the one
-- the group is still on: they go back to it.
local START

before_load(function()
    START = time() - 3600
    forge.item(20513, { name = "Abyssal Crest", link = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r", quality = 4 })
    forge.setSaved("RaidLedgerDB", { session = "Lead-" .. START, startedAt = START, nextID = 0, raids = {},
        history = { { id = 1, rev = 1, origin = "Lead", itemID = 20513, item = "item:20513", recipient = "Bob",
            state = "given", confirmed = true, spec = "ms", at = START, time = "20:15" } } })
end)

test("FR-RL-088 a raid closed by NEW RAID alone comes back when the group is on it", function()
    forge.advance(10, 0.25)
    forge.slash("/ledger newraid confirm")
    forge.advance(2, 0.25)
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob" })
    forge.advance(2, 0.25)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "H;2.13.0;1;Lead-" .. START .. ";;1;", "RAID", "Lead")
    forge.advance(1, 0.25)
    expect(forge.saved("RaidLedgerDB").session).toBe("Lead-" .. START)
    expect(#forge.saved("RaidLedgerDB").history).toBe(1)
end)
