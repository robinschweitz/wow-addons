-- FR-RL-088 (wow-addons#64, AC-01, AC-05, AC-10, AC-11), seen from the group's
-- ledger: a newcomer's raid never replaces the group's.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local WEEK = 7 * 86400
local OLD

before_load(function()
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    local at = time() - WEEK
    OLD = "Tester-" .. at
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Bob" }, editorsRaid = true })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function receive(message, sender) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender or "Lead") end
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
local function chat(text) return string.find(table.concat(forge.english(forge.chat()), "\n"), text, 1, true) ~= nil end

local function hello(raid, group, sender)
    receive("H;2.13.0;1;" .. raid .. ";;" .. group .. ";", sender)
    forge.advance(1, 0.25)
end

test("FR-RL-088 AC-01 an empty ledger does not take over the raid a new editor brought along", function()
    forge.leader(true)
    forge.raid({ { name = "Tester", rank = 2 }, "Bob", "Cara" })
    lootMaster(1)
    forge.advance(12, 0.25)
    hello("Bob-" .. (time() - WEEK), "0", "Bob")
    expect(db().session).toBeNil()
end)

test("FR-RL-088 AC-05 the group's raid is not replaced, also not by one that started later", function()
    award(20513, "Cara")
    local mine = db().session
    forge.advance(300, 1)
    hello("Bob-" .. (time() - 60), "0", "Bob")
    hello("Bob-" .. (time() - WEEK), "1", "Bob")
    expect(db().session).toBe(mine)
end)

test("FR-RL-088 AC-10 AC-11 a raider's hello, a malformed key and one from the future change nothing", function()
    local mine = db().session
    hello("Cara-" .. (time() - 1), "1", "Cara")              -- Cara is no editor
    hello("Bob-" .. (time() + 400), "1", "Bob")
    hello("Bob-" .. (time() - 1) .. "|cffff0000", "1", "Bob")
    hello("Bob-" .. (time() - 1), "x", "Bob")
    receive("H;2.13.0;1;Bob-" .. (time() - 1) .. ";;1;nonsense", "Bob")
    forge.advance(1, 0.25)
    expect(db().session).toBe(mine)
end)

test("FR-RL-088 an editor's newer raid of the group is followed from the hello, and nothing is lost", function()
    local mine, newer = db().session, "Bob-" .. (time() - 1)
    hello(newer, "1", "Bob")
    expect(db().session).toBe(newer)
    expect(#raidOf(mine).history).toBe(1)
end)
