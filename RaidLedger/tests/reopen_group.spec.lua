-- FR-RL-088, MSG-RL-17: CONTINUE THIS RAID by an editor holds for the group, because
-- the older raid would no longer win by itself.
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
local function mark() return #forge.addonMessages() end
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

test("FR-RL-088 an editor's reopened raid is followed and the newer one does not come back", function()
    forge.raid({ "Tester", { name = "Lead", rank = 2 }, "Bob", "Cara" })
    forge.advance(12, 0.25)
    local first, second = "Lead-" .. (time() - 3600), "Lead-" .. (time() - 60)
    awardFrom(first, 1, "Lead")
    receive("N;" .. second)
    expect(db().session).toBe(second)
    receive("R;" .. first .. ";Lead;1")
    expect(db().session).toBe(first)
    expect(#db().history).toBe(1)
    receive("H;2.13.0;1;" .. second .. ";;1;", "Bob")        -- a hello from before the reopening
    forge.advance(1, 0.25)
    expect(db().session).toBe(first)
end)

test("MSG-RL-17 malformed: a wrong name, key, mark or field count changes nothing", function()
    local mine, key = db().session, "Lead-" .. (time() - 7200)
    receive("R;" .. key .. ";Bob;1")
    receive("R;" .. key .. ";Lead;2")
    receive("R;" .. key .. ";Lead;1;x")
    receive("R;" .. key .. ";Lead")                          -- an older ledger's line for wishlists
    receive("R;|cffff0000x;Lead;1")
    receive("R;Lead-" .. (time() + 4000) .. ";Lead;1")
    receive("R;;Lead;1")
    expect(db().session).toBe(mine)
end)

test("MSG-RL-17 unauthorized: a raider who is no editor changes nothing", function()
    local mine = db().session
    receive("R;Cara-" .. (time() - 10) .. ";Cara;1", "Cara")
    expect(db().session).toBe(mine)
end)

test("MSG-RL-17 this ledger's own reopening tells the group", function()
    forge.slash("/ledger newraid confirm")
    forge.advance(3, 0.25)
    local before, old = mark(), db().raids[1]
    StaticPopupDialogs["RAIDLEDGER_REOPEN_RAID"].OnAccept(nil, old)
    forge.advance(2, 0.25)
    expect(sentSince(before, "R;")).toEqual({ "R;" .. old.session .. ";Tester;1" })
end)
