-- RaidRecorder: when it records, what a line holds, and the /rrec commands.
local combatLog, chatLog = false, false

local function stubs()
    forge.stub("LoggingCombat", function(on) if on ~= nil then combatLog = on end return combatLog end)
    forge.stub("LoggingChat", function(on) if on ~= nil then chatLog = on end return chatLog end)
end

local function db() return forge.saved("RaidRecorderDB") end
local function last() return db().sessions[#db().sessions] end

-- The last recorded line of an event, split at its tabs (1 time, 2 GetTime, 3 event, 4... arguments).
local function line(event)
    local lines = last().lines
    for i = #lines, 1, -1 do
        local fields = {}
        for field in (lines[i] .. "\t"):gmatch("(.-)\t") do fields[#fields + 1] = field end
        if fields[3] == event then return fields end
    end
end

local RAID = {
    { name = "Tester", rank = 2, subgroup = 1, classToken = "WARRIOR", online = true },
    { name = "Zed", rank = 0, subgroup = 2, classToken = "PRIEST", online = true },
}

test("FR-RR-001 joining a raid starts a recording and switches the client's logs on", function()
    stubs()
    expect(#db().sessions).toBe(0)
    forge.raid(RAID)
    expect(RaidRecorder.Session() ~= nil).toBe(true)
    expect(last().reason).toBe("auto")
    expect(combatLog).toBe(true)
    expect(chatLog).toBe(true)
    expect(line("ROSTER")[4]).toBe("raid")
    expect(line("ROSTER")[5]).toBe("2")
end)

test("FR-RR-002 rolls, loot and deaths are recorded, one line per event", function()
    forge.roll("Zed", 87)
    expect(line("CHAT_MSG_SYSTEM")[4]).toContain("87")
    forge.item(50274, { name = "Shadowfrost Shard", quality = 4,
        link = "|cffa335ee|Hitem:50274:0:0:0:0:0:0:0:80|h[Shadowfrost Shard]|h|r" })
    forge.openLoot({ { id = 50274 } })
    expect(line("LOOT_OPENED")[5]).toBe("1")
    expect(line("LOOT_SLOT")[5]).toContain("item:50274")
    forge.closeLoot()
    forge.fire("COMBAT_LOG_EVENT_UNFILTERED", 1, "UNIT_DIED", "0x0", nil, 0, "0xF130008F04000123", "Lord Marrowgar", 0)
    expect(line("UNIT_DIED")[6]).toBe("36612")
end)

test("FR-RR-002 a tab, line break or backslash in a text never splits a line", function()
    forge.chatEvent("CHAT_MSG_RAID", "a\tb\nc\\d", "Zed")
    expect(line("CHAT_MSG_RAID")[4]).toBe("a\\tb\\nc\\\\d")
end)

test("FR-RR-004 whispers are recorded until they are switched off", function()
    forge.chatEvent("CHAT_MSG_WHISPER", "first", "Zed")
    expect(line("CHAT_MSG_WHISPER")[4]).toBe("first")
    forge.slash("/rrec whispers aus")
    forge.chatEvent("CHAT_MSG_WHISPER", "second", "Zed")
    expect(line("CHAT_MSG_WHISPER")[4]).toBe("first")
    forge.slash("/rrec whispers an")
end)

test("FR-RR-003 /reload continues the same recording", function()
    forge.slash("/rrec mark before")
    forge.reload()
    stubs()
    expect(#db().sessions).toBe(1)
    expect(RaidRecorder.Session() ~= nil).toBe(true)
    expect(line("MARK")[4]).toBe("before")
    expect(line("RESUME")[4]).toBe("load")
end)

test("FR-RR-001 a minute after leaving the raid the recording ends and the logs go off", function()
    forge.raid({})
    forge.advance(30)
    expect(RaidRecorder.Session() ~= nil).toBe(true)
    forge.advance(45)
    expect(RaidRecorder.Session()).toBe(nil)
    expect(last().stopReason).toBe("left")
    expect(combatLog).toBe(false)
    expect(chatLog).toBe(false)
end)

test("FR-RR-003 coming back within 30 minutes continues the recording, later starts a new one", function()
    forge.raid(RAID)
    expect(#db().sessions).toBe(1)
    forge.raid({})
    forge.advance(75)
    last().ended = time() - 1801
    forge.raid(RAID)
    expect(#db().sessions).toBe(2)
end)

test("FR-RR-004 after /rrec stop nothing starts by itself until the raid is left", function()
    forge.slash("/rrec stop")
    expect(last().stopReason).toBe("manual")
    forge.advance(10)
    expect(RaidRecorder.Session()).toBe(nil)
    forge.raid({})
    forge.advance(10)
    forge.raid(RAID)
    expect(RaidRecorder.Session() ~= nil).toBe(true)
end)

test("FR-RR-004 /rrec keep drops the oldest recordings, /rrec clear all but the running one", function()
    forge.slash("/rrec keep 2")
    expect(#db().sessions).toBe(2)
    forge.slash("/rrec keep 0")
    expect(db().settings.keep).toBe(2)
    forge.slash("/rrec clear")
    expect(#db().sessions).toBe(1)
    expect(db().sessions[1] == RaidRecorder.Session()).toBe(true)
end)

test("NFR-RR-001 RaidRecorder itself sends nothing", function()
    expect(#forge.sent()).toBe(0)
    expect(#forge.addonMessages()).toBe(0)
end)
