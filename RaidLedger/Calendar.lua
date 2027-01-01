-- RaidLedger and the game calendar: CALENDAR EVENT creates the raid's event from the
-- website's invite list (Raid.lua reads it); SYNC CALENDAR brings the website's answers
-- into the existing event and ANSWERS FOR THE WEBSITE brings the event's answers back
-- (FR-RL-095, wow-addons#70, website ADR 134).
-- Text format, ";"-separated:
--   calendar answers (addon -> website): RS2;CAL;<raidID>;<recorder>;<exportUnix>
--                                        <name>;<answer, see CAL>
local _, ns = ...
local L = ns.L
local raidTab = ns.raidSetup
local setup, panel, calendarButton = raidTab.data, raidTab.panel, raidTab.calendarButton

local CALENDAR_MAX_INVITES = 100   -- the client's limit per event, the creator included
local CALENDAR_TITLE_BYTES = 31
local sync                         -- the running sync or export: { mode, phase, raid, members, title, wait, ... }

-- Under the invite list: the two buttons, and beside SORT GROUPS two lines that
-- say what the sync is doing.
local infoLine = ns.label(panel, "GameFontNormalSmall", 9, "column")
infoLine:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 324, 12)
infoLine:SetPoint("RIGHT", panel, "RIGHT", -160, 0)
infoLine:SetHeight(24)
infoLine:SetJustifyH("LEFT")
infoLine:SetText(L["Calendar: SYNC CALENDAR invites the missing, then sets the statuses."])
local syncButton = ns.flatButton(panel, L["SYNC CALENDAR"], 190, "RaidLedgerCalendarSync")
syncButton:SetHeight(20)
syncButton:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 324, 42)
local answersButton = ns.flatButton(panel, L["ANSWERS FOR THE WEBSITE"], 190, "RaidLedgerCalendarExport")
answersButton:SetHeight(20)
answersButton:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 42)

local function info(text, inChat)
    infoLine:SetText(text)
    if inChat then ns.say(text) end
end

-- stopSync ends the sync. `message` goes to chat; the two lines show `short` instead, if given.
local function stopSync(message, short)
    sync = nil
    syncButton:SetText(L["SYNC CALENDAR"])
    if message then
        ns.say(message)
        info(short or message)
    end
end

---------------------------------------------------------------------------
-- Calendar event (raider feedback 2026-10-18): the website's invite list
-- carries the raid's date and start; CALENDAR EVENT creates the raid event in
-- the game calendar and invites everyone on the list (the bench too: they
-- signed up).
---------------------------------------------------------------------------
local function calendarTitle(name)
    local title = ns.trim(name or "")
    if title == "" then title = "Raid" end
    if string.len(title) <= CALENDAR_TITLE_BYTES then return title end
    title = string.sub(title, 1, CALENDAR_TITLE_BYTES)
    -- Do not cut a UTF-8 character (umlauts) in half.
    while string.len(title) > 0 do
        local last = string.byte(title, string.len(title))
        if last < 128 then break end
        title = string.sub(title, 1, string.len(title) - 1)
        if last >= 192 then break end      -- dropped a lead byte: the character is gone
    end
    return title
end

local function dateKey(year, month, day, hour, minute)
    return (((year * 100 + month) * 100 + day) * 100 + hour) * 100 + minute
end

-- The server resolves each invite of a new event (name -> character) before
-- the client lists it, so invites go out one at a time. Once all are listed
-- (or a few seconds after the last answer) the button reads CREATE EVENT: the
-- client adds an event only from a real click or key press (live run
-- 08455f4dff39: ADDON_ACTION_BLOCKED from a timer).
-- The check afterwards polls: CalendarSetAbsMonth itself fires
-- CALENDAR_UPDATE_EVENT_LIST, so reading the list on that event recursed.
-- The client takes one calendar invite about every 2 seconds and refuses the
-- others with CALENDAR_ERROR_INVITE_THROTTLED (live run on a local realm, website
-- ADR 134: 0.5, 1 and 1.5 s lost the second invite, 2 s did not). A refused one is
-- sent again (inviteThrottled).
local CALENDAR_INVITE_DELAY = 2.2
local CALENDAR_INVITE_RETRIES = 3
local CALENDAR_SETTLE = 6
local CALENDAR_CONFIRM = 20   -- seconds to wait for the event in the server's calendar
local calendarJob    -- { names, next, before, lastAt, wait, title, when, left }
local calendarCheck  -- the added event, until it shows up in the calendar

-- confirmCalendarEvent looks for the added event in the calendar the server
-- sent back, and saves the result (setup.calendar) for the raid lead.
local function countMatches(event)
    CalendarSetAbsMonth(event.month, event.year)
    local count = 0
    for i = 1, CalendarGetNumDayEvents(0, event.day) or 0 do
        local title, hour, minute = CalendarGetDayEvent(0, event.day, i)
        if title == event.title and hour == event.hour and minute == event.minute then count = count + 1 end
    end
    return count
end

-- An older event with the same title and time does not count: one more
-- than before the add must show up.
local function confirmCalendarEvent()
    local check = calendarCheck
    if not check then return end
    if countMatches(check) > check.before then
        calendarCheck = nil
        setup().calendar = { raid = check.raid, title = check.title, confirmed = true, invites = check.invites }
        ns.say(L["The calendar event is in the calendar: confirmed by the server."])
        info(L["SYNC CALENDAR sets everyone's status in the event."], true)
        return
    end
    if GetTime() >= check.deadline then
        calendarCheck = nil
        setup().calendar = { raid = check.raid, title = check.title, confirmed = false, invites = check.invites }
        ns.say(L["The calendar event did not show up in the calendar; check it with the calendar button."])
    end
end

local function setCalendarButton(text)
    calendarButton:SetText(text or L["CALENDAR EVENT"])
end

local function finishCalendarEvent()
    local job = calendarJob
    calendarJob = nil
    setCalendarButton()
    local added = math.max(0, (CalendarEventGetNumInvites() or 0) - job.before)
    local before = countMatches(job)
    CalendarAddEvent()
    calendarCheck = { before = before, raid = job.raid, title = job.title, year = job.year, month = job.month, day = job.day,
        hour = job.hour, minute = job.minute, invites = added, deadline = GetTime() + CALENDAR_CONFIRM, nextAt = GetTime() + 1 }
    OpenCalendar()      -- asks the server for the calendar, with the new event
    ns.say(string.format(L["Calendar event \"%s\" on %s created with %d invites."], job.title, job.when, added))
    local missing = table.getn(job.names) - added
    if missing > 0 then ns.say(string.format(L["%d characters could not be invited (not found?)."], missing)) end
    if job.left > 0 then ns.say(string.format(L["%d characters not invited: the calendar takes 100 per event."], job.left)) end
end

local function createStep(elapsed)
    if calendarCheck and GetTime() >= calendarCheck.nextAt then
        calendarCheck.nextAt = GetTime() + 1
        confirmCalendarEvent()
    end
    local job = calendarJob
    if not job then return end
    job.wait = job.wait - elapsed
    if job.wait > 0 then return end
    if job.next <= table.getn(job.names) then
        -- Before the call: a refusal may arrive while it runs.
        job.lastName, job.next, job.wait, job.lastAt = job.names[job.next], job.next + 1, CALENDAR_INVITE_DELAY, GetTime()
        setCalendarButton(string.format(L["INVITING %d/%d..."], job.next - 1, table.getn(job.names)))
        CalendarEventInvite(job.lastName)
        return
    end
    if job.ready then return end
    local listed = (CalendarEventGetNumInvites() or 0) - job.before
    if listed >= table.getn(job.names) or GetTime() - job.lastAt >= CALENDAR_SETTLE then
        job.ready = true
        setCalendarButton(string.format(L["CREATE EVENT (%d)"], math.max(0, listed)))
        ns.say(string.format(L["%d invites ready: click CREATE EVENT (or /ledger calendar again) to add the event."], math.max(0, listed)))
    else
        job.wait = 0.2
    end
end

local function createCalendarEvent()
    if ns.testMode then return ns.say(L["not in test mode: end it first (/ledger test off)."]) end   -- FR-RL-041
    if calendarJob and calendarJob.ready then
        finishCalendarEvent()       -- this click or slash command is the key press the client wants
        return
    end
    if calendarJob then
        ns.say(L["The calendar event is still being created."])
        return
    end
    if sync then
        if sync.phase ~= "ready" then return ns.say(L["The calendar is still being synced."]) end
        stopSync()      -- the new event closes the one whose statuses wait for the click
    end
    local data = setup()
    local raid = data.raid
    if not raid or table.getn(data.members) == 0 then
        ns.say(L["Read the website's invite list first."])
        return
    end
    if not raid.year then
        ns.say(L["This invite list has no date: export it again on the website."])
        return
    end
    local _, month, day, year = CalendarGetDate()
    local hour, minute = GetGameTime()
    if dateKey(raid.year, raid.month, raid.day, raid.hour, raid.minute) <= dateKey(year, month, day, hour, minute) then
        ns.say(string.format(L["The raid on %s is already over; the calendar only takes future events."],
            string.format("%02d.%02d.%04d %02d:%02d", raid.day, raid.month, raid.year, raid.hour, raid.minute)))
        return
    end
    local title = calendarTitle(raid.name)
    OpenCalendar()      -- the calendar as it is, to tell the new event from older ones
    CalendarCloseEvent()
    CalendarNewEvent()
    CalendarEventSetType(CALENDAR_EVENTTYPE_RAID)
    CalendarEventSetTitle(title)
    CalendarEventSetDescription(string.format(L["Raid #%d - invites from RaidLedger"], raid.id))
    CalendarEventSetDate(raid.month, raid.day, raid.year)
    CalendarEventSetTime(raid.hour, raid.minute)
    local me, names, left = ns.lower(ns.playerName()), {}, 0
    for _, member in ipairs(data.members) do
        if ns.lower(member.name) ~= me then
            if table.getn(names) < CALENDAR_MAX_INVITES - 1 then table.insert(names, member.name) else left = left + 1 end
        end
    end
    calendarJob = { names = names, next = 1, before = CalendarEventGetNumInvites() or 0, lastAt = GetTime(), wait = 0,
        title = title, when = string.format("%02d.%02d. %02d:%02d", raid.day, raid.month, raid.hour, raid.minute), left = left,
        raid = raid.id, year = raid.year, month = raid.month, day = raid.day, hour = raid.hour, minute = raid.minute }
    ns.say(string.format(L["Creating the calendar event: inviting %d characters (about %d seconds)..."], table.getn(names),
        math.ceil(table.getn(names) * CALENDAR_INVITE_DELAY)))
end

---------------------------------------------------------------------------
-- Calendar sync (FR-RL-095). SYNC CALENDAR opens the list's event and invites
-- whoever is missing; the button then reads SET STATUSES (n) and only that
-- click sets statuses, because the client may block calendar changes that do
-- not come from one. ANSWERS FOR THE WEBSITE only reads the event. Both run
-- step by step: the server answers a little later.
---------------------------------------------------------------------------
local FIND_TIME = 8        -- seconds to wait for the calendar and for the event
local READ_TIME = 1.5      -- let the opened event's invite list arrive
local VERIFY_TIME = 2      -- let the server answer the status changes

-- The calendar's invite statuses by the name the website's import knows. The
-- 3.3.5a calendar has no "tentative".
local CAL = {
    invited = CALENDAR_INVITESTATUS_INVITED or 1, accepted = CALENDAR_INVITESTATUS_ACCEPTED or 2,
    declined = CALENDAR_INVITESTATUS_DECLINED or 3, confirmed = CALENDAR_INVITESTATUS_CONFIRMED or 4,
    out = CALENDAR_INVITESTATUS_OUT or 5, standby = CALENDAR_INVITESTATUS_STANDBY or 6,
    signedup = CALENDAR_INVITESTATUS_SIGNEDUP or 7, notsignedup = CALENDAR_INVITESTATUS_NOT_SIGNEDUP or 8,
}
local CAL_NAMES = {}
for name, value in pairs(CAL) do CAL_NAMES[value] = name end

-- wantedStatus: the status the website's list asks for, nil to leave it alone
-- (unsure, or a player who only whispered and is not on the website's list).
local function wantedStatus(member)
    if member.extra or member.answer == "tentative" then return nil end
    if member.answer == "signup" then return CAL.accepted end
    if member.answer == "absent" then return CAL.declined end
    return member.bench and CAL.standby or CAL.confirmed
end

-- mayOverwrite keeps the players' own answers: a website answer only fills in a
-- missing one, and a roster slot confirms an acceptance but never hides a refusal.
local function mayOverwrite(member, current)
    if current == CAL.invited or current == CAL.notsignedup then return true end
    return not member.answer and current ~= CAL.declined and current ~= CAL.out
end

-- invites: everyone in the open event, by lower-case name.
local function invites()
    local list = {}
    for i = 1, CalendarEventGetNumInvites() or 0 do
        local name, _, _, _, status = CalendarEventGetInvite(i)
        if name then list[ns.lower(name)] = { index = i, name = name, status = status } end
    end
    return list
end

-- planStatuses: the changes the list asks for, and who refused in game.
local function planStatuses(members)
    local listed, changes, refused = invites(), {}, {}
    for _, member in ipairs(members) do
        local invite = listed[ns.lower(member.name)]
        local want = invite and wantedStatus(member)
        if want and want ~= invite.status then
            if mayOverwrite(member, invite.status) then
                table.insert(changes, { name = invite.name, status = want })
            elseif not member.answer then
                table.insert(refused, invite.name)
            end
        end
    end
    return changes, refused
end

-- isOpen: the calendar still has the sync's event open, not another one.
local function isOpen()
    local title, _, _, _, _, _, _, _, month, day = CalendarGetEventInfo()
    return title == sync.title and month == sync.raid.month and day == sync.raid.day
end

local function findEvent()
    local raid, found = sync.raid, nil
    CalendarSetAbsMonth(raid.month, raid.year)
    for i = 1, CalendarGetNumDayEvents(0, raid.day) or 0 do
        local title, hour, minute = CalendarGetDayEvent(0, raid.day, i)
        if title == sync.title and hour == raid.hour and minute == raid.minute then found = i end
    end
    return found
end

local function exportAnswers()
    local rows, accepted, declined = {}, 0, 0
    for _, invite in pairs(invites()) do
        table.insert(rows, invite)
        if invite.status == CAL.accepted or invite.status == CAL.signedup then accepted = accepted + 1 end
        if invite.status == CAL.declined or invite.status == CAL.out then declined = declined + 1 end
    end
    table.sort(rows, function(a, b) return ns.lower(a.name) < ns.lower(b.name) end)
    local lines = { table.concat({ raidTab.FORMAT, "CAL", tostring(sync.raid.id), ns.field(ns.playerName()), tostring(time()) }, ";") }
    for _, invite in ipairs(rows) do
        table.insert(lines, ns.field(invite.name) .. ";" .. (CAL_NAMES[invite.status] or "invited"))
    end
    raidTab.showExport(L["ANSWERS FOR THE WEBSITE"], table.concat(lines, "\n"),
        L["Calendar answers selected: press Ctrl+C and paste them into the raid website's calendar import."])
    stopSync(string.format(L["%d invites, %d accepted, %d declined."],
        table.getn(rows), accepted, declined))
end

local function queueInvites()
    if not CalendarEventCanEdit() then
        return stopSync(L["You may not change this event: its creator has to make you a moderator."])
    end
    local listed, me = invites(), ns.lower(ns.playerName())
    local room = CALENDAR_MAX_INVITES - (CalendarEventGetNumInvites() or 0)
    sync.queue, sync.left = {}, 0
    for _, member in ipairs(sync.members) do
        local key = ns.lower(member.name)
        if key ~= me and not member.extra and not listed[key] then
            if table.getn(sync.queue) < room then
                table.insert(sync.queue, member.name)
            else
                sync.left = sync.left + 1
            end
        end
    end
    sync.before, sync.asked, sync.phase = CalendarEventGetNumInvites() or 0, table.getn(sync.queue), "invite"
end

-- finish says what the sync did, who could not be invited and who refused in game.
local function finish(message)
    local short, missing = message, sync.asked - sync.invited
    if missing > 0 then
        message = message .. " " .. string.format(L["%d characters could not be invited (not found?)."], missing)
    end
    if sync.left > 0 then
        message = message .. " " .. string.format(L["%d characters not invited: the calendar takes 100 per event."], sync.left)
    end
    if table.getn(sync.refused) > 0 then
        message = message .. " " .. string.format(L["Declined in game: %s (export the answers for the website)."],
            table.concat(sync.refused, ", "))
    end
    stopSync(message, short)
end

-- planSync ends the invites: done, or waiting for the click on SET STATUSES (n).
local function planSync()
    sync.invited = math.max(0, (CalendarEventGetNumInvites() or 0) - sync.before)
    sync.changes, sync.refused = planStatuses(sync.members)
    local count = table.getn(sync.changes)
    if count == 0 then
        return finish(string.format(L["Calendar synced: %d invited, no status to set."], sync.invited))
    end
    sync.phase = "ready"
    syncButton:SetText(string.format(L["SET STATUSES (%d)"], count))
    info(string.format(L["%d invited. Now click SET STATUSES (%d)."], sync.invited, count), true)
end

-- setStatuses runs from the click. A status change may re-sort the list, so each
-- name is looked up again. "verify" comes first: the client reports a blocked
-- call while it is made.
local function setStatuses()
    if not isOpen() then
        return stopSync(L["The calendar event is no longer open: click SYNC CALENDAR again."])
    end
    sync.phase, sync.wait = "verify", VERIFY_TIME
    syncButton:SetText(L["SYNCING..."])
    info(L["Checking the statuses..."])
    for _, change in ipairs(sync.changes) do
        local invite = invites()[ns.lower(change.name)]
        if invite then CalendarEventSetStatus(invite.index, change.status) end
    end
end

local function verify()
    local listed, done, count = invites(), 0, table.getn(sync.changes)
    for _, change in ipairs(sync.changes) do
        local invite = listed[ns.lower(change.name)]
        if invite and invite.status == change.status then done = done + 1 end
    end
    local message = string.format(L["Calendar synced: %d invited, %d of %d statuses set."], sync.invited, done, count)
    if sync.blocked then
        message = message .. " " .. L["The game client blocked setting statuses: set them by hand in the calendar."]
    elseif done < count then
        message = message .. " " .. L["Check the missing ones in the calendar and set them by hand if needed."]
    end
    finish(message)
end

local PHASES = {
    find = function()
        local index = findEvent()
        if index then
            CalendarOpenEvent(0, sync.raid.day, index)
            sync.phase, sync.deadline = "open", GetTime() + FIND_TIME
        elseif GetTime() >= sync.deadline then
            return stopSync(L["No calendar event for this list found: create it with CALENDAR EVENT first."])
        end
        sync.wait = 0.5
    end,
    open = function()
        if isOpen() then
            sync.phase, sync.wait = "read", READ_TIME
        elseif GetTime() >= sync.deadline then
            stopSync(L["The calendar event did not open; try again."])
        else
            sync.wait = 0.3
        end
    end,
    read = function()
        if sync.mode == "export" then exportAnswers() else queueInvites() end
    end,
    invite = function()
        local name = table.remove(sync.queue, 1)
        if name then
            sync.lastName, sync.wait = name, CALENDAR_INVITE_DELAY   -- before the call: a refusal may arrive while it runs
            info(string.format(L["Inviting %s..."], name))
            CalendarEventInvite(name)
        else
            sync.phase, sync.wait = "plan", sync.asked > 0 and CALENDAR_SETTLE or 0
        end
    end,
    plan = planSync,
    ready = function() end,
    verify = verify,
}

local function syncStep(elapsed)
    if not sync then return end
    if ns.testMode then return stopSync() end    -- its list is put aside
    sync.wait = sync.wait - elapsed
    if sync.wait > 0 then return end
    if sync.phase ~= "find" and sync.phase ~= "open" and sync.phase ~= "ready" and not isOpen() then
        return stopSync(L["The calendar event is no longer open: click SYNC CALENDAR again."])
    end
    PHASES[sync.phase]()
end

-- startSync runs SYNC CALENDAR ("sync") or ANSWERS FOR THE WEBSITE ("export").
local function startSync(mode)
    if ns.testMode then return ns.say(L["not in test mode: end it first (/ledger test off)."]) end   -- FR-RL-041
    if sync and sync.phase ~= "ready" then return ns.say(L["The calendar is still being synced."]) end
    if calendarJob then return ns.say(L["The calendar event is still being created."]) end
    stopSync()      -- statuses still waiting for the click are planned again
    local data = setup()
    local raid = data.raid
    if not raid or table.getn(data.members) == 0 then return ns.say(L["Read the website's invite list first."]) end
    if not raid.year then return ns.say(L["This invite list has no date: export it again on the website."]) end
    OpenCalendar()
    sync = { mode = mode, phase = "find", raid = raid, members = data.members, title = calendarTitle(raid.name),
        deadline = GetTime() + FIND_TIME, wait = 0.5 }
    syncButton:SetText(L["SYNCING..."])
    info(L["Looking for the calendar event..."])
end

-- inviteThrottled sends an invite again that the client refused as too soon, at
-- most CALENDAR_INVITE_RETRIES times per character.
local function inviteThrottled()
    local job = calendarJob and not calendarJob.ready and calendarJob or sync
    local name = job and job.lastName
    if not name then return end
    job.retries = job.retries or {}
    if (job.retries[name] or 0) >= CALENDAR_INVITE_RETRIES then return end
    job.retries[name] = (job.retries[name] or 0) + 1
    if job == calendarJob then
        job.next, job.wait, job.lastAt = job.next - 1, CALENDAR_INVITE_DELAY, GetTime()
    elseif job.phase == "invite" or job.phase == "plan" then
        table.insert(job.queue, 1, name)
        job.phase, job.wait = "invite", CALENDAR_INVITE_DELAY
    end
    job.lastName = nil    -- one refusal per invite
end

---------------------------------------------------------------------------
-- Buttons, events, commands
---------------------------------------------------------------------------
calendarButton:SetScript("OnClick", createCalendarEvent)
syncButton:SetScript("OnClick", function()
    if sync and sync.phase == "ready" then setStatuses() else startSync("sync") end
end)
answersButton:SetScript("OnClick", function() startSync("export") end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("CALENDAR_UPDATE_ERROR")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, event, first, second)
    if event == "PLAYER_LOGIN" then
        if ForgeTestBridge and ForgeTestBridge.RegisterFrame then
            ForgeTestBridge:RegisterFrame("RaidLedgerCalendar", calendarButton)
            ForgeTestBridge:RegisterFrame("RaidLedgerCalendarSync", syncButton)
            ForgeTestBridge:RegisterFrame("RaidLedgerCalendarExport", answersButton)
        end
    elseif event == "CALENDAR_UPDATE_ERROR" then
        if first and first == CALENDAR_ERROR_INVITE_THROTTLED then inviteThrottled() end
    elseif sync and sync.phase == "verify" and string.find(tostring(second), "CalendarEventSetStatus", 1, true) then
        sync.blocked = true
    end
end)
events:SetScript("OnUpdate", function(_, elapsed)
    createStep(elapsed)
    syncStep(elapsed)
end)

ns.tip(calendarButton, L["Create a calendar raid event for the list's date and time, everyone on it invited"])
ns.tip(syncButton, L["Invite the missing into the existing calendar event; then a second click sets every status from the website's list"])
ns.tip(answersButton, L["Who answered what in the calendar event, for the website's calendar import"])

RaidLedger:RegisterModule("Calendar", {   -- FR-RL-060
    commands = { calendar = function(rest)
        rest = ns.lower(ns.trim(rest or ""))
        if rest == "sync" then
            startSync("sync")
        elseif rest == "export" then
            raidTab.show()
            startSync("export")
        else
            createCalendarEvent()
        end
    end },
    help = {
        L["/ledger calendar - calendar raid event from the invite list, everyone on it invited"],
        L["/ledger calendar sync - invite the missing into the existing calendar event, then click SET STATUSES"],
        L["/ledger calendar export - the calendar answers for the website"],
    },
})
