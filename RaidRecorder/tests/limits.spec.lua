-- RaidRecorder: the saved file must stay loadable. Lua 5.1 allows 262,143 constants in one
-- function, the SavedVariables file is one function, and every recorded line is a constant.
local function lines(n)
    local t = {}
    for i = 1, n do t[i] = "x" end
    return t
end
local function saved(...)
    local sessions = {}
    for i, n in ipairs({ ... }) do
        sessions[i] = { format = 1, reason = "auto", started = 1, ended = 2, stopReason = "left", lines = lines(n) }
    end
    return { format = 1, sessions = sessions }
end
local function total()
    local n = 0
    for _, s in ipairs(forge.saved("RaidRecorderDB").sessions) do n = n + #s.lines end
    return n
end

test("NFR-RR-002 all recordings together stay at or below 250,000 lines; the oldest goes first", function()
    RaidRecorderDB = saved(90000, 80000, 79000)
    forge.reload()
    forge.slash("/rrec start")
    local sessions = forge.saved("RaidRecorderDB").sessions
    expect(#sessions).toBe(4)
    for _ = 1, 1100 do RaidRecorder.record("X") end
    expect(#sessions).toBe(3)
    expect(#sessions[1].lines).toBe(80000)
    expect(sessions[3] == RaidRecorder.Session()).toBe(true)
    expect(total() <= 250000).toBe(true)
end)

test("NFR-RR-002 one recording stops at 150,000 lines and says so once", function()
    local s = RaidRecorder.Session()
    s.lines = lines(150000)
    RaidRecorder.record("X")
    RaidRecorder.record("X")
    expect(s.truncated).toBe(true)
    expect(#s.lines).toBe(150001)
    expect(s.lines[150001]).toContain("TRUNCATED")
end)
