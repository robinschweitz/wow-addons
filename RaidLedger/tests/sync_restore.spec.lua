-- A master looter whose SavedVariables were lost (client crash) starts from an
-- empty ledger: awards restored from the group must keep their numbers, and new
-- awards must not reuse them.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Alice" }, editorsRaid = true })   -- this ledger's player and Alice, whose ledger restores it, are editors (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

test("restored awards keep their numbers and new awards continue after them", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Alice", "Bob" })
    expect(forge.saved("RaidLedgerDB").nextID).toBe(0)
    local session = "Tester-" .. (time() - 600)
    forge.fire("CHAT_MSG_ADDON", "FLLedger",
        "A;" .. session .. ";Tester;7;2;1281052900;20513;;Bob;given;1;ms;61;1;100;Bob;1;;21:00", "RAID", "Alice")
    expect(forge.saved("RaidLedgerDB").history[1].id).toBe(7)
    expect(forge.english(forge.saved("RaidLedgerDB").session)).toBe(session)
    forge.openLoot({ { id = 20513 } })
    forge.type("RaidLedgerRecipient", "Alice")
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    expect(forge.saved("RaidLedgerDB").history[1].id).toBe(8)
end)

test("NFR-RL-003 a new raid's key is the player's name and the time it started, as the specs write them", function()
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger roll 20513")
    local name, at = string.match(forge.saved("RaidLedgerDB").session, "^(%a+)%-(%d+)$")
    expect(name).toBe("Tester")
    expect(string.len(at)).toBe(10)
    expect(tonumber(at) >= time() - 5 and tonumber(at) <= time()).toBe(true)
end)
