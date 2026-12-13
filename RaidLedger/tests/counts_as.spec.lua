-- FR-RL-079: COUNTS AS offers the kinds of the raid's roll mode, and SPIELER
-- shows the focus wins without ranking by them (WEM1, 2026-12-13).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Cara" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function core() return forge.ns().core end

local function rollFor(rolls)
    forge.click("RaidLedgerTabButtonLoot")
    forge.slash("/ledger clear")
    forge.openLoot({ { id = 20513 } })
    forge.slash("/ledger start")
    for _, r in ipairs(rolls) do forge.roll(r[1], r[2], r[3], r[4]) end
    forge.advance(31, 0.25)
    forge.click("RaidLedgerAward")
    forge.closeLoot()
    return db().history[1]
end

local function open(record)
    forge.click("RaidLedgerTabButtonAwards")
    forge.clickText(string.format("#%d  %s  %s", record.id, record.time, CREST))
end

local function shown(prefix, keys)
    local out = {}
    for _, key in ipairs(keys) do
        if forge.frame(prefix .. key):IsVisible() then table.insert(out, key) end
    end
    return table.concat(out, " ")
end
local function kinds() return shown("RaidLedgerSpec", { "ms", "enh", "fr", "os", "none" }) end

-- marked: the one button drawn as the award's kind.
local function marked()
    local out = {}
    for _, key in ipairs({ "ms", "enh", "fr", "os", "none" }) do
        local button = forge.frame("RaidLedgerSpec" .. key)
        local _, green = button:GetBackdropColor()
        if button:IsVisible() and green > 0.3 then table.insert(out, key) end
    end
    return table.concat(out, " ")
end

local function row(name)
    for i = 1, 25 do
        local r = _G["RaidLedgerTallyRow" .. i]
        if r and r:IsVisible() and r.playerName == name then return r end
    end
end

test("FR-RL-079 enhanced mode: MAIN, ENHANCED, OFF, NOTHING; MAIN gives the points back", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Tester", "Alice", "Bob", "Cara" })
    local record = rollFor({ { "Alice", 120, 21, 120 }, { "Bob", 90 } })
    open(record)
    expect(kinds()).toBe("ms enh os none")
    expect(marked()).toBe("enh")
    forge.click("RaidLedgerSpecms")
    expect(marked()).toBe("ms")
    expect(record.roll).toBe(100)
    expect(record.low).toBe(1)
    expect(record.high).toBe(100)
    expect(record.spec).toBe("ms")
end)

test("FR-RL-079 ENHANCED asks for the points", function()
    local record = db().history[1]
    forge.click("RaidLedgerSpecenh")
    local popup = forge.popups()[table.getn(forge.popups())]
    expect(popup.which).toBe("RAIDLEDGER_POINTS")
    forge.stub("FakePopupEditBox", { GetText = function() return "30" end })
    StaticPopupDialogs["RAIDLEDGER_POINTS"].OnAccept({ GetName = function() return "FakePopup" end }, popup.data)
    expect(record.roll).toBe(130)
    expect(record.low).toBe(31)
    expect(record.high).toBe(130)
    expect(marked()).toBe("enh")
end)

test("FR-RL-079 normal mode has no extra kind, but an award keeps its own", function()
    local enhanced = db().history[1]
    forge.slash("/ledger rollmode normal")
    local record = rollFor({ { "Bob", 50 } })
    open(record)
    expect(kinds()).toBe("ms os none")
    open(enhanced)
    expect(kinds()).toBe("ms enh os none")
end)

test("FR-RL-079 focus mode: MAIN, FOCUS, OFF, NOTHING, and the focus award is marked FOCUS", function()
    forge.slash("/ledger newraid confirm")
    forge.slash("/ledger rollmode focus")
    local record = rollFor({ { "Alice", 150, 101, 200 }, { "Bob", 90 } })
    open(record)
    expect(kinds()).toBe("ms fr os none")
    expect(marked()).toBe("fr")
    forge.click("RaidLedgerSpecnone")
    expect(record.spec).toBeNil()
    expect(marked()).toBe("none")
    forge.slash("/ledger spec " .. record.id .. " fr")
    expect(record.spec).toBe("fr")
end)

test("FR-RL-079 SPIELER shows focus wins; they never rank", function()
    local roster = core().roster
    expect(core().focusCount("Alice")).toBe(1)
    forge.click("RaidLedgerTabButtonTally")
    expect(row("Alice").columns[5]:GetText()).toBe("1")
    expect(row("Bob").columns[5]:GetText()).toBe("0")
    expect(row("Alice").columns[4]:GetText()).toBe("0")      -- no main-spec item
    -- Alice has a focus win, Bob nothing: on main spec her higher roll still wins.
    expect(rollFor({ { "Alice", 60 }, { "Bob", 50 } }).recipient).toBe("Alice")
    -- Among focus rolls the roll alone decides.
    expect(rollFor({ { "Alice", 180, 101, 200 }, { "Bob", 120, 101, 200 } }).recipient).toBe("Alice")
    expect(core().focusCount("Alice")).toBe(2)
    expect(roster.focusWon("Alice")).toBe(2)
end)

test("FR-RL-079 an award set to FOCUS by hand uses up none of the two focus wins", function()
    local record = rollFor({ { "Bob", 70 } })
    open(record)
    forge.click("RaidLedgerSpecfr")
    expect(record.spec).toBe("fr")
    expect(core().focusCount("Bob")).toBe(1)
    expect(core().roster.focusWon("Bob")).toBe(0)
    -- A 1-100 roll recounted as a focus roll: plus 100, ranked as focus, uses up none.
    record = rollFor({ { "Cara", 40 }, { "Bob", 90 } })
    open(record)
    forge.slash("/ledger count Cara fr")
    expect(record.recipient).toBe("Cara")
    expect(record.spec).toBe("fr")
    expect(record.roll).toBe(140)
    expect(core().focusCount("Cara")).toBe(1)
    expect(core().roster.focusWon("Cara")).toBe(0)
end)

test("FR-RL-079 - / + correct the focus count and share it, the limit stays", function()
    forge.click("RaidLedgerTabButtonTally")
    forge.click(row("Cara"))
    local mark = #forge.addonMessages()
    forge.click("RaidLedgerTallyPlusfr")
    forge.click("RaidLedgerTallyPlusfr")
    forge.click("RaidLedgerTallyMinusfr")
    expect(core().focusCount("Cara")).toBe(2)
    expect(core().roster.focusWon("Cara")).toBe(0)
    forge.advance(10, 0.25)
    local last
    for i, m in ipairs(forge.addonMessages()) do
        local text = m.message or ""
        if i > mark and string.sub(text, 1, 2) == "T;" then last = text end
    end
    expect(last).toMatch("^T;[^;]+;Cara;0;0;0;0;%d+;1$")
    forge.click("RaidLedgerTallyReset")
    expect(core().focusCount("Cara")).toBe(1)
end)

test("MSG-RL-5 a focus correction arrives; an older ledger's line keeps it; malformed is dropped", function()
    local function receive(text) forge.fire("CHAT_MSG_ADDON", "FLLedger", text, "RAID", "Cara") end
    local head, at = "T;" .. db().session .. ";Tester;", time() + 50
    receive(head .. "0;0;0;0;" .. at .. ";2")
    expect(core().focusCount("Tester")).toBe(2)
    receive(head .. "1;0;0;0;" .. (at + 1))                 -- RaidLedger without the focus field
    expect(core().focusCount("Tester")).toBe(2)
    expect(core().tallyOf(core().tallies(), "Tester", "ms")).toBe(1)
    receive(head .. "9;0;0;0;" .. (at + 2) .. ";x")
    receive(head .. "9;0;0;0;" .. (at + 3) .. ";1.5")
    expect(core().tallyOf(core().tallies(), "Tester", "ms")).toBe(1)
    expect(core().focusCount("Tester")).toBe(2)
end)

test("FR-RL-079 the roll menu offers the kinds of the roll mode", function()
    local keys = { "MS", "Enhanced", "Focus", "OS" }
    forge.click("RaidLedgerTabButtonAwards")
    open(db().history[1])
    forge.click("RaidLedgerRoll1", "RightButton")
    expect(shown("RaidLedgerRollMenu", keys)).toBe("MS Focus OS")
    forge.click("RaidLedgerRoll1", "RightButton")
    forge.slash("/ledger rollmode normal")
    local record = rollFor({ { "Bob", 50 } })
    open(record)
    forge.click("RaidLedgerRoll1", "RightButton")
    expect(shown("RaidLedgerRollMenu", keys)).toBe("MS OS")
end)

test("FR-RL-079 the finished raid keeps its focus wins and its roll mode", function()
    forge.slash("/ledger rollmode focus")
    forge.slash("/ledger newraid confirm")
    local raid = db().raids[1]
    expect(raid.rollMode).toBe("focus")
    expect(core().focusCount("Alice", raid)).toBe(2)
    expect(core().focusCount("Alice")).toBe(0)
    -- Without focus mode and focus wins the column is gone.
    forge.click("RaidLedgerTabButtonTally")
    expect(forge.frame("RaidLedgerTallyPlusfr"):IsVisible()).toBeFalsy()
end)
