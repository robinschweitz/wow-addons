-- FR-RL-075 (raid feedback 2026-12-10, robinschweitz/wow-addons#36): "Auditlog anstatt
-- 'Handel'-Fenster". The PROTOKOLL tab lists, newest first, what changed the
-- current raid's ledger: trades, awards (new, changed, removed, added by hand),
-- tally corrections, the disenchanter and the editor list, each with its time,
-- the player who made the change (the message's sender, never a payload field)
-- and its kind. It can be filtered by kind and searched. It only records.
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local TOKEN = "|cffa335ee|Hitem:52025:0:0:0:0:0:0:0:80|h[Mark of Sanctification]|h|r"
local bags = {}

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Cara" }, editorsRaid = true })   -- this ledger's player and Cara, whose ledger sends, are editors (FR-RL-055)
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
    forge.item(52025, { name = "Mark of Sanctification", link = TOKEN, quality = 4 })
    bags = { [0] = { CREST } }
    forge.stub("ContainerFrameItemButton_OnModifiedClick", function() end)
    forge.stub("GetContainerItemLink", function(bag, slot) return bags[bag] and bags[bag][slot] end)
    forge.stub("GetContainerNumSlots", function(bag) return bags[bag] and 16 or 0 end)
    -- Not emulated offline (a real 3.3.5a API, FR-RL-066 reads the stack size): one item per slot.
    forge.stub("GetContainerItemInfo", function(bag, slot) if bags[bag] and bags[bag][slot] then return "icon", 1 end end)
    -- Not emulated offline: a trade window with a raider is filled (FR-RL-066, trade_winner.spec.lua).
    forge.stub("ClearCursor", function() end)
    forge.stub("PickupContainerItem", function() end)
    forge.stub("ClickTradeButton", function() end)
end)

local function db() return forge.saved("RaidLedgerDB") end
local function log() return db().log or {} end
local function logged(ref)
    for _, entry in ipairs(log()) do
        if entry.ref == ref then return entry end
    end
end

local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
end

-- The shown rows' texts (English), top to bottom, with their kind column.
local function rows()
    local found = {}
    for i = 1, 30 do
        local row = forge.frame("RaidLedgerLogRow" .. i)
        if not row or not row:IsShown() then break end
        table.insert(found, forge.english(forge.text(row)) .. " | " .. forge.english(forge.text(_G["RaidLedgerLogRow" .. i .. "Kind"])))
    end
    return found
end

local function showing(text)
    for _, line in ipairs(rows()) do
        if string.find(line, text, 1, true) then return line end
    end
end

-- choose picks an entry of a drop-down (FR-RL-091) by its English wording.
local function choose(button, text)
    forge.click(button)
    for i = 1, 12 do
        local row = forge.frame("RaidLedgerNameMenu" .. i)
        if row:IsShown() and forge.english(forge.text("RaidLedgerNameMenu" .. i .. "Text")) == text then
            return forge.click("RaidLedgerNameMenu" .. i)
        end
    end
    error("no entry " .. text)
end

-- openLog shows the log with every line: no filter, no search.
local function openLog()
    if not RaidLedgerFrame:IsShown() then forge.frame("RaidLedgerFrame"):Show() end
    forge.click("RaidLedgerTabButtonLog")
    choose("RaidLedgerLogFilter", "SHOW: ALL")
    forge.type("RaidLedgerLogSearch", "")
end

-- A stable text of a value, so two dumps compare equal only when nothing changed.
local function dump(value, depth)
    depth = depth or 0
    if type(value) ~= "table" then return type(value) .. ":" .. tostring(value) end
    if depth > 12 then return "<deep>" end
    local keys = {}
    for k in pairs(value) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. dump(value[k], depth + 1) end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- A mate's award, made a minute ago.
local function award(session, id, rev, recipient, state, confirmed)
    return table.concat({ "A", session, "Cara", id, rev, time() - 60, 20513, "", recipient, state, confirmed and 1 or 0,
        "ms", 50, 1, 100, recipient, 1, "", "12:01" }, ";")
end

test("FR-RL-075 the PROTOKOLL tab replaces HANDEL", function()
    forge.frame("RaidLedgerFrame"):Show()   -- the window starts closed (FR-RL-067)
    local names = { "Tester", "Alice", "Bob", "Cara" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    expect(forge.frame("RaidLedgerTabButtonTrades")).toBeFalsy()
    openLog()
    expect("RaidLedgerLogTab").toBeShown()
    expect(forge.english(forge.text("RaidLedgerTabButtonLog"))).toBe("LOG (0)")
    expect(#rows()).toBe(0)
end)

test("FR-RL-075 AC-02 an award is logged with its time and the player who made it", function()
    forge.slash("/ledger roll 20513")         -- the crest from the bags, Alice wins it
    forge.roll("Alice", 80)
    forge.advance(31, 0.25)
    expect(forge.english(db().history[1].recipient)).toBe("Alice")
    local entry = log()[1]
    expect(entry.kind).toBe("award")
    expect(forge.english(entry.by)).toBe("Tester")
    expect(forge.english(entry.who)).toBe("Alice")
    expect(entry.itemID).toBe(20513)
    openLog()
    local line = showing("Abyssal Crest")
    expect(line).toContain("Tester: ")
    expect(line).toContain("-> Alice")
    expect(line).toContain("AWARD")
    -- The date with the time (wow-addons#36, WEM1 2026-12-12): a raid can run over several evenings.
    expect(forge.text("RaidLedgerLogRow1Time")).toBe(forge.ns().lootTime.show(entry.at, GetLocale() == "deDE" and "%d.%m. %H:%M" or "%m/%d %H:%M"))
    forge.hover(forge.frame("RaidLedgerLogRow1"))
    local tip = ""
    for _, l in ipairs(forge.tooltip()) do tip = tip .. " " .. (type(l) == "table" and (l.text or l[1] or "") or tostring(l)) end
    expect(tip).toContain(forge.ns().lootTime.show(entry.at, GetLocale() == "deDE" and "%d.%m. %H:%M" or "%m/%d %H:%M"))
    forge.hover(forge.frame("RaidLedgerLogRow1"), true)
end)

test("FR-RL-075 AC-02 a mate's award is logged under its sender, once", function()
    local session = db().session
    local before = #log()
    receive(award(session, 1, 1, "Bob", "given"), "Cara")
    expect(#log()).toBe(before + 1)
    local entry = logged("cara#1")
    expect(forge.english(entry.by)).toBe("Cara")
    expect(forge.english(entry.who)).toBe("Bob")
    expect(entry.at).toBe(time() - 60)   -- a new award carries the time it was made
    -- The same line again, and a confirmation with nothing else changed, add nothing.
    receive(award(session, 1, 1, "Bob", "given"), "Cara")
    receive(award(session, 1, 2, "Bob", "given", true), "Cara")
    expect(#log()).toBe(before + 1)
    -- A new recipient is a change.
    receive(award(session, 1, 3, "Alice", "manual", true), "Cara")
    expect(#log()).toBe(before + 2)
    openLog()
    expect(showing("Cara: ")).toContain("-> Alice, MS (changed)")
end)

test("FR-RL-075 removed awards and items added by hand are logged", function()
    forge.slash("/ledger del 1@Tester")   -- another ledger recorded a #1 too (FR-RL-081)
    expect(log()[1].kind).toBe("deleted")
    forge.ns().core.roster.addOpenItem(TOKEN, "Bob")
    expect(log()[1].kind).toBe("added")
    expect(forge.english(log()[1].who)).toBe("Bob")
    openLog()
    expect(showing("removed (was ")).toContain("Tester: ")
    expect(showing("removed (was ")).toContain("Abyssal Crest")
    expect(showing("added by hand, held by Bob")).toContain("Mark of Sanctification")
end)

test("FR-RL-075 AC-03 tally corrections name the editor and the change", function()
    forge.ns().core.roster.adjustTally("Alice", "ms", 1)
    expect(log()[1].kind).toBe("tally")
    receive("T;" .. db().session .. ";Bob;2;0;0;-1;" .. time(), "Cara")
    expect(forge.english(log()[1].by)).toBe("Cara")
    openLog()
    expect(showing("Tester: items of Alice: ")).toContain("MS +1")
    expect(showing("Cara: items of Bob: ")).toContain("MS +2, token OS -1")
    expect(showing("Cara: items of Bob: ")).toContain("CORRECTION")
end)

test("FR-RL-075 the disenchanter and the editor list are logged when they change", function()
    forge.slash("/ledger de Bob")
    expect(log()[1].kind).toBe("disenchanter")
    receive("D;" .. db().session .. ";Alice", "Cara")
    expect(forge.english(log()[1].by)).toBe("Cara")
    local before = #log()
    receive("D;" .. db().session .. ";Alice", "Cara")   -- no change: no line
    expect(#log()).toBe(before)
    forge.slash("/ledger allow Alice")
    expect(log()[1].kind).toBe("editors")
    receive("E;" .. (time() + 100) .. ";Alice,Tester,Bob", "Alice")
    expect(forge.english(log()[1].by)).toBe("Alice")
    openLog()
    expect(showing("Cara: disenchanter: Alice")).toContain("DISENCHANTER")
    expect(showing("Alice: editors: Alice, Tester, Bob")).toContain("EDITORS")
end)

test("FR-RL-075 AC-01 trades are listed as before, also a mate's", function()
    forge.trade("Alice", { CREST }, { clearOnComplete = true })
    receive("X;" .. db().session .. ";Bob;20513;" .. time(), "Cara")
    openLog()
    expect(showing("Tester -> Alice: ")).toContain("TRADE")
    expect(showing("Cara -> Bob: ")).toContain("Abyssal Crest")
    expect(#db().trades).toBe(2)
end)

test("FR-RL-075 AC-04 refused changes are not logged", function()
    -- Alice, Tester and Bob are editors now; Dora is in the group but not one, Stranger is outside.
    forge.raid({ "Tester", "Alice", "Bob", "Cara", "Dora" })
    local session = db().session
    local before = dump(log())
    receive(award(session, 7, 1, "Bob", "given"), "Dora")                    -- not an editor
    receive(award(session, 8, 1, "Bob", "given"), "Stranger")                -- not in the group
    receive("A;" .. session .. ";Cara;x;1;;;", "Alice")                       -- malformed
    receive(award("other-raid", 9, 1, "Bob", "given"), "Alice")              -- another raid's correction
    receive("T;" .. session .. ";Bob;3;0;0;0;" .. time(), "Dora")
    receive("T;" .. session .. ";Bob;x;y;z;w;1", "Alice")
    receive("D;" .. session .. ";Dora", "Dora")
    receive("D;" .. session .. ";B|cffff0000ob", "Alice")
    receive("E;" .. (time() + 200) .. ";Dora", "Dora")
    receive("E;notanumber;Alice", "Alice")
    receive("X;" .. session .. ";Bob;abc;1", "Cara")
    expect(dump(log())).toBe(before)
end)

test("FR-RL-075 filter by kind and search by text", function()
    openLog()
    local all = #rows()
    expect(forge.english(forge.text("RaidLedgerLogFilter"))).toBe("SHOW: ALL")
    choose("RaidLedgerLogFilter", "SHOW: TRADES")
    expect(forge.english(forge.text("RaidLedgerLogFilter"))).toBe("SHOW: TRADES")
    expect(#rows()).toBe(2)
    for _, line in ipairs(rows()) do expect(line).toContain("TRADE") end
    choose("RaidLedgerLogFilter", "SHOW: AWARDS")
    expect(forge.english(forge.text("RaidLedgerLogFilter"))).toBe("SHOW: AWARDS")
    for _, line in ipairs(rows()) do expect(line).toContain("AWARD") end
    expect(showing("added by hand")).toBeTruthy()
    choose("RaidLedgerLogFilter", "SHOW: CORRECTIONS")
    expect(forge.english(forge.text("RaidLedgerLogFilter"))).toBe("SHOW: CORRECTIONS")
    expect(#rows()).toBe(2)
    choose("RaidLedgerLogFilter", "SHOW: OTHER")
    expect(forge.english(forge.text("RaidLedgerLogFilter"))).toBe("SHOW: OTHER")
    for _, line in ipairs(rows()) do
        expect(string.find(line, "DISENCHANTER", 1, true) or string.find(line, "EDITORS", 1, true)).toBeTruthy()
    end
    choose("RaidLedgerLogFilter", "SHOW: ALL")
    expect(#rows()).toBe(all)
    -- The search keeps lines with the text anywhere (player, names, item), in any case.
    forge.type("RaidLedgerLogSearch", "CREST")
    expect(#rows() > 0).toBe(true)
    for _, line in ipairs(rows()) do expect(line).toContain("Abyssal Crest") end
    expect(forge.english(forge.text(RaidLedgerLogPane.heading))).toContain(" OF ")
    forge.type("RaidLedgerLogSearch", "nobody has this name")
    expect(#rows()).toBe(0)
    expect("RaidLedgerLogEmpty").toBeShown()
    forge.type("RaidLedgerLogSearch", "")
    expect(#rows()).toBe(all)
end)

test("FR-RL-075 AC-05 the log changes no award, tally or open item", function()
    local history, tally, trades = dump(db().history), dump(db().tallyAdjust), dump(db().trades)
    openLog()
    choose("RaidLedgerLogFilter", "SHOW: TRADES")
    forge.type("RaidLedgerLogSearch", "Alice")
    forge.type("RaidLedgerLogSearch", "")
    forge.click("RaidLedgerLogRow1")
    forge.click("RaidLedgerLogRow1", "RightButton")
    expect(dump(db().history)).toBe(history)
    expect(dump(db().tallyAdjust)).toBe(tally)
    expect(dump(db().trades)).toBe(trades)
end)

test("FR-RL-075 a new raid keeps the log with its raid and a reopened raid brings it back", function()
    local count = #log()
    forge.slash("/ledger newraid confirm")
    expect(#log()).toBe(0)
    expect(table.getn(db().raids[1].log or {})).toBe(count)
    openLog()
    expect(#rows()).toBe(0)
    StaticPopupDialogs["RAIDLEDGER_REOPEN_RAID"].OnAccept(nil, db().raids[1])
    expect(#log()).toBe(count)
    expect(forge.errors()).toEqual({})
end)

test("FR-RL-075 test mode puts the log aside", function()
    forge.raid({})
    forge.slash("/ledger clear")
    local count = #log()
    forge.slash("/ledger test on")
    expect(forge.ns().testMode).toBe(true)
    expect(#log()).toBe(0)
    forge.slash("/ledger test off")
    expect(#log()).toBe(count)
end)

-- The flow of the live plan RaidLedger-trade-bot-opens-acceptance.json: the master looter keeps the
-- winner's item, then trades it to them. The log shows the trade on top and the award below it.
test("FR-RL-075 an item kept for the winner and traded shows the trade above the award", function()
    local names = { "Tester", "Alice", "Bob" }
    forge.raid(names)
    forge.masterLoot(names)
    forge.slash("/ledger newraid confirm")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    forge.roll("Bob", 70)
    forge.advance(31, 0.25)
    forge.type("RaidLedgerRecipient", "Tester")
    forge.click("RaidLedgerAward")
    forge.advance(0.5, 0.1)
    forge.closeLoot()
    expect(forge.english(db().history[1].recipient)).toBe("Bob")
    expect(forge.english(db().history[1].holder)).toBe("Tester")
    forge.advance(2, 0.5)
    forge.trade("Bob", { CREST }, { clearOnComplete = true })
    openLog()
    expect(forge.english(forge.text("RaidLedgerLogRow1"))).toContain("Tester -> Bob: ")
    expect(forge.english(forge.text("RaidLedgerLogRow2"))).toContain("-> Bob (held by Tester)")
end)
