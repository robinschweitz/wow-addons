-- FR-RL-088 (wow-addons#64, AC-07): the player was offline when an editor pressed NEW
-- RAID, and the new raid is still empty.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local WEEK = 7 * 86400
local OLD

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    local at = time() - WEEK
    OLD = "Tester-" .. at
    forge.setSaved("RaidLedgerDB", { session = OLD, startedAt = at, nextID = 1, raids = {},
        history = { { id = 1, rev = 1, origin = "Tester", itemID = 20513, item = CREST, recipient = "Bob", state = "given",
            confirmed = true, spec = "ms", roll = 50, low = 1, high = 100, winner = "Bob", at = at, time = "20:15" } } })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead") end
local function sentSince(before, start)
    local out = {}
    for i, m in ipairs(forge.addonMessages()) do
        if i > before and string.sub(m.message, 1, string.len(start)) == start then table.insert(out, m.message) end
    end
    return out
end
local function raidOf(session)
    if db().session == session then return db() end
    for _, raid in ipairs(db().raids) do if raid.session == session then return raid end end
end
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end

test("FR-RL-088 a missed NEW RAID is made up for by the hello, although the new raid is empty", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })                -- logs in, still in the raid
    forge.advance(12, 0.25)
    expect(db().session).toBe(OLD)
    expect(#sentSince(0, "HQ;")).toBe(1)
    local new = "Lead-" .. (time() - 600)
    receive("H;2.13.0;1;" .. new .. ";;1;")
    forge.advance(1, 0.25)
    expect(db().session).toBe(new)
    expect(#db().history).toBe(0)
    expect(#raidOf(OLD).history).toBe(1)
end)
