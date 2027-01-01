-- RaidLedger catch-up (FR-RL-080, wow-addons#39): an addon message has no
-- receipt, so a lost award used to stay lost until the next login or
-- /ledger sync. Once a minute every editor's ledger sends a short overview of
-- the awards it recorded; a ledger that lacks some asks for exactly those.
-- Messages (prefix FLLedger, ";"-separated like every RaidLedger format):
--   V;<session>;<origin>;<instance ID or empty>;<award>:<revision>:<rolls>,...
--       an editor's overview of one recorder's awards in its current raid
--   M;<session>;<origin>;<editor asked>;<award>,<award>,...
--       the awards the sender lacks; the editor answers with A and L lines
local addonName, ns = ...
local catchUp = {}
ns.catchUp = catchUp
local hooks = ns.syncHooks

local INTERVAL = 60      -- seconds between two overviews
local JOIN_WAIT = 8      -- after joining a group, like after a login: the editor list comes first
local MAX_LIST = 150     -- characters of award numbers per message (an addon message holds 254)
local MAX_ASKS = 3       -- how often one revision of an award is asked for, per login
local RESEND_WAIT = 10   -- an award just sent went to the whole group: not again at once

local askAt              -- when to ask the group for its awards
local nextAt             -- when the next overview is due
local refused = {}       -- lower(name) -> name: awards refused, the sender was no editor
local asked = {}         -- "session;origin;id;rev;rolls" -> times asked
local sentAt = {}        -- "session;origin;id" -> when it was last sent on request

function catchUp.joined() askAt = GetTime() + JOIN_WAIT end
function catchUp.forget() asked = {} end   -- SYNC asks for everything again (FR-RL-089)
function catchUp.refused(sender) refused[ns.lower(sender)] = sender end

local function rollsOf(record) return table.getn(record.rollLog or {}) end

-- sendList sends `entries` in as many messages as their length needs.
local function sendList(head, entries)
    local part, length = {}, 0
    for _, entry in ipairs(entries) do
        if length + string.len(entry) > MAX_LIST then
            hooks.queue(head .. table.concat(part, ","))
            part, length = {}, 0
        end
        table.insert(part, entry)
        length = length + string.len(entry) + 1
    end
    if part[1] then hooks.queue(head .. table.concat(part, ",")) end
end

-- sendRecord sends one award with its roll log, unless the group just got it.
local function sendRecord(record, session, origin)
    local key = table.concat({ session, ns.lower(origin), record.id }, ";")
    if sentAt[key] and GetTime() - sentAt[key] < RESEND_WAIT then return end
    sentAt[key] = GetTime()
    record.origin = record.origin or ns.playerName()
    hooks.queue(hooks.encodeRecord(record))
    for _, message in ipairs(hooks.encodeLog(record)) do hooks.queue(message) end
end

-- announce sends our overview. Awards of a recorder who is not in the group
-- are listed by the master looter and the raid leader (FR-RL-029).
local function announce()
    local db = ns.ensureDatabase()
    if not db.session or not db.history[1] or not ns.mayEdit() then return end
    local master = ns.masterLooterName and ns.masterLooterName()
    local forAbsent = IsRaidLeader() or (master and ns.isPlayer(master))
    local origins, lists = {}, {}
    for _, record in ipairs(db.history) do
        local origin = record.origin or ns.playerName()
        if ns.isPlayer(origin) or (forAbsent and not hooks.inGroup(origin)) then
            if not lists[origin] then
                lists[origin] = {}
                table.insert(origins, origin)
            end
            table.insert(lists[origin], table.concat({ record.id, record.rev or 1, rollsOf(record) }, ":"))
        end
    end
    for _, origin in ipairs(origins) do
        sendList(table.concat({ "V", db.session, ns.field(origin), db.instance or "", "" }, ";"), lists[origin])
    end
end

-- overview compares an editor's overview with our ledger.
function catchUp.overview(f, sender)
    local session, origin, instance, list = f[2], f[3], f[4], f[5]
    if ns.testMode or not ns.trusts(sender) or table.getn(f) ~= 5 then return end
    if not hooks.isName(session) or not hooks.isName(origin) then return end
    if instance ~= "" and not hooks.isInstance(instance) then return end
    local entries = {}
    for entry in string.gmatch(list .. ",", "([^,]*),") do
        local id, rev, rolls = string.match(entry, "^(%d+):(%d+):(%d+)$")
        if not id or string.len(entry) > 24 then return end   -- malformed: drop the whole line
        table.insert(entries, { id = tonumber(id), rev = tonumber(rev), rolls = tonumber(rolls) })
    end
    -- Another raid counts only when its awards would become our current raid;
    -- a raid deleted from HISTORY must not come back every minute.
    local same = session == ns.ensureDatabase().session
    if not same and not hooks.follows(session, sender, instance ~= "" and instance or nil) then return end
    local lacking = {}
    for _, entry in ipairs(entries) do
        local record = same and hooks.findShared(origin, entry.id) or nil
        local rev = record and (record.rev or 1) or 0
        if rev < entry.rev or (rev == entry.rev and rollsOf(record) < entry.rolls) then
            local key = table.concat({ session, ns.lower(origin), entry.id, entry.rev, entry.rolls }, ";")
            if (asked[key] or 0) < MAX_ASKS then
                asked[key] = (asked[key] or 0) + 1
                table.insert(lacking, tostring(entry.id))
            end
        elseif rev > entry.rev and ns.mayEdit() then
            sendRecord(record, session, origin)   -- the sender missed an editor's correction
        end
    end
    sendList(table.concat({ "M", session, ns.field(origin), ns.field(sender), "" }, ";"), lacking)
end

-- missing answers a group member that lacks awards of ours.
function catchUp.missing(f, sender)
    local session, origin, target, list = f[2], f[3], f[4], f[5]
    if ns.testMode or table.getn(f) ~= 5 or not ns.isPlayer(target) or not ns.mayEdit() then return end
    if session ~= ns.ensureDatabase().session or not hooks.isName(origin) then return end
    if not string.find(list, "^[%d,]+$") then return end
    for id in string.gmatch(list, "%d+") do
        local record = hooks.findShared(origin, tonumber(id))
        if record then sendRecord(record, session, origin) end
    end
end

-- tick runs four times a second with the ledger's timers.
function catchUp.tick()
    local now = GetTime()
    if not ns.groupChannel() then
        nextAt = nil
        return
    end
    for key, name in pairs(refused) do
        if not hooks.inGroup(name) then
            refused[key] = nil
        elseif ns.trusts(name) then
            refused[key] = nil
            askAt = askAt or now + 1
        end
    end
    if askAt and now >= askAt then
        askAt = nil
        hooks.requestSync()
    end
    nextAt = nextAt or now + INTERVAL
    if now >= nextAt and not hooks.busy() then
        nextAt = now + INTERVAL
        announce()
    end
end
