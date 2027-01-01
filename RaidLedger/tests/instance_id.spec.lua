-- FR-RL-077: old and new raids by the raid instance's ID (Robin's review of
-- PR #23, owner decisions 2026-12-08, issue #33). The file is the master
-- looter's ledger. The client's instance functions are stubbed: the server
-- binds the player at the first boss kill (system line INSTANCE_SAVED), and
-- RequestRaidInfo() answers with UPDATE_INSTANCE_INFO (wotlk-client
-- src/world/Instances.ts, WorldApi.ts after Wow.exe 0x52bb10, 0x4ff2c0, 0x51a8c0).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local ICC = "Icecrown Citadel"

-- locks: what GetSavedInstanceInfo lists; inside: the instance the player is in (nil: the open world).
local locks, inside, requested = {}, nil, 0

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Bob", "Cara", "Dora" }, editorsRaid = true })   -- this player and the mates whose ledgers send are editors (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.stub("INSTANCE_SAVED", "You are now saved to this instance")
    forge.stub("RequestRaidInfo", function() requested = requested + 1 end)
    forge.stub("GetNumSavedInstances", function() return #locks end)
    forge.stub("GetSavedInstanceInfo", function(i)
        local l = locks[i]
        if not l then return nil, 0, nil, 0, false, false, 0, false, 0, "" end
        return l.name, l.low, l.reset, l.difficulty, true, false, l.high, true, l.players, ""
    end)
    forge.stub("GetInstanceInfo", function()
        if not inside then return nil, "none", 0, "", 0, 0, nil end
        return inside.name, "raid", inside.difficulty, "", inside.players, 0, true
    end)
    forge.stub("IsInInstance", function()
        if inside then return 1, "raid" end
        return nil, "none"
    end)
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

-- awardFrom: another ledger's award line; `instance` is field 21 (nil: an older RaidLedger without it).
local function awardFrom(session, origin, id, item, recipient, instance)
    local line = table.concat({ "A", session, origin, id, 1, time() - 100 + id, item, "", recipient, "given", 1,
        "ms", 50, 1, 100, recipient, 1, "", "21:00" }, ";")
    if instance then line = line .. ";;" .. instance end
    receive(line, origin)
end

local function saved(session)
    for _, raid in ipairs(db().raids or {}) do
        if raid.session == session then return raid end
    end
end

-- ICC 25 normal: difficulty 2 (difficulty + 1, as the client returns it).
local function lock(high, low, reset)
    return { name = ICC, high = high, low = low, reset = reset or 3 * 86400, difficulty = 2, players = 25 }
end

local function award(id, winner)
    forge.slash("/ledger clear")
    forge.openLoot({ { id = id } })
    forge.slash("/ledger start")
    forge.roll(winner, 70)
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    forge.advance(2, 0.25)
end

local function lastAward()
    local all = forge.addonMessages()
    for i = #all, 1, -1 do
        if string.sub(all[i].message, 1, 2) == "A;" then return all[i].message end
    end
end

test("FR-RL-077 the first boss kill's INSTANCE_SAVED line makes RaidLedger learn the instance's ID", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    forge.raid({ "Tester", "Bob", "Cara" })
    forge.advance(10, 0.5)
    inside = { name = ICC, difficulty = 2, players = 25 }
    local before = requested
    forge.fire("PLAYER_ENTERING_WORLD")
    expect(requested).toBe(before + 1)          -- entering a raid instance asks
    forge.fire("UPDATE_INSTANCE_INFO")
    expect(db().instance).toBe(nil)             -- not saved yet: no boss killed
    locks = { lock(7, 12345) }
    forge.fire("CHAT_MSG_SYSTEM", INSTANCE_SAVED)
    expect(requested).toBe(before + 2)
    forge.fire("UPDATE_INSTANCE_INFO")
    expect(db().instance).toBe("7:12345")       -- before any loot
end)

test("FR-RL-077 an award carries its raid's instance ID as field 21", function()
    award(20513, "Bob")
    expect(string.match(lastAward(), ";;7:12345;%d+$")).toBeTruthy()   -- field 20 empty, field 21 the ID
    -- Another lock of a later UPDATE_INSTANCE_INFO does not change the raid's ID (one ID per raid).
    locks = { lock(7, 12345), { name = "Naxxramas", high = 0, low = 99, reset = 86400, difficulty = 2, players = 25 } }
    forge.fire("UPDATE_INSTANCE_INFO")
    expect(db().instance).toBe("7:12345")
end)

-- The same evening: an assistant's raid of the same instance that started
-- before NEW RAID was pressed stays under HISTORY, although it started after
-- the closed raid (the start-time rule alone followed it).
test("FR-RL-077 after NEW RAID a raid with the closed raid's ID that started before the press stays old", function()
    local closed = db().session
    forge.advance(3600, 60)
    forge.slash("/ledger newraid confirm")
    expect(saved(closed).instance).toBe("7:12345")
    local assistant = "Bob-" .. (time() - 600)
    awardFrom(assistant, "Bob", 1, 21281, "Bob", "7:12345")
    expect(db().session == assistant).toBe(false)
    expect(#db().history).toBe(0)
    expect(saved(assistant)).toBeTruthy()
end)

-- A second evening in the same lock: NEW RAID starts a new raid, and the
-- lead's raid of tonight (started after the press) is followed.
test("FR-RL-077 a raid in the closed raid's lock that started after the press is followed", function()
    local lead = "Cara-" .. (time() + 60)
    awardFrom(lead, "Cara", 1, 20513, "Cara", "7:12345")
    expect(db().session).toBe(lead)
    expect(db().instance).toBe("7:12345")
end)

-- The lead's PC clock is 10 minutes behind: the start in its raid key looks
-- older than the raid this ledger closed, but its ID is the lock the player
-- is in, so it is followed.
test("FR-RL-077 a raid with the ID of the player's lock is followed although its start looks older", function()
    local closedStart = tonumber(string.match(db().session, "%-(%d+)$"))
    forge.advance(300, 60)
    forge.slash("/ledger newraid confirm")
    locks = { lock(7, 22222) }
    forge.fire("UPDATE_INSTANCE_INFO")
    local lead = "Bob-" .. (closedStart - 300)
    forge.stub("GetLootMethod", function() return "master", nil, 2 end)   -- Bob: in one lock the master looter's raid wins (FR-RL-088)
    awardFrom(lead, "Bob", 2, 21281, "Bob", "7:22222")
    expect(db().session).toBe(lead)
    expect(db().instance).toBe("7:22222")
end)

test("FR-RL-077 a raid whose lock RaidLedger saw reset stays under HISTORY", function()
    forge.slash("/ledger newraid confirm")
    inside = nil
    locks = { lock(7, 33333, 30) }
    forge.fire("UPDATE_INSTANCE_INFO")
    forge.advance(120, 60)
    locks = {}
    forge.fire("UPDATE_INSTANCE_INFO")
    local other = "Dora-" .. (time() + 60)     -- newer than everything: the start-time rule follows it
    forge.raid({ "Tester", "Bob", "Cara", "Dora" })
    awardFrom(other, "Dora", 1, 20513, "Dora", "7:33333")
    expect(db().session == other).toBe(false)
    expect(#db().history).toBe(0)
end)

test("FR-RL-077 a raid without an ID keeps the start-time rule", function()
    local older = "Cara-" .. (time() - 30 * 86400)
    awardFrom(older, "Cara", 2, 20513, "Cara")
    expect(db().session == older).toBe(false)
    local newer = "Bob-" .. (time() + 120)
    awardFrom(newer, "Bob", 3, 21281, "Bob")
    expect(db().session).toBe(newer)
    expect(db().instance).toBe(nil)
end)
