-- SPDX-License-Identifier: GPL-2.0-only
-- RaidWishlist roll ranges: which range a wish rolls. Main spec 1-100, off spec
-- 1-99, enhanced 1+X..100+X with X = min(EP balance, 50) (FR-RW-004), or the
-- range of a roll chosen in OPEN (FR-RW-012).
-- Moved from RaidWishlist.lua (#60); the other files reach it through ns.rollRange.
local _, ns = ...
local L = ns.L
local wl = ns.wl
local ensureDatabase = wl.ensureDatabase

local MAX_ENHANCED = 50     -- X = min(EP, 50), the website's rule

-- currentBalance is the EP balance from the last export or typed value, minus
-- what enhanced wins since then cost. enhancedPoints is X for an enhanced
-- main-spec roll: that balance, at most 50.
local function currentBalance(char)
    local balance = char.balance or 0
    for _, spent in pairs(char.spent or {}) do balance = balance - spent end
    return math.max(0, balance)
end

local function enhancedPoints(char)
    return math.min(currentBalance(char), MAX_ENHANCED)
end

-- The roll range for a wishlist entry: main spec 1-100 (1+X..100+X when the
-- website marked it enhanced and EP are left), off spec always 1-99.
local function rollRange(entry)
    if entry.low then return entry.low, entry.high end   -- a roll chosen in OPEN (FR-RW-012)
    if entry.spec == "os" then return 1, 99 end
    local x = 0
    if entry.enhanced then
        local _, char = ensureDatabase()
        x = enhancedPoints(char)
    end
    return 1 + x, 100 + x
end

local function rangeLabel(entry)
    if entry.label then return entry.label end
    local low, high = rollRange(entry)
    if entry.spec == "os" then return "OS 1-99" end
    return low > 1 and ("MS " .. low .. "-" .. high) or "MS 1-100"
end

ns.rollRange = {
    MAX_ENHANCED = MAX_ENHANCED, currentBalance = currentBalance, enhancedPoints = enhancedPoints,
    rollRange = rollRange, rangeLabel = rangeLabel,
}
