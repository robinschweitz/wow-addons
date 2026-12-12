-- Loot rules decided by the user: the first /rnd counts, and ties go to a
-- tie-break announced to the group in which only the tied players may roll.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester" }, editorsRaid = true })   -- this ledger's player is an editor (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function sentTo(chatType, needle)
    for _, m in ipairs(forge.sent()) do
        if forge.english(m.chatType) == chatType and string.find(forge.english(m.message), needle, 1, true) then return true end
    end
    return false
end

test("FR-RL-044 a re-roll does not replace a player's first roll", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll("Alice", 42)
    forge.roll("Bob", 50)
    forge.roll("Alice", 99)               -- re-roll: ignored
    forge.advance(31, 0.25)
    expect(forge.english(forge.chat())).toContain("won by Bob (50)")
    forge.closeLoot()
    forge.slash("/ledger clear")
end)

test("FR-RL-045 a tie on the top roll starts a raid tie-break among the tied players only", function()
    forge.raid({ { name = "Alice", rank = 2 }, "Bob", "Cara" })
    forge.fire("CHAT_MSG_ADDON", "FLLedger", "E;" .. time() .. ";Alice,Tester", "RAID", "Alice")   -- an editor here (FR-RL-055)
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll("Alice", 97)
    forge.roll("Bob", 97)
    forge.roll("Cara", 20)
    forge.advance(31, 0.25)
    expect(sentTo("RAID", "tie between Alice and Bob (97)")).toBe(true)
    expect(sentTo("RAID", "won by")).toBe(false)
    forge.roll("Cara", 100)               -- not in the tie-break: ignored
    forge.roll("Alice", 12)
    forge.roll("Bob", 64)
    forge.advance(16, 0.25)
    expect(sentTo("RAID", "won by Bob (64)")).toBe(true)
end)

test("FR-RL-045 a tie-break can itself tie and repeats", function()
    forge.closeLoot()
    forge.slash("/ledger clear")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll("Alice", 50)
    forge.roll("Bob", 50)
    forge.advance(31, 0.25)
    forge.roll("Alice", 33)
    forge.roll("Bob", 33)
    forge.advance(16, 0.25)
    forge.roll("Alice", 80)
    forge.roll("Bob", 5)
    forge.advance(16, 0.25)
    expect(sentTo("RAID", "won by Alice (80)")).toBe(true)
end)
