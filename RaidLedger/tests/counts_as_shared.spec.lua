-- FR-RL-079 rule 5 on the other ledgers (Robin's review of wow-addons#51): a focus set by hand uses up
-- none of the two focus wins there either, also when the next roll runs on another editor's ledger.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Alice" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function roster() return forge.ns().core.roster end

local function rollFor(rolls, before)
    forge.click("RaidLedgerTabButtonLoot")
    forge.slash("/ledger clear")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    for _, r in ipairs(rolls) do forge.roll(r[1], r[2], r[3], r[4]) end
    if before then before() end
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    forge.advance(10, 0.25)
    return db().history[1]
end

-- otherLedger hands this ledger's messages after `mark` back as Alice's: what her ledger would have
-- sent for the same awards. Returns her copy of award `id` (numbered 100 higher).
local function otherLedger(mark, id)
    local all, sent = forge.addonMessages(), {}
    for i = mark + 1, #all do sent[#sent + 1] = all[i].message end
    for _, message in ipairs(sent) do
        local kind, session, number, rest = string.match(message, "^([AL]);([^;]*);[^;]*;(%d+);(.*)$")
        if kind and tonumber(number) == id then
            forge.fire("CHAT_MSG_ADDON", "FLLedger", table.concat({ kind, session, "Alice", 100 + id, rest }, ";"), "RAID", "Alice")
        end
    end
    for _, record in ipairs(db().history) do
        if record.id == 100 + id then return record end
    end
end

test("FR-RL-079 the raid rolls focus", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ { name = "Tester", rank = 2 }, "Alice", "Bob", "Cara", "Dora", "Emil" })

    forge.slash("/ledger rollmode focus")
    forge.advance(10, 0.25)
end)

test("FR-RL-079 a roll recounted as focus before the award uses up none on the other ledgers", function()
    local mark = #forge.addonMessages()
    local record = rollFor({ { "Cara", 40 }, { "Bob", 30 } }, function() forge.slash("/ledger count Cara fr") end)
    expect(record.spec).toBe("fr")
    expect(roster().focusWon("Cara")).toBe(0)
    local copy = otherLedger(mark, record.id)
    expect(copy.spec).toBe("fr")
    expect(#copy.rollLog).toBe(2)
    expect(roster().focusWon("Cara")).toBe(0)
end)

test("FR-RL-079 a roll recounted on the award reaches the other ledgers, and uses up none", function()
    local mark = #forge.addonMessages()
    local record = rollFor({ { "Dora", 40 }, { "Bob", 90 } })
    forge.click("RaidLedgerTabButtonAwards")
    forge.clickText(string.format("#%d  %s  %s", record.id, record.time, CREST))
    forge.slash("/ledger count Dora fr")
    expect(record.recipient).toBe("Dora")
    forge.advance(10, 0.25)
    local copy = otherLedger(mark, record.id)
    expect(copy.recipient).toBe("Dora")
    local kind
    for _, r in ipairs(copy.rollLog) do if r.name == "Dora" then kind = r.kind end end
    expect(kind).toBe("fr")
    expect(roster().focusWon("Dora")).toBe(0)
end)

test("FR-RL-079 a focus roll the player really rolled still uses up one, also after a correction and back", function()
    local mark = #forge.addonMessages()
    local record = rollFor({ { "Emil", 150, 101, 200 } })
    expect(roster().focusWon("Emil")).toBe(1)
    expect(otherLedger(mark, record.id).spec).toBe("fr")
    expect(roster().focusWon("Emil")).toBe(2)
    mark = #forge.addonMessages()
    record = rollFor({ { "Bob", 150, 101, 200 } }, function()
        forge.slash("/ledger count Bob ms")
        forge.slash("/ledger count Bob fr")
    end)
    expect(roster().focusWon("Bob")).toBe(1)
    otherLedger(mark, record.id)
    expect(roster().focusWon("Bob")).toBe(2)
end)

test("FR-RL-079 the mark survives a second ledger that passes the log on", function()
    local hooks = forge.ns().syncHooks
    for _, record in ipairs(db().history) do
        if record.origin == "Alice" and record.recipient == "Cara" then
            expect(table.concat(hooks.encodeLog(record), " ")).toContain("Cara,140,101,200,1,h,")
        end
    end
end)
