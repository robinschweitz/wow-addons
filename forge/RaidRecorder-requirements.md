# RaidRecorder Requirements

RaidRecorder records a whole raid, so it can be analysed afterwards and used as a test case for
RaidLedger. It has no window; `/rrec` controls it. Written from the existing code of version 1.0.0.

## Functional Requirements

### FR-RR-001 - Record a raid by itself
- **Status:** Implemented (offline)
- **Statement:** RaidRecorder MUST start a recording when the character joins a raid group or enters a raid instance, and end it 60 s after the character left both. While it records, the client's combat log and chat log MUST be on; at the end it MUST switch off only the logs it switched on itself.
- **Evidence:** `RaidRecorder/tests/recording.spec.lua`. Entering a raid instance without a raid group is not covered by a spec.

### FR-RR-002 - What is recorded
- **Status:** Implemented (offline)
- **Statement:** Each event MUST become one line `time() TAB GetTime() TAB EVENT TAB arguments`, with tabs, line breaks and backslashes in texts escaped. Recorded are rolls, system, loot and money messages, raid, party and whisper chat, addon messages, boss yells and emotes, NPC deaths with their NPC ID, combat start and end, loot windows with slots and candidates, master-loot awards, group-loot rolls, trades, the roster, the loot method, the zone and the player's own actions.
- **Evidence:** `RaidRecorder/tests/recording.spec.lua` covers rolls, loot windows, deaths, whispers, the roster and the escaping. Trades, group-loot rolls, chest names and the player's own actions have no spec yet.

### FR-RR-003 - One raid, one recording
- **Status:** Implemented (offline)
- **Statement:** `/reload`, a logout or a disconnect MUST continue the open recording. Rejoining a raid within 30 minutes after an automatic end MUST continue that recording; later a new one starts.
- **Evidence:** `RaidRecorder/tests/recording.spec.lua`

### FR-RR-004 - Commands
- **Status:** Implemented (offline)
- **Statement:** `/rrec` MUST show the state and offer `start`, `stop`, `mark <text>`, `list`, `clear`, `keep <1-50>` and on/off switches for `auto`, `whispers`, `combatlog`, `chatlog` and `hint`. After `/rrec stop` nothing starts by itself until the raid is left. `clear` MUST keep the running recording. Whispers are recorded by default.
- **Evidence:** `RaidRecorder/tests/recording.spec.lua`

## Non-Functional Requirements

### NFR-RR-001 - Passive
- **Status:** Implemented (offline)
- **Statement:** RaidRecorder MUST NOT send chat or addon messages, click anything or show received text outside its own recording.
- **Evidence:** `RaidRecorder/tests/recording.spec.lua`

### NFR-RR-002 - The saved file stays loadable
- **Status:** Implemented (offline)
- **Statement:** All recordings together MUST stay at or below 250,000 lines; when the limit is reached, the oldest recording is deleted and chat says so. One recording MUST stop at 150,000 lines.
- **Rationale:** WoW saves all recordings of an account in one file. Lua 5.1 allows 262,143 constants in it and every line is one. Measured 2027-01-01 with Lua 5.1: 262,000 lines load, 280,000 fail with `constant table overflow`, which would lose every recording. One account's real file held 173,885 lines in five recordings.
- **Evidence:** `RaidRecorder/tests/limits.spec.lua` (fails on 1.0.0)

## Open Questions

- **OQ-RR-1** RaidRecorder's own texts are German in every client, unlike RaidLedger and RaidWishlist. Should it get English texts too?
