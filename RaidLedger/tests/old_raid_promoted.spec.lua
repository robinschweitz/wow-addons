-- FR-RL-088 (wow-addons#64, AC-01, AC-05, AC-06, AC-12): a player with last
-- week's raid joins and becomes master looter before tonight's raid reached them.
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
local function mark() return #forge.addonMessages() end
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
local function lootMaster(index) forge.stub("GetLootMethod", function() return "master", nil, index end) end
local function award(item, name)
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonLoot")
    forge.masterLoot({ "Tester", "Bob", "Cara" })
    forge.openLoot({ { id = item } })
    forge.type("RaidLedgerRecipient", name)
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.25)                                 -- the client's loot line confirms it
    forge.closeLoot()
end
local function questions()
    local n = 0
    for _, popup in ipairs(forge.popups()) do if popup.which == "RAIDLEDGER_OLD_RAID" then n = n + 1 end end
    return n
end
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end
local function awardFrom(session, id, sender, item)
    receive(table.concat({ "A", session, sender, id, 1, time() - 1000 + id, item or 20513, "", "Bob", "given", 1,
        "ms", 50, 1, 100, "Bob", 1, "", "21:00" }, ";"), sender)
end

local TONIGHT

test("FR-RL-088 becoming master looter sends nothing of the old raid, also not when asked", function()
    forge.advance(10, 0.25)                                  -- logged in without a group
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    lootMaster(2)
    forge.advance(12, 0.25)
    lootMaster(1)                                            -- Tester is the master looter now
    local before = mark()
    receive("Q;-;Lead")
    receive("M;" .. OLD .. ";Tester;Tester;1")
    forge.advance(70, 0.25)                                  -- also past the overview each minute
    expect(sentSince(0, "A;")).toEqual({})
    expect(sentSince(0, "L;")).toEqual({})
    expect(sentSince(0, "V;")).toEqual({})
    expect(sentSince(0, "O;")).toEqual({})
    expect(#sentSince(before, "HQ;")).toBe(1)                -- it asks which raid the group is on
    local hellos = sentSince(before, "H;")
    expect(string.find(hellos[#hellos], ";" .. OLD .. ";;0;", 1, true) ~= nil).toBe(true)
end)

test("FR-RL-088 the master looter's own ledger switches as soon as tonight's raid is known", function()
    TONIGHT = "Lead-" .. (time() - 3600)
    receive("H;2.13.0;1;" .. TONIGHT .. ";;1;")
    forge.advance(1, 0.25)
    expect(db().session).toBe(TONIGHT)
    expect(#raidOf(OLD).history).toBe(1)                     -- nothing is lost
    expect(chat("now following Lead's raid; yours is kept under HISTORY.")).toBe(true)
    awardFrom(TONIGHT, 1, "Lead")
    awardFrom(TONIGHT, 2, "Lead", 21281)
    expect(#db().history).toBe(2)
end)

test("FR-RL-088 their next award is the third one of tonight's raid, without a question", function()
    local before = mark()
    award(20513, "Cara")
    forge.advance(2, 0.25)
    expect(db().session).toBe(TONIGHT)
    expect(#db().history).toBe(3)
    expect(questions()).toBe(0)
    expect(#sentSince(before, "A;" .. TONIGHT .. ";Tester;")).toBe(1)
end)
