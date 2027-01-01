-- FR-RL-088 (wow-addons#64, AC-04): the raid leader pressed NEW RAID before the invites.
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
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end
local function awardFrom(session, id, sender, item)
    receive(table.concat({ "A", session, sender, id, 1, time() - 1000 + id, item or 20513, "", "Bob", "given", 1,
        "ms", 50, 1, 100, "Bob", 1, "", "21:00" }, ";"), sender)
end

local NEW

test("FR-RL-088 the leader's empty new raid is named in the hello once there is a group", function()
    forge.advance(10, 0.25)
    forge.slash("/ledger newraid confirm")
    NEW = "Tester-" .. time()
    forge.advance(60, 0.25)
    forge.leader(true)
    forge.raid({ { name = "Tester", rank = 2 }, "Bob", "Cara" })
    forge.slash("/ledger allow Bob")
    forge.advance(8, 0.25)
    expect(db().session).toBe(NEW)
    local hellos = sentSince(0, "H;")
    expect(string.find(hellos[#hellos], ";" .. NEW .. ";;1;", 1, true) ~= nil).toBe(true)
end)

test("FR-RL-088 last week's raid of an editor does not replace it; an award for it is taken", function()
    receive("H;2.13.0;1;" .. OLD .. ";;0;", "Bob")
    awardFrom("Bob-" .. (time() - WEEK), 1, "Bob")           -- an older RaidLedger still sends it
    forge.advance(1, 0.25)
    expect(db().session).toBe(NEW)
    awardFrom(NEW, 2, "Bob")
    expect(#db().history).toBe(1)
end)
