-- When an item was looted (FR-RL-087): `lootedAt`, the moment this ledger first
-- saw it in a loot window or it was added by hand. An award's `at` stays the
-- time it was recorded; awards of older versions have only that.
local _, ns = ...
local L = ns.L
local lootTime = {}
ns.lootTime = lootTime

-- A time date() can show: more digits come only from a damaged or made-up line.
local function valid(at)
    return type(at) == "number" and at > 0 and at < 1e10 and at or nil
end

local function show(at) return date(L["%m/%d %H:%M"], at) or "?" end

-- lootTime.wire: whether field `text` of an award line is a time (MSG-RL-1):
-- a whole number with at most 10 digits.
function lootTime.wire(text)
    return string.find(text or "", "^%d+$") ~= nil and string.len(text) <= 10
end

-- lootTime.recorded: "Recorded: 12/30 21:40", or nil.
function lootTime.recorded(record)
    return valid(record.at) and string.format(L["Recorded: %s"], show(record.at)) or nil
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
