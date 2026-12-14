-- FR-RL-083 (robinschweitz/wow-addons#25): NEW RAID on an editor's ledger resets the raid
-- for the whole group at once (N, MSG-RL-16). Other ledgers close their raid under HISTORY
-- and follow the new raid before any loot, also with awards of their own, and every ledger
-- notes who reset the raid. NEW RAID by a player who is no editor stays local.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    -- This ledger's player (Tester) and Cara are on the list (FR-RL-055).
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Cara" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end

local function awardFrom(session, origin, id, recipient, at)
    receive(table.concat({ "A", session, origin, id, 1, at or (time() - 100 + id), 20513, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";"), origin)
end

local function saved(session)
    for _, raid in ipairs(db().raids or {}) do
        if raid.session == session then return raid end
    end
end

-- resets: the N messages this ledger sent since message `from`.
local function resets(from)
    local found = {}
    for i = (from or 0) + 1, #forge.addonMessages() do
        local m = forge.addonMessages()[i].message
        if string.sub(m, 1, 2) == "N;" then table.insert(found, m) end
    end
    return found
end

local function said(text)
    for _, line in ipairs(forge.chat()) do
        if string.find(forge.english(line), text, 1, true) then return true end
    end
end

-- An award of this ledger's own in the current raid, so it has something to keep.
local function ownAward()
    table.insert(db().history, 1, { id = 900, item = CREST, itemID = 20513, recipient = "Alice", state = "given",
        spec = "ms", confirmed = true, at = time(), time = "20:00", rolls = 1 })
end

test("FR-RL-083 AC-01 the master looter's NEW RAID starts the new raid at once and tells the group", function()
    forge.raid({ "Tester", "Bob", "Cara", "Dave" })
    forge.masterLoot({ "Tester", "Bob", "Cara", "Dave" })    -- Tester is the master looter
    forge.advance(1, 0.25)
    local old = "Tester-" .. (time() - 3600)
    db().session = old
    ownAward()
    local from = #forge.addonMessages()
    forge.slash("/ledger newraid confirm")
    forge.advance(10, 0.25)
    expect(string.find(db().session or "", "^Tester%-%d+$")).toBeTruthy()
    expect(db().session ~= old).toBe(true)
    expect(#db().history).toBe(0)
    local sent = resets(from)
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("N;" .. db().session)
    expect(forge.english(saved(old).closedBy)).toBe("Tester")
end)

test("FR-RL-083 AC-01 a ledger follows the master looter's new raid at once, with awards of its own", function()
    forge.raid({ "Bob", "Tester", "Cara", "Dave" })
    forge.masterLoot({ "Bob", "Tester", "Cara", "Dave" })    -- Bob is the master looter now
    forge.advance(1, 0.25)
    local current = db().session
    ownAward()
    local new = "Bob-" .. time()
    receive("N;" .. new, "Bob")
    expect(db().session).toBe(new)
    expect(#db().history).toBe(0)
    expect(saved(current)).toBeTruthy()
    expect(forge.english(saved(current).closedBy)).toBe("Bob")
    expect(said("Bob started a new raid for the whole group")).toBe(true)
    -- The closed raid does not come back with another ledger's sync answer.
    awardFrom(current, "Dave", 7, "Dave")
    expect(db().session).toBe(new)
end)

test("FR-RL-083 AC-06 HISTORY shows who reset a raid", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonHistory")
    forge.click("RaidLedgerRaidRow1")
    expect(forge.findText("reset by Bob", true)).toBeTruthy()
end)

test("FR-RL-083 AC-02 an editor who is not the master looter resets the raid for everyone", function()
    local current = db().session
    ownAward()
    local new = "Cara-" .. (time() + 5)
    receive("N;" .. new, "Cara")
    expect(db().session).toBe(new)
    expect(forge.english(saved(current).closedBy)).toBe("Cara")
end)

test("FR-RL-083 AC-03 NEW RAID by a raider who is no editor stays local", function()
    receive("E;" .. (time() + 60) .. ";Cara", "Cara")        -- Tester is no longer on the list
    forge.advance(10, 0.25)
    local from = #forge.addonMessages()
    forge.slash("/ledger newraid confirm")
    forge.advance(10, 0.25)
    expect(#resets(from)).toBe(0)
    expect(db().session).toBeNil()                           -- the new raid starts with its first loot, as before
end)

test("FR-RL-083 AC-05 without N the master looter's first award of the new raid is followed as before", function()
    local new = "Bob-" .. (time() + 20)
    awardFrom(new, "Bob", 1, "Dave", time() + 21)
    expect(db().session).toBe(new)
end)

test("FR-RL-083 AC-07 in a party with no listed editor NEW RAID stays local", function()
    forge.raid({})
    forge.party({ "Bob", "Cara" })
    forge.advance(1, 0.25)
    receive("E;" .. (time() + 120) .. ";", "Cara")
    local from = #forge.addonMessages()
    forge.slash("/ledger newraid confirm")
    forge.advance(10, 0.25)
    expect(#resets(from)).toBe(0)
end)

-- Review of PR #55 (WEM1, 2026-12-14).
test("FR-RL-083 a ledger without a raid keeps the new raid when the old one comes back", function()
    forge.raid({ "Bob", "Tester", "Cara" })
    forge.masterLoot({ "Bob", "Tester", "Cara" })             -- Bob is the master looter
    forge.advance(1, 0.25)
    db().session, db().history, db().closedSession, db().oldBefore = nil, {}, nil, nil   -- a fresh ledger
    local new = "Bob-" .. time()
    receive("N;" .. new, "Bob")
    expect(db().session).toBe(new)
    awardFrom("Bob-" .. (time() - 3600), "Bob", 7, "Dave")    -- a sync answer from last week's raid
    expect(db().session).toBe(new)
end)

test("FR-RL-083 an item still to be rolled stays with the raid N closes, not in BEUTE", function()
    forge.raid({ "Bob", { name = "Tester", rank = 2 }, "Cara" })   -- Tester leads the raid and may start rolls
    forge.masterLoot({ "Bob", "Tester", "Cara" })             -- Bob is the master looter
    forge.advance(1, 0.25)
    db().session = "Tester-" .. (time() - 1800)
    ownAward()
    forge.frame("RaidLedgerFrame"):Show()
    forge.ns().rollBagItem(CREST)                            -- an item from the bags, its roll in BEUTE
    forge.advance(1, 0.25)
    forge.click("RaidLedgerTabButtonLoot")
    expect(forge.findText("Abyssal Crest", true)).toBeTruthy()
    receive("N;Bob-" .. (time() + 1), "Bob")
    forge.click("RaidLedgerTabButtonLoot")
    forge.advance(1, 0.25)
    expect(forge.findText("Abyssal Crest", true)).toBeFalsy()
end)

test("FR-RL-083 the NEW RAID question says when it resets the whole group", function()
    local function question()
        forge.slash("/ledger newraid")
        local popups = forge.popups()
        expect(popups[#popups].which).toBe("RAIDLEDGER_NEW_RAID")
        return forge.english(forge.frame("StaticPopupDialogs").RAIDLEDGER_NEW_RAID.text)
    end
    forge.raid({ "Tester", "Bob", "Cara" })
    forge.masterLoot({ "Tester", "Bob", "Cara" })             -- Tester is the master looter
    forge.advance(1, 0.25)
    expect(question()).toBe("Start a new raid for the whole group? Every ledger in the group keeps the current raid under HISTORY.")
    forge.stub("GetNumRaidMembers", function() return 0 end)   -- alone: the old question
    forge.stub("GetNumPartyMembers", function() return 0 end)
    expect(question()).toBe("Start a new raid? The current raid is kept under HISTORY.")
end)
