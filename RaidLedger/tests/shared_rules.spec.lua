-- FR-RL-082 (robinschweitz/wow-addons#36, decided 2026-12-13): the item rules are one
-- rule set that every editor's ledger shares with the group (MSG-RL-15). A ledger takes
-- the newest rule set of an editor and uses it as its own; the master looter's ledger
-- hands out loot by it. Every change is logged under the player who made it (FR-RL-075).
local SHARD = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r"
local corpses = 0

before_load(function()
    -- This ledger's player (Tester, the master looter) and Alice are editors (FR-RL-055).
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Alice" }, editorsRaid = true })
    forge.item(50274, { name = "Shadowfrost Shard", link = SHARD, quality = 4 })
    forge.stub("UNKNOWNOBJECT", "Unknown")
end)

local function db() return forge.saved("RaidLedgerDB") end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end

-- sent: the rule sets this ledger sent since message `from`.
local function sent(from)
    local found = {}
    for i = (from or 0) + 1, #forge.addonMessages() do
        local m = forge.addonMessages()[i].message
        if string.sub(m, 1, 2) == "G;" then table.insert(found, m) end
    end
    return found
end

local function ruleLines()
    local found = {}
    for _, entry in ipairs(db().log or {}) do
        if entry.kind == "rules" then table.insert(found, entry) end
    end
    return found
end

local function lootCorpse(items)
    corpses = corpses + 1
    forge.unit("mouseover", false)
    forge.unit("target", false)
    forge.unit("target", { name = "Lord Marrowgar", guid = string.format("0xF130008F05%06X", corpses), dead = true,
        isPlayer = false })
    forge.openLoot(items)
    forge.advance(0.1)
end

local function inRaid()
    forge.raid({ "Tester", "Alice", "Bob", "Tank" })
    forge.masterLoot({ "Tester", "Alice", "Bob", "Tank" })
    forge.advance(1, 0.25)
end

test("FR-RL-082 a rule change by hand is shared with the group and logged", function()
    inRaid()
    local from = #forge.addonMessages()
    forge.slash("/ledger rule add 50274 Tank")
    forge.advance(1, 0.25)
    local shared = sent(from)
    expect(#shared).toBe(1)
    expect(string.find(shared[1], "^G;%d+;000;;Tank;$")).toBeTruthy()
    forge.slash("/ledger rule on")
    forge.advance(1, 0.25)
    shared = sent(from)
    expect(#shared).toBe(2)
    expect(string.find(shared[2], "^G;%d+;100;;Tank;$")).toBeTruthy()
    -- Each change has a newer time than the one before it.
    expect(tonumber(string.match(shared[2], "^G;(%d+);")) > tonumber(string.match(shared[1], "^G;(%d+);"))).toBe(true)
    local lines = ruleLines()
    expect(#lines).toBe(2)
    expect(forge.english(lines[1].by)).toBe("Tester")
end)

test("FR-RL-082 AC-01 an editor's rule set is taken: the master looter hands out by it and logs it", function()
    forge.slash("/ledger newraid confirm")
    inRaid()
    receive("G;" .. (time() + 10) .. ";100;;Bob;", "Alice")
    expect(db().rules.enabled).toBe(true)
    expect(forge.english(db().rules.items[50274].name)).toBe("Bob")
    local lines = ruleLines()
    expect(forge.english(lines[1].by)).toBe("Alice")
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerTabButtonLog")
    expect(forge.english(forge.text("RaidLedgerLogRow1"))).toContain("Alice: rules: collector off, shards Bob, blood Bob")
    expect(forge.english(forge.text("RaidLedgerLogRow1Kind"))).toBe("RULES")
    lootCorpse({ { id = 50274 } })
    expect(#forge.awards()).toBe(1)
    expect(forge.english(forge.awards()[1].candidate)).toBe("Bob")
    forge.closeLoot()
end)

test("FR-RL-082 AC-03 an older rule set changes nothing", function()
    local before, lines = db().rules.items[50274].name, #ruleLines()
    receive("G;1000;000;;Tank;", "Alice")
    expect(db().rules.items[50274].name).toBe(before)
    expect(db().rules.enabled).toBe(true)
    expect(#ruleLines()).toBe(lines)
end)

test("FR-RL-082 the collector and the blood player are shared too", function()
    receive("G;" .. (time() + 20) .. ";011;Tank;Bob;Alice", "Alice")
    local rules = db().rules
    expect(rules.enabled).toBeNil()
    expect(rules.quiet).toBe(true)
    expect(rules.collect).toBe(true)
    expect(forge.english(rules.collector)).toBe("Tank")
    expect(forge.english(rules.blood)).toBe("Alice")
end)

test("FR-RL-082 AC-05 a ledger shares its rules with its hello", function()
    local from = #forge.addonMessages()
    receive("HQ;Tester", "Alice")                         -- Alice asks this ledger to say hello
    forge.advance(10, 0.25)                               -- the outbox sends one message at a time
    local shared = sent(from)
    expect(#shared).toBe(1)
    expect(string.find(shared[1], "^G;%d+;011;Tank;Bob;Alice$")).toBeTruthy()
end)

test("FR-RL-082 AC-06 NEW RAID on an editor's ledger resets the rules for the group", function()
    local from = #forge.addonMessages()
    forge.slash("/ledger newraid confirm")
    forge.advance(10, 0.25)
    local shared = sent(from)
    expect(#shared).toBe(1)
    expect(string.find(shared[1], "^G;%d+;000;;;$")).toBeTruthy()
    expect(db().rules.collect).toBeNil()
end)

test("FR-RL-082 a ledger that is no editor shares nothing and takes the next editor's rules after its NEW RAID", function()
    -- Alice leads and is the master looter now, and her list leaves Tester out.
    forge.raid({ "Alice", "Tester", "Bob", "Tank" })
    forge.masterLoot({ "Alice", "Tester", "Bob", "Tank" })
    forge.advance(1, 0.25)
    receive("E;" .. (time() + 40) .. ";Alice", "Alice")
    local from = #forge.addonMessages()
    forge.slash("/ledger rule add 50274 Tank")             -- refused: Tester is no editor
    forge.advance(1, 0.25)
    expect(#sent(from)).toBe(0)
    local at = time() + 60
    receive("G;" .. at .. ";100;;Bob;", "Alice")
    expect(db().rules.enabled).toBe(true)
    forge.slash("/ledger newraid confirm")
    forge.advance(1, 0.25)
    expect(#sent(from)).toBe(0)                             -- its reset stays local
    expect(db().rules.enabled).toBeNil()
    receive("G;" .. at .. ";100;;Bob;", "Alice")           -- the same rule set again, after the local reset
    expect(db().rules.enabled).toBe(true)
end)

test("FR-RL-082 AC-02 MSG-RL-15 a rule set from a player who is no editor changes nothing", function()
    local before, lines = forge.english(db().rules.items[50274].name), #ruleLines()
    receive("G;" .. (time() + 100) .. ";000;;Tank;", "Bob")
    expect(forge.english(db().rules.items[50274].name)).toBe(before)
    expect(#ruleLines()).toBe(lines)
end)

test("FR-RL-082 a name typed in the ITEM RULES window is shared once the player stops typing", function()
    forge.raid({ "Tester", "Alice", "Bob", "Tank" })
    forge.masterLoot({ "Tester", "Alice", "Bob", "Tank" })
    receive("E;" .. (time() + 70) .. ";Tester,Alice", "Alice")   -- Tester is an editor again
    forge.advance(10, 0.25)
    local from = #forge.addonMessages()
    forge.slash("/ledger rules")
    forge.frame("RaidLedgerRulesWindow"):Show()
    forge.type("RaidLedgerRuleName", "Heiler")
    forge.advance(0.5, 0.25)
    expect(#sent(from)).toBe(0)                            -- still typing
    forge.advance(10, 0.25)
    local shared = sent(from)
    expect(#shared).toBe(1)
    expect(string.find(shared[1], ";Heiler;", 1, true)).toBeTruthy()
end)

test("FR-RL-082 a collector without a name is shared as this ledger's player", function()
    local from = #forge.addonMessages()
    forge.slash("/ledger collect off")
    forge.slash("/ledger collect me")
    forge.slash("/ledger collect on")
    forge.advance(10, 0.25)
    local shared = sent(from)
    expect(string.find(shared[#shared], "^G;%d+;%d%d1;Tester;", 1)).toBeTruthy()
end)
