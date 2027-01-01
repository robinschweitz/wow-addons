-- FR-RL-037: a third setting, ALL, invites anyone who whispers the word; a
-- full raid invites nobody, and only ALL answers, once a minute per sender. Its own file:
-- one with whisper_invites.spec.lua is over the emulator's instruction budget.
local INVITES = "RS2;INV;42;ICC 25 Mittwoch;25\nTank;TANK;Krieger;0\nHealer;HEAL;Priester;0\nStandby;DD;Jäger;1"

local invited, whispers = {}, {}

before_load(function()
    forge.stub("InviteUnit", function(name) table.insert(invited, name) end)
    forge.stub("ConvertToRaid", function() end)
    local send = SendChatMessage
    forge.stub("SendChatMessage", function(text, kind, ...)
        if kind == "WHISPER" then table.insert(whispers, text) end
        return send(text, kind, ...)
    end)
end)

local function whisper(text, sender)
    forge.fire("CHAT_MSG_WHISPER", text, sender)
    forge.advance(1)
end

local function setup() return forge.saved("RaidLedgerDB").setup end

local function memberNamed(name)
    for _, member in ipairs(setup().members) do
        if forge.english(member.name) == name then return member end
    end
end

local function raidOf(count)
    local names = { "Tester" }
    for i = 2, count do names[i] = "Raider" .. i end
    forge.raid(names)
end

test("FR-RL-037 the list is read and set to LIST with the bench", function()
    forge.leader(true)
    forge.frame("RaidLedgerFrame"):Show()
    forge.click("RaidLedgerRaidButton")
    forge.type("RaidLedgerInviteText", INVITES)
    forge.clickText(forge.L("READ"))
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu2")
    forge.clickText(forge.L("BENCH: NO"))
    whisper("inv", "Standby")
    expect(forge.english(invited)).toEqual({ "Standby" })
end)

test("FR-RL-037 the switch cycles OFF, LIST, ALL and is saved", function()
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: LIST")
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu3")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: ALL")
    expect(setup().whisperInvites).toBe(true)
    expect(setup().whisperOpen).toBe(true)
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu1")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: OFF")
    expect(setup().whisperInvites).toBeNil()
    expect(setup().whisperOpen).toBeNil()
    forge.click("RaidLedgerWhisperInvites")
    forge.click("RaidLedgerNameMenu3")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: ALL")
end)

test("FR-RL-037 with ALL a stranger is invited once and joins the list, without an answer", function()
    invited, whispers = {}, {}
    forge.raid({})
    whisper(" INV ", "Fremder")
    expect(forge.english(invited)).toEqual({ "Fremder" })
    whisper("inv", "Fremder")
    expect(forge.english(invited)).toEqual({ "Fremder" })
    local member = memberNamed("Fremder")
    expect(member.role).toBe("?")
    expect(member.extra).toBe(true)
    expect(forge.findText(forge.L("Fremder  ?"))).toBeTruthy()
    expect(whispers).toEqual({})
end)

test("FR-RL-037 with ALL a bench player still needs BENCH: YES", function()
    invited = {}
    forge.clickText(forge.L("BENCH: YES"))
    forge.advance(70, 0.25)                             -- Standby's earlier invite ran out
    whisper("inv", "Standby")
    expect(invited).toEqual({})
end)

test("FR-RL-037 a full raid invites nobody; ALL answers once a minute per sender", function()
    invited, whispers = {}, {}
    raidOf(40)
    whisper("inv", "Neuling")
    whisper("inv", "Neuling")
    expect(invited).toEqual({})
    expect(forge.english(whispers)).toEqual({ "The raid is full." })
    expect(memberNamed("Neuling")).toBeNil()
    forge.advance(61, 0.25)
    whisper("inv", "Neuling")
    expect(forge.english(whispers)).toEqual({ "The raid is full.", "The raid is full." })
end)

test("FR-RL-037 with LIST a full raid sends no answer", function()
    whispers = {}
    forge.slash("/ledger whisper list")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: LIST")
    whisper("inv", "Spaeter")
    whisper("inv", "Tank")
    expect(whispers).toEqual({})
    expect(invited).toEqual({})
end)

test("FR-RL-037 with ALL a raid member without rights invites and answers nobody", function()
    invited, whispers = {}, {}
    forge.slash("/ledger whisper open")
    raidOf(10)
    forge.leader(false)
    whisper("inv", "Fremder2")
    expect(invited).toEqual({})
    expect(whispers).toEqual({})
    forge.leader(true)
end)

test("FR-RL-037 /ledger whisper sets the mode and the word", function()
    forge.slash("/ledger whisper off")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: OFF")
    forge.slash("/ledger whisper open")
    expect(forge.english(forge.text("RaidLedgerWhisperInvites"))).toBe("WHISPER INVITES: ALL")
    forge.slash("/ledger whisper word Komm")
    expect(forge.english(setup().whisperWord)).toBe("Komm")
    expect(forge.english(forge.text("RaidLedgerWhisperWord"))).toBe("Komm")
    forge.slash("/ledger whisper banana")
    expect(forge.english(forge.chat())).toContain("usage: /ledger whisper off|list|open  or  /ledger whisper word <word>")
end)
