-- PROTOKOLL tab, the audit log (FR-RL-075, raid feedback 2026-12-10: "Auditlog
-- anstatt 'Handel'-Fenster"; it replaces the HANDEL tab of FR-RL-032). One
-- list, newest first, of what changed the current raid's ledger: trades
-- (Trades.lua keeps them in `trades`, as before), awards (new, changed,
-- removed, added by hand), tally corrections, the disenchanter and the editor
-- list. Each line names the player who made the change: this ledger's player
-- for its own changes, the addon message's sender for received ones, never a
-- payload field (Addon Forge SC-019). The core calls ns.logRecord and
-- ns.logEntry only after it accepted a change, so a refused message is never
-- logged. The log only records: it changes no award, tally or open item
-- (FR-RL-003). It belongs to its raid (`log` beside `trades`) and keeps at
-- most MAX_LOG lines (NFR-RL-001).
local _, ns = ...
local L = ns.L
local ui = ns.ui
local MAX_LOG = 300

local function lower(name) return ns.lower(name or "") end

local function logOf(raid)
    raid.log = raid.log or {}
    return raid.log
end

-- insert keeps the log newest first; a line of the same second goes above.
local function insert(raid, entry)
    local list = logOf(raid)
    local position = table.getn(list) + 1
    for i, other in ipairs(list) do
        if (other.at or 0) <= entry.at then position = i break end
    end
    table.insert(list, position, entry)
    while table.getn(list) > MAX_LOG do table.remove(list) end
end

-- ns.logEntry logs a change of the tally, the disenchanter or the editors:
-- `entry` has `kind` and `by`, and `at` (now when missing).
function ns.logEntry(raid, entry)
    if not raid or not entry.by then return end
    entry.at = entry.at or time()
    insert(raid, entry)
    ui.refresh()
end

-- ns.logRecord logs an award after it changed: `how` is "new" for an award
-- this ledger did not hold before, "added" for one added by hand (FR-RL-033),
-- nil for a change. A change that keeps recipient, state and spec (a
-- confirmation, a new roll log) adds no line.
local OPEN = { held = true, parked = true }
function ns.logRecord(raid, record, by, at, how)
    if not raid or not record or not record.id or not by then return end
    local ref = lower(record.origin or ns.playerName()) .. "#" .. record.id
    local last
    for _, entry in ipairs(logOf(raid)) do
        if entry.ref == ref then last = entry break end
    end
    if last and last.who == record.recipient and last.state == record.state and last.spec == record.spec then return end
    -- An open item (held or parked) that is handed out is an award, not a change of one.
    if last and OPEN[last.state] and not OPEN[record.state] then how = "new" end
    local kind = (record.state == "deleted" and "deleted") or (how == "added" and "added")
        or (how == "new" and "award") or "change"
    insert(raid, { at = at or time(), by = by, kind = kind, ref = ref, itemID = record.itemID, who = record.recipient,
        state = record.state, spec = record.spec, holder = record.holder })
end

local COUNTERS = { "ms", "os", "tms", "tos", "fr" }

-- ns.logTally logs a tally correction of `name` from `old` to `new` (the five
-- counters of RaidLedger.lua), with the difference of each changed counter.
function ns.logTally(raid, name, old, new, by, at)
    local entry, changed = { kind = "tally", who = name, by = by, at = at }, false
    for _, key in ipairs(COUNTERS) do
        local delta = ((new and new[key]) or 0) - ((old and old[key]) or 0)
        if delta ~= 0 then entry[key], changed = delta, true end
    end
    if changed then ns.logEntry(raid, entry) end
end

---------------------------------------------------------------------------
-- Lines as the tab shows them
---------------------------------------------------------------------------
local KINDS = {
    trade = { group = "trades", label = L["TRADE"] },
    award = { group = "awards", label = L["AWARD"] },
    change = { group = "awards", label = L["AWARD"] },
    deleted = { group = "awards", label = L["AWARD"] },
    added = { group = "awards", label = L["AWARD"] },
    tally = { group = "corrections", label = L["CORRECTION"] },
    disenchanter = { group = "other", label = L["DISENCHANTER"] },
    editors = { group = "other", label = L["EDITORS"] },
    rules = { group = "other", label = L["RULES"] },   -- the item rules (FR-RL-082)
}
local FILTERS = {
    { group = nil, caption = L["SHOW: ALL"] },
    { group = "trades", caption = L["SHOW: TRADES"] },
    { group = "awards", caption = L["SHOW: AWARDS"] },
    { group = "corrections", caption = L["SHOW: CORRECTIONS"] },
    { group = "other", caption = L["SHOW: OTHER"] },
}
local COUNTER_NAMES = { ms = L["MS"], os = L["OS"], tms = L["token MS"], tos = L["token OS"], fr = L["focus"] }
local SPEC_SHORT = { ms = L["MS"], os = L["OS"], fr = L["focus"] }

local function itemText(itemID)
    if not itemID then return "?" end
    return (select(2, GetItemInfo(itemID))) or ("[item " .. itemID .. "]")
end

-- awardText: what an award line says the award is now.
local function awardText(e)
    local item, who = itemText(e.itemID), e.who or "?"
    local text
    if e.kind == "deleted" then
        text = string.format(L["%s removed (was %s)"], item, who)
    elseif e.kind == "added" then
        text = string.format(L["%s added by hand, held by %s"], item, who)
    elseif e.state == "held" then
        text = string.format(L["%s held by %s"], item, who)
    elseif e.state == "parked" then
        text = string.format(L["%s open, held by %s"], item, who)
    elseif e.state == "disenchanted" then
        text = string.format(L["%s disenchanted by %s"], item, who)
    elseif e.state == "bank" then
        text = string.format(L["%s to the guild bank (%s)"], item, who)
    elseif e.holder and e.holder ~= "" and lower(e.holder) ~= lower(who) then
        text = string.format(L["%s -> %s (held by %s)"], item, who, e.holder)
    else
        text = string.format("%s -> %s", item, who)
    end
    if SPEC_SHORT[e.spec] and e.kind ~= "deleted" then text = text .. ", " .. SPEC_SHORT[e.spec] end
    if e.kind == "change" then text = text .. L[" (changed)"] end
    return text
end

local function lineText(e)
    if e.kind == "trade" then
        return string.format("%s -> %s: %s", e.by, e.who, itemText(e.itemID))
    elseif e.kind == "tally" then
        local parts = {}
        for _, key in ipairs(COUNTERS) do
            if e[key] then table.insert(parts, string.format("%s %+d", COUNTER_NAMES[key], e[key])) end
        end
        return string.format("%s: %s", e.by, string.format(L["items of %s: %s"], e.who or "?", table.concat(parts, ", ")))
    elseif e.kind == "disenchanter" then
        return string.format("%s: %s", e.by, string.format(L["disenchanter: %s"], e.who or "?"))
    elseif e.kind == "editors" then
        local names = (e.names and e.names ~= "") and e.names or L["nobody (everyone may change the ledger)"]
        return string.format("%s: %s", e.by, string.format(L["editors: %s"], names))
    elseif e.kind == "rules" then
        local text = string.format(L["rules: collector %s, shards %s, blood %s"], e.collector or "?", e.shards or "?",
            e.blood or "?")
        return string.format("%s: %s", e.by, text .. (e.quiet and L[" (hand-outs not announced)"] or ""))
    end
    return string.format("%s: %s", e.by, awardText(e))
end

-- plain: a line's text without escape codes, in lower case, for the search.
local function plain(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "|H[^|]*|h", "")
    text = string.gsub(text, "|h", "")
    return lower(text)
end

-- lines: the current raid's log and trades, newest first.
local function lines()
    local db = ns.ensureDatabase()
    local log, trades, merged = db.log or {}, db.trades or {}, {}
    local i, j = 1, 1
    while log[i] or trades[j] do
        local a, t = log[i], trades[j]
        if a and (not t or (a.at or 0) >= (t.at or 0)) then
            table.insert(merged, a)
            i = i + 1
        else
            table.insert(merged, { kind = "trade", at = t.at or 0, by = t.giver, who = t.receiver, itemID = t.itemID })
            j = j + 1
        end
    end
    return merged
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local filter, offset = 1, 0
local contentHeight = ns.CONTENT_HEIGHT

local panel = CreateFrame("Frame", "RaidLedgerLogTab")
local list = ns.pane(panel, 0, 0, nil, nil, "RaidLedgerLogPane")

local search = ns.inputBox("RaidLedgerLogSearch", list)
search:SetPoint("TOPRIGHT", list, "TOPRIGHT", -12, -5)
search:SetWidth(130)
search:SetHeight(20)
search:SetAutoFocus(false)
search:SetMaxLetters(40)
local searchLabel = ns.label(list, "GameFontNormalSmall", 9, "hint")
searchLabel:SetPoint("RIGHT", search, "LEFT", -10, 0)
searchLabel:SetText(L["SEARCH"])
ns.tip(search, L["Show only lines that contain this text: a player, a name or an item"])

local filterButton = ns.flatButton(list, FILTERS[1].caption, 150, "RaidLedgerLogFilter")
filterButton:SetHeight(20)
filterButton:SetPoint("RIGHT", searchLabel, "LEFT", -10, 0)
ns.tip(filterButton, L["Show every line, or only trades, awards, tally corrections or the rest (disenchanter, editors, item rules)"])

local emptyText = ns.label(list, "GameFontNormalSmall", 11, "empty", "RaidLedgerLogEmpty")
emptyText:SetPoint("LEFT", list, "LEFT", 16, 0)
emptyText:SetPoint("RIGHT", list, "RIGHT", -16, 0)

local rows = ns.rowList(function(i)
    local row = ns.listRow(list, 0, { 72, 84 }, "RaidLedgerLogRow" .. i)
    row:SetPoint("TOPLEFT", list, "TOPLEFT", 10, -30 - (i - 1) * ns.ROW_HEIGHT)
    row:SetPoint("RIGHT", list, "RIGHT", -10, 0)
    _G["RaidLedgerLogRow" .. i .. "Time"] = row.columns[1]
    _G["RaidLedgerLogRow" .. i .. "Kind"] = row.columns[2]
    row:SetScript("OnEnter", function(self)
        local e = self.entry
        if not e then return end
        if e.itemID then
            ns.itemTooltip(self, itemText(e.itemID))
        else
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
        end
        local when = ns.lootTime.show(e.at)   -- with the date: a raid can run over several evenings
        if e.kind == "trade" then
            GameTooltip:AddLine(string.format(L["%s gave it to %s at %s."], e.by, e.who, when), 0.8, 0.8, 0.8, true)
        else
            GameTooltip:AddLine(string.format(L["Changed by %s at %s."], e.by, when), 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Rows are made when the tab is first drawn: register the first two for live plans then.
    if i <= 2 and ForgeTestBridge and ForgeTestBridge.RegisterFrame then
        ForgeTestBridge:RegisterFrame("RaidLedgerLogRow" .. i, row)
    end
    return row
end)

ns.onResize(function(_, height) contentHeight = height end)

local function shown()
    local group, needle = FILTERS[filter].group, plain(search:GetText() or "")
    local all, result = lines(), {}
    for _, e in ipairs(all) do
        local kind = KINDS[e.kind]
        if kind and (not group or kind.group == group) then
            e.text = lineText(e)
            if needle == "" or string.find(plain(e.text .. " " .. kind.label), needle, 1, true) then
                table.insert(result, e)
            end
        end
    end
    return result, table.getn(all)
end

local function draw()
    local entries, total = shown()
    local count = table.getn(entries)
    local filtered = count ~= total or filter ~= 1 or (search:GetText() or "") ~= ""
    offset = math.max(0, math.min(offset, count - table.getn(rows)))
    local scroll = count > table.getn(rows)
    if filtered then
        list.heading:SetText(string.format(scroll and L["LOG OF THIS RAID (%d OF %d, SCROLL)"] or L["LOG OF THIS RAID (%d OF %d)"],
            count, total))
    else
        list.heading:SetText(string.format(scroll and L["LOG OF THIS RAID (%d, SCROLL)"] or L["LOG OF THIS RAID (%d)"], count))
    end
    filterButton:SetText(FILTERS[filter].caption)
    emptyText:SetText(total == 0
        and L["Nothing changed in this raid's ledger yet. Every RaidLedger in the raid shares its changes."]
        or L["No line matches the filter or the search."])
    if count == 0 then emptyText:Show() else emptyText:Hide() end
    for i, row in ipairs(rows) do
        local e = entries[i + offset]
        row.entry = e
        if e then
            row:SetText(e.text)
            row.columns[1]:SetText(ns.lootTime.show(e.at))
            row.columns[2]:SetText(KINDS[e.kind].label)
            ns.highlight(row, nil)
            row:Show()
        else
            row:Hide()
        end
    end
end

local function refresh()
    rows.fit(ns.rowsFit(contentHeight, 30, 16))
    draw()
end

local choices = {}   -- FR-RL-091: a drop-down
for i, entry in ipairs(FILTERS) do choices[i] = { value = i, caption = entry.caption } end
ns.choiceButton(filterButton, choices, function() return filter end, function(value)
    filter, offset = value, 0
    draw()
end)
search:SetScript("OnTextChanged", function()
    offset = 0
    draw()
end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

local tab = ns.addTab("log", function()
    local db = ns.ensureDatabase()
    return string.format(L["LOG (%d)"], table.getn(db.log or {}) + table.getn(db.trades or {}))
end, panel, refresh, "RaidLedgerTabButtonLog")
ns.tip(tab.button, L["What changed in this raid's ledger, who did it and when: trades, awards, tally corrections, the disenchanter, the editors and the item rules (the log changes nothing)"])
ns.scrollable(list, function() return offset end, function(v) offset = v end, draw)
