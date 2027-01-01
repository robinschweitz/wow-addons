-- FR-RL-095 (wow-addons#70, website ADR 134): the invite list also names players
-- without a roster slot who answered on the website. They only go into the calendar
-- event. SYNC CALENDAR invites the missing, SET STATUSES (n) sets the statuses from a
-- click, a player's own answer is never replaced, and ANSWERS FOR THE WEBSITE writes
-- the RS2;CAL export.
local HEADER = "RS2;INV;42;ICC 25;25;2026-10-21;20:00\n"
local LIST = HEADER .. "Tank;TANK;Krieger;0\nAbsager;DD;Magier;0\nStandby;DD;Jäger;1\n"
    .. "Heilerin;HEAL;Priester;0;SIGNUP\nZweifler;DD;Schurke;0;TENTATIVE\nUrlauber;DD;Druide;0;DECLINED"
local INVITED, ACCEPTED, DECLINED, CONFIRMED, STANDBY = 1, 2, 3, 4, 6
local event, groupInvites, asked, statusCalls, throttle, open, mayEdit, exists

local seen = 0      -- chat lines before the part under test
local function forgetChat() seen = table.getn(forge.chat()) end
local function chatHas(text)
    local lines = forge.chat()
    for i = seen + 1, table.getn(lines) do
        if forge.english(lines[i]) == "RaidLedger: " .. text then return true end
    end
    return false
end
local function statusOf(name)
    for _, invite in ipairs(event) do if invite.name == name then return invite.status end end
end
-- said: the message is in chat and the tab still fits with it.
local function said(text)
    expect(chatHas(text)).toBe(true)
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
end
local function read(list)
    forge.type("RaidLedgerInviteText", list)
    forge.clickText(forge.L("READ"))
end
local function count(name)
    local n = 0
    for _, asking in ipairs(asked) do if asking.name == name then n = n + 1 end end
    return n
end

before_load(function()
    groupInvites, asked, statusCalls, throttle, open, mayEdit, exists = {}, {}, 0, {}, false, true, true
    forge.stub("CALENDAR_ERROR_INVITE_THROTTLED", "too soon")
    -- The existing event: the raid lead, a refusal of a rostered player and one own answer.
    event = { { name = "Tester", status = CONFIRMED }, { name = "Absager", status = DECLINED }, { name = "Urlauber", status = ACCEPTED } }
    forge.stub("InviteUnit", function(name) table.insert(groupInvites, name) end)
    forge.stub("OpenCalendar", function() end)
    forge.stub("CalendarSetAbsMonth", function() end)
    forge.stub("CalendarGetNumDayEvents", function(_, day) return exists and day == 21 and 1 or 0 end)
    forge.stub("CalendarGetDayEvent", function() return "ICC 25", 20, 0 end)
    forge.stub("CalendarOpenEvent", function() open = true end)
    forge.stub("CalendarGetEventInfo", function()
        if open then return "ICC 25", "", "Tester", 1, 1, 100, 1, 4, 10, 21, 2026, 20, 0 end
    end)
    forge.stub("CalendarEventCanEdit", function() return mayEdit end)
    forge.stub("CalendarEventGetNumInvites", function() return table.getn(event) end)
    forge.stub("CalendarEventGetInvite", function(i)
        local invite = event[i]
        if invite then return invite.name, 80, "", "", invite.status end
    end)
    forge.stub("CalendarEventInvite", function(name)
        table.insert(asked, { name = name, at = forge.time() })
        if (throttle[name] or 0) > 0 then
            throttle[name] = throttle[name] - 1
            forge.fire("CALENDAR_UPDATE_ERROR", "too soon")
        elseif name ~= "Nobodyhere" then
            table.insert(event, { name = name, status = INVITED })
        end
    end)
    forge.stub("CalendarEventSetStatus", function(i, status)
        statusCalls = statusCalls + 1
        event[i].status = status
    end)
end)

test("FR-RL-095 website answers are read but never invited into the group", function()
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerRaidButton")
    read(LIST)
    said("6 characters read for raid #42.")
    expect(forge.english(forge.text(forge.frame("RaidLedgerRaidMember4").state))).toBe("signed up")
    forge.clickText(forge.L("INVITE ALL"))
    forge.advance(5, 0.1)
    expect(table.concat(groupInvites, ",")).toBe("Tank,Absager")
    forge.clickText(forge.L("RETRY MISSING"))
    forge.advance(5, 0.1)
    expect(table.concat(groupInvites, ",")).toBe("Tank,Absager")
end)

test("FR-RL-095 a whisper invites them only with ALL", function()
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu2")      -- LIST
    forge.fire("CHAT_MSG_WHISPER", "inv", "Heilerin")
    forge.advance(2, 0.1)
    expect(table.concat(groupInvites, ",")).toBe("Tank,Absager")
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu3")      -- ALL
    forge.fire("CHAT_MSG_WHISPER", "inv", "Heilerin")
    forge.advance(2, 0.1)
    expect(table.concat(groupInvites, ",")).toBe("Tank,Absager,Heilerin")
end)

test("FR-RL-095 a line with an unknown answer is skipped", function()
    read(HEADER .. "Tank;TANK;Krieger;0\nFremd;DD;Magier;0;MAYBE")
    said("skipped line: Fremd;DD;Magier;0;MAYBE")
    said("1 characters read for raid #42.")
    read(LIST)
end)

test("FR-RL-095 SYNC CALENDAR invites the missing every 2.2 seconds and waits for the click", function()
    throttle = { Tank = 1 }
    forge.click("RaidLedgerCalendarSync")
    forge.advance(25, 0.1)
    expect(table.getn(event)).toBe(7)
    expect(count("Tank")).toBe(2)           -- refused as too soon once, then sent again
    for i = 2, table.getn(asked) do expect(asked[i].at - asked[i - 1].at > 2.1).toBe(true) end
    expect(statusCalls).toBe(0)
    expect(forge.text("RaidLedgerCalendarSync")).toBe(forge.L("SET STATUSES (3)"))
    said("4 invited. Now click SET STATUSES (3).")
    forge.click("RaidLedgerCalendarSync")
    forge.advance(4, 0.1)
    expect(statusOf("Tank")).toBe(CONFIRMED)
    expect(statusOf("Standby")).toBe(STANDBY)
    expect(statusOf("Heilerin")).toBe(ACCEPTED)
    expect(statusOf("Zweifler")).toBe(INVITED)    -- 3.3.5a has no "tentative"
    said("Calendar synced: 4 invited, 3 of 3 statuses set. Declined in game: Absager (export the answers for the website).")
    expect(forge.text("RaidLedgerCalendarSync")).toBe(forge.L("SYNC CALENDAR"))
end)

test("FR-RL-095 a player's own calendar answer is never replaced", function()
    expect(statusOf("Absager")).toBe(DECLINED)
    expect(statusOf("Urlauber")).toBe(ACCEPTED)
end)

test("FR-RL-095 a second sync has nothing to set; an acceptance of a rostered player is confirmed", function()
    event[4].status = ACCEPTED      -- Tank accepts
    forge.slash("/ledger calendar sync")
    forge.advance(6, 0.1)
    expect(forge.text("RaidLedgerCalendarSync")).toBe(forge.L("SET STATUSES (1)"))
    forge.click("RaidLedgerCalendarSync")
    forge.advance(4, 0.1)
    expect(statusOf("Tank")).toBe(CONFIRMED)
    forge.slash("/ledger calendar sync")
    forge.advance(6, 0.1)
    said("Calendar synced: 0 invited, no status to set. Declined in game: Absager (export the answers for the website).")
end)

test("FR-RL-095 the answers export lists every invite for the website", function()
    forge.click("RaidLedgerCalendarExport")
    forge.advance(4, 0.1)
    local text = forge.text("RaidLedgerRosterText")
    expect(string.find(text, "^RS2;CAL;42;Tester;%d+\n")).toBeTruthy()
    expect((string.gsub(text, "^[^\n]*\n", ""))).toBe(
        "Absager;declined\nHeilerin;accepted\nStandby;standby\nTank;confirmed\nTester;confirmed\nUrlauber;accepted\nZweifler;invited")
    said("7 invites, 2 accepted, 1 declined.")
    expect(forge.layoutIssues("RaidLedgerFrame")).toEqual({})
    forge.sketch("raid-calendar", "RaidLedgerFrame")
end)

test("FR-RL-095 an invite refused as too soon is repeated at most 3 times", function()
    asked, throttle = {}, { Spaet = 9 }
    read(LIST .. "\nSpaet;DD;Magier;0\nNobodyhere;DD;Magier;0")
    forge.click("RaidLedgerCalendarSync")
    forge.advance(30, 0.1)
    expect(count("Spaet")).toBe(4)
    expect(count("Nobodyhere")).toBe(1)
    said("Calendar synced: 0 invited, no status to set. 2 characters could not be invited (not found?)."
        .. " Declined in game: Absager (export the answers for the website).")
end)

test("FR-RL-095 the client blocking the statuses is said", function()
    event[4].status = INVITED
    forge.stub("CalendarEventSetStatus", function()
        forge.fire("ADDON_ACTION_BLOCKED", "RaidLedger", "CalendarEventSetStatus()")
    end)
    read(LIST)
    forge.click("RaidLedgerCalendarSync")
    forge.advance(6, 0.1)
    forge.click("RaidLedgerCalendarSync")
    forge.advance(4, 0.1)
    said("Calendar synced: 0 invited, 0 of 1 statuses set. The game client blocked setting statuses: set them by hand in the calendar."
        .. " Declined in game: Absager (export the answers for the website).")
end)

test("FR-RL-095 another event opened meanwhile gets neither invites nor statuses", function()
    forge.click("RaidLedgerCalendarSync")
    forge.advance(6, 0.1)
    open = false
    forge.click("RaidLedgerCalendarSync")
    said("The calendar event is no longer open: click SYNC CALENDAR again.")
    forgetChat()
    asked = {}
    read(LIST .. "\nNeu;DD;Magier;0\nNeuer;DD;Magier;0")
    forge.click("RaidLedgerCalendarSync")
    forge.advance(3, 0.1)
    expect(count("Neu")).toBe(1)
    open = false
    forge.advance(8, 0.1)
    expect(count("Neuer")).toBe(0)
    said("The calendar event is no longer open: click SYNC CALENDAR again.")
end)

test("FR-RL-095 no event, no right to change it, no date and no list are said", function()
    exists = false
    forge.click("RaidLedgerCalendarSync")
    forge.click("RaidLedgerCalendarExport")
    said("The calendar is still being synced.")
    forge.advance(10, 0.1)
    said("No calendar event for this list found: create it with CALENDAR EVENT first.")
    exists, mayEdit, asked = true, nil, {}
    forge.click("RaidLedgerCalendarSync")
    forge.advance(8, 0.1)
    said("You may not change this event: its creator has to make you a moderator.")
    expect(table.getn(asked)).toBe(0)
    read("RS2;INV;42;ICC 25;25\nTank;TANK;Krieger;0")
    forge.click("RaidLedgerCalendarSync")
    said("This invite list has no date: export it again on the website.")
end)

test("FR-RL-095 in test mode the sync and the export do nothing but say why", function()
    read(LIST)
    forge.slash("/ledger test")
    forgetChat()
    asked = {}
    for _, action in ipairs({ "sync", "export" }) do
        forgetChat()
        forge.slash("/ledger calendar " .. action)
        said("not in test mode: end it first (/ledger test off).")
    end
    forge.advance(10, 0.1)
    expect(table.getn(asked)).toBe(0)
    forge.slash("/ledger test off")
    expect(#forge.errors()).toBe(0)
end)
