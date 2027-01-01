-- FR-RL-090 (WEM1, 2026-12-31): every time RaidLedger shows is the realm's clock: the raid's
-- start, PROTOCOL, HISTORY and chat. The saved times stay this PC's (raid keys, order, sync).
local CREST = "|cffa335ee|Hitem:20513:0:0:0:0:0:0:0:80|h[Abyssal Crest]|h|r"
local start

before_load(function()
    forge.setSaved("RaidLedgerDB", { editors = { "Tester", "Bob" }, editorsRaid = true })
    forge.item(20513, { name = "Abyssal Crest", link = CREST, quality = 4 })
end)

local function db() return forge.saved("RaidLedgerDB") end
local function receive(message, sender)
    forge.fire("CHAT_MSG_ADDON", "FLLedger", message, "RAID", sender)
    forge.advance(0.5, 0.25)
end
-- The realm is another day and hour than this PC.
local function realm(hour, minute)
    forge.stub("CalendarGetDate", function() return 5, 12, 30, 2027 end)
    forge.gameTime(hour, minute)
end
local function text(german, english) return GetLocale() == "deDE" and german or english end

test("FR-RL-090 the status bar shows the raid's start on the realm's clock; its key keeps the PC's time", function()
    realm(20, 15)
    forge.frame("RaidLedgerFrame"):Show()
    forge.raid({ "Bob", "Tester", "Cara" })
    forge.masterLoot({ "Bob", "Tester", "Cara" })
    forge.advance(1, 0.25)
    start = time() - 600
    receive(table.concat({ "A", "Bob-" .. start, "Bob", 1, 1, start + 60, 20513, "", "Cara", "given", 1,
        "ms", 50, 1, 100, "Cara", 1, "", "21:00" }, ";"), "Bob")
    forge.advance(11, 0.5)
    expect(db().session).toBe("Bob-" .. start)
    expect(forge.findText("Raid of Bob since " .. text("30.12. 20:05", "12/30 20:05"), true)).toBeTruthy()
end)

test("FR-RL-090 the shown time does not jump when only one of the two clocks turns to the next minute", function()
    local show, first = forge.ns().lootTime.show
    first = show(start)
    for _ = 1, 12 do
        forge.advance(10, 1)
        expect(show(start)).toBe(first)
    end
end)

test("FR-RL-090 PROTOCOL shows an entry's time on the realm's clock", function()
    forge.click("RaidLedgerTabButtonLog")
    expect(db().log or db().history).toBeTruthy()
    expect(forge.text("RaidLedgerLogRow1Time")).toBe(text("30.12. 20:06", "12/30 20:06"))
end)

test("FR-RL-090 another editor's NEW RAID and the raid under HISTORY show the realm's clock", function()
    realm(20, 30)
    receive("N;Bob-" .. time(), "Bob")
    expect(table.concat(forge.english(forge.chat()), "\n")).toContain("whole group at 20:30")
    local raid = db().raids[1]
    expect(raid.session).toBe("Bob-" .. start)
    local label = forge.ns().core.raidLabel
    expect(string.find(label(raid), "^30%.12%. 20:%d%d  Bob$")).toBeTruthy()
end)

test("FR-RL-090 a PC in another time zone with the right clock shows exact hours; a damaged time shows ?", function()
    local lootTime = forge.ns().lootTime
    local pc = date("!*t", time())
    forge.stub("CalendarGetDate", function() return 1, pc.month, pc.day, pc.year end)
    local minutes = pc.hour * 60 + pc.min
    local shift = minutes >= 60 and -60 or 60
    forge.gameTime(math.floor((minutes + shift) / 60), (minutes + shift) % 60)
    expect(lootTime.show(time(), "%H:%M")).toBe(date("!%H:%M", time() + shift * 60))
    expect(lootTime.show(nil)).toBe("?")
    expect(lootTime.show(1e12)).toBe("?")
    expect(forge.errors()).toEqual({})
end)
