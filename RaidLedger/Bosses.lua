-- RaidLedger boss names (FR-RL-040): which boss an item or award came from.
-- The core keeps each loot source's creature ID (`npc`, exported to the
-- website) and, for chests, the boss of the last boss fight (`boss`). This
-- file turns them into names, in this order:
--   1. the name the client gave that creature when its loot was taken
--      (RaidLedgerDB.npcNames, so it is in the client's language),
--   2. the built-in table below (always for bosses made of several creatures,
--      such as the Blood Prince Council), then the loot table of the other
--      WotLK raids (LootTable.lua, FR-RL-064),
--   3. the creature ID itself.
-- Loot from no boss corpse (chests, an untargeted or trash corpse) gets its
-- boss from the items in the loot window (FR-RL-064) before the chest name.
-- FR-RL-078 (#40): each item's boss is decided per item (bosses.decide):
-- a hand pick, the group TOKENS & MATERIALS, the loot table, the loot
-- window's boss, else Other; never a time-based guess or a creature's ID.
-- Names are learned only for creatures whose loot was taken, so the saved
-- list stays as small as the loot list.
local _, ns = ...
local L = ns.L

-- Icecrown Citadel. `fixed` bosses consist of several creatures and always
-- show the table's name. ASSUMPTION: the gunship's and Valithria's IDs are the
-- units the client shows during those fights (boss1-boss4 or the target);
-- to be checked live.
local BOSSES = {
    [36612] = { name = "Lord Marrowgar" },
    [36855] = { name = "Lady Deathwhisper" },
    [36948] = { name = "Gunship Battle", fixed = true },   -- Muradin Bronzebeard
    [36939] = { name = "Gunship Battle", fixed = true },   -- High Overlord Saurfang
    [37540] = { name = "Gunship Battle", fixed = true },   -- The Skybreaker
    [37215] = { name = "Gunship Battle", fixed = true },   -- Orgrim's Hammer
    [37813] = { name = "Deathbringer Saurfang" },
    [36626] = { name = "Festergut" },
    [36627] = { name = "Rotface" },
    [36678] = { name = "Professor Putricide" },
    [37970] = { name = "Blood Prince Council", fixed = true },   -- Prince Valanar
    [37972] = { name = "Blood Prince Council", fixed = true },   -- Prince Keleseth
    [37973] = { name = "Blood Prince Council", fixed = true },   -- Prince Taldaram
    [37955] = { name = "Blood-Queen Lana'thel" },
    [36789] = { name = "Valithria Dreamwalker" },
    [36853] = { name = "Sindragosa" },
    [36597] = { name = "The Lich King" },
}

-- Chests (FR-RL-063): the name the client shows for the chest when it is
-- opened, read from the mouse-over tooltip. The English names are built in;
-- any other (e.g. German) name is learned when a player picks the boss for
-- that chest's loot by hand, and recognised from then on.
local CHESTS = {
    ["Gunship Armory"] = 36948,
    ["Cache of the Dreamwalker"] = 36789,
}
-- FR-RL-064: the chest names of the loot table (English and German) as well.
local TABLE = ns.lootTable or { bosses = {}, chests = {} }
for name, npc in pairs(TABLE.chests or {}) do
    if not CHESTS[name] then CHESTS[name] = npc end
end

-- The bosses offered when a player picks one by hand, in Icecrown order.
local CHOICES = { 36612, 36855, 36948, 37813, 36626, 36627, 36678, 37970, 37955, 36789, 36853, 36597 }

local bosses = {}
ns.bosses = bosses

-- npcFromGUID reads the creature ID from a 3.3.5a GUID (same rule as the core).
local function npcFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind = string.sub(guid, 3, 5)
    if kind ~= "F13" and kind ~= "F15" then return nil end
    return tonumber(string.sub(guid, 7, 12), 16)   -- six hex digits: 0xF130 + ID + counter
end

local function names()
    local db = ns.ensureDatabase()
    db.npcNames = db.npcNames or {}
    return db.npcNames
end

-- ns.learnName keeps the client's name of a creature whose loot was taken.
function ns.learnName(npc, name)
    npc = tonumber(npc)
    if not npc or type(name) ~= "string" then return end
    name = ns.field(ns.trim(name))
    -- A creature the client does not know yet is "Unknown" (UNKNOWNOBJECT).
    if name == "" or name == (UNKNOWNOBJECT or "Unknown") then return end
    names()[npc] = name
end

-- tableName: the loot table's name of boss `npc` in the client's language,
-- and whether that boss consists of several creatures.
local function tableName(npc)
    npc = TABLE.members and TABLE.members[npc] or npc
    local row = TABLE.bosses and TABLE.bosses[npc]
    if not row then return nil end
    return (GetLocale() == "deDE" and row[3] or row[2]), row[4]
end

-- bosses.nameOf: the name of creature `npc`, or nil without an ID.
function bosses.nameOf(npc)
    npc = tonumber(npc)
    if not npc then return nil end
    local known = BOSSES[npc]
    if known and known.fixed then return L[known.name] end
    local listed, several = tableName(npc)
    if listed and several then return listed end
    local learned = names()[npc]
    if learned then return learned end
    if known then return L[known.name] end
    if listed then return listed end
    return string.format(L["NPC %d"], npc)
end

---------------------------------------------------------------------------
-- FR-RL-064: the boss from the items in the loot window. Each item of the
-- loot table names the bosses that drop it; the boss is the one that all
-- listed items of the window share. Items in no list (tokens, trash, gold)
-- say nothing; items of two different bosses give no boss.
---------------------------------------------------------------------------
local itemBosses   -- itemID -> { npc, ... }, built on first use

local function bossesOf(itemID)
    if not itemBosses then
        itemBosses = {}
        for npc, row in pairs(TABLE.bosses or {}) do
            for _, id in ipairs(row[5] or {}) do
                itemBosses[id] = itemBosses[id] or {}
                table.insert(itemBosses[id], npc)
            end
        end
    end
    return itemBosses[itemID]
end
bosses.bossesOf = bossesOf

-- bosses.fromItems: the one boss all listed items of `links` share, or nil.
function bosses.fromItems(links)
    local common
    for _, link in ipairs(links) do
        local id = tonumber(string.match(link or "", "item:(%d+)"))
        local list = id and bossesOf(id)
        if list then
            if not common then
                common = {}
                for _, npc in ipairs(list) do common[npc] = true end
            else
                local still = {}
                for _, npc in ipairs(list) do
                    if common[npc] then still[npc] = true end
                end
                common = still
            end
        end
    end
    if not common then return nil end
    local found
    for npc in pairs(common) do
        if found then return nil end   -- still two bosses possible
        found = npc
    end
    return found
end

-- ns.lootWindowBoss: the boss of the items in the open loot window, or nil.
function ns.lootWindowBoss()
    local links = {}
    for slot = 1, GetNumLootItems() or 0 do
        local link = GetLootSlotLink(slot)
        if link then table.insert(links, link) end
    end
    return bosses.fromItems(links)
end

-- ns.isBossNpc: whether a creature entry is a known boss (the boss list or the
-- loot table, FR-RL-040/063); FR-RL-074 keeps other corpses' loot out of BEUTE.
function ns.isBossNpc(npc)
    npc = tonumber(npc)
    return npc ~= nil and (BOSSES[npc] ~= nil or tableName(npc) ~= nil)
end

-- ns.canComeFromBoss: whether a boss or boss chest can drop the item of `link`
-- (an item link or ID) and no raid trash does (LootTable.lua `bossItems`);
-- FR-RL-074 lists such an item from any corpse.
local bossItems
function ns.canComeFromBoss(link)
    local id = tonumber(link) or tonumber(string.match(link or "", "item:(%d+)"))
    if not id then return false end
    if not bossItems then
        bossItems = {}
        for _, item in ipairs(TABLE.bossItems or {}) do bossItems[item] = true end
    end
    return bossItems[id] == true
end

-- ns.corpseBoss: for a corpse that is no known boss (trash, a wrong
-- mouse-over), the boss of its items; nil for a boss's own corpse.
function ns.corpseBoss(npc)
    npc = tonumber(npc)
    if npc and (BOSSES[npc] or tableName(npc)) then return nil end
    return ns.lootWindowBoss()
end

---------------------------------------------------------------------------
-- FR-RL-078: one boss per item, and the group TOKENS & MATERIALS.
---------------------------------------------------------------------------
-- The kinds of the group, in heading order: the six Marks of Sanctification
-- (normal and heroic counted apart), the Shadowfrost Shard and Primordial Saronite.
local KINDS = {
    { id = 52027, name = "Conqueror's Mark of Sanctification", deName = "Weiheabzeichen des Eroberers", classes = "Paladin, Priest, Warlock" },
    { id = 52030, name = "Conqueror's Mark of Sanctification", deName = "Weiheabzeichen des Eroberers", classes = "Paladin, Priest, Warlock", hc = true },
    { id = 52026, name = "Protector's Mark of Sanctification", deName = "Weiheabzeichen des Beschützers", classes = "Warrior, Hunter, Shaman" },
    { id = 52029, name = "Protector's Mark of Sanctification", deName = "Weiheabzeichen des Beschützers", classes = "Warrior, Hunter, Shaman", hc = true },
    { id = 52025, name = "Vanquisher's Mark of Sanctification", deName = "Weiheabzeichen des Bezwingers", classes = "Rogue, Death Knight, Mage, Druid" },
    { id = 52028, name = "Vanquisher's Mark of Sanctification", deName = "Weiheabzeichen des Bezwingers", classes = "Rogue, Death Knight, Mage, Druid", hc = true },
    { id = 50274, name = "Shadowfrost Shard", deName = "Schattenfrostsplitter" },
    { id = 49908, name = "Primordial Saronite", deName = "Urtümliches Saronit" },
}
local KIND_OF = {}
for i, kind in ipairs(KINDS) do KIND_OF[kind.id] = i end

local function itemIDOf(x)
    return tonumber(x.itemID) or tonumber(string.match(x.item or "", "item:(%d+)"))
end

-- tableBoss: the one boss the loot table names for an item, or nil.
local function tableBoss(id)
    local list = id and bossesOf(id)
    if list and table.getn(list) == 1 then return list[1] end
end

-- windowBossOf: the boss the item's loot window gave (FR-RL-040/063/064): the
-- saved `boss` (a pick marks itself `picked`), else a boss's own corpse.
local function windowBossOf(x)
    if x.boss then return x.boss end
    if x.npc and ns.isBossNpc(x.npc) then return x.npc end
end

-- bosses.decide: how the boss of an entry or award is decided, first match
-- wins: "picked", "group", "table", "window" or "other", with the boss.
function bosses.decide(x)
    local id = itemIDOf(x)
    if x.picked and x.boss then return "picked", x.boss end
    if id and KIND_OF[id] then return "group" end
    local listed = tableBoss(id)
    if listed then return "table", listed end
    local window = windowBossOf(x)
    if window then return "window", window end
    return "other"
end

-- bosses.isGroupItem: the item belongs to TOKENS & MATERIALS.
function bosses.isGroupItem(x) return x and KIND_OF[itemIDOf(x) or 0] ~= nil end

-- bosses.sourceOf: the boss name an entry or award is shown under.
function bosses.sourceOf(x)
    if not x then return nil end
    local how, npc = bosses.decide(x)
    if how == "group" then return L["TOKENS & MATERIALS"] end
    return bosses.nameOf(npc) or L["Other"]
end

-- ns.addSourceLine adds "From: <boss>" to the shown tooltip; a pick against
-- the table shows both, and a group item says where it was looted.
function ns.addSourceLine(x)
    if not x then return end
    local how, npc = bosses.decide(x)
    local source = bosses.sourceOf(x)
    local listed = how == "picked" and tableBoss(itemIDOf(x))
    if listed and bosses.nameOf(listed) ~= source then
        source = string.format(L["%s (picked; table: %s)"], source, bosses.nameOf(listed))
    end
    GameTooltip:AddLine(string.format(L["From: %s"], source), 0.75, 0.85, 0.92)
    local window = how == "group" and windowBossOf(x)
    if window then GameTooltip:AddLine(string.format(L["Looted from: %s"], bosses.nameOf(window)), 0.75, 0.85, 0.92) end
end

-- kindCounts: how many items of each kind `lines` hold (countOf(line) each).
local function kindCounts(lines, itemOf, countOf)
    local counts = {}
    for _, line in ipairs(lines) do
        local x = itemOf(line)
        local i = x and KIND_OF[itemIDOf(x) or 0]
        if i then counts[i] = (counts[i] or 0) + (countOf and countOf(line) or 1) end
    end
    return counts
end

-- bosses.addGroupLines adds each counted kind to the heading's tooltip: its
-- icon (none while the client has not cached it), name, [HC], count, classes.
function bosses.addGroupLines(counts)
    for i, kind in ipairs(KINDS) do
        if counts and counts[i] then
            -- The item's own name; until the client caches it, the built-in one
            -- (not in ns.L, so item names in chat stay as the client sent them).
            local name, _, _, _, _, _, _, _, _, icon = GetItemInfo(kind.id)
            name = name or (GetLocale() == "deDE" and kind.deName or kind.name)
            local text = string.format("%s%s%s: %d", icon and ("|T" .. icon .. ":0|t ") or "", name,
                kind.hc and " [HC]" or "", counts[i])
            if kind.classes then text = text .. " (" .. L[kind.classes] .. ")" end
            GameTooltip:AddLine(text, 0.82, 0.91, 0.96)
        end
    end
end

-- bosses.group: `lines` grouped by boss, in the order the bosses appear, with
-- TOKENS & MATERIALS last, headed like a boss. Each group: { source, lines,
-- counts (the group only, per kind, for its tooltip) }.
function bosses.group(lines, itemOf, countOf)
    local order, groups, special = {}, {}, nil
    for _, line in ipairs(lines) do
        local x = itemOf(line)
        if x and bosses.isGroupItem(x) and not (x.picked and x.boss) then
            special = special or { source = L["TOKENS & MATERIALS"], lines = {} }
            table.insert(special.lines, line)
        else
            local source = bosses.sourceOf(x)
            if not groups[source] then
                groups[source] = { source = source, lines = {} }
                table.insert(order, groups[source])
            end
            table.insert(groups[source].lines, line)
        end
    end
    if special then
        special.counts = kindCounts(special.lines, itemOf, countOf)
        table.insert(order, special)
    end
    return order
end

-- ns.isBossUnit: `unit` is a raid boss: a boss unit (boss1-boss4), classified
-- "worldboss", or a creature the built-in table or the loot table names as a
-- boss (bosses the server does not classify as "worldboss"). Used by the loot
-- method button (FR-RL-019).
function ns.isBossUnit(unit)
    if string.find(unit, "^boss") then return UnitExists(unit) and true or false end
    if UnitClassification and UnitClassification(unit) == "worldboss" then return true end
    if not UnitExists(unit) or UnitIsPlayer(unit) then return false end
    local npc = npcFromGUID(UnitGUID(unit))
    return npc and (BOSSES[npc] or tableName(npc)) and true or false
end

local function chestNames()
    local db = ns.ensureDatabase()
    db.chestNames = db.chestNames or {}
    return db.chestNames
end

-- ns.chestName: the name of the object under the mouse when loot opens from
-- no corpse (a chest), from the game tooltip, or nil.
function ns.chestName()
    if not (GameTooltip and GameTooltip:IsShown()) then return nil end
    local line = _G["GameTooltipTextLeft1"]
    local text = line and line:GetText()
    if type(text) ~= "string" then return nil end
    text = ns.field(ns.trim(string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")))
    text = string.gsub(text, "|r", "")
    return text ~= "" and text or nil
end

-- ns.chestBoss: for loot that comes from no corpse, the boss of its items
-- (FR-RL-064), else of a known chest (learned or built in, FR-RL-063). No
-- time-based guess (FR-RL-078): the last boss fight names nothing.
function ns.chestBoss(chest)
    local fromItems = ns.lootWindowBoss()
    if fromItems then return fromItems end
    return chest and (chestNames()[chest] or CHESTS[chest]) or nil
end

---------------------------------------------------------------------------
-- /ledger bosses: the shown raid's awards per boss, in the order of their
-- first award.
---------------------------------------------------------------------------
function bosses.report(raid)
    local order, groups = {}, {}
    for i = table.getn(raid.history or {}), 1, -1 do   -- history is newest first
        local record = raid.history[i]
        if record.state ~= "deleted" then
            local source = bosses.sourceOf(record)
            if not groups[source] then
                groups[source] = {}
                table.insert(order, source)
            end
            table.insert(groups[source], record)
        end
    end
    if table.getn(order) == 0 then
        ns.say(L["no awards to list by boss."])
        return
    end
    for _, source in ipairs(order) do
        local list = groups[source]
        ns.say(string.format(L["%s: %d item(s)"], source, table.getn(list)))
        for _, record in ipairs(list) do
            ns.say(string.format("  %s -> %s", record.item or "?", record.recipient or "?"))
        end
    end
end

---------------------------------------------------------------------------
-- Picking the boss by hand (FR-RL-063): a click on a boss heading in BEUTE or
-- VERGABEN (grouping on) opens this list; the choice applies to every item
-- under that heading and teaches the names of the chests they came from.
---------------------------------------------------------------------------
-- bosses.assign sets the boss of list lines ({ entry }, { record },
-- { records }) or of awards; npc nil goes back to the creature the loot came from.
function bosses.assign(items, npc)
    local function set(x)
        if not x then return end
        x.boss = npc
        x.picked = npc and true or nil   -- FR-RL-078: a pick wins over the table
        -- (no boss) forgets a learned chest name too, so a wrong one can be undone (2026-12-07).
        if x.chest then chestNames()[x.chest] = npc end
    end
    for _, item in ipairs(items or {}) do
        local x = item.entry or item.record or (not item.records and item) or nil
        set(x)
        if x and x.record then set(x.record) end
        for _, record in ipairs((item.records or (x and x.records)) or {}) do set(record) end
    end
end

local ROW_HEIGHT = 16
local menu = CreateFrame("Frame", "RaidLedgerBossMenu", UIParent)
-- Above the RaidLedger window (DIALOG, raised on every click), which covered
-- the list when both shared a strata (live run 673670a42706).
menu:SetFrameStrata("FULLSCREEN_DIALOG")
menu:SetClampedToScreen(true)
menu:SetWidth(230)   -- the German caption needs 221 px
menu:SetHeight((table.getn(CHOICES) + 1) * ROW_HEIGHT + 26)
ns.makeBackdrop(menu, 0.025, 0.052, 0.078, 0.99)
menu:EnableMouse(true)
menu:Hide()
local menuCaption = ns.label(menu, "GameFontNormalSmall", 10, {0.94, 0.97, 1.00}, "RaidLedgerBossMenuCaption")
menuCaption:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -6)
menuCaption:SetText(L["Which boss did this drop?"])
for i = 1, table.getn(CHOICES) + 1 do
    local npc = CHOICES[i]   -- the last row: no boss (back to the loot's own source)
    local row = CreateFrame("Button", "RaidLedgerBossMenu" .. i, menu)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -22 - (i - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", menu, "RIGHT", -4, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    local text = ns.label(row, "GameFontNormalSmall", 10, {0.82, 0.91, 0.96}, "RaidLedgerBossMenu" .. i .. "Text")
    text:SetPoint("LEFT", row, "LEFT", 4, 0)
    text:SetText(npc and L[BOSSES[npc].name] or L["(no boss)"])
    row:SetScript("OnClick", function()
        local items = menu.items
        menu:Hide()
        if ns.mayEdit and not ns.mayEdit() then
            ns.say(ns.deniedText())
            return
        end
        bosses.assign(items, npc)
        if ns.ui and ns.ui.refresh then ns.ui.refresh() end
    end)
end

-- ns.openBossMenu shows the boss list below `anchor` for `items`.
function ns.openBossMenu(anchor, items)
    if menu:IsShown() and menu.anchor == anchor then
        menu:Hide()
        return
    end
    menu.anchor, menu.items = anchor, items
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu:Show()
end

local commands, help = {}, {}   -- registered at the end (FR-RL-060)
commands.bosses = function()
    bosses.report(ns.core.shownRaid())
end
table.insert(help, L["/ledger bosses - the shown raid's loot per boss"])

RaidLedger:RegisterModule("Bosses", { commands = commands, help = help })   -- FR-RL-060
