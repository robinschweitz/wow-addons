-- RaidLedger item rules (FR-RL-038) and counted items (FR-RL-039).
-- A rule hands an item to a fixed player as soon as the master looter opens
-- the corpse, e.g. every Shadowfrost Shard to the raider on the legendary
-- quest. It goes through GiveMasterLoot like any hand-out, so the core records
-- it only when the server's loot line confirms it: state `given` without a
-- spec, which counts for nobody and leaves the website export as it is.
-- Rules are off by default, act only on an editor's ledger while that player
-- is the master looter, and never touch an item that is being rolled, was won,
-- or was put aside. Counted items (the Shadowfrost Shard and every rule's item)
-- are counted per raid from the awards; nothing extra is saved or shared.
local _, ns = ...
local L = ns.L

local SHARD = 50274    -- Shadowfrost Shard
local MAX_ROWS = 6

local rules = {}
ns.rules = rules

local function db()
    local data = ns.ensureDatabase()
    data.rules = data.rules or {}
    data.rules.items = data.rules.items or {}
    return data.rules
end

local function itemID(link)
    if type(link) == "number" then return link end   -- a rule row keeps the ID as a number
    if type(link) ~= "string" then return nil end
    return tonumber(string.match(link, "item:(%d+)")) or tonumber(string.match(link, "^%s*(%d+)%s*$"))
end

local function linkOf(id, link)
    if link and string.find(link, "|H") then return link end
    local _, known = GetItemInfo(id)
    return known or ("item:" .. id)
end

function rules.enabled() return db().enabled and true or false end
function rules.announces() return not db().quiet end

-- rules.add / rules.remove change the rule list; false with a reason when refused.
function rules.add(item, name)
    if ns.mayEdit and not ns.mayEdit() then return false, ns.deniedText() end
    local id = itemID(item)
    name = ns.field(ns.trim(name or ""))
    if not id or name == "" then return false, L["usage: /ledger rule add <item link or ID> <name>"] end
    db().items[id] = { name = name, link = linkOf(id, item) }
    return true, string.format(L["rule: %s goes to %s."], linkOf(id, item), name)
end

function rules.remove(item)
    if ns.mayEdit and not ns.mayEdit() then return false, ns.deniedText() end
    local id = itemID(item)
    if not id or not db().items[id] then return false, L["no rule for that item."] end
    local rule = db().items[id]
    db().items[id] = nil
    return true, string.format(L["rule removed: %s."], rule.link or id)
end

function rules.setEnabled(on) db().enabled = on and true or nil end
function rules.setAnnounce(on) db().quiet = not on or nil end

-- rules.list: the rules sorted by item ID, as { id, name, link }.
function rules.list()
    local list = {}
    for id, rule in pairs(db().items) do table.insert(list, { id = id, name = rule.name, link = linkOf(id, rule.link) }) end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

-- An item a rule may still hand out: not rolled, won, set aside or handed out.
local function untouched(entry)
    return entry and not entry.endsAt and not entry.winner and not entry.winners and not entry.nobody
        and not entry.rollLog and not entry.later and not entry.record and not entry.disenchanter
        and not entry.free and not entry.ruleTarget
end

-- rules.waitingFor: the rule's player for an item in BEUTE that the rule has
-- not handed out yet (shown as RULE -> name), else nil.
function rules.waitingFor(entry)
    if not rules.enabled() or not untouched(entry) then return nil end
    local rule = db().items[itemID(entry.item) or 0]
    return rule and rule.name or nil
end

-- rules.onLootOpened hands every rule's item in the window to its player.
function rules.onLootOpened()
    local hooks = ns.ruleHooks
    if not rules.enabled() or ns.testMode or not hooks or not hooks.isMasterLooter() then return end
    if ns.mayEdit and not ns.mayEdit() then return end
    for slot, info in pairs(hooks.slots()) do
        local entry = info.entry
        local rule = db().items[itemID(info.link) or 0]
        if rule and untouched(entry) and not hooks.pending(slot) and GetLootSlotLink(slot) == info.link then
            local index = hooks.candidateIndex(rule.name)
            if index then
                entry.ruleTarget = rule.name
                GiveMasterLoot(slot, index)
            elseif not entry.ruleWarned then
                entry.ruleWarned = true
                local text = string.format(L["Rule: %s cannot receive %s (not a master-loot candidate); it stays in BEUTE."],
                    rule.name, info.link)
                ns.setStatus(text)
                ns.say(text)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Counted items (FR-RL-039): per raid, from its awards.
---------------------------------------------------------------------------
function rules.countedIDs()
    local ids = { [SHARD] = true }
    for id in pairs(db().items) do ids[id] = true end
    return ids
end

-- rules.count: { { id, link, total, players = { { name, count } } } } of `raid`.
function rules.count(raid)
    local ids, byID, order = rules.countedIDs(), {}, {}
    for _, record in ipairs(raid and raid.history or {}) do
        local id = record.itemID or itemID(record.item)
        if id and ids[id] and record.state ~= "deleted" then
            local entry = byID[id]
            if not entry then
                entry = { id = id, link = linkOf(id, record.item), total = 0, byName = {}, players = {} }
                byID[id] = entry
                table.insert(order, entry)
            end
            entry.total = entry.total + 1
            local name = record.recipient or "?"
            if not entry.byName[ns.lower(name)] then
                entry.byName[ns.lower(name)] = { name = name, count = 0 }
                table.insert(entry.players, entry.byName[ns.lower(name)])
            end
            entry.byName[ns.lower(name)].count = entry.byName[ns.lower(name)].count + 1
        end
    end
    table.sort(order, function(a, b) return a.id < b.id end)
    for _, entry in ipairs(order) do
        table.sort(entry.players, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return ns.lower(a.name) < ns.lower(b.name)
        end)
    end
    return order
end

-- rules.countedSuffix: "  |  4x [Shadowfrost Shard]" for a heading, or "".
function rules.countedSuffix(raid)
    local parts = {}
    for _, entry in ipairs(rules.count(raid)) do table.insert(parts, entry.total .. "x " .. entry.link) end
    if table.getn(parts) == 0 then return "" end
    return "  |  " .. table.concat(parts, ", ")
end

-- rules.countedLines: "[Shadowfrost Shard]: 4 (Tank 3, Heal 1)" per counted item.
function rules.countedLines(raid)
    local lines = {}
    for _, entry in ipairs(rules.count(raid)) do
        local names = {}
        for _, player in ipairs(entry.players) do table.insert(names, player.name .. " " .. player.count) end
        table.insert(lines, string.format("%s: %d (%s)", entry.link, entry.total, table.concat(names, ", ")))
    end
    return lines
end

---------------------------------------------------------------------------
-- The ITEM RULES window (SETTINGS > ITEM RULES, or /ledger rules).
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "RaidLedgerRulesWindow", ns.Ledger)
window:SetWidth(300)
window:SetHeight(MAX_ROWS * 18 + 172)
window:SetPoint("TOPLEFT", ns.Ledger, "TOPRIGHT", 4, 0)
window:SetFrameLevel(ns.Ledger:GetFrameLevel() + 10)
ns.makeBackdrop(window, 0.018, 0.031, 0.055, 0.97)
window:Hide()

local title = ns.label(window, "GameFontNormal", 12, {0.54, 0.88, 1.00})
title:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -12)
title:SetText(L["ITEM RULES"])
local close = ns.flatButton(window, "X", 22, "RaidLedgerRulesClose")
close:SetHeight(20)
close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -8, -8)
close:SetScript("OnClick", function() window:Hide() end)

local onButton = ns.flatButton(window, L["RULES: OFF"], 134, "RaidLedgerRulesToggle")
onButton:SetHeight(20)
onButton:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -36)
local announceButton = ns.flatButton(window, L["ANNOUNCE: ON"], 134, "RaidLedgerRulesAnnounce")
announceButton:SetHeight(20)
announceButton:SetPoint("LEFT", onButton, "RIGHT", 8, 0)

local function box(name, caption, y)
    local text = ns.label(window, "GameFontNormalSmall", 10, {0.75, 0.85, 0.92})
    text:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y - 5)
    text:SetText(caption)
    local edit = CreateFrame("EditBox", name, window, "InputBoxTemplate")
    edit:SetPoint("TOPLEFT", window, "TOPLEFT", 72, y)
    edit:SetWidth(120)
    edit:SetHeight(22)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return edit
end
local itemBox = box("RaidLedgerRuleItem", L["Item"], -64)
local nameBox = box("RaidLedgerRuleName", L["Player"], -90)
nameBox:SetMaxLetters(24)
local targetButton = ns.flatButton(window, L["+ TARGET"], 90, "RaidLedgerRuleTarget")
targetButton:SetHeight(20)
targetButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -91)
local addButton = ns.flatButton(window, L["ADD"], 90, "RaidLedgerRuleAdd")
addButton:SetHeight(20)
addButton:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -65)

local hint = ns.label(window, "GameFontNormalSmall", 9, {0.45, 0.60, 0.68})
hint:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -118)
hint:SetPoint("RIGHT", window, "RIGHT", -12, 0)
hint:SetJustifyH("LEFT")
hint:SetText(L["Shift-click an item or type its ID. Rule items count for nobody."])

local rows = {}
for i = 1, MAX_ROWS do
    local row = CreateFrame("Frame", "RaidLedgerRule" .. i, window)
    row:SetHeight(16)
    row:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -136 - (i - 1) * 18)
    row:SetPoint("RIGHT", window, "RIGHT", -12, 0)
    row.text = ns.label(row, "GameFontNormalSmall", 10, {0.82, 0.91, 0.96}, "RaidLedgerRule" .. i .. "Text")
    row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -28, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.remove = ns.flatButton(row, "X", 22, "RaidLedgerRule" .. i .. "Remove")
    row.remove:SetHeight(16)
    row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.remove:SetScript("OnClick", function()
        local _, text = rules.remove(row.id)
        ns.setStatus(text)
        rules.refresh()
    end)
    ns.tip(row.remove, L["Remove this rule"])
    rows[i] = row
end
local emptyText = ns.label(window, "GameFontNormalSmall", 10, {0.42, 0.61, 0.70})
emptyText:SetPoint("TOPLEFT", window, "TOPLEFT", 12, -138)
emptyText:SetText(L["No rules yet."])

function rules.refresh()
    onButton:SetText(rules.enabled() and L["RULES: ON"] or L["RULES: OFF"])
    announceButton:SetText(rules.announces() and L["ANNOUNCE: ON"] or L["ANNOUNCE: OFF"])
    local list = rules.list()
    for i, row in ipairs(rows) do
        local rule = list[i]
        if rule then
            row.id = rule.id
            row.text:SetText(string.format("%s -> %s", rule.link, rule.name))
            row:Show()
        else
            row.id = nil
            row:Hide()
        end
    end
    if list[1] then emptyText:Hide() else emptyText:Show() end
    local mayEdit = not ns.mayEdit or ns.mayEdit()
    for _, button in ipairs({ onButton, announceButton, addButton, targetButton }) do ns.setEnabled(button, mayEdit) end
    if ns.ui and ns.ui.refresh then ns.ui.refresh() end
end

function rules.toggleWindow()
    if window:IsShown() then window:Hide() else
        if not ns.Ledger:IsShown() then ns.Ledger:Show() end
        rules.refresh()
        window:Show()
    end
end

local function addFromBoxes()
    local ok, text = rules.add(itemBox:GetText(), nameBox:GetText())
    ns.setStatus(text)
    if ok then
        itemBox:SetText("")
        nameBox:SetText("")
        itemBox:ClearFocus()
        nameBox:ClearFocus()
    end
    rules.refresh()
end
addButton:SetScript("OnClick", addFromBoxes)
nameBox:SetScript("OnEnterPressed", addFromBoxes)
itemBox:SetScript("OnEnterPressed", function(self) nameBox:SetFocus() end)
targetButton:SetScript("OnClick", function()
    if UnitExists("target") and UnitIsPlayer("target") then nameBox:SetText(UnitName("target")) end
end)
onButton:SetScript("OnClick", function()
    rules.setEnabled(not rules.enabled())
    rules.refresh()
end)
announceButton:SetScript("OnClick", function()
    rules.setAnnounce(not rules.announces())
    rules.refresh()
end)

-- Shift-click on an item puts its link into the item box while it has focus.
if ChatEdit_InsertLink then
    local insertLink = ChatEdit_InsertLink
    ChatEdit_InsertLink = function(text)
        if itemBox:HasFocus() and text then
            itemBox:SetText(text)
            return true
        end
        return insertLink(text)
    end
end

ns.tip(onButton, L["Rules act only while this is on, you are the master looter and an editor"])
ns.tip(announceButton, L["Announce rule hand-outs in raid chat, or tell only you"])
ns.tip(itemBox, L["The item: shift-click it, or type its item ID"])
ns.tip(nameBox, L["Who gets it"])
ns.tip(targetButton, L["Use your target's name"])
ns.tip(addButton, L["Add the rule (an item has one rule; a new one replaces it)"])

-- Addon Forge's test bridge (test client only) may observe and click the window.
local bridgeEvents = CreateFrame("Frame")
bridgeEvents:RegisterEvent("PLAYER_LOGIN")
bridgeEvents:SetScript("OnEvent", function()
    if not (ForgeTestBridge and ForgeTestBridge.RegisterFrame) then return end
    ForgeTestBridge:RegisterFrame("RaidLedgerRulesWindow", window)
    ForgeTestBridge:RegisterFrame("RaidLedgerRulesToggle", onButton)
    ForgeTestBridge:RegisterFrame("RaidLedgerRulesAnnounce", announceButton)
    ForgeTestBridge:RegisterFrame("RaidLedgerRuleItem", itemBox)
    ForgeTestBridge:RegisterFrame("RaidLedgerRuleName", nameBox)
    ForgeTestBridge:RegisterFrame("RaidLedgerRuleAdd", addButton)
    ForgeTestBridge:RegisterFrame("RaidLedgerRule1Text", rows[1].text)
    ForgeTestBridge:RegisterFrame("RaidLedgerRule1Remove", rows[1].remove)
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------
ns.commands.rule = function(rest)
    local command, args = ns.trim(rest or ""):match("^(%S*)%s*(.-)$")
    command = ns.lower(command or "")
    local ok, text
    if command == "add" then
        -- The name is the last word; the item is a link (with spaces) or an ID.
        local item, name = string.match(args, "^(.-)%s+(%S+)$")
        ok, text = rules.add(item, name)
    elseif command == "del" or command == "remove" then
        ok, text = rules.remove(args)
    elseif command == "on" or command == "off" then
        if ns.mayEdit and not ns.mayEdit() then
            text = ns.deniedText()
        else
            rules.setEnabled(command == "on")
            text = rules.enabled() and L["item rules are on."] or L["item rules are off."]
        end
    elseif command == "announce" and (args == "on" or args == "off") then
        rules.setAnnounce(args == "on")
        text = rules.announces() and L["rule hand-outs are announced."] or L["rule hand-outs are told only to you."]
    else
        text = L["usage: /ledger rule add <item link or ID> <name> | del <ID> | on | off | announce on|off"]
    end
    ns.say(text)
    rules.refresh()
end
ns.commands.rules = function()
    local list = rules.list()
    ns.say(rules.enabled() and L["item rules are on."] or L["item rules are off."])
    if not list[1] then ns.say(L["No rules yet."]) end
    for _, rule in ipairs(list) do ns.say(string.format("  %s -> %s", rule.link, rule.name)) end
end
ns.commands.counted = function()
    local lines = rules.countedLines(ns.core.shownRaid())
    if not lines[1] then ns.say(L["no counted items in the shown raid."]) end
    for _, line in ipairs(lines) do ns.say(line) end
end
table.insert(ns.help, L["/ledger rule add <item> <name> | del <ID> | on | off, /ledger rules - item rules"])
table.insert(ns.help, L["/ledger counted - counted items (Shadowfrost Shards) of the shown raid, per player"])
