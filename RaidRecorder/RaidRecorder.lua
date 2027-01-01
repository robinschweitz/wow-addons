-- RaidRecorder: schreibt einen kompletten Raid mit, damit er hinterher
-- ausgewertet und als Testfall für RaidLedger verwendet werden kann.
-- Das Addon zeichnet nur auf: es sendet nichts und klickt nichts.
--
-- Jede Zeile in RaidRecorderDB.sessions[n].lines ist
--   time() TAB GetTime() TAB EVENT TAB arg1 TAB arg2 ...
-- nil wird zu "", Tabulatoren, Zeilenumbrüche und \ werden als \t, \n, \r, \\ geschrieben.

local ADDON = "RaidRecorder"
local VERSION = "1.0.1"
local FORMAT = 1
local MAX_LINES = 150000      -- Schutz gegen eine riesige SavedVariables-Datei
-- Lua 5.1 erlaubt 262143 Konstanten pro Datei, und jede Zeile ist eine. Darüber lädt die
-- SavedVariables-Datei nicht mehr und alle Aufzeichnungen wären weg (NFR-RR-002).
local MAX_TOTAL = 250000
local GRACE = 60              -- Sekunden außerhalb von Raid/Raidinstanz bis zum automatischen Ende
local RESUME_WINDOW = 1800    -- eine Sitzung, die vor weniger als 30 min endete, wird fortgesetzt
local TICK = 5

local DEFAULTS = { keep = 5, auto = true, whispers = true, combatLog = true, chatLog = true, hint = true }

local R = {}
RaidRecorder = R

local db, session
local otherLines = 0           -- Zeilen aller Aufzeichnungen außer der laufenden
local trimSessions
local outsideSince, combatStart, lastHint, errorShown
local lastRoster, lastLootMethod, lastTooltip, lastUiError
local recent = { name = nil, at = 0 }   -- zuletzt gesehenes Weltobjekt (Truhe)

local frame = CreateFrame("Frame", "RaidRecorderFrame")

local function say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccff[RaidRecorder]|r " .. msg)
end

local function onOff(v) return v and "an" or "aus" end

-- ------------------------------------------------------------------
-- Zeilen schreiben
-- ------------------------------------------------------------------
local function clean(v)
    if v == nil then return "" end
    if v == true then return "1" end
    if v == false then return "0" end
    v = tostring(v)
    if v:find("[\t\n\r\\]") then
        v = v:gsub("\\", "\\\\"):gsub("\t", "\\t"):gsub("\n", "\\n")
        v = (v:gsub("\r", "\\r"))
    end
    return v
end

local QUIET = { RESUME = true, STOP = true, LOGOUT = true }

local function record(event, ...)
    local s = session
    if not s then return end
    local lines = s.lines
    local n = #lines
    if n >= MAX_LINES then
        if not s.truncated then
            s.truncated = true
            lines[n + 1] = time() .. "\t" .. format("%.3f", GetTime()) .. "\tTRUNCATED"
            say("Zeilenlimit erreicht (" .. MAX_LINES .. "), es wird nichts mehr aufgezeichnet.")
        end
        return
    end
    if n + otherLines >= MAX_TOTAL then trimSessions() end
    local now = time()
    local parts = { tostring(now), format("%.3f", GetTime()), event }
    for i = 1, select("#", ...) do
        parts[i + 3] = clean((select(i, ...)))
    end
    lines[n + 1] = table.concat(parts, "\t")
    if not QUIET[event] then s.lastActive = now end
end
R.record = record

local function fail(err)
    if not errorShown then
        errorShown = true
        say("Interner Fehler, Aufzeichnung läuft weiter: " .. tostring(err))
    end
    if session then record("RR_ERROR", err) end
end

-- ------------------------------------------------------------------
-- Hilfen
-- ------------------------------------------------------------------
-- 3.3.5a-GUID: 0xF130 00XXXX ...; XXXX ist die NPC-ID (F130 Kreatur, F150 Fahrzeug)
local function npcID(guid)
    if type(guid) ~= "string" or #guid < 12 then return nil end
    local kind = guid:sub(3, 5):upper()
    if kind ~= "F13" and kind ~= "F15" then return nil end
    return tonumber(guid:sub(9, 12), 16)
end
R.npcID = npcID

local function instanceType()
    local _, kind = IsInInstance()
    return kind
end

local function inRaidContext()
    return instanceType() == "raid" or (GetNumRaidMembers() or 0) > 0
end

local function snapshotZone()
    local name, kind, diff, diffName, maxPlayers
    if GetInstanceInfo then name, kind, diff, diffName, maxPlayers = GetInstanceInfo() end
    record("ZONE", GetRealZoneText(), GetSubZoneText and GetSubZoneText() or "", instanceType(), name, diff, diffName, maxPlayers)
    if session and instanceType() == "raid" and not session.instance then
        session.instance = name or GetRealZoneText()
    end
end

local function snapshotRoster(force)
    local parts, kind = {}, "solo"
    local nRaid = GetNumRaidMembers() or 0
    if nRaid > 0 then
        kind = "raid"
        for i = 1, nRaid do
            local name, rank, subgroup, _, _, classToken, _, online, _, _, isML = GetRaidRosterInfo(i)
            if name then
                parts[#parts + 1] = table.concat({ name, rank or 0, subgroup or 0, classToken or "",
                    online and 1 or 0, isML and 1 or 0 }, ":")
            end
        end
    else
        local nParty = GetNumPartyMembers() or 0
        if nParty > 0 then kind = "party" end
        local leader = GetPartyLeaderIndex and GetPartyLeaderIndex() or 0
        local units = { "player", "party1", "party2", "party3", "party4" }
        for i = 0, nParty do
            local unit = units[i + 1]
            local name = UnitName(unit)
            if name then
                local _, classToken = UnitClass(unit)
                parts[#parts + 1] = table.concat({ name, leader == i and 2 or 0, 1, classToken or "", 1, 0 }, ":")
            end
        end
    end
    local key = kind .. "|" .. table.concat(parts, ",")
    if force or key ~= lastRoster then
        lastRoster = key
        record("ROSTER", kind, #parts, unpack(parts))
    end
end

local function snapshotLootMethod(force)
    local method, partyMaster, raidMaster = GetLootMethod()
    local threshold = GetLootThreshold()
    local key = table.concat({ tostring(method), tostring(partyMaster), tostring(raidMaster), tostring(threshold) }, "|")
    if force or key ~= lastLootMethod then
        lastLootMethod = key
        record("LOOT_METHOD", method, partyMaster, raidMaster, threshold)
    end
end

local function tradeSnapshot()
    if GetTradePlayerItemLink then
        local p = {}
        for i = 1, 7 do p[i] = GetTradePlayerItemLink(i) or "" end
        record("TRADE_ITEMS", "player", UnitName("NPC"), unpack(p))
    end
    if GetTradeTargetItemLink then
        local t = {}
        for i = 1, 7 do t[i] = GetTradeTargetItemLink(i) or "" end
        record("TRADE_ITEMS", "target", UnitName("NPC"), unpack(t))
    end
end

-- ------------------------------------------------------------------
-- Kampf- und Chatlog des Clients
-- ------------------------------------------------------------------
local function enableClientLogs()
    if not session then return end
    if db.settings.combatLog and LoggingCombat and not LoggingCombat() then
        LoggingCombat(true)
        session.combatLogByUs = true
        say("Kampflog an: Logs\\WoWCombatLog.txt")
    end
    if db.settings.chatLog and LoggingChat and not LoggingChat() then
        LoggingChat(true)
        session.chatLogByUs = true
        say("Chatlog an: Logs\\WoWChatLog.txt")
    end
end

local function restoreClientLogs(s)
    if s.combatLogByUs and LoggingCombat then LoggingCombat(false) end
    if s.chatLogByUs and LoggingChat then LoggingChat(false) end
    s.combatLogByUs, s.chatLogByUs = nil, nil
end

-- ------------------------------------------------------------------
-- Was aufgezeichnet wird
-- ------------------------------------------------------------------
local WHISPER_EVENTS = { CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true }

local RECORDED = {
    -- Würfe, System, Beute, Gold
    "CHAT_MSG_SYSTEM", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY",
    -- Chat
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_ADDON",
    -- Bosse
    "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_RAID_BOSS_WHISPER",
    "COMBAT_LOG_EVENT_UNFILTERED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    -- Beute (Plündermeister und Leiche/Truhe)
    "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "OPEN_MASTER_LOOT_LIST", "UPDATE_MASTER_LOOT_LIST",
    "PARTY_LOOT_METHOD_CHANGED",
    -- Plündern als Gruppe (Bedarf/Gier/Entzaubern)
    "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CONFIRM_LOOT_ROLL", "CONFIRM_DISENCHANT_ROLL", "LOOT_BIND_CONFIRM",
    -- Handel
    "TRADE_SHOW", "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "TRADE_ACCEPT_UPDATE",
    "TRADE_MONEY_CHANGED", "TRADE_CLOSED", "TRADE_REQUEST_CANCEL", "UI_INFO_MESSAGE", "UI_ERROR_MESSAGE",
}

local H = {}

H.COMBAT_LOG_EVENT_UNFILTERED = function(timestamp, subevent, _, _, _, destGUID, destName)
    if subevent ~= "UNIT_DIED" then return end
    local id = npcID(destGUID)
    if id then record("UNIT_DIED", destGUID, destName, id, timestamp) end
end

H.PLAYER_REGEN_DISABLED = function()
    combatStart = GetTime()
    record("COMBAT_START")
end

H.PLAYER_REGEN_ENABLED = function()
    local duration = combatStart and (GetTime() - combatStart) or 0
    combatStart = nil
    record("COMBAT_END", format("%.1f", duration))
    if db.settings.hint and instanceType() == "raid" and duration >= 60
        and (not lastHint or GetTime() - lastHint >= 600) then
        lastHint = GetTime()
        say("Kampf vorbei. Mit /reload sicherst du die Aufzeichnung bis hierher.")
    end
end

H.LOOT_OPENED = function(autoLoot)
    local guid = UnitGUID("target")
    local n = GetNumLootItems() or 0
    local object = (GetTime() - recent.at <= 15) and recent.name or ""
    record("LOOT_OPENED", autoLoot, n, guid, UnitName("target"), UnitIsDead("target") and 1 or 0, npcID(guid), object)
    for slot = 1, n do
        local _, name, quantity, quality, locked = GetLootSlotInfo(slot)
        local link = LootSlotIsItem(slot) and GetLootSlotLink(slot) or ""
        record("LOOT_SLOT", slot, link, name, quantity, quality, locked and 1 or 0)
    end
    snapshotLootMethod(true)
    local method = GetLootMethod()
    if method == "master" then
        local names = {}
        for i = 1, 40 do
            local c = GetMasterLootCandidate(i)
            if c then names[#names + 1] = c end
        end
        record("LOOT_CANDIDATES", #names, unpack(names))
    end
end

H.PARTY_LOOT_METHOD_CHANGED = function()
    record("PARTY_LOOT_METHOD_CHANGED")
    snapshotLootMethod(true)
end

H.START_LOOT_ROLL = function(rollID, rollTime)
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID) or ""
    if GetLootRollItemInfo then
        record("START_LOOT_ROLL", rollID, rollTime, link, GetLootRollItemInfo(rollID))
    else
        record("START_LOOT_ROLL", rollID, rollTime, link)
    end
end

H.TRADE_SHOW = function()
    record("TRADE_SHOW", UnitName("NPC"))
end

H.TRADE_PLAYER_ITEM_CHANGED = function(slot)
    record("TRADE_PLAYER_ITEM_CHANGED", slot, GetTradePlayerItemLink and GetTradePlayerItemLink(slot) or "")
end

H.TRADE_TARGET_ITEM_CHANGED = function(slot)
    record("TRADE_TARGET_ITEM_CHANGED", slot, GetTradeTargetItemLink and GetTradeTargetItemLink(slot) or "")
end

H.TRADE_ACCEPT_UPDATE = function(player, target)
    record("TRADE_ACCEPT_UPDATE", player, target)
    tradeSnapshot()
end

H.TRADE_MONEY_CHANGED = function()
    record("TRADE_MONEY_CHANGED", GetPlayerTradeMoney and GetPlayerTradeMoney() or "",
        GetTargetTradeMoney and GetTargetTradeMoney() or "")
end

H.UI_ERROR_MESSAGE = function(msg)
    local now = GetTime()
    if lastUiError and lastUiError.msg == msg and now - lastUiError.at < 2 then return end
    lastUiError = { msg = msg, at = now }
    record("UI_ERROR_MESSAGE", msg)
end

local function onRecordedEvent(event, ...)
    if WHISPER_EVENTS[event] and not db.settings.whispers then return end
    local h = H[event]
    if h then h(...) else record(event, ...) end
end

local registered = false
local function setRecording(on)
    if on == registered then return end
    registered = on
    for _, event in ipairs(RECORDED) do
        if on then
            local ok = pcall(frame.RegisterEvent, frame, event)
            if not ok then record("RR_UNKNOWN_EVENT", event) end
        else
            pcall(frame.UnregisterEvent, frame, event)
        end
    end
end

-- ------------------------------------------------------------------
-- Eigene Aktionen (Hooks, laufen nach dem Original)
-- ------------------------------------------------------------------
local function hook(name, fn)
    if type(_G[name]) == "function" then
        hooksecurefunc(name, function(...)
            if not session then return end
            local ok, err = pcall(fn, ...)
            if not ok then fail(err) end
        end)
    end
end

hook("SendChatMessage", function(msg, chatType, language, target)
    if chatType == "WHISPER" and not db.settings.whispers then return end
    record("OUT_CHAT", chatType, target, msg)
end)
hook("SendAddonMessage", function(prefix, msg, kind, target)
    record("OUT_ADDON", prefix, kind, target, msg)
end)
hook("RandomRoll", function(low, high) record("OUT_RANDOMROLL", low, high) end)
hook("GiveMasterLoot", function(slot, index)
    record("GIVE_MASTER_LOOT", slot, index, GetLootSlotLink(slot), GetMasterLootCandidate(index))
end)
hook("LootSlot", function(slot)
    record("OUT_LOOTSLOT", slot, LootSlotIsItem(slot) and GetLootSlotLink(slot) or "")
end)
hook("RollOnLoot", function(rollID, rollType)
    record("ROLL_ON_LOOT", rollID, rollType, GetLootRollItemLink and GetLootRollItemLink(rollID) or "")
end)
hook("ConfirmLootRoll", function(rollID, rollType) record("CONFIRM_LOOT_ROLL_OUT", rollID, rollType) end)
hook("InviteUnit", function(name) record("OUT_INVITE", name) end)
hook("SetLootMethod", function(method, master) record("OUT_SET_LOOT_METHOD", method, master) end)
hook("SetLootThreshold", function(threshold) record("OUT_SET_LOOT_THRESHOLD", threshold) end)

-- Namen von Weltobjekten (Truhen) aus dem Tooltip lernen, nur in Raidinstanzen
local function onTooltip(tt)
    if not session or instanceType() ~= "raid" then return end
    if tt.GetUnit and tt:GetUnit() then return end
    if tt.GetItem and tt:GetItem() then return end
    if tt.GetSpell and tt:GetSpell() then return end
    if tt:GetOwner() ~= UIParent then return end
    local base = tt:GetName()
    local first = _G[base .. "TextLeft1"] and _G[base .. "TextLeft1"]:GetText()
    if not first or first == "" then return end
    local now = GetTime()
    recent.name, recent.at = first, now
    if lastTooltip and lastTooltip.text == first and now - lastTooltip.at < 30 then return end
    lastTooltip = { text = first, at = now }
    local texts = {}
    for i = 1, math.min(tt:NumLines() or 1, 6) do
        local fs = _G[base .. "TextLeft" .. i]
        texts[i] = fs and fs:GetText() or ""
    end
    record("TOOLTIP_OBJECT", unpack(texts))
end

if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnShow", function(tt)
        local ok, err = pcall(onTooltip, tt)
        if not ok then fail(err) end
    end)
end

-- ------------------------------------------------------------------
-- Sitzungen
-- ------------------------------------------------------------------
-- Löscht die ältesten Aufzeichnungen, bis höchstens `keep` übrig sind und die nächste Zeile
-- noch unter MAX_TOTAL passt. Die laufende bleibt immer.
function trimSessions()
    local keep = math.max(1, tonumber(db.settings.keep) or DEFAULTS.keep)
    local running = session and #session.lines or 0
    otherLines = 0
    for _, s in ipairs(db.sessions) do
        if s ~= session then otherLines = otherLines + #s.lines end
    end
    local i = 1
    while i <= #db.sessions and (#db.sessions > keep or running + otherLines >= MAX_TOTAL) do
        local s = db.sessions[i]
        if s == session then
            i = i + 1
        else
            if #db.sessions <= keep then
                say("Speicher voll: Die Aufzeichnung vom " .. (s.startedText or "?") .. " wurde gelöscht.")
            end
            otherLines = otherLines - #s.lines
            table.remove(db.sessions, i)
        end
    end
end

local function snapshotAll()
    snapshotZone()
    snapshotRoster(true)
    snapshotLootMethod(true)
end

local function resume(s, why)
    session = s
    s.open = true
    s.ended, s.endedText, s.stopReason = nil, nil, nil
    trimSessions()
    lastRoster, lastLootMethod = nil, nil
    setRecording(true)
    record("RESUME", why)
    snapshotAll()
    enableClientLogs()
end

function R.Start(reason)
    if session then return false end
    reason = reason or "manual"
    local me, realm = UnitName("player"), GetRealmName()
    local last = db.sessions[#db.sessions]
    if reason == "auto" and last and last.ended and last.stopReason ~= "manual"
        and last.player == me and last.realm == realm and time() - last.ended <= RESUME_WINDOW then
        resume(last, "rejoin")
        say("Aufzeichnung fortgesetzt (Raid vom " .. (last.startedText or "?") .. ").")
        return true
    end
    local version, build = GetBuildInfo()
    local s = {
        format = FORMAT, addon = VERSION, reason = reason,
        started = time(), startedText = date("%Y-%m-%d %H:%M:%S"),
        player = me, realm = realm, locale = GetLocale(),
        client = tostring(version) .. " " .. tostring(build),
        open = true, lines = {},
    }
    db.sessions[#db.sessions + 1] = s
    session = s
    trimSessions()
    lastRoster, lastLootMethod = nil, nil
    setRecording(true)
    record("START", reason, VERSION, FORMAT)
    snapshotAll()
    enableClientLogs()
    say("Aufzeichnung gestartet" .. (reason == "manual" and " (von Hand, endet nur mit /rrec stop)." or ". Ende automatisch nach Verlassen des Raids."))
    return true
end

function R.Stop(why)
    local s = session
    if not s then return false end
    why = why or "manual"
    record("STOP", why)
    s.open = nil
    s.ended = (why == "manual") and time() or (s.lastActive or time())
    s.endedText = date("%Y-%m-%d %H:%M:%S", s.ended)
    s.stopReason = why
    restoreClientLogs(s)
    session = nil
    outsideSince = nil
    setRecording(false)
    say(format("Aufzeichnung beendet: %d Zeilen. Gespeichert wird bei /reload oder beim Ausloggen.", #s.lines))
    return true
end

function R.Session() return session end

local function check()
    if not db then return end
    local inRaid = inRaidContext()
    if not inRaid then db.suppressed = nil end
    if session then
        if session.reason == "manual" or inRaid then
            outsideSince = nil
        else
            outsideSince = outsideSince or GetTime()
            if GetTime() - outsideSince >= GRACE then R.Stop("left") end
        end
    elseif inRaid and db.settings.auto and not db.suppressed then
        R.Start("auto")
    end
end
R.Check = check

-- ------------------------------------------------------------------
-- Laden
-- ------------------------------------------------------------------
local function init()
    RaidRecorderDB = RaidRecorderDB or {}
    db = RaidRecorderDB
    db.format = FORMAT
    db.settings = db.settings or {}
    for k, v in pairs(DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    db.sessions = db.sessions or {}
    -- Eine beim letzten Mal offene Sitzung (Reload, Ausloggen, Verbindungsabbruch) fortsetzen
    local open
    for i = #db.sessions, 1, -1 do
        local s = db.sessions[i]
        if s.open then
            if open then
                s.open = nil
                s.ended = s.lastActive or s.started
                s.endedText = date("%Y-%m-%d %H:%M:%S", s.ended)
                s.stopReason = "interrupted"
            else
                open = s
            end
        end
    end
    if open then
        local idle = time() - (open.lastActive or open.started or 0)
        if open.reason ~= "manual" and idle > RESUME_WINDOW then
            open.open = nil
            open.ended = open.lastActive or open.started
            open.endedText = date("%Y-%m-%d %H:%M:%S", open.ended)
            open.stopReason = "interrupted"
        else
            resume(open, "load")
        end
    end
end

local CONTROL = {
    ADDON_LOADED = true, PLAYER_ENTERING_WORLD = true, ZONE_CHANGED_NEW_AREA = true,
    RAID_ROSTER_UPDATE = true, PARTY_MEMBERS_CHANGED = true, PLAYER_LOGOUT = true,
}
for event in pairs(CONTROL) do frame:RegisterEvent(event) end

local function onEvent(event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then init() end
        return
    end
    if not db then return end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        check()
        if session then snapshotZone(); enableClientLogs() end
    elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
        check()
        if session then snapshotRoster(); snapshotLootMethod() end
    elseif event == "PLAYER_LOGOUT" then
        record("LOGOUT")
    elseif session then
        onRecordedEvent(event, ...)
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    local ok, err = pcall(onEvent, event, ...)
    if not ok then fail(err) end
end)

local elapsed = 0
frame:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < TICK then return end
    elapsed = 0
    local ok, err = pcall(check)
    if not ok then fail(err) end
end)

-- ------------------------------------------------------------------
-- /rrec
-- ------------------------------------------------------------------
local function describe(s, i)
    local stop = s.open and "läuft" or (s.endedText and s.endedText:sub(12, 16) or "?")
    return format("#%d %s-%s %s%s, %d Zeilen%s", i, s.startedText or "?", stop, s.player or "?",
        s.instance and (", " .. s.instance) or "", #s.lines, s.truncated and " (gekürzt)" or "")
end

local SETTING_NAMES = {
    whispers = "whispers", fluestern = "whispers", ["flüstern"] = "whispers",
    combatlog = "combatLog", kampflog = "combatLog",
    chatlog = "chatLog",
    hint = "hint", hinweis = "hint",
    auto = "auto",
}

local function parseBool(v)
    v = (v or ""):lower()
    if v == "an" or v == "on" or v == "1" or v == "ja" then return true end
    if v == "aus" or v == "off" or v == "0" or v == "nein" then return false end
    return nil
end

local function help()
    say("/rrec status | start | stop | mark <Text> | list | clear")
    say("/rrec keep <Anzahl> | auto an/aus | whispers an/aus | combatlog an/aus | chatlog an/aus | hint an/aus")
end

local function slash(text)
    if not db then return end
    local cmd, rest = (text or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "status" then
        if session then
            say(format("Aufzeichnung läuft seit %s (%s), %d Zeilen. Kampflog %s, Chatlog %s.",
                session.startedText or "?", session.reason == "manual" and "von Hand" or "automatisch",
                #session.lines, onOff(LoggingCombat and LoggingCombat()), onOff(LoggingChat and LoggingChat())))
        else
            say(format("Keine Aufzeichnung. Gespeichert: %d Raid(s). Automatisch: %s.", #db.sessions, onOff(db.settings.auto)))
        end
    elseif cmd == "start" then
        if session then say("Die Aufzeichnung läuft bereits.") else db.suppressed = nil; R.Start("manual") end
    elseif cmd == "stop" then
        if R.Stop("manual") then
            if inRaidContext() then db.suppressed = true end
        else
            say("Es läuft keine Aufzeichnung.")
        end
    elseif cmd == "mark" then
        if session then record("MARK", rest); say("Markierung gesetzt: " .. rest) else say("Es läuft keine Aufzeichnung.") end
    elseif cmd == "list" then
        if #db.sessions == 0 then say("Noch keine Aufzeichnungen.") end
        for i, s in ipairs(db.sessions) do say(describe(s, i)) end
    elseif cmd == "clear" then
        local removed, kept = 0, {}
        for _, s in ipairs(db.sessions) do
            if s == session then kept[#kept + 1] = s else removed = removed + 1 end
        end
        db.sessions = kept
        trimSessions()
        say(format("%d Aufzeichnung(en) gelöscht.", removed))
    elseif cmd == "keep" then
        local n = tonumber(rest)
        if n and n >= 1 and n <= 50 then
            db.settings.keep = math.floor(n)
            trimSessions()
            say("Es bleiben die letzten " .. db.settings.keep .. " Raids gespeichert.")
        else
            say("Bitte eine Zahl von 1 bis 50 angeben.")
        end
    elseif SETTING_NAMES[cmd] then
        local key, value = SETTING_NAMES[cmd], parseBool(rest)
        if value == nil then say(cmd .. " ist " .. onOff(db.settings[key]) .. ".") return end
        db.settings[key] = value
        say(cmd .. " " .. onOff(value) .. ".")
        if session and value and (key == "combatLog" or key == "chatLog") then enableClientLogs() end
        if session and not value and key == "combatLog" and session.combatLogByUs then LoggingCombat(false); session.combatLogByUs = nil end
        if session and not value and key == "chatLog" and session.chatLogByUs then LoggingChat(false); session.chatLogByUs = nil end
    else
        help()
    end
end
R.Slash = slash

SLASH_RAIDRECORDER1 = "/rrec"
SLASH_RAIDRECORDER2 = "/raidrecorder"
SlashCmdList.RAIDRECORDER = slash
