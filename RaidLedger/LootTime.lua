-- When an item was looted (FR-RL-087): `lootedAt`, the moment this ledger first
-- saw it in a loot window or it was added by hand. An award's `at` stays the
-- time it was recorded; awards of older versions have only that.
-- `lootedAt` is the realm's clock, not the PC's: its date and time counted as if
-- they were UTC, so every ledger shows the same time in any time zone. Never
-- compare it with time() or `at`, which are the PC's.
local _, ns = ...
local L = ns.L
local lootTime = {}
ns.lootTime = lootTime

-- A time date() can show: more digits come only from a damaged or made-up line.
local function valid(at)
    return type(at) == "number" and at > 0 and at < 1e10 and at or nil
end

local function show(at) return date("!" .. L["%m/%d %H:%M"], at) or "?" end

-- A date and time as seconds since 1970, without any time zone.
local function seconds(year, month, day, hour, minute)
    if month < 3 then year, month = year - 1, month + 12 end   -- a leap day ends the year
    local days = 365 * year + math.floor(year / 4) - math.floor(year / 100) + math.floor(year / 400)
        + math.floor((153 * (month - 3) + 2) / 5) + day - 1 - 719468
    return ((days * 24) + hour) * 3600 + minute * 60
end

-- lootTime.now: the realm's date and time, to the minute. The PC's while the
-- client has no realm date yet.
function lootTime.now()
    local _, month, day, year = CalendarGetDate()
    local hour, minute = GetGameTime()
    if not year or year < 2000 or not hour then
        local pc = date("*t")
        year, month, day, hour, minute = pc.year, pc.month, pc.day, pc.hour, pc.min
    end
    return seconds(year, month, day, hour, minute)
end

-- lootTime.wire: whether field `text` of an award line is a time (MSG-RL-1):
-- a whole number with at most 10 digits.
function lootTime.wire(text)
    return string.find(text or "", "^%d+$") ~= nil and string.len(text) <= 10
end

-- lootTime.recorded: "Recorded: 12/30 21:40", or nil. `at` is a PC's time(): shown
-- on the realm's clock by how far that is from this PC's now.
function lootTime.recorded(record)
    if not valid(record.at) then return nil end
    local pc = time()
    return string.format(L["Recorded: %s"], show(record.at + lootTime.now() - (pc - pc % 60)))
end

-- lootTime.line: "Looted: 12/30 20:15" for a loot entry, an award or several
-- copies (from the first to the last); without a loot time when it was recorded.
function lootTime.line(items)
    local first, last
    for _, item in ipairs(items) do
        local at = valid(item.lootedAt)
        if at then first, last = math.min(first or at, at), math.max(last or at, at) end
    end
    if not first then return items[1] and lootTime.recorded(items[1]) end
    local text = show(first)
    if show(last) ~= text then text = text .. " - " .. show(last) end
    return string.format(L["Looted: %s"], text)
end
