-- RaidLedger editors and addon users (raid feedback 2026-10-19).
-- Editors: the names that may change the ledger (start rolls, award, park,
-- correct). Set in the SETTINGS panel or with /ledger allow|deny|editors,
-- saved for the account and shared with the group, so everybody else's ledger
-- only watches and ignores awards from non-editors. Since 2026-12-11
-- (FR-RL-055, wow-addons#44) the list is never open in a group: the raid
-- leader is always an editor, and since 2026-12-13 so is the master looter.
-- The list belongs to one raid: entering a raid starts it again with only
-- those two, so nobody brings editors along. Outside a group a ledger is its
-- own player's.
-- Addon users: every ledger says hello with its version, RaidWishlist answers
-- too, and the panel shows which raid members run which addon.
-- Messages (prefix FLLedger, ";"-separated like every RaidLedger format):
--   HQ;<name>                  who runs the addons? (after login / joining a group)
--   H;<version>;<editor 0/1>   a ledger: its version, and whether it may edit
--   HW;<version>               a wishlist
--   E;<changedAt>;<name,...>   the editor list (accepted from an editor only)
local addonName, ns = ...
local L = ns.L
local Ledger = ns.Ledger
local VERSION = GetAddOnMetadata and GetAddOnMetadata(addonName, "Version") or "?"
local EDITOR_SLOTS = 8
local COLUMNS, ROWS = 5, 5

local users = {}        -- lower(name) -> { name, ledger = version, editor = bool, wishlist = version }
local helloAt, askAt    -- when to send our hello (and ask the group for theirs)
local groupSize = 0

local function editors()
    local db = ns.ensureDatabase()
    db.editors = db.editors or {}
    return db.editors
end

local function listed(name)
    for _, editor in ipairs(editors()) do
        if ns.lower(editor) == ns.lower(name or "") then return true end
    end
    return false
end

-- A battleground's group looks like a raid to the API, but is none here.
local function inBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end
local function inRaid() return (GetNumRaidMembers() or 0) > 0 and not inBattleground() end
local function inGroup() return (GetNumRaidMembers() or 0) > 0 or (GetNumPartyMembers() or 0) > 0 end

-- raidLeaderName: the raid's leader (rank 2), nil outside a raid. A party
-- leader is not one (FR-RL-055: only a raid leader is always an editor).
local function raidLeaderName()
    if not inRaid() then return nil end
    if IsRaidLeader() then return ns.playerName() end
    for i = 1, GetNumRaidMembers() do
        local name, rank = GetRaidRosterInfo(i)
        if name and rank == 2 then return name end
    end
end

local function isRaidLeader(name)
    local leader = raidLeaderName()
    return leader ~= nil and ns.lower(leader) == ns.lower(name or "")
end

-- isMasterLooter: whether the raid's loot goes to `name` (nobody in a party).
local function isMasterLooter(name)
    local master = inRaid() and ns.masterLooterName and ns.masterLooterName() or nil
    return master ~= nil and ns.lower(master) == ns.lower(name or "")
end

local function isEditor(name) return listed(name) or isRaidLeader(name) or isMasterLooter(name) end

function ns.hasEditors() return table.getn(editors()) > 0 end
function ns.mayEdit() return not inGroup() or isEditor(ns.playerName()) end
function ns.trusts(sender) return isEditor(sender) end

-- keepFixed puts the raid leader and the master looter on the list. Every
-- ledger does that by itself, so it does not count as a change to share
-- (editorsAt stays).
local function keepFixed()
    if not inRaid() then return false end
    local added = false
    local master = ns.masterLooterName and ns.masterLooterName()
    for _, name in ipairs({ raidLeaderName() or "", master or "" }) do
        if name ~= "" and not listed(name) then
            table.insert(editors(), name)
            added = true
        end
    end
    return added
end

-- checkRaid starts the list again when this player enters a raid (FR-RL-055
-- rule 2). db.editorsRaid says that the list is the current raid's; it is
-- saved, so a reload in a raid keeps the list. After a login the client
-- learns its raid only a moment later: until settledAt no raid means "not
-- known yet", not "left the raid".
local settledAt
local function checkRaid()
    if inBattleground() then return end
    local db = ns.ensureDatabase()
    if not inRaid() then
        if settledAt and GetTime() >= settledAt then db.editorsRaid = nil end
        return
    end
    if not db.editorsRaid then
        local others = false
        for _, name in ipairs(editors()) do
            if not isRaidLeader(name) and not isMasterLooter(name) then others = true end
        end
        db.editors, db.editorsAt, db.editorsRaid = {}, 0, true
        helloAt, askAt = helloAt or (GetTime() + 5), true   -- ask for the raid's own list
        if others then ns.say(L["new raid group: the editor list starts again with the raid leader and the master looter."]) end
    end
end

-- capitalize writes a typed name like the client does ("cara" -> "Cara").
-- Only the first ASCII letter changes: string.lower/upper must never touch
-- the bytes of letters like "ä" (an emulated run turned "Seelenfänger" into
-- garbage that way); names are compared case-insensitively anyway.
local function capitalize(name)
    name = ns.trim(name or "")
    local first = string.sub(name, 1, 1)
    if first == "" or string.byte(first) > 127 then return name end
    return string.upper(first) .. string.sub(name, 2)
end

-- What a shared list may hold (MSG-RL-11, Addon Forge SC-019): letters only (bytes
-- above 127 are parts of letters like "ä"), so never "|"; a raid has 40 players.
local MAX_EDITORS, MAX_AHEAD = 40, 300

local function isName(name)
    local length = string.len(name)
    return length >= 2 and length <= 24 and string.find(name, "^[%a\128-\255]+$") ~= nil
end

-- listTime: when our list last changed. The newest list wins, so a time far ahead
-- of our clock (an older version accepted any) would freeze it: that one counts as 0.
local function listTime()
    local at = ns.ensureDatabase().editorsAt or 0
    return at <= time() + MAX_AHEAD and at or 0
end

local function editorText()
    return table.getn(editors()) > 0 and table.concat(editors(), ", ") or L["nobody"]
end

function ns.deniedText()
    return string.format(L["Only the editors may change the ledger: %s."], editorText())
end

local function shareEditors()
    if not ns.groupChannel() then return end
    local names = {}
    for _, name in ipairs(editors()) do
        if isName(name) then table.insert(names, name) end
    end
    ns.queue(table.concat({ "E", tostring(listTime()), table.concat(names, ",") }, ";"))
end

local saidRaid, raidHelloAt   -- the raid (key and raid ID) our last hello carried, and when to tell the new one (FR-RL-085)

local function raidOfHello()
    local db = RaidLedgerDB
    if not db then return ";" end
    -- Since FR-RL-088 also whether the raid is the group's ("1") or brought along ("0"), and its lock.
    return table.concat({ db.session or "", db.raidID and tostring(db.raidID) or "",
        db.session and (ns.currentRaid.brought() and "0" or "1") or "", db.instance or "" }, ";")
end

-- raidHello sends the hello alone; its raid and raid ID close it (FR-RL-085).
local function raidHello()
    saidRaid = raidOfHello()
    ns.queue(table.concat({ "H", VERSION, ns.mayEdit() and "1" or "0", saidRaid }, ";"))
end

local function sayHello(ask)
    if not ns.groupChannel() then return end
    if ask then ns.queue("HQ;" .. ns.field(ns.playerName())) end
    raidHello()
    if ns.hasEditors() and ns.mayEdit() then shareEditors() end
    if ns.rules and ns.rules.share then ns.rules.share() end   -- the item rules (FR-RL-082)
    ns.raidLooter.share()   -- the raid's master looter (FR-RL-086)
end

---------------------------------------------------------------------------
-- Settings panel
---------------------------------------------------------------------------
local panel = CreateFrame("Frame", "RaidLedgerSettings")
ns.style(panel, "pane")
local settingsButton   -- the tab's button, once refresh exists

local heading = ns.label(panel, "GameFontNormal", 11, "heading")
heading:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -11)
heading:SetText(L["SETTINGS"])

-- The editors are the first lines of REGELN (Rules.lua, FR-RL-093).
local rulesPanel = RaidLedgerRulesWindow
local editorHeading = ns.label(rulesPanel, "GameFontNormal", 10, "section")
editorHeading:SetPoint("TOPLEFT", rulesPanel, "TOPLEFT", 12, -38)
editorHeading:SetText(L["EDITORS: MAY START ROLLS, AWARD AND CORRECT"])

local editorHint = ns.label(rulesPanel, "GameFontNormalSmall", 9, "hint")
editorHint:SetPoint("TOPLEFT", editorHeading, "BOTTOMLEFT", 0, -4)
editorHint:SetText(L["The raid leader is always an editor. Click a name to remove it. Shared with the group."])

local editorButtons = {}
for i = 1, EDITOR_SLOTS do
    local button = CreateFrame("Button", "RaidLedgerEditor" .. i, rulesPanel)
    button:SetWidth(128)
    button:SetHeight(18)
    button:SetPoint("TOPLEFT", rulesPanel, "TOPLEFT", 12 + ((i - 1) % 4) * 136, -72 - math.floor((i - 1) / 4) * 22)
    ns.style(button, "chip")
    local text = ns.label(button, "GameFontNormalSmall", 10, "accent")
    text:SetPoint("LEFT", button, "LEFT", 6, 0)
    text:SetPoint("RIGHT", button, "RIGHT", -18, 0)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    button:SetFontString(text)
    button.remove = ns.label(button, "GameFontNormalSmall", 10, "bad")
    button.remove:SetPoint("RIGHT", button, "RIGHT", -6, 0)
    button.remove:SetText("x")
    editorButtons[i] = button
end

local nameBox = ns.inputBox("RaidLedgerEditorName", rulesPanel)
nameBox:SetPoint("TOPLEFT", rulesPanel, "TOPLEFT", 18, -122)
nameBox:SetWidth(140)
nameBox:SetHeight(24)
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(24)

local addButton = ns.flatButton(rulesPanel, L["ADD"], 84)
addButton:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
local targetButton = ns.flatButton(rulesPanel, L["+ TARGET"], 80)
targetButton:SetPoint("LEFT", addButton, "RIGHT", 6, 0)

local mineText = ns.label(rulesPanel, "GameFontNormalSmall", 10, "good")
mineText:SetPoint("LEFT", targetButton, "RIGHT", 12, 0)
mineText:SetWidth(320)
mineText:SetJustifyH("LEFT")
mineText:SetHeight(14)
mineText:SetWordWrap(false)

local usersHeading = ns.label(panel, "GameFontNormal", 10, "section")
usersHeading:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -38)

local checkButton = ns.flatButton(panel, L["CHECK"], 70)
checkButton:SetHeight(18)
checkButton:SetPoint("LEFT", usersHeading, "RIGHT", 12, 0)

local cells = {}
for column = 1, COLUMNS do
    cells[column] = {}
    for row = 1, ROWS do
        -- A frame, so hovering a member shows its ledger's raid (FR-RL-085).
        local cell = CreateFrame("Frame", "RaidLedgerGroupCell" .. column .. "_" .. row, panel)
        cell:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + (column - 1) * 109, -60 - (row - 1) * 17)
        cell:SetWidth(104)
        cell:SetHeight(14)
        cell:EnableMouse(true)
        cell.label = ns.label(cell, "GameFontNormalSmall", 9, "faint")
        cell.label:SetAllPoints(cell)
        cell.label:SetJustifyH("LEFT")
        cell.label:SetWordWrap(false)
        cells[column][row] = cell
    end
end

local legend = ns.label(panel, "GameFontNormalSmall", 9, "hint")
legend:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 12)
legend:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 12)
legend:SetJustifyH("LEFT")
legend:SetText(L["Green: RaidLedger  |  blue: RaidWishlist only  |  grey: no addon  |  gold: editor  |  !: another raid (hover)"])

-- Options only this player sees: the minimap button, the window's place and
-- size, the look; and a sync of the awards.
local OPTIONS_X = -154   -- from the right edge, so the column follows a wider window
-- The roll lengths and the roll mode, the last lines of REGELN.
ns.rules.row("time", L["Roll time"], L["How long a roll and a tie-break run, in seconds."], 372)
local timerButton = ns.flatButton(rulesPanel, L["APPLY"], 100, "RaidLedgerApplyTimers")
ns.rules.place("time", timerButton, 0)
local function secondsBox(name, caption, right)
    local box = ns.inputBox(name, rulesPanel)
    box:SetWidth(36)
    ns.rules.place("time", box, right, 22)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(3)
    local text = ns.label(rulesPanel, "GameFontNormalSmall", 10, "value")
    text:SetPoint("RIGHT", box, "LEFT", -10, 0)
    text:SetText(caption)
    return box
end
local tieBox = secondsBox("RaidLedgerTieSeconds", L["Tie-break (s)"], 108)
local rollBox = secondsBox("RaidLedgerRollSeconds", L["Roll (s)"], 262)
-- The roll mode (FR-RL-073), a drop-down (FR-RL-091).
local ROLL_MODES = {
    { value = "normal", caption = L["NORMAL: 100 and 99"] },
    { value = "enhanced", caption = L["ENHANCED: also 1+X to 100+X"] },
    { value = "focus", caption = L["FOCUS: also 101-200, 2 wins per raid"] },
}
local ROLL_MODE_TEXT = { normal = L["ROLLS: NORMAL"], enhanced = L["ROLLS: ENHANCED"], focus = L["ROLLS: FOCUS"] }
ns.rules.row("mode", L["Roll mode"], L["Which rolls count, until the next NEW RAID."], 142)
local rollModeButton = ns.flatButton(rulesPanel, ROLL_MODE_TEXT.enhanced, 142, "RaidLedgerRollMode")
ns.rules.place("mode", rollModeButton, 0)

local miscHeading = ns.label(panel, "GameFontNormal", 10, "section")
miscHeading:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -38)
miscHeading:SetText(L["WINDOW"])
local minimapButton = ns.flatButton(panel, L["MINIMAP: ON"], 136, "RaidLedgerMinimapToggle")
minimapButton:SetHeight(20)
minimapButton:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -56)
ns.asSwitch(minimapButton)
-- Scale: smaller for low resolutions, larger for high ones.
local scaleText = ns.label(panel, "GameFontNormalSmall", 10, "value")
scaleText:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -109)
scaleText:SetText(L["Scale"])
local scaleUp = ns.flatButton(panel, "+", 20, "RaidLedgerScaleUp")
scaleUp:SetHeight(20)
scaleUp:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -104)
local scaleValue = ns.label(panel, "GameFontNormalSmall", 10, "accent", "RaidLedgerScaleValue")
scaleValue:SetPoint("RIGHT", scaleUp, "LEFT", -2, 0)
scaleValue:SetWidth(32)
scaleValue:SetJustifyH("CENTER")
local scaleDown = ns.flatButton(panel, "-", 20, "RaidLedgerScaleDown")
scaleDown:SetHeight(20)
scaleDown:SetPoint("RIGHT", scaleValue, "LEFT", -2, 0)
local centerButton = ns.flatButton(panel, L["RESET WINDOW"], 136)
centerButton:SetHeight(20)
centerButton:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -128)
local syncButton = ns.flatButton(panel, L["SYNC AWARDS"], 136, "RaidLedgerSync")
syncButton:SetHeight(20)
syncButton:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -152)
local lootButtonOption = ns.flatButton(panel, L["LOOT BUTTON: ON"], 136, "RaidLedgerLootButtonOption")
lootButtonOption:SetHeight(20)
lootButtonOption:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -80)
ns.asSwitch(lootButtonOption)
-- The look (FR-RL-092), last because it is rarely changed.
local designButton = ns.flatButton(panel, "", 136, "RaidLedgerDesign")
designButton:SetHeight(20)
designButton:SetPoint("TOPLEFT", panel, "TOPRIGHT", OPTIONS_X, -176)
ns.choiceButton(designButton, ns.looks.choices(), ns.looks.current, function(id)
    ns.looks.set(id)
    ns.refreshOptions()
end)
ns.tip(designButton, L["How RaidLedger looks, only for you: BLUE, flat like ELVUI, or CLASSIC like Blizzard's own windows"])
ns.commands.look = function(rest)
    if not ns.looks.set(string.lower(ns.trim(rest or ""))) then ns.say(L["usage: /ledger look blue|elvui|classic"]) end
    ns.refreshOptions()
end
table.insert(ns.help, L["/ledger look blue|elvui|classic - how RaidLedger looks"])

function ns.refreshOptions()
    designButton:SetText(string.format(L["LOOK: %s"], ns.looks.caption(ns.looks.current())))
    if not rollBox:HasFocus() then rollBox:SetText(tostring(ns.core.rollSeconds())) end
    if not tieBox:HasFocus() then tieBox:SetText(tostring(ns.core.tieSeconds())) end
    rollModeButton:SetText(ROLL_MODE_TEXT[ns.core.roster.rollMode()])
    minimapButton:SetText(ns.ensureDatabase().minimapHidden and L["MINIMAP: OFF"] or L["MINIMAP: ON"])
    ns.setSwitch(minimapButton, not ns.ensureDatabase().minimapHidden)
    lootButtonOption:SetText(ns.ensureDatabase().lootButtonHidden and L["LOOT BUTTON: OFF"] or L["LOOT BUTTON: ON"])
    ns.setSwitch(lootButtonOption, not ns.ensureDatabase().lootButtonHidden)
    scaleValue:SetText(string.format("%d%%", math.floor(ns.ui.scale() * 100 + 0.5)))
end

timerButton:SetScript("OnClick", function()
    local roll, tie = tonumber(rollBox:GetText()), tonumber(tieBox:GetText())
    rollBox:ClearFocus()
    tieBox:ClearFocus()
    if ns.core.roster.setTimers(roll, tie) then
        ns.say(string.format(L["roll timer: %d seconds, tie-break: %d seconds."], ns.core.rollSeconds(), ns.core.tieSeconds()))
    else
        local limits, tieLimits = ns.core.ROLL_LIMITS, ns.core.TIE_LIMITS
        ns.say(string.format(L["usage: /ledger timer [seconds] [tie-break seconds] (roll %d-%d, tie-break %d-%d), or /ledger timer reset"],
            limits[1], limits[2], tieLimits[1], tieLimits[2]))
    end
    ns.refreshOptions()
end)
-- setRollMode: editors only, like every other change to how loot is decided.
local function setRollMode(mode)
    if ns.core.roster.denied() then return end
    if ns.core.roster.setRollMode(mode) then
        ns.say(string.format(L["roll mode: %s."], L[mode]))
    else
        ns.say(L["usage: /ledger rollmode normal|enhanced|focus"])
    end
    ns.refreshOptions()
end
ns.choiceButton(rollModeButton, ROLL_MODES, function() return ns.core.roster.rollMode() end, setRollMode,
    function() return not ns.core.roster.denied() end)
ns.commands.rollmode = function(rest) setRollMode(string.lower(ns.trim(rest or ""))) end
table.insert(ns.help, L["/ledger rollmode normal|enhanced|focus - which rolls count (enhanced: 1+X to 100+X, focus: 101-200)"])
minimapButton:SetScript("OnClick", function()
    ns.commands.minimap(ns.ensureDatabase().minimapHidden and "on" or "off")
    ns.refreshOptions()
end)
centerButton:SetScript("OnClick", function() ns.ui.resetPosition() ns.refreshOptions() end)
scaleUp:SetScript("OnClick", function() ns.ui.setScale(ns.ui.scale() + 0.1) ns.refreshOptions() end)
scaleDown:SetScript("OnClick", function() ns.ui.setScale(ns.ui.scale() - 0.1) ns.refreshOptions() end)
syncButton:SetScript("OnClick", function() ns.core.sync() end)
lootButtonOption:SetScript("OnClick", function()
    ns.commands.lootbutton(ns.ensureDatabase().lootButtonHidden and "on" or "off")
end)
ns.tip(rollBox, L["How long a roll runs; reminders come at half and a quarter of it"])
ns.tip(tieBox, L["How long a tie-break runs"])
ns.tip(rollModeButton, L["Which rolls count: NORMAL /rnd 100 and 99; ENHANCED also 1+X to 100+X; FOCUS also 101-200, 2 won per player and raid"])
ns.tip(timerButton, L["Use these lengths for the next rolls (a running roll keeps its time)"])
ns.tip(minimapButton, L["Show or hide the minimap button"])
ns.tip(centerButton, L["Move this window back to the middle of the screen, at its normal size and scale"])
ns.tip(scaleUp, L["Make the window larger (up to 150%)"])
ns.tip(scaleDown, L["Make the window smaller (down to 60%)"])
ns.tip(syncButton, L["Ask the group's other ledgers for this raid's awards (e.g. after a crash)"])
ns.tip(lootButtonOption, L["Show a button when the loot method does not fit a boss fight"])

local function userOf(name)
    if ns.isPlayer(name) then
        local db = ns.ensureDatabase()
        return { name = name, ledger = VERSION, editor = ns.mayEdit(), raid = db.session or "", raidID = db.raidID }
    end
    return users[ns.lower(name)]
end

-- raidOfMaster: the raid the master looter's ledger holds, when it is known (FR-RL-085).
local function raidOfMaster()
    for _, member in ipairs(ns.members()) do
        if isMasterLooter(member.name) then
            local user = userOf(member.name)
            return user and user.raid ~= nil and user.raid ~= "" and user.raid or nil
        end
    end
end

-- otherRaid: true when a member's ledger holds another raid than the master looter's.
local function otherRaid(user)
    local master = raidOfMaster()
    return master ~= nil and user ~= nil and user.raid ~= nil and user.raid ~= master
end

-- raidText: the tooltip of a member in the grid: its ledger's raid.
local function raidText(name)
    local user = name and userOf(name)
    if not user or not user.ledger then return nil end
    local text
    if user.raid == nil then
        text = L["raid unknown (an older RaidLedger)"]
    elseif user.raid == "" then
        text = L["no raid yet"]
    else
        local start = tonumber(string.match(user.raid, "%-(%d+)$"))
        text = string.format(L["Raid of %s since %s"], string.match(user.raid, "^(.-)%-%d+$"),
            ns.lootTime.show(start)) .. (user.raidID and string.format(" (#%d)", user.raidID) or "")
    end
    if otherRaid(user) then text = text .. "\n" .. L["not on the master looter's raid"] end
    return name .. "\n" .. text
end
for column = 1, COLUMNS do
    for row = 1, ROWS do
        ns.tip(cells[column][row], function(self) return raidText(self.name) end)
    end
end

-- refreshEditors: REGELN's first lines; refreshGroup: who has the addon, in SETTINGS.
local function refreshEditors()
    local list = editors()
    for i, button in ipairs(editorButtons) do
        local name = list[i]
        button.name = name
        if name then
            button:SetText(i == EDITOR_SLOTS and table.getn(list) > EDITOR_SLOTS
                and string.format(L["%s (+%d)"], name, table.getn(list) - EDITOR_SLOTS) or name)
            button:Show()
        else
            button:Hide()
        end
    end
    if not inGroup() then
        mineText:SetText(L["Not in a group: your ledger is yours."])
        ns.color(mineText, "neutral")
    elseif listed(ns.playerName()) or isRaidLeader(ns.playerName()) then
        mineText:SetText(L["You are an editor."])
        ns.color(mineText, "good")
    elseif ns.mayEdit() then
        mineText:SetText(L["Master looter: you edit for now."])
        ns.color(mineText, "good")
    else
        mineText:SetText(L["You only watch: not an editor."])
        ns.color(mineText, "warning")
    end
end
ns.refreshEditors = refreshEditors

local function refreshGroup()
    -- The group, one column per raid group (a party is group 1).
    local members = ns.members()
    local rows, withAddon, other = {}, 0, 0
    for column = 1, COLUMNS do
        rows[column] = 0
        for row = 1, ROWS do cells[column][row]:Hide() end
    end
    for _, member in ipairs(members) do
        local user = userOf(member.name)
        if user and (user.ledger or user.wishlist) then withAddon = withAddon + 1 end
        if user and user.ledger and otherRaid(user) then other = other + 1 end
        local column = math.min(math.max(tonumber(member.group) or 1, 1), COLUMNS)
        if rows[column] < ROWS then
            rows[column] = rows[column] + 1
            local cell = cells[column][rows[column]]
            cell.name = member.name
            if user and user.ledger then
                -- "! " marks a ledger on another raid than the master looter's (FR-RL-085).
                cell.label:SetText((otherRaid(user) and "! " or "") .. member.name .. "  " .. user.ledger)
                if isEditor(member.name) then ns.color(cell.label, "accent")
                else ns.color(cell.label, "good") end
            elseif user and user.wishlist then
                cell.label:SetText(member.name .. "  WL " .. user.wishlist)
                ns.color(cell.label, "wishlist")
            else
                cell.label:SetText(member.name .. "  -")
                ns.color(cell.label, "grey")
            end
            cell:Show()
        end
    end
    usersHeading:SetText(string.format(L["ADDON IN THE GROUP (%d/%d)"], withAddon, table.getn(members))
        .. (other > 0 and "  " .. string.format(L["! %d not on the master looter's raid"], other) or ""))
end
local function refresh()
    refreshEditors()
    refreshGroup()
    ns.updateLootButton()   -- an editor's loot method button (FR-RL-094)
end
ns.refreshSettings = function() if panel:IsShown() or rulesPanel:IsShown() then refresh() end end
settingsButton = ns.addTab("settings", L["SETTINGS"], panel, function() refreshGroup() ns.refreshOptions() end,
    "RaidLedgerSettingsButton").button

local function showSettings() ns.ui.show("settings") end

-- changeEditors adds or removes a name; only editors may change the list
-- (outside a group the ledger is yours: the first name added also adds you).
-- The raid leader and the master looter are never removed while they are it.
local function changeEditors(name, add)
    if not ns.mayEdit() then
        ns.say(ns.deniedText())
        return false
    end
    name = capitalize(name)
    if name == "" or (add and not isName(name)) then
        ns.say(L["usage: /ledger allow|deny <name>"])
        return false
    end
    local list = editors()
    if add then
        if listed(name) then return false end
        table.insert(list, name)
        if not inGroup() and not listed(ns.playerName()) then table.insert(list, ns.playerName()) end
    elseif isRaidLeader(name) then
        ns.say(string.format(L["%s leads the raid and stays an editor."], name))
        return false
    elseif isMasterLooter(name) then
        ns.say(string.format(L["%s is the master looter and stays an editor."], name))
        return false
    else
        for i = table.getn(list), 1, -1 do
            if ns.lower(list[i]) == ns.lower(name) then table.remove(list, i) end
        end
    end
    -- Newer than the list before it, also when its sender's clock was ahead of ours.
    ns.ensureDatabase().editorsAt = math.max(time(), listTime() + 1)
    shareEditors()
    if ns.logEntry then   -- the audit log (FR-RL-075)
        ns.logEntry(ns.ensureDatabase(), { kind = "editors", names = table.concat(list, ", "), by = ns.playerName() })
    end
    ns.say(string.format(L["editors: %s"], editorText()))
    refresh()
    ns.ui.refresh()
    return true
end

-- acceptEditors takes a newer list from an editor of ours; the raid leader
-- and the master looter stay on it (FR-RL-055). A list with a time from the
-- future or a name no character can have is dropped as a whole (MSG-RL-11).
local function acceptEditors(f, sender)
    checkRaid()   -- the list may arrive before the roster event
    local at = string.find(f[2] or "", "^%d+$") and tonumber(f[2])
    if not at or at > time() + MAX_AHEAD or at <= listTime() then return end
    if not ns.trusts(sender) then return end
    local names = {}
    if (f[3] or "") ~= "" then   -- an empty list is allowed
        for name in string.gmatch(f[3] .. ",", "([^,]*),") do
            if not isName(name) or table.getn(names) >= MAX_EDITORS then return end
            table.insert(names, name)
        end
    end
    local db = ns.ensureDatabase()
    db.editors, db.editorsAt = names, at
    keepFixed()
    if ns.logEntry then ns.logEntry(db, { kind = "editors", names = table.concat(names, ", "), by = sender }) end   -- FR-RL-075
    ns.say(string.format(L["%s shared the editors: %s"], sender, editorText()))
    refresh()
    ns.ui.refresh()
end

-- isVersion: an addon version as the hellos carry it, e.g. 2.12.0.
function ns.isVersion(value)
    return type(value) == "string" and string.len(value) <= 16 and string.find(value, "^%d+%.%d+%.?%d*$") ~= nil
end

-- isRaidKey: a raid's key "<name>-<time>", as every ledger makes it.
function ns.isRaidKey(value)
    return type(value) == "string" and string.len(value) <= 40
        and string.find(value, "^[%a\128-\255]+%-%d+$") ~= nil and string.len(string.match(value, "%-(%d+)$")) <= 10
end

-- For CurrentRaid.lua (FR-RL-088): what the hellos said, forgetting the raids of
-- an earlier group, and asking the group soon.
function ns.ledgerUsers() return users end
function ns.forgetRaids()
    for _, user in pairs(users) do user.raid, user.raidID = nil, nil end
end
function ns.askRaid()
    helloAt, askAt = math.min(helloAt or math.huge, GetTime() + 1), true
end

-- onMessage handles hellos and editor lists; true when the message is done.
function ns.onMessage(f, sender)
    local kind = f[1]
    local key = ns.lower(sender)
    -- A hello carries a version that SETTINGS shows: only a version number is taken (MSG-RL-8 to 10,
    -- Addon Forge SC-019); a malformed hello is dropped.
    if kind == "HQ" then
        if ns.lower(f[2] or "") ~= key then return true end
        helloAt = helloAt or (GetTime() + 1)
    elseif kind == "H" then
        if not ns.isVersion(f[2]) or (f[3] ~= "0" and f[3] ~= "1") then return true end
        users[key] = users[key] or { name = sender }
        users[key].ledger, users[key].editor = f[2], f[3] == "1"
        -- Its raid (FR-RL-085): a key "<name>-<time>" and digits, or empty; anything else, or an
        -- older ledger without them, is unknown (SC-019).
        local raid, id = f[4], f[5] or ""
        -- The time has at most 10 digits: date() has nothing to show for a longer one (review of PR #56).
        local valid = raid == "" or ns.isRaidKey(raid)
        -- FR-RL-088: the group's raid or one brought along, and its lock (absent in older ledgers).
        local group, instance = f[6] or "", f[7] or ""
        valid = valid and (group == "" or group == "0" or group == "1")
            and (instance == "" or ns.syncHooks.isInstance(instance))
        ns.currentRaid.heard(sender)
        users[key].group, users[key].instance = group ~= "" and group or nil, instance ~= "" and instance or nil
        if raid and valid and (id == "" or (string.len(id) <= 10 and string.find(id, "^%d+$"))) then
            users[key].raid, users[key].raidID = raid, tonumber(id)
        else
            users[key].raid, users[key].raidID = nil, nil
        end
    elseif kind == "HW" then
        if not ns.isVersion(f[2]) then return true end
        users[key] = users[key] or { name = sender }
        users[key].wishlist = f[2]
    elseif kind == "W" then
        users[key] = users[key] or { name = sender }
        users[key].wishlist = users[key].wishlist or "?"
        ns.refreshSettings()
        return false
    elseif kind == "E" then
        acceptEditors(f, sender)
        return true
    elseif kind == "G" then
        checkRaid()
        if ns.rules and ns.rules.accept then ns.rules.accept(f, sender) end   -- MSG-RL-15
        return true
    elseif kind == "ML" then
        checkRaid()
        ns.raidLooter.accept(f, sender)   -- MSG-RL-18
        return true
    else
        return false
    end
    ns.refreshSettings()
    return true
end

nameBox:SetScript("OnEnterPressed", function(self)
    if changeEditors(self:GetText(), true) then self:SetText("") end
    self:ClearFocus()
end)
nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
addButton:SetScript("OnClick", function()
    if changeEditors(nameBox:GetText(), true) then nameBox:SetText("") end
end)
targetButton:SetScript("OnClick", function()
    if UnitExists("target") and UnitIsPlayer("target") then changeEditors(UnitName("target"), true)
    else ns.say(L["target a player to add them."]) end
end)
for _, button in ipairs(editorButtons) do
    button:SetScript("OnClick", function(self) if self.name then changeEditors(self.name, false) end end)
end
checkButton:SetScript("OnClick", function()
    if ns.groupChannel() then sayHello(true) else ns.say(L["not in a group."]) end
end)

ns.tip(settingsButton, L["Who in the group runs RaidLedger or RaidWishlist, and this window's options"])
ns.tip(addButton, L["Add the name in the box as an editor (the first one also adds you)"])
ns.tip(targetButton, L["Add your target as an editor"])
ns.tip(checkButton, L["Ask the group again which addons they run"])
for _, button in ipairs(editorButtons) do ns.tip(button, L["Click: no longer an editor"]) end
ns.tip(nameBox, L["Name of a new editor; Enter adds it"])

---------------------------------------------------------------------------
-- Events, timers, commands
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("RAID_ROSTER_UPDATE")
events:RegisterEvent("PARTY_MEMBERS_CHANGED")
events:RegisterEvent("PARTY_LEADER_CHANGED")
events:RegisterEvent("PARTY_LOOT_METHOD_CHANGED")
events:SetScript("OnEvent", function(_, event)
    local size = math.max(GetNumRaidMembers() or 0, GetNumPartyMembers() or 0)
    if event == "PLAYER_LOGIN" then settledAt = GetTime() + 10 end
    checkRaid()
    if keepFixed() then ns.ui.refresh() end
    if event == "PLAYER_LOGIN" then
        helloAt, askAt = GetTime() + 9, true
        if ForgeTestBridge and ForgeTestBridge.RegisterFrame then
            ForgeTestBridge:RegisterFrame("RaidLedgerSettings", panel)
            ForgeTestBridge:RegisterFrame("RaidLedgerSettingsButton", settingsButton)
            ForgeTestBridge:RegisterFrame("RaidLedgerDesign", designButton)          -- FR-RL-092
            ForgeTestBridge:RegisterFrame("RaidLedgerRollMode", rollModeButton)      -- FR-RL-091
            ForgeTestBridge:RegisterFrame("RaidLedgerMinimapToggle", minimapButton)
            ForgeTestBridge:RegisterFrame("RaidLedgerCheckButton", checkButton)      -- FR-RL-085
            ForgeTestBridge:RegisterFrame("RaidLedgerGroupHeading", usersHeading)
        end
    elseif size > groupSize then
        -- Joining a group: ask who runs what. Someone else joining: say hello.
        helloAt = helloAt or (GetTime() + 5)
        if groupSize == 0 then askAt = true end
    end
    groupSize = size
    ns.refreshSettings()
    ns.updateLootButton()   -- after checkRaid: the editor list may have started again
end)
local settled = false
events:SetScript("OnUpdate", function()
    if not settled and settledAt and GetTime() >= settledAt then
        settled = true
        checkRaid()   -- a raid left while logged out is over
    end
    -- The ledger's raid changed (an award, a reset, following another raid): say hello again
    -- after a short random wait, so SETTINGS elsewhere stops marking it (review of PR #56).
    if not helloAt and not raidHelloAt and saidRaid and saidRaid ~= raidOfHello() and ns.groupChannel() then
        raidHelloAt = GetTime() + 2 + math.random() * 4
    end
    if raidHelloAt and GetTime() >= raidHelloAt then
        raidHelloAt = nil
        if ns.groupChannel() and saidRaid ~= raidOfHello() then raidHello() end
    end
    if helloAt and GetTime() >= helloAt then
        helloAt = nil
        sayHello(askAt)
        askAt = nil
    end
end)

ns.commands.allow = function(rest) changeEditors(rest, true) end
ns.commands.deny = function(rest) changeEditors(rest, false) end
ns.commands.editors = function() ns.say(string.format(L["editors: %s"], editorText())) end
ns.commands.settings = function() showSettings(true) end
table.insert(ns.help, L["/ledger allow|deny <name> - add or remove an editor;  /ledger editors - list them"])
table.insert(ns.help, L["/ledger settings - who runs the addons, and the window's options"])
table.insert(ns.help, L["/ledger rules - who may edit, who gets the loot and which rolls count"])
