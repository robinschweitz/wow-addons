-- FR-RL-087 (wow-addons#63): every item keeps the date and time it was looted,
-- apart from the time its award was recorded. BEUTE and VERGABEN show it, and
-- the other ledgers get it with the award (MSG-RL-1 field 22).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOME = "|cffa335ee|Hitem:21281:0:0:0:0:0:0:0:60|h[Grimoire of Shadow Bolt]|h|r"
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Weiheabzeichen des Bezwingers]|h|r"
local SESSION = "Alice-1281059000"
local WEEK = 7 * 86400

before_load(function()
    -- The test corpse stands for a boss kill: only boss loot reaches BEUTE (FR-RL-074).
    forge.stub("UnitClassification", function() return "worldboss" end)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(21281, { name = "Grimoire of Shadow Bolt", link = TOME, quality = 4 })
    forge.item(52025, { name = "Weiheabzeichen des Bezwingers", link = TOKEN, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end
-- Loot times are the realm's clock (its wall clock counted as UTC); award times are this PC's.
local function shown(at) return date("!" .. forge.ns().L["%m/%d %H:%M"], at) end
local function now() return forge.ns().lootTime.now() end
local function recordedLine(at)
    local pc = time()
    return string.format(forge.L("Recorded: %s"), shown(at + now() - (pc - pc % 60)))
end

local function tooltipOf(frame)
    forge.hover(frame)
    local out = {}
    for _, l in ipairs(forge.tooltip()) do table.insert(out, type(l) == "table" and (l.text or l[1] or "") or tostring(l)) end
    forge.hover(frame, true)
    return table.concat(out, "\n")
end

local function rowWith(prefix, text)
    for i = 1, 20 do
        local row = forge.frame(prefix .. i)
        if row and row:IsShown() and string.find(forge.text(row) or "", text, 1, true) then return row end
    end
    error("no " .. prefix .. " row with " .. text)
end

local looted   -- when the corpse was opened

test("FR-RL-087 BEUTE shows when the selected item was looted, also in the row's tooltip", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Tester", "Alice", "Bob" })
    forge.masterLoot({ "Tester", "Alice", "Bob" })
    forge.slash("/ledger newraid confirm")
    forge.unit("target", { name = "Crimson Templar", guid = "0xF130003B6900182E", dead = true, isPlayer = false })
    -- The realm's clock is not this PC's: another day and hour.
    forge.stub("CalendarGetDate", function() return 5, 12, 30, 2027 end)
    forge.gameTime(20, 15)
    looted = 1830197700                      -- 2027-12-30 20:15 as UTC
    forge.openLoot({ { id = 20513 }, { id = 21281 } })
    forge.advance(120, 1)
    forge.click(rowWith("RaidLedgerItemRow", CREST))
    local line = string.format(forge.L("Looted: %s"), GetLocale() == "deDE" and "30.12. 20:15" or "12/30 20:15")
    expect(forge.text("RaidLedgerItemLooted")).toBe(line)
    expect(tooltipOf(rowWith("RaidLedgerItemRow", CREST))).toContain(line)
end)

test("FR-RL-087 an item handed out later keeps its loot time beside the award time", function()
    forge.closeLoot()
    forge.advance(600, 5)
    forge.openLoot({ { id = 20513 }, { id = 21281 } })   -- opened again: still the first look counts
    forge.advance(1)
    forge.click(rowWith("RaidLedgerItemRow", CREST))
    forge.type("RaidLedgerRecipient", "Bob")
    local pc = time()
    forge.click("RaidLedgerAward")
    forge.advance(1, 0.25)
    local record = db().history[1]
    expect(record.itemID).toBe(20513)
    expect(record.lootedAt).toBe(looted)
    expect(record.at >= pc and record.at <= pc + 2).toBe(true)               -- the award's own time stays this PC's (order, sync, export)
    forge.click("RaidLedgerTabButtonAwards")
    local row = rowWith("RaidLedgerAwardLine", CREST)
    expect(forge.text(row)).toBe("#1  " .. CREST)   -- the row stays short: no date, no time
    forge.click(row)
    expect(forge.text("RaidLedgerAwardLooted")).toBe(string.format(forge.L("Looted: %s"), shown(looted)))
    local tip = tooltipOf(row)
    expect(tip).toContain(string.format(forge.L("Looted: %s"), shown(looted)))
    -- 12 minutes later on the realm's clock too, not the PC's date.
    expect(tip).toContain(string.format(forge.L("Recorded: %s"), GetLocale() == "deDE" and "30.12. 20:27" or "12/30 20:27"))
end)

test("FR-RL-087 rolling an open item later, another recipient and a trade leave the loot time", function()
    forge.click("RaidLedgerTabButtonLoot")
    forge.closeLoot()
    forge.slash("/ledger clear")
    forge.advance(60, 1)
    forge.slash("/ledger roll " .. TOME)     -- not in the loot window any more: rolled from the bags
    local record = db().history[1]
    expect(record.itemID).toBe(21281)
    local at = record.lootedAt
    expect(at).toBeTruthy()
    forge.advance(3, 0.25)
    forge.roll("Alice", 77)
    forge.advance(40, 0.25)
    if record.winner == nil then forge.click("RaidLedgerAward") end
    expect(forge.english(record.recipient)).toBe("Alice")
    forge.click("RaidLedgerTabButtonAwards")
    forge.click(rowWith("RaidLedgerAwardLine", TOME))
    forge.type("RaidLedgerAwardRecipient", "Bob")
    forge.click("RaidLedgerChangeRecipient")
    expect(forge.english(record.recipient)).toBe("Bob")
    forge.trade("Bob", { TOME })
    expect(record.lootedAt).toBe(at)
    forge.click("RaidLedgerAwardPark")       -- back to BEUTE as an open item
    expect(record.lootedAt).toBe(at)
    forge.click(rowWith("RaidLedgerItemRow", TOME))
    expect(forge.text("RaidLedgerItemLooted")).toBe(string.format(forge.L("Looted: %s"), shown(at)))
end)

test("FR-RL-087 an item added by hand was looted when it was added; a bundle's copies keep their own times", function()
    forge.click("RaidLedgerAddItemOpen")
    local times = {}
    for i = 1, 2 do
        forge.type("RaidLedgerAddItemLink", TOKEN)
        forge.type("RaidLedgerAddItemHolder", "Bob")
        times[i] = now()
        forge.click("RaidLedgerAddItemAdd")
        expect(db().history[1].lootedAt).toBe(times[i])
        forge.advance(180, 1)
    end
    expect(db().history[2].lootedAt).toBe(times[1])
    forge.click("RaidLedgerAddItemClose")
    local row = rowWith("RaidLedgerItemRow", "2x " .. TOKEN)
    forge.click(row)
    local line = string.format(forge.L("Looted: %s"), shown(times[1]) .. " - " .. shown(times[2]))
    expect(forge.text("RaidLedgerItemLooted")).toBe(line)
    expect(tooltipOf(row)).toContain(line)
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end)

-- Award lines as the ledgers send them: fields 20 (mark) and 21 (lock ID) stay empty when unset.
local function award(id, rev, at, itemID, tail)
    return table.concat({ "A", SESSION, "Alice", id, rev, at, itemID, "", "Bob", "given", 1, "ms", 50, 1, 100, "Bob",
        1, "", "20:15" }, ";") .. (tail or "")
end
local function receive(message) forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", "Alice") end
local function find(id)
    for _, record in ipairs(db().history) do
        if record.id == id and forge.english(record.origin) == "Alice" then return record end
    end
end

test("FR-RL-087 the loot time goes out as field 22 of the award", function()
    forge.advance(30, 0.25)
    local found
    for _, m in ipairs(forge.addonMessages()) do
        local f = { strsplit(";", m.message) }
        if f[1] == "A" and f[7] == "20513" then
            found = f
            expect(f[20]).toBe("")
            expect(tonumber(f[22])).toBe(looted)
        end
    end
    expect(found).toBeTruthy()
end)

test("FR-RL-087 a received award keeps its first loot time through every later line", function()
    db().session = SESSION
    forge.slash("/ledger allow Alice")
    local at = now()
    receive(award(41, 1, at, 20513, ";;;" .. at - 5000))
    expect(find(41).lootedAt).toBe(at - 5000)
    receive(award(41, 2, at, 20513))                       -- corrected on an older version
    expect(find(41).rev).toBe(2)
    expect(find(41).lootedAt).toBe(at - 5000)
    receive(award(41, 3, at, 20513, ";;;" .. at))
    expect(find(41).rev).toBe(3)
    expect(find(41).lootedAt).toBe(at - 5000)
end)

test("FR-RL-087 the selected award shows its date; an older one has no loot time", function()
    local at = time() - WEEK
    receive(award(42, 1, at, 20513))                       -- an older ledger: no loot time
    expect(find(42).lootedAt).toBeNil()
    forge.click("RaidLedgerTabButtonAwards")
    forge.click(rowWith("RaidLedgerAwardLine", "#41 "))
    expect(forge.text("RaidLedgerAwardLooted")).toBe(string.format(forge.L("Looted: %s"), shown(find(41).lootedAt)))
    local row = rowWith("RaidLedgerAwardLine", "#42 ")
    forge.click(row)
    expect(forge.text("RaidLedgerAwardLooted")).toBe(recordedLine(at))
    local tip = tooltipOf(row)
    expect(tip).toContain(recordedLine(at))
    expect(string.find(tip, string.format(forge.L("Looted: %s"), ""), 1, true)).toBeNil()
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-087 the loot time follows the realm's calendar; without a realm date it is this PC's clock", function()
    forge.stub("CalendarGetDate", function() return 3, 2, 29, 2028 end)
    forge.gameTime(23, 59)
    expect(date("!%Y-%m-%d %H:%M", now())).toBe("2028-02-29 23:59")
    forge.stub("CalendarGetDate", function() return 7, 1, 1, 2028 end)
    forge.gameTime(0, 0)
    expect(date("!%Y-%m-%d %H:%M", now())).toBe("2028-01-01 00:00")
    forge.stub("CalendarGetDate", function() return 0, 0, 0, 0 end)
    expect(date("!%Y-%m-%d %H:%M", now())).toBe(date("%Y-%m-%d %H:%M"))
end)
