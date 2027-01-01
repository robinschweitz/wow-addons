-- RaidLedger: which raid is the group's (FR-RL-088, wow-addons#64), and the
-- SYNC button (FR-RL-089).
-- A raid that a ledger already had when its player joined a group was "brought
-- along": it is not shown to belong to this group. It is never sent, so making
-- its player an editor spreads nothing, and it takes no award before the group
-- was asked for its raid. It becomes the group's when an editor's ledger names
-- the same raid as the group's, or when its player says so in the popup.
-- Saved with the current raid:
--   noGroup        the player was seen without a group: the next one is a new group
--   brought        the key of the raid brought along
--   pressedAlone   when NEW RAID was pressed outside a group
--   joinedMode, joinedAt   the roll mode at joining, and when that was
-- An award recorded meanwhile has `pending`: it is not sent yet and moves along
-- to the raid this ledger switches to.
-- Message (prefix FLLedger): R;<session>;<name>;1   an editor continued a saved raid for the group
local _, ns = ...
local L = ns.L
local hooks = ns.syncHooks
local current = {}
ns.currentRaid = current

local ASK_WAIT = 6       -- seconds to wait for the other ledgers' hellos
local LOGIN_WAIT = 2     -- after a login the group needs a moment to appear
local GAP = 60           -- a group gone for less, with a member in common, is the same group
local MAX_AHEAD = 300
local AWARD_KINDS = { A = true, L = true, T = true, V = true, O = true, D = true }

local mates              -- lower(name) -> true: the last group's other members
local goneAt             -- since when there is no group
local askedUntil         -- until then the group's answers are awaited
local mayEdit, isMaster  -- what the player was at the last look
local waiting            -- a roll start that waits for the group's raid
local asking             -- the popup is open
local checkAt = 0
local sync               -- { at, last, n, heard }: a sync asked for by hand

local function db() return ns.ensureDatabase() end
local function startOf(session) return tonumber(string.match(session or "", "%-(%d+)$")) end

-- current.leads: the group's leader; only their NEW RAID from before the group counts.
function current.leads()
    if (GetNumRaidMembers() or 0) > 0 then return IsRaidLeader() and true or false end
    return IsPartyLeader() and true or false
end

function current.brought()
    local data = db()
    return data.session ~= nil and data.brought == data.session
end

local function readMates()
    local found = {}
    for _, member in ipairs(ns.members()) do
        if not ns.isPlayer(member.name) then found[ns.lower(member.name)] = true end
    end
    return found
end

local function ask()
    askedUntil = GetTime() + ASK_WAIT
    ns.askRaid()
end

local function joined()
    local data = db()
    data.noGroup = nil
    if data.history[1] and not data.session then
        data.session = ns.field(ns.playerName()) .. "-" .. (data.startedAt or time())
    end
    data.brought = data.session
    data.joinedMode, data.joinedAt = data.rollMode or "enhanced", time()
    ns.forgetRaids()
    if data.session or data.pressedAlone then ask() end
end

-- current.look notices that the player joined another group, or may edit now.
function current.look()
    local now = GetTime()
    if not ns.groupChannel() then
        goneAt = goneAt or now
        if now - goneAt >= (mates and GAP or LOGIN_WAIT) then db().noGroup, mates = true, nil end
        askedUntil, mayEdit, isMaster = nil, nil, nil
        return false
    end
    local members = readMates()
    if goneAt then
        local same = not mates
        for name in pairs(mates or {}) do same = same or members[name] end
        goneAt = nil
        if db().noGroup or not same then joined() end
    end
    mates = members
    local master = ns.masterLooterName and ns.masterLooterName()
    local edits, masters = ns.mayEdit(), master ~= nil and ns.isPlayer(master)
    if current.brought() and mayEdit ~= nil and ((edits and not mayEdit) or (masters and not isMaster)) then ask() end
    mayEdit, isMaster = edits, masters
    return true
end

-- current.state: whether the current raid may take an award now. "ok"; "wait"
-- (the group was just asked); "over" (its lock has expired); "empty" (an empty
-- raid from before the group); "old" (only the player can tell).
function current.state()
    if ns.testMode then return "ok" end
    local inGroup, data = current.look(), db()
    if not ns.mayEdit() then return "ok" end
    local brought = inGroup and current.brought()
    if brought and askedUntil and GetTime() < askedUntil then return "wait" end
    if data.history[1] and hooks.over(data.instance) then return "over" end
    if not brought then return "ok" end
    return next(data.history) and "old" or "empty"
end

-- current.silent: a message about the raid brought along stays here. A
-- correction ("1" in field 20) goes out: only ledgers that hold that raid take it.
function current.silent(message)
    local kind, session = string.match(message, "^(%u);([^;]*)")
    if not AWARD_KINDS[kind or ""] or session ~= db().session or not current.brought() then return false end
    return not (kind == "A" and hooks.split(message)[20] == "1")
end

-- current.take removes the awards that wait from the raid that is left;
-- current.put records them in the raid that is current now.
function current.take()
    local history, taken = db().history, {}
    for i = table.getn(history), 1, -1 do
        if history[i].pending then table.insert(taken, table.remove(history, i)) end
    end
    return taken
end
function current.put(taken)
    local data = db()
    for _, record in ipairs(taken) do   -- oldest first
        table.insert(data.history, 1, record)
        data.startedAt = data.startedAt or record.at
    end
end

local function flush()
    for i = table.getn(db().history), 1, -1 do
        local record = db().history[i]
        if record.pending then
            record.pending = nil
            hooks.publish(record, true)
        end
    end
    local start = waiting
    waiting = nil
    if start then start() end
    ns.ui.refresh()
end

-- startNew starts the new raid for the group. Item rules and a roll mode set
-- since joining were meant for tonight, so they stay.
local function startNew()
    local data = db()
    local rulesAt = ns.rules and ns.rules.setAt and ns.rules.setAt() or 0
    current.keep = { rules = data.joinedAt and rulesAt >= data.joinedAt,
        mode = data.joinedMode and (data.rollMode or "enhanced") ~= data.joinedMode }
    hooks.startNewRaid()
    if current.keep.rules then ns.rules.share() end
    current.keep = nil
end

local function showQuestion()
    if asking then return end
    asking = db().session
    local dialog = StaticPopup_Show("RAIDLEDGER_OLD_RAID", ns.lootTime.show(db().startedAt or startOf(db().session), L["%m/%d"]), nil, asking)
    if dialog and ForgeTestBridge and ForgeTestBridge.RegisterFrame then   -- live tests answer it with a real click
        ForgeTestBridge:RegisterFrame("RaidLedgerOldRaid", dialog)
        ForgeTestBridge:RegisterFrame("RaidLedgerOldRaidYes", _G[dialog:GetName() .. "Button1"])
        ForgeTestBridge:RegisterFrame("RaidLedgerOldRaidNo", _G[dialog:GetName() .. "Button2"])
    end
end

local function closeQuestion()
    if asking then
        asking = nil
        StaticPopup_Hide("RAIDLEDGER_OLD_RAID")
    end
end

local function setStrata(strata, ...)
    for i = 1, select("#", ...) do select(i, ...):SetFrameStrata(strata) end
end

StaticPopupDialogs["RAIDLEDGER_OLD_RAID"] = {
    text = L["Last raid is from %s. Start a new raid?"],
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, session)
        asking = nil
        if session ~= db().session then return end   -- the group's raid arrived meanwhile
        startNew()
        flush()
    end,
    OnCancel = function(_, session, reason)
        asking = nil
        if session ~= db().session or (reason and reason ~= "clicked") then return end
        db().brought = nil
        flush()
        hooks.answerSync(ns.playerName())   -- it is the group's raid now
    end,
    -- Above the RaidLedger window, whose tabs drew through the buttons (live run
    -- 5ccd5fd0acaa); the popup frames are shared, so the strata goes back after.
    OnShow = function(self) setStrata("FULLSCREEN_DIALOG", self, self:GetChildren()) end,
    OnHide = function(self) setStrata("DIALOG", self, self:GetChildren()) end,
    timeout = 0,
    whileDead = 1,
}

-- decide settles an expired or an empty raid by itself; true when the current raid takes awards.
local function decide(state)
    if state == "over" then
        ns.say(string.format(L["the lock of the raid of %s has expired: a new raid starts."],
            ns.lootTime.show(db().startedAt or startOf(db().session), L["%m/%d"])))
        startNew()
    elseif state == "empty" then
        db().session, db().brought = nil, nil
    elseif state ~= "ok" then
        if state == "old" then showQuestion() end
        return false
    end
    return true
end

-- current.takesAward: called before an award is recorded; false when it has to wait.
function current.takesAward() return decide(current.state()) end

-- current.ready: whether a roll may start now; otherwise `start` runs once the raid is known.
function current.ready(start)
    if decide(current.state()) then return true end
    waiting = start
    ns.ui.status(L["Checking which raid the group is on..."])
    return false
end

---------------------------------------------------------------------------
-- The raids in the editors' hellos
---------------------------------------------------------------------------
-- follow looks at every editor's last hello and switches to the group's raid.
local function follow()
    local data, best = db(), nil
    local brought = current.brought()
    for _, user in pairs(ns.ledgerUsers()) do
        if user.raid and user.raid ~= "" and hooks.inGroup(user.name) and ns.trusts(user.name) then
            if user.raid == data.session then
                if brought and user.group == "1" then
                    data.brought = nil
                    return
                end
            elseif hooks.follows(user.raid, user.name, user.instance, user.group or "") then
                local rank = (brought and user.group == "1" and 1e11 or 0) + (startOf(user.raid) or 0)
                if not best or rank > best.rank then best = { user = user, rank = rank } end
            end
        end
    end
    if not best then return end
    local user = best.user
    hooks.acceptSession(user.raid, user.name, nil, user.instance, user.group or "")
    data.brought = user.group == "0" and data.session or nil
    hooks.requestSync()
    ns.ui.refresh()
end

-- current.reopened takes an editor's "continue this raid" (MSG-RL-17).
function current.reopened(f, sender)
    if ns.testMode or table.getn(f) ~= 4 or f[4] ~= "1" or ns.lower(f[3]) ~= ns.lower(sender) then return end
    if not ns.isRaidKey(f[2]) or startOf(f[2]) > time() + MAX_AHEAD or not ns.trusts(sender) then return end
    local data = db()
    if f[2] ~= data.session then
        hooks.acceptSession(f[2], sender, nil, nil, "reopen")
        hooks.requestSync()
    end
    data.brought, data.oldBefore = nil, time()   -- the raid left does not come back with a late hello
    ns.ui.refresh()
end

---------------------------------------------------------------------------
-- SYNC (FR-RL-089): ask for everything again and say what came
---------------------------------------------------------------------------
function current.sync()
    sync = { at = GetTime(), last = GetTime(), n = 0 }
    ns.catchUp.forget()
    ns.askRaid()
    hooks.requestSync()
end
function current.received()
    if sync then sync.n, sync.last, sync.heard = sync.n + 1, GetTime(), true end
end
function current.heard(sender)
    if sync and ns.trusts(sender) then sync.heard = true end
end

local function reportSync()
    if not sync or GetTime() - sync.at < ASK_WAIT + 2 or GetTime() - sync.last < 5 then return end
    local text = L["sync: no other editor's ledger answered."]
    if sync.heard then
        text = string.format(L["sync done: %d awards new or changed, %d in this raid."], sync.n, table.getn(db().history))
    end
    sync = nil
    ns.say(text)
    ns.ui.status(text)
end

-- An invite only reaches a player without a group: the next group is a new one,
-- also right after a login. The leader sees it by their own invites.
local events = CreateFrame("Frame")
events:RegisterEvent("PARTY_INVITE_REQUEST")
events:RegisterEvent("CHAT_MSG_SYSTEM")
local invited = ns.patternFromFormat(ERR_INVITE_PLAYER_S)
events:SetScript("OnEvent", function(_, event, text)
    if ns.groupChannel() or (event == "CHAT_MSG_SYSTEM" and not (invited and string.find(text or "", invited))) then return end
    if not mates then db().noGroup = true end   -- with mates: a short gap may be the same group
end)

-- current.tick runs four times a second with the ledger's timers.
function current.tick()
    if ns.testMode or GetTime() < checkAt then return end
    checkAt = GetTime() + 0.5
    if not current.look() then return end
    local data = db()
    if data.pressedAlone and current.leads() then
        -- The leader's NEW RAID from before the invites is the group's raid, also while it is empty.
        if not data.session and not data.history[1] then
            data.session = ns.field(ns.playerName()) .. "-" .. data.pressedAlone
        end
        data.pressedAlone = nil
    end
    follow()
    if asking and asking ~= data.session then closeQuestion() end
    local held = waiting
    for _, record in ipairs(data.history) do held = held or record.pending end
    if held and decide(current.state()) then
        closeQuestion()
        flush()
    end
    reportSync()
end
