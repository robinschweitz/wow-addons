-- FR-RL-073: an award won with a focus roll keeps its focus tally on the other ledgers.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local SESSION = "Alice-1281052000"

test("FR-RL-073 a shared focus award stays a focus award", function()
    forge.raid({ "Alice", "Bob" })
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger allow Alice")
    forge.advance(20, 0.5)                   -- hellos and the editor list go out first
    forge.fire("CHAT_MSG_ADDON", "FLLedger",
        "A;" .. SESSION .. ";Alice;1;1;1281052900;20513;;Bob;given;1;fr;150;101;200;Bob;1;;12:01", "RAID", "Alice")
    forge.advance(1, 0.25)
    expect(#db().history).toBe(1)
    expect(db().history[1].spec).toBe("fr")
    expect(db().history[1].low).toBe(101)
end)
