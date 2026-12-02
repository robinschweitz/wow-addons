# RaidLedger Requirements

This file holds RaidLedger's requirements that were decided after the raid of
2026-10-26. The older loot rules (rolls, tallies, tie-breaks, parking, BoE
rolls, editors) are still only in `RaidLedger/README.md` and its specs; moving
them here is open work (REQUIREMENTS.md FR-14.5).

## Functional Requirements

### FR-RL-001 - Reopening a corpse never adds its loot twice
- **Status:** Implemented (offline)
- **Source:** Raid of 2026-10-26: reopening the boss corpse put its loot into the list several times.
- **Statement:** RaidLedger MUST add each item of a corpse or chest to the loot list once, however often the loot window is opened. An item already listed, rolled or handed out from that corpse MUST NOT be added again. A second copy of the same item on the same corpse MUST still be listed (bundled tokens stay one row).
- **Cause:** Items were recognized by corpse, loot slot and item. After a hand-out the client moves the remaining items up a slot, and a corpse that is not the player's target was named after the latest creature death (a trash kill in between gave it a new name).
- **Acceptance criteria:** Given a corpse with three items, when the master looter hands out the first and opens the corpse again, then the list holds the same three items (one of them awarded) and no new rows. Given an untargeted corpse, when another creature dies and the corpse is opened again, then no item is added. Given a corpse with two copies of one item, when it is opened, then both copies are listed.
- **Evidence:** `RaidLedger/tests/raid_feedback_2026_10_26.spec.lua::FR-RL-001 a corpse reopened after a hand-out lists no item twice`, `::FR-RL-001 an untargeted corpse keeps its name when another creature dies`, `::FR-RL-001 two copies of one item on a corpse are both listed`; `RaidLedger/tests/loot_tracking.spec.lua::handouts from the default master-loot menu are recorded, and a reopened corpse lists items once`. Offline only: no plan step reopens a corpse. ASSUMPTION: the 3.3.5a client lists the remaining items from slot 1 on when a corpse is opened again (the emulator lists what the spec passes).

### FR-RL-002 - Group loot is not recorded
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-26; replaces the decision of 2026-10-19 that recorded group-loot wins without a spec.
- **Statement:** RaidLedger MUST NOT record items won with group loot (need, greed or disenchant rolls of the client). Only master-loot hand-outs and the ledger's own actions create awards.
- **Acceptance criteria:** Given group loot, when the chat says `Bob won: [item]` or `You won: [item]` and then `Bob receives loot: [item]`, then no award is added.
- **Evidence:** `RaidLedger/tests/raid_feedback_2026_10_26.spec.lua::FR-RL-002 an item won with group loot is not recorded`. Offline only.

### FR-RL-003 - No trade tracking
- **Status:** Verified Live
- **Source:** User decision, 2026-10-26 ("macht mehr Ärger als alles andere").
- **Statement:** RaidLedger MUST NOT watch trades. An item the master looter keeps for a roll winner MUST be recorded right away as the winner's award, not as "held until traded". Its chat announcement MUST name both the winner and the current holder as the person from whom the winner picks it up. An item kept without a roll stays an open item (FR-RL-004) until it is rolled; its roll winner then becomes the recipient at once.
- **Acceptance criteria:** Given a roll won by Alice, when the master looter gives the item to himself, then the award's recipient is Alice, it counts in Alice's tally, and the raid hears that it goes to Alice and is picked up from the master looter. Given a completed trade, then no award changes.
- **Evidence:** `RaidLedger/tests/fairness.spec.lua::corrections and hand-overs are announced too`; `RaidLedger/tests/raid_feedback_2026_10_26.spec.lua::FR-RL-003 an item the master looter keeps for the winner is the winner's award at once`; `RaidLedger/tests/open_items.spec.lua::a later roll on an item another raider holds goes to the winner, from the holder`; `RaidLedger/tests/bag_roll.spec.lua::the winner is the recipient of the same award at once (no trade tracking)`. The former live run `0424b57ddf78` announced `geht an Flo... - Main-Spec (Test gibt es weiter).`, which does not use the new pickup wording. Live: all 20 plans of the RaidLedger 2.7.0 release passed on 2026-10-31. `RaidLedger-kept-for-winner-acceptance.json` (run `c5dec4914796`) announced `geht an Flo... - Main-Spec (bei Test abholen).`; `RaidLedger-bag-roll-acceptance.json` (run `9a3e010a5be6`) recorded the winner as recipient at once.

### FR-RL-004 - Open items only in BEUTE
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-26.
- **Statement:** Open items (parked with a raider or kept without a roll, waiting for their roll) MUST appear only in the BEUTE tab, under OPEN ITEMS. The VERGABEN tab and its count MUST list them only once they are rolled and handed out. A winning roll on an open item MUST record its winner immediately, without a second VERGEBEN click. The website export keeps them as `parked` lines. LEEREN and `/ledger clear` MUST discard every open item completely: it leaves neither a BEUTE row nor an award/export record.
- **Acceptance criteria:** Given a parked item, then BEUTE lists it under OPEN ITEMS and VERGABEN does not list it. Given that item's roll is won, then its winner is recorded immediately, VERGABEN lists the award and BEUTE no longer does. Given open items, when LEEREN or `/ledger clear` is used, then no open item remains in BEUTE, VERGABEN or the saved ledger.
- **Evidence:** `RaidLedger/tests/open_items.spec.lua::a later roll on an item another raider holds goes to the winner, from the holder`; `::a later roll on an item the master looter holds goes to the winner at once`; `RaidLedger/tests/open_in_loot.spec.lua::a later roll lists the item once, as a roll; the award ends its OPEN row`; `RaidLedger/tests/raid_feedback_2026_10_26.spec.lua::FR-RL-004 an open item is listed in BEUTE only, until its roll is won`; `RaidLedger/tests/clear_open_items.spec.lua::FR-RL-004 LEEREN removes open items and their saved awards`. Offline only.

### FR-RL-005 - Disenchanter roll
- **Status:** Verified Live
- **Source:** User decision, 2026-10-26.
- **Statement:** An editor MUST be able to start one disenchanter roll per raid (DE ROLL in BEUTE, or `/ledger deroll`). Everyone in the group may roll `/rnd 100`; other ranges are ignored, the highest roll wins (a tie starts the usual tie-break), and the roll counts in no tally. The winner is the raid's disenchanter until NEW RAID, announced to the raid and shared with the other ledgers. An editor can start it only while no other roll runs, since `/rnd` results go to the latest roll. While a disenchanter is set, DE gives the selected item to the disenchanter, whatever name is in the box; without one, DE keeps today's behaviour (the name in the box, else the player).
- **Acceptance criteria:** Given a started disenchanter roll with rolls of 40 and 87 (1-100) and one of 300 (1-300), when it ends, then the 87 roller is the disenchanter and the raid hears it. Given a disenchanter, when the master looter presses DE on an item nobody wanted, then the item goes to the disenchanter as `disenchanted`, counts for nobody, and no roll starts. Given NEW RAID, then no disenchanter is set.
- **Evidence:** `RaidLedger/tests/raid_feedback_2026_10_26.spec.lua::FR-RL-005 the disenchanter roll takes /rnd 100 only and names the raid's disenchanter`, `::FR-RL-005 DE gives an unwanted item to the disenchanter, whatever the box holds`, `::FR-RL-005 NEW RAID forgets the disenchanter`; `RaidLedger/tests/loot_flow_deDE.spec.lua::FR-RL-005 the disenchanter roll is German and fits beside the roll buttons` (refused while another roll runs, `forge.layoutIssues` empty, sketch `RaidLedger-de-roll.svg` checked). Live plan `examples/RaidLedger-disenchanter-acceptance.json`. Sharing the disenchanter with other ledgers (`D` message) is offline untested. Live session `c59b3ef83f50` (bridge run `5d8647f6c30f`, 2026-10-26): DE ROLL, Test's 1-1000 roll was ignored, the bot's 1-100 roll made it the disenchanter (`[Loot] Flo... ist der Entzauberer dieses Raids`), and after a roll nobody took, DE gave the item to the bot (`wird entzaubert (Flo...`), state `disenchanted`, confirmed, no Lua errors. An earlier session (`b3bb366082e0`) also gave both to the bot but failed on plan checks that expected the exact name `Flo`; a run before that was disturbed by a manual click.

### FR-RL-006 - BEUTE shows the next step
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-10-26: a friend could not use the window (an item nobody wanted was stuck, the bottom buttons were unclear).
- **Statement:** BEUTE MUST offer the roll controls (ROLL, NOCHMAL WÜRFELN, free BoE roll) and hand-out controls (a name box with ALLE, a give button that names the recipient, ENTZAUBERN and GILDENBANK) without numbered step headings or text that tells the player what to do next. The status line MUST state only what happened, for example that an item is open, who won, or that nobody wanted it. The relevant action remains highlighted: ROLL before a roll, the give button after a win, ENTZAUBERN when nobody wanted the item. The give button MUST name the recipient (`VERGEBEN AN BOB`); with an empty box it is disabled and reads `VERGEBEN AN ...`. FREE BOE ROLL is shown only for bind-on-equip items.
- **Acceptance criteria:** Given an item nobody rolled on, then the state line says only that nobody wanted it, without `Weiter:` or another instruction, while ENTZAUBERN is highlighted and enabled. Given a won roll, then the state line names the winner without an instruction and the give button reads `VERGEBEN AN <winner>` and is highlighted. Given an open item, then its state line names its holder without an instruction. BEUTE shows neither `1 WÜRFELN` nor `2 VERGEBEN`. Given a German client with full data, then `forge.layoutIssues` finds nothing.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-006 BEUTE states the loot result without numbered steps or instructions` checks the German unrolled, won, open and unwanted states, absence of the two headings, highlights and empty German layout issues; `RaidLedger/tests/bag_roll.spec.lua::the winner is the recipient of the same award at once (no trade tracking)`; `RaidLedger/tests/boe_free_roll.spec.lua::only /rnd 100 counts and the highest roll wins, whatever the tallies`; `RaidLedger/tests/ui_countdown_park.spec.lua::the roll countdown in the window ticks down without new rolls`. Offline only. Live session `c18da0d451ba` (bridge run `06c45772a69a`, 2026-10-26, plan `RaidLedger-open-in-loot`) predates the simplified language; it showed the previous labelled layout. The highlight after a win or with nobody is offline only.

### FR-RL-007 - Every item in BEUTE can be handed out
- **Status:** Verified Live
- **Source:** User feedback, 2026-10-26 (screenshot: an open item with "NIEMAND" offered only ROLL AGAIN).
- **Statement:** Every item in BEUTE - corpse loot, an open item, and an open item whose later roll ended - MUST offer the same hand-outs: give to a name, ENTZAUBERN, GILDENBANK and PARKEN. For an open item they change its award (the holder hands it over); with an empty name box it stays with its holder.
- **Acceptance criteria:** Given an open item whose roll nobody took, when ENTZAUBERN is pressed, then its award becomes `disenchanted` for the disenchanter, and it leaves BEUTE. Given an open item that was not rolled, when GILDENBANK is pressed, then its award becomes `bank` and leaves BEUTE.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-007 an open item nobody rolled on is disenchanted from BEUTE` (the screenshot case), `::FR-RL-007 an open item that was not rolled goes to the guild bank from BEUTE`; `RaidLedger/tests/disenchant_bank.spec.lua::an existing award goes back to BEUTE and is disenchanted there; the export keeps the state`. Live session `9573c7100628` (bridge run `be24f145d644`, plan `RaidLedger-park-self`): an award sent back to BEUTE was selected there and given to Test with the give button (state `manual`). Disenchanting an open item nobody rolled on is offline only.

### FR-RL-008 - The disenchanter belongs to the raid
- **Status:** Verified Live
- **Source:** User feedback, 2026-10-26 ("der DE-Wurf ist doch ein allgemeiner Wurf").
- **Statement:** The disenchanter roll MUST be started from a raid bar below the loot list that shows the current disenchanter (`ENTZAUBERER: Bob` or `ENTZAUBERER: -`) and an AUSWÜRFELN button (NOCHMAL WÜRFELN once one is set), not from the selected item. It otherwise keeps FR-RL-005.
- **Acceptance criteria:** Given no item selected, when AUSWÜRFELN is pressed, then the disenchanter roll starts. Given a disenchanter, then the bar names them and ENTZAUBERN's tooltip names them.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-008 the disenchanter is rolled from the raid bar, without a selected item`; `RaidLedger/tests/loot_flow_deDE.spec.lua::FR-RL-005 the disenchanter roll is German and fits beside the roll buttons`. Live session `164041b87f5d` (bridge run `2af22f0b9458`, plan `RaidLedger-disenchanter`): the raid-bar button started the disenchanter roll, the bot won, and DE gave the item to it.

### FR-RL-009 - VERGABEN only corrects
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-10-26 ("bei Vergabe gibt's dann plötzlich wieder Parken, DE und Bank").
- **Statement:** VERGABEN MUST NOT offer PARK, DE or BANK. A selected award offers: counts as main spec / off spec / nothing, change recipient, ZURÜCK IN BEUTE (the award becomes an open item with its current holder, to be rolled or handed out again in BEUTE), and remove or restore. The internal `manual` state MUST NOT be shown in the award list, selected-award line or tooltip. The recipient and correction actions use one two-column grid: EMPFÄNGER ÄNDERN is exactly above ENTFERNEN, while the name box is above ZURÜCK IN BEUTE. Both columns grow equally when the window is made wider, with a 6 px gap and 12 px margins.
- **Acceptance criteria:** Given a recorded award, when ZURÜCK IN BEUTE is pressed, then it leaves VERGABEN and BEUTE lists it under OPEN ITEMS with its holder. VERGABEN has no PARK, DE or BANK button and does not display MANUELL. Given the recipient and action rows at the default size and after the window grows, then EMPFÄNGER ÄNDERN and ENTFERNEN have identical left and right edges, their left-column controls have identical visual edges, both columns have equal widths, the gap is 6 px, and the right margin is 12 px.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-009 VERGABEN only corrects: no park, DE or bank button` checks the action grid at the default size and after a 200 px resize: matching recipient/back-to-loot and change/remove column edges, equal lower widths, 6 px gaps and a 12 px right margin; `RaidLedger/tests/corrections_export.spec.lua::clicking an award in the list lets you change its recipient`; `RaidLedger/tests/tabs.spec.lua::VERGABEN: COUNTS AS moves an award between the tallies`. Offline only. Previous live evidence covers the action behaviour only.

### FR-RL-010 - Rolls are announced as raid warnings
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-26 ("die Rolls immer über Raidwarnung, damit die Leute es besser mitbekommen").
- **Statement:** In a raid where the player is leader or assistant, the start of every roll (item roll, free BoE roll, later roll, disenchanter roll) and every tie-break MUST be sent as a raid warning (`RAID_WARNING`). Reminders, winners and awards stay in raid chat. Without the right to send raid warnings, or in a party, the announcement goes to raid or party chat as before.
- **Acceptance criteria:** Given a raid assistant, when a roll starts, then its announcement is sent as `RAID_WARNING`. Given a plain raid member who may start rolls (editor list), then it is sent to `RAID`. Given a party, then to `PARTY`.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-010 an assistant announces roll starts and tie-breaks as raid warnings`, `::FR-RL-010 a raid member without rank announces in raid chat`. Offline only: the live fixture forms a party, not a raid.

### FR-RL-011 - The disenchanter can be chosen by hand
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-26.
- **Statement:** Besides the roll (FR-RL-005), an editor MUST be able to set the raid's disenchanter by hand: WÄHLEN in the raid bar opens the raid list, and a click on a name makes that player the disenchanter (also `/ledger de <name>`). It is announced and shared like a rolled disenchanter.
- **Acceptance criteria:** Given the raid bar, when WÄHLEN is pressed and Bob is clicked, then Bob is the disenchanter, the bar says so, the raid hears it, and DE gives items to Bob.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-011 WÄHLEN makes a raid member the disenchanter without a roll` (also `/ledger de`). Offline only.

### FR-RL-012 - SPÄTER WÜRFELN belongs in the master-loot popup
- **Status:** Verified Live
- **Source:** User decision, 2026-10-27: the compact master-loot popup owns all corpse actions; the RaidLedger main window does not need SPÄTER WÜRFELN.
- **Statement:** SPÄTER WÜRFELN MUST appear only in the master-loot assignment popup, beside WÜRFELN and ZUWEISEN. It MUST NOT appear in the RaidLedger main window. It asks who keeps the item (the raid list, titled `Wer behält es bis zum Würfeln?`) and hands it to that player straight from the corpse through master loot, so a unique item the master looter already has goes to the raider who holds it until the roll. Giving an item without a roll stays possible with ZUWEISEN in the popup and the main window's existing give control.
- **Acceptance criteria:** Given an item in the main RaidLedger window, then no SPÄTER-WÜRFELN control is visible. Given an item in the master-loot popup, then it shows WÜRFELN, ZUWEISEN and SPÄTER WÜRFELN, but no ENTZAUBERN or GILDENBANK controls. Given a raid member selected for SPÄTER WÜRFELN, then that member receives the item by master loot and becomes an open item held by them.
- **Evidence:** `RaidLedger/tests/master_loot_popup.spec.lua::FR-RL-014 master loot opens a compact assignment popup and records its actions`; `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-012 SPÄTER WÜRFELN asks who keeps the item and gives it from the corpse`; the migrated open-item specs exercise the popup path with full raid data. The former main-window live sessions `e2cfe402f74b` and `88d33ec3310a` remain historical evidence for the old interaction only. Live: all 20 plans of the RaidLedger 2.7.0 release passed on 2026-10-31. `RaidLedger-open-in-loot-acceptance.json` (run `86ece96c06d5`) started SPÄTER WÜRFELN from the popup and showed the open item.

### FR-RL-013 - A tidy window
- **Status:** Verified Live
- **Source:** User feedback, 2026-10-26 (screenshots after the raid: texts running over boxes, misaligned boxes, large gaps, cut texts).
- **Statement:** In every tab, controls in one column MUST share their left and right edges (rows of buttons and boxes end at the same x), section headings of a pane MUST start at the same x, and help texts MUST wrap instead of being cut. This holds at the default size and when the window grows. DESIGN.md readability rules apply.
- **Acceptance criteria:** Given BEUTE at 760x480 and wider, then both rows of step 2 end at the same x, and step 1's buttons start where step 2's do. Given SPIELER, then the correction help text is shown in full. Given EINSTELLUNGEN and RAID, then their section headings start at the same x. `forge.layoutIssues` finds nothing on a German client with full data.
- **Evidence:** `RaidLedger/tests/loot_steps_deDE.spec.lua::FR-RL-013 the steps share one grid, at the default size and wider` (edges compared with `forge.rect`, sketches `RaidLedger-steps-grid.svg` and `-steps-grid-wide.svg` checked). The headings of EINSTELLUNGEN and RAID start at x = 12 in the code; the sketches draw labels without a fixed width centred in an over-estimated box, which looked like misalignment. The SPIELER hint wraps in the client (two lines); sketches do not wrap. ASSUMPTION until a live screenshot of those tabs. Live: `step-open_selected.png` of session `c8feceeb768e` shows both steps starting and ending at the same x in the client.

### FR-RL-014 - A compact assignment window opens with master loot
- **Status:** Verified Live
- **Source:** User decision, 2026-10-27: assigning a corpse item needs its own small window, not the full RaidLedger window or Blizzard's right-click menu.
- **Statement:** When this player is the master looter and opens a corpse with assignable items, RaidLedger MUST show a compact, independent assignment window. It MUST leave the main RaidLedger window closed when it was closed, use the same scale as the RaidLedger window, and be movable by dragging its title area. The window lists the current corpse items, visibly selects a clicked row, and lets the master looter use WÜRFELN, direct recipient selection (**ZUWEISEN**) or **SPÄTER WÜRFELN** on that selected item. Its three actions sit immediately below the visible item rows, not above unused panel space. It shows all ten corpse items that RaidLedger tracks at once. Recipient selection groups the raid by group. A later holder receives the corpse item through `GiveMasterLoot` and is recorded as `parked`; direct Blizzard hand-outs remain recorded by the existing `GiveMasterLoot` hook. The popup MUST close when the loot window closes or has no assignable item left. The Raidliste used for recipient selection MUST stay compact and fit its popup without overlaps.
- **Acceptance criteria:** Given a closed RaidLedger main window and an opened master-loot corpse, then the compact assignment window is visible and the main window stays hidden. Given a RaidLedger scale of 80% or 150%, when the master-loot popup opens, then its frame scale is the same. Given two corpse items, when the second row is clicked, then it is visibly selected and ZUWEISEN or SPÄTER WÜRFELN acts on it. Given one corpse item, then the popup is only high enough for its title, item and actions. Given an active corpse item, then the popup lists it and exposes only the three assignment actions. Given ten corpse items, then all ten are visible and the popup has no overlaps or overflow. Given a title-area drag, then the popup moves by that amount. Given a raid member selected for SPÄTER WÜRFELN, then that member receives the item by master loot and the ledger records an open `parked` award. Given a full 25-player raid and long German names, then `forge.layoutIssues("RaidLedgerMasterLoot")` reports nothing.
- **Evidence:** `RaidLedger/tests/master_loot_popup.spec.lua::FR-RL-014 master loot opens a compact assignment popup and records its actions`; `::FR-RL-014 a corpse with many items fills the popup without empty space`; `::FR-RL-014 the compact recipient chooser fits a full raid with long German names`; `::FR-RL-014 the master-loot popup follows the ledger scale`; `::FR-RL-014 the popup removes blank rows when the client loot list shrinks`; `::FR-RL-014 clicking another corpse row selects and assigns that item`. Session `10e2868130c6` (bridge run `98752b4d4e1f`) remains evidence for the former five-action, non-movable popup. The former `GroupLootDropDown` route was rejected after sessions `2b63eca8f3c4`, `e74aa8471b14` and `4d2f503ccd3d` did not expose a dropdown line; it is removed rather than retained as a second interface. Live: all 20 plans of the RaidLedger 2.7.0 release passed on 2026-10-31. `RaidLedger-master-loot-popup-acceptance.json` (run `cb5b8f37796e`) used the three-action popup.

### FR-RL-015 - Master-loot records confirmed hand-outs only
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-10-27: attempting to give a quest-restricted Soul Shard created two ledger entries even though the client did not hand it out.
- **Statement:** RaidLedger MUST create or change a master-loot award only after the client confirms that the target received the item in its loot message. Calling `GiveMasterLoot` alone, including a server-rejected assignment, MUST leave no award, remove no source item and create no duplicate when the loot window is reopened.
- **Acceptance criteria:** Given an assignable corpse item and a valid master-loot candidate, when `GiveMasterLoot` is called but no loot receipt arrives, then the saved ledger has no new award and the item remains one selectable row. Given a receipt for the target and item, then exactly one confirmed award is recorded and the item leaves the loot list.
- **Evidence:** `RaidLedger/tests/master_loot_rejected.spec.lua::FR-RL-015 a rejected hand-out records nothing and leaves one loot row`; `RaidLedger/tests/loot_tracking.spec.lua::the award button hands the item to the roll winner and records the real recipient`; `::the server's loot message confirms the handout`. Offline only.

### FR-RL-016 - Open token bundles roll together
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-10-27.
- **Statement:** Open copies of the same token MUST appear as one `Nx <item>` row under OPEN ITEMS, even when they were handed to holders separately. Starting its roll MUST announce the `Nx <item>` bundle and decide all copies together: the highest N valid rollers each receive one copy, and with fewer valid rollers than copies the copies go round (FR-RL-059). The ledger records those winners at once; each record keeps its original holder so the winner knows who has the physical token. A bundle nobody rolled on MUST go back to OPEN ITEMS as one row with no award changed, ready for another roll.
- **Acceptance criteria:** Given five open copies of one token, then BEUTE shows exactly one `5x <item>` row. Given six valid rollers, when its roll starts, then the raid announcement names the `5x <item>` bundle. When its roll ends, then the best five each receive one token and the sixth stays without one. Given no rolls on an open bundle, when its roll ends, then the raid hears that nobody wanted it, the bundle's hand-out buttons stay disabled, its copies stay `parked` with their holders, and ROLL can start again.
- **Evidence:** `RaidLedger/tests/token_bundles.spec.lua::one roll: the best three win a token each, announced together`; `::FR-RL-016 open copies of one token roll together for the best five`, `::FR-RL-016 an open token bundle nobody rolled on goes back to OPEN ITEMS`. Offline only.

### FR-RL-017 - Boss fights use automatic master loot
- **Status:** Removed
- **Source:** User decision, 2026-11-01: replaced by the loot method button (FR-RL-019). A visible reminder and one click are better than a switch that depends on detecting the pull.
- **Statement:** Removed. RaidLedger MUST NOT change the loot method on its own.
- **Evidence:** `RaidLedger/tests/loot_method_button.spec.lua::FR-RL-017 a boss fight never changes the loot method`. Live run `62c8ab7d3742` (2026-10-27) showed that `SetLootMethod("master", "player")` does not work; the second argument is a player name.

### FR-RL-018 - SETTINGS controls automatic master loot
- **Status:** Removed
- **Source:** User decision, 2026-11-01: removed with FR-RL-017.
- **Statement:** Removed. SETTINGS has no master-loot control and `/ledger automaster` is gone.
- **Evidence:** `RaidLedger/tests/loot_method_button.spec.lua::FR-RL-018 SETTINGS and the slash command no longer offer automatic master loot`.

### FR-RL-019 - A loot method button appears when the loot method does not fit the boss fight
- **Status:** Implemented (offline; click and text verified live, appearing when needed offline only)
- **Source:** User decisions, 2026-11-01: a reminder with one click instead of an automatic switch; then shown only when needed; then based only on boss-fight detection, to try out.
- **Statement:** Inside an instance, the leader of a party or raid MUST get a small, movable on-screen button, independent of the main window, when the loot method does not fit: in a boss fight without master loot, and outside a boss fight with master loot. A boss fight starts when a `boss1`-`boss4` unit exists, or when the player is in combat and the player's target or a group member's target has classification `worldboss`. It lasts until the player leaves combat and no boss unit exists. What the player targets otherwise does not matter. The button MUST hide once the method fits, and for anyone else. Its text names the current method and the change, starts with `!` and it is red (`! BEUTE: GRUPPE > PLÜNDERMEISTER`). The method comes from the client (`GetLootMethod`): the text and the hiding change only when the client reports it (`PARTY_LOOT_METHOD_CHANGED`), never on the click alone. A click MUST switch master loot to group loot, and any other method to master loot with the player as master looter (by name, not by unit). The loot threshold is not changed.
- **Acceptance criteria:** Given a raid led by Tester on group loot inside an instance, when a boss fight starts, then the button shows `! BEUTE: GRUPPE > PLÜNDERMEISTER`; a click calls `SetLootMethod("master", "Tester")`, and it stays until the client reports the change, then hides. Given master loot, when the fight ends, then it shows `! BEUTE: PLÜNDERMEISTER > GRUPPE` and a click calls `SetLootMethod("group")`. Given a fight with a boss that a raid member targets, when the player's target changes to an add, then it is still a boss fight. Given master loot in a fight with trash only, then the button shows. Given group loot outside a boss fight, master loot in a boss fight, master loot outside an instance, or a player who leads no group, then it is hidden. Given a German client and a long name, then `forge.layoutIssues` finds nothing. Given a drag, then the button moves.
- **Evidence:** `RaidLedger/tests/loot_method_button.spec.lua`. Live plan `examples/RaidLedger-loot-method-acceptance.json`, bridge run `3ea78443b3b0` (2026-11-01, party led by Test, before the button hid itself): two clicks changed the method to group loot and back, the client confirmed both (`Plündern in "Plündern als Gruppe" geändert.`, `Plündern in "Plündermeister" geändert.`, `Test ist jetzt der Plündermeister.`), the button text followed in the screenshots, no Lua errors. This also shows that `SetLootMethod("master", <name>)` works live. The user tried the boss-fight version in the test client on 2026-11-01 and reported that it works (manual test, no run ID or recorded evidence). No automated live run covers appearing and hiding by boss fight (no fixture reaches an instance), a raid (the fixture forms a party), or dragging. ASSUMPTION: every raid boss the guild fights is classified `worldboss` or has a `boss1` unit. Known effect, accepted to try it: right after a kill the fight is over, so with master loot still on the button asks for group loot before the corpse is looted.

### FR-RL-020 - Listed players can whisper for an invite
- **Status:** Implemented (offline)
- **Source:** User decisions, 2026-11-01, after comparing Method Raid Tools; limited to the invite list. The word can be chosen.
- **Statement:** RAID MUST have a switch for whisper invites, off by default and saved, and a box for the word, default `inv`, at most 20 letters and saved; an empty box means `inv`. While the switch is on and the player may invite, a whisper of exactly that word (any case, spaces around it ignored) MUST invite its sender when the sender (taken from the event, SC-019) is on the invite list, not in the group and not already invited. Bench players count only with BENCH: YES. Any other whisper, and any sender not on the list, MUST be ignored without an answer. The invite goes through the same queue as INVITE ALL, so a party still turns into a raid.
- **Acceptance criteria:** Given the switch on and Tank on the list, when Tank whispers ` INV `, then Tank is invited once, also when Tank whispers again. Given the word `Komm`, when Healer whispers `komm`, then Healer is invited, and `inv` no longer invites. Given an emptied box, then `inv` works again. Given a stranger, a bench player without BENCH: YES, a whisper of `inv please`, the switch off, or a raid member without rights, then nobody is invited and no whisper is sent. Given a German client with a full list, then `forge.layoutIssues` finds nothing.
- **Evidence:** `RaidLedger/tests/whisper_invites.spec.lua`; `RaidLedger/tests/raid_layout.spec.lua::a full invite list fills the tab; its bottom lines up with the attendance field`. Offline only: no plan step can whisper the client.

### FR-RL-021 - The loot method button can be switched off
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-11-01.
- **Statement:** SETTINGS MUST have an on/off control for the loot method button, on when nothing is saved, saved in `RaidLedgerDB`. While it is off the button never shows. `/ledger lootbutton on|off` MUST do the same. `/ledger lootbutton show` MUST show the button to a group's leader until the next `on`, `off` or `/reload`, whatever the method, in plain colors, for an unusual fight and for live plans, which cannot reach an instance.
- **Acceptance criteria:** Given nothing saved, then SETTINGS shows it as on. Given a click, then it shows off, `RaidLedgerDB.lootButtonHidden` is true, and a boss target shows no button. Given another click, then it works again. Given `/ledger lootbutton show`, then the leader sees the button with the current method and a click still switches.
- **Evidence:** `RaidLedger/tests/loot_method_button.spec.lua`. Live: bridge run `af1ef1e6cd73` (2026-11-01): the plan's first step `/ledger lootbutton show` brought the button up outside an instance, two clicks switched to group loot and back with the client's confirmation, no Lua errors. The SETTINGS control and hiding are offline only.

### FR-RL-022 - Sync says why another raid is not merged and offers to switch
- **Status:** Implemented (offline)
- **Source:** User report 2026-11-06 (a character that was not in Monday's raid ran `/ledger sync`; nothing arrived and nothing said why) and user decision 2026-11-06: say why every time, and offer to switch.
- **Statement:** When a sync the player asked for (`/ledger sync` or SYNC AWARDS) brings awards of another raid while this ledger has awards of its own, RaidLedger MUST say so in chat every time, naming the sender, and MUST ask once per sync and raid whether to replace this ledger with that raid. YES MUST keep this ledger's raid under HISTORY (FR-RL-023), make that raid the current one and ask the group again, so its awards arrive. NO MUST change nothing. Since 2.10.0 the other raid is also kept under HISTORY, and outside a sync of the player's own the question comes once per raid (FR-RL-026: the player is always told and decides). An empty ledger keeps following the sender's raid without a question (unchanged).
- **Rationale:** Players switch characters between raid days, and a ledger that silently keeps its own raid looks broken.
- **Security:** Only group members' ledgers are asked; with an editor list, only editors' ledgers count (unchanged). The question names the sender from the event (SC-019). Replacing the ledger needs the player's click.
- **Acceptance criteria:** Given a ledger with its own awards, when the player syncs and another raid's ledger answers, then chat names that ledger and a question appears; a second sync says it again. Given YES, then this ledger's raid is kept under HISTORY, that raid is current, and the awards sent next are stored. Given NO, then the current raid stays. Given awards of another raid without a sync of the player's own, then the question appears once.
- **Evidence:** `RaidLedger/tests/shared_ledger.spec.lua::FR-RL-022 a sync explains another raid every time and offers to switch`. Offline only.

### FR-RL-023 - Finished raids are kept, not deleted
- **Status:** Implemented (offline; NEW RAID keeping the raid verified live)
- **Source:** User question 2026-11-06 ("store multiple raids so in the end we might even be able to have a history of them in the addon").
- **Statement:** NEW RAID MUST close the current raid and keep it as a saved raid instead of deleting it: its awards with their roll logs, its tally corrections, its raid key (`session`), start time, website raid ID and disenchanter. The new raid starts empty, as today. How many saved raids RaidLedger keeps MUST be a setting the player chooses, with no fixed upper limit (decided 2026-11-06, OQ-RL-1). Beyond that number it drops the oldest. Each raid keeps the current award cap of 250. A ledger saved before this feature MUST keep its awards as the current raid.
- **Rationale:** Raids span several days, and raid leads want to look back at earlier raids without an export.
- **Security:** Saved raids are local data. Their size stays bounded by the raid and award caps (SC-019).
- **Acceptance criteria:** Given a current raid with awards, when the player confirms NEW RAID, then the ledger is empty and the old raid is listed as a saved raid with all its awards. Given a ledger saved by RaidLedger 2.9.0, when the new version loads it, then its awards are the current raid. Given more saved raids than the limit, then the oldest one is dropped.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-023 NEW RAID keeps the finished raid with all its awards`, `::FR-RL-023 the player chooses how many raids to keep`; `tests/migration.spec.lua::old awards get IDs oldest first and appear in the export` (a 2.9.0 ledger). The default of 20 kept raids is an `ASSUMPTION` until NFR-RL-001's live check. Live: plan `RaidLedger-history-acceptance.json`, session `39e6f3124f56` (bridge run `0f451cf0f6ce`, screenshots `step-history_tab`, `step-history_awards`) and again in the 2.10.0 release (run `8679e12f91be`), 2026-11-07.

### FR-RL-024 - A list of past raids
- **Status:** Verified Live
- **Source:** User question 2026-11-06.
- **Statement:** RaidLedger MUST show the saved raids newest first, each with its date and start time, who recorded it, its website raid ID when set, and its number of awards. Selecting one MUST show its awards, roll logs and tallies, and its RS2 export, the same way as for the current raid. The list MUST be on its own new tab (decided 2026-11-06, OQ-RL-2). A saved raid can be reopened (FR-RL-025), corrected by editors (FR-RL-027) and deleted (FR-RL-028).
- **Acceptance criteria:** Given three saved raids, when the player opens the list, then they appear newest first with date, recorder and award count. Given a selected raid, then its awards, roll logs and tallies are shown and its export matches the export that raid produced before it was closed. Given a German client and 25 raiders with long names, then `forge.layoutIssues` finds nothing.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-024 the VERLAUF tab lists the saved raids newest first`, `::FR-RL-024 a selected raid shows its tallies and its export`; `tests/history_layout.spec.lua::VERLAUF fits 30 saved raids with 25 raiders each` (deDE, sketches `history-list`, `history-raid`, `history-awards`). Awards and roll logs show in VERGABEN, whose heading names the raid. Live: plan `RaidLedger-history-acceptance.json`, session `39e6f3124f56` (bridge run `0f451cf0f6ce`, screenshots `step-history_tab`, `step-history_awards`) and again in the 2.10.0 release (run `8679e12f91be`), 2026-11-07.

### FR-RL-025 - Reopen a past raid
- **Status:** Implemented (offline)
- **Source:** User report 2026-11-06 (a raid that continues on another day); wanted, decided 2026-11-06 (OQ-RL-3).
- **Statement:** The player MUST be able to make a saved raid the current raid again, after a confirmation. The current raid is then kept as a saved raid. Rolls, tallies and new awards then belong to the reopened raid, and the group's ledgers and wishlists follow it like any shared raid.
- **Acceptance criteria:** Given a saved raid from Monday and a current raid from today, when the player reopens Monday's raid and confirms, then Monday's raid is current, today's is saved, and the next award joins Monday's raid with the next free award number.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-025 a saved raid is reopened after a confirmation`. Group ledgers follow on their next message as for any shared raid; RaidWishlist only follows newer raids by itself, so the ledger sends `R;session;origin` and the wishlist asks (FR-RW-010). Offline only.

### FR-RL-026 - A sync from another raid is kept as a saved raid
- **Status:** Implemented (offline)
- **Source:** User decisions 2026-11-06 (FR-RL-022) and the raid-history question.
- **Statement:** When a sync brings awards of another raid, RaidLedger MUST store them as a saved raid of that raid's recorder, instead of only offering to replace the current raid (FR-RL-022). The current raid stays as it is. RaidLedger MUST tell the player that it stored that raid and from whom, and offer to make it the current raid; nothing switches without the player's yes (decided 2026-11-06, OQ-RL-4: the player is always told and decides). A sync MUST keep sharing only the current raid, so the traffic stays the same as today.
- **Security:** Only group members' ledgers are stored, and with an editor list only editors' (unchanged). Per sync at most one raid per sender is stored, within the raid and award caps (SC-019).
- **Acceptance criteria:** Given a ledger with today's raid, when the player syncs and Admin's ledger answers with Monday's raid, then Monday's raid appears in the saved raids with Admin as recorder and all its awards, and today's raid is unchanged. Given the same sync again, then Monday's raid is updated, not stored twice.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-026 a sync from another raid is stored beside ours and offered`; `tests/shared_ledger.spec.lua::FR-RL-022 a sync explains another raid every time and offers to switch`. Each sender may store one other raid per login, so a ledger cannot push saved raids out with made-up raids. Offline only.

### FR-RL-027 - Tallies belong to their raid
- **Status:** Implemented (offline)
- **Source:** Follows from FR-RL-023.
- **Statement:** Roll rankings and the SPIELER tally MUST count only the current raid's awards and corrections, as today. A saved raid's tallies MUST be computed from its own awards and corrections. Editors MAY correct awards of a saved raid (decided 2026-11-06, OQ-RL-5). The correction MUST be shared with the group like a correction in the current raid, and every ledger that holds that raid applies it; ledgers without it ignore it. The editor-list rule is the same as for the current raid (SC-019).
- **Acceptance criteria:** Given Bob won an item in a saved raid, when a roll starts in the current raid, then Bob's tally is 0. Given the saved raid is selected in the list, then Bob shows 1 item there.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-027 a saved raid's awards no longer count in the current raid's rolls`, `::FR-RL-027 an editor corrects a saved raid and the group gets it`, `::FR-RL-027 a correction of a raid we do not hold is ignored`. A correction of a saved raid is an `A` line with that raid's key and a 20th field `1`. Offline only.

### FR-RL-028 - Delete a saved raid
- **Status:** Implemented (offline)
- **Source:** User decision 2026-11-06 (OQ-RL-6).
- **Statement:** The player MUST be able to delete a saved raid by hand, after a confirmation that names the raid. The current raid cannot be deleted this way (NEW RAID closes it). A deletion MUST remove the raid only from the player's own ledger; nothing is sent to the group, and other players keep their copy (decided 2026-11-06, OQ-RL-7). A later sync MAY bring that raid back as a stored raid, which the player is told about (FR-RL-026).
- **Acceptance criteria:** Given three saved raids, when the player deletes the middle one and confirms, then two remain and the current raid is unchanged. Given the player cancels, then all three remain. Given a deletion, then no addon message is sent.
- **Evidence:** `RaidLedger/tests/raid_history.spec.lua::FR-RL-028 deleting a saved raid asks, removes it only here and sends nothing`. Offline only.

### FR-RL-029 - A sync passes on the loot of ledgers that are not there
- **Status:** Implemented (offline)
- **Source:** User report 2026-11-07 (Kleinbutoho's `/ledger sync` brought only one parked item: Kühlesauge had recorded all 37 Monday awards and was not online, and Kleinermagus's ledger answered only with its own awards). Saved data read once with the user's permission.
- **Statement:** A ledger that answers a sync MUST send, besides its own awards and the asker's, every award of the current raid whose recording ledger (its origin) is not in the group. Awards of ledgers that are in the group are still sent only by those ledgers, so the traffic stays the same when everyone is there.
- **Security:** Unchanged: receivers accept them only from group members, and with an editor list only from editors (SC-019).
- **Acceptance criteria:** Given a ledger holding Kühlesauge's awards while Kühlesauge is not in the group, when Kleinbutoho asks, then those awards are sent. Given Kühlesauge is in the group, then they are not sent by this ledger.
- **Evidence:** `RaidLedger/tests/share_raid.spec.lua::FR-RL-029 a sync answer passes on the awards of a ledger that is not in the group`, `::FR-RL-029 with Kühlesauge in the group, Kühlesauge's ledger answers for its awards`. The user reported it working in the game on 2026-11-07 (Monday's raid shared from Kleinermagus to Kleinbutoho); no Forge live run yet.

### FR-RL-030 - Share a finished raid with the group
- **Status:** Implemented (offline)
- **Source:** User decision 2026-11-07 ("Yes, build both"): Monday's raid was already under HISTORY, which a sync does not send.
- **Statement:** The HISTORY tab MUST have a SHARE button that sends the selected saved raid's awards and roll logs to the group, marked as a finished raid (`A` line field 20 = `2`). A receiving ledger MUST store them: in its current raid when that is the same raid, in its saved raid of that raid, or as a new saved raid in date order. It MUST say once per raid who shared which raid and where it is kept, and MUST NOT switch raids or ask to. Each sender may add at most 5 such raids per login. Without a group, SHARE says so and sends nothing.
- **Security:** Same acceptance rules as any award (group members, editor list; SC-019). The per-sender limit keeps a ledger from pushing saved raids out.
- **Acceptance criteria:** Given a saved raid with 3 awards, when the player presses SHARE in a group, then 3 awards with their logs are sent with the mark. Given a ledger with its own current raid receives them, then the raid appears under HISTORY with all awards, the current raid is unchanged, chat says who shared it, and no question appears. Given a ledger whose current raid is that raid, then the awards join it. Given no group, then nothing is sent.
- **Evidence:** `RaidLedger/tests/share_raid.spec.lua::FR-RL-030 SHARE without a group sends nothing and says so`, `::FR-RL-030 SHARE sends the saved raid's awards and logs, marked as finished`, `::FR-RL-030 a shared raid is kept under VERLAUF in date order, told once, never offered`, `::FR-RL-030 a shared raid that is our current raid joins it`, `::FR-RL-030 one sender adds at most 5 shared raids per login`; sketch `history-share`. The user reported it working in the game on 2026-11-07 (Monday's raid shared from Kleinermagus to Kleinbutoho); no Forge live run yet.

### FR-RL-031 - Leftover open tokens show their roll and can be handed out
- **Status:** Implemented (offline)
- **Source:** Raid feedback, 2026-11-17: three Weiheabzeichen taken from the corpse were rolled later as `3x`, only two players rolled, and the master looter could not give the third to the first-placed roller ("bereits einmal verrollt anzeigen", "auch Zuweisung ohne Roll erlauben").
- **Statement:** An open item (FR-RL-016 bundle or single) whose roll ended with copies nobody won (since FR-RL-059: nobody rolled at all) MUST stay under OPEN ITEMS and MUST say that it was already rolled and nobody wanted it: the row status reads `NIEMAND` and the state line `Schon gewürfelt: wollte niemand.`, until it is rolled again or handed out. Every open token row, also a bundle and a single leftover copy, MUST offer the same hand-outs as any open item (FR-RL-007): the give button, ENTZAUBERN and GILDENBANK, each handing out one copy without a roll. The recipient MAY be a player who already won a copy of it.
- **Cause:** Open tokens always formed a bundle row, even with one copy, and a bundle row disabled every hand-out. The leftover record kept no mark of the roll.
- **Acceptance criteria:** Given three open tokens rolled as `3x` with no rollers, then the `3x` row stays in BEUTE, reads `NIEMAND`, its state line says it was already rolled and nobody wanted it, and the roll button reads NOCHMAL WÜRFELN. When the master looter types a name and presses the give button twice, then that player holds two copies and one copy stays open. Given an open bundle of two copies, when one is given to a name, then one copy stays open. (Until FR-RL-059 the scenario was three tokens and two rollers, which now hand out every copy.)
- **Evidence:** `RaidLedger/tests/open_token_leftover.spec.lua::FR-RL-031 the leftover copy stays in BEUTE and says nobody wanted it`, `::FR-RL-031 the leftover copy goes to a player who already won one, without a roll`, `::FR-RL-031 a copy of an open bundle is handed out without a roll`. Offline only.

### FR-RL-032 - A shared trade log
- **Status:** Verified Live
- **Source:** Raid feedback, 2026-11-17 ("vielleicht noch nen Log wer was an wen gehandelt hat. auch geteilt, so dass ich sehen kann, was mein Mate, der auch das Addon hat, getradet hat"). User decision 2026-11-24: a log only.
- **Statement:** RaidLedger MUST write down each completed trade of raid loot (who gave which item to whom, and when). The log MUST NOT create, change or confirm any award, tally or open item: FR-RL-003 stays (no trade tracking for awards). Each RaidLedger in the raid MUST share its own trades with every raid member who runs RaidLedger, not only with editors (decided 2026-11-24, OQ-RL-8). A shared entry names the player who sent it, taken from the addon message's sender, never from its payload (SC-019); since the log changes nothing, any raid member MAY send one. Malformed entries MUST be dropped. The client shows a ledger only its own side of a trade, so each ledger logs the items it gives; the items a player receives are logged by the giver's RaidLedger, if the giver runs one. The trades are listed on a new HANDEL tab, newest first, and stay with their raid when NEW RAID keeps it. Shared as `X;session;receiver;itemID;at`, only for the current raid. Only trades of raid loot count: an item that is in the current raid's ledger (an award, an open or a parked item). Other items, gold and trades outside the raid MUST NOT be logged or shared (decided 2026-11-24, OQ-RL-9).
- **Acceptance criteria:** Given an award of item X to Alice held by Bob, when Bob trades X to Alice, then Bob's log lists `Bob -> Alice: X` with the time, Carol's RaidLedger lists the same entry sent by Bob, and no award, tally or open item changes. Given a trade of a potion or of gold, then no entry is logged or sent. Given an addon message whose payload names another sender, or that is malformed, then no entry is added.
- **Evidence:** `RaidLedger/tests/trades.spec.lua::FR-RL-032 a trade of raid loot is logged and shared, and no award changes`, `::FR-RL-032 potions, cancelled trades and trades outside the raid are not logged`, `::FR-RL-032 a mate's shared trade is listed under its sender`, `::FR-RL-032 malformed or foreign trade messages are dropped`, `::FR-RL-032 a new raid starts an empty trade log and keeps the old one with its raid`; layout: `RaidLedger/tests/busy_raid_layout.spec.lua::FR-RL-032 the HANDEL tab fits a full raid's trades with long German names` (sketch `RaidLedger-busy-trades.svg`). Offline only; trade detection follows the trade tracking that was verified live before 2.7.0 (live run `1445c70cd623`), but this log is not verified live.
  Live evidence (live: session `5d344d8b877e`, bridge run `b3b42c4b933f`, 2026-11-24, plan `examples/RaidLedger-raid-feedback-2026-11-17-acceptance.json`): Test traded the crest to the fixture bot; `RaidLedgerDB.trades.1` named Test and item 20513, and the first HANDEL row read `Test -> Floleadmwtee [Abyssisches Wappen]`. Sharing with a mate's RaidLedger is offline only (the bot runs no addon).

### FR-RL-033 - Add raid loot by hand
- **Status:** Implemented (offline; the dialog opening verified live)
- **Source:** Raid feedback, 2026-11-17 ("manuelles Hinzufügen von Items sollte möglich sein - gerade bei Tokens sehr wichtig"). User answer 2026-11-24: the items reach a player without a master-loot window, so RaidLedger never saw them.
- **Statement:** The master looter or an editor MUST be able to add an item that RaidLedger did not see on a corpse as an open item held by a named raid member, so it can be rolled or handed out like any open item (FR-RL-004, FR-RL-007, FR-RL-016). BEUTE MUST offer this through a `+` button beside LEEREN that opens a small ITEM HINZUFÜGEN dialog: the player shift-clicks the item into its item box (from the bags or a chat link), enters the holder's name (empty: themselves) and presses HINZUFÜGEN (decided 2026-11-24, OQ-RL-10). Only a real item link is accepted. Each press adds one copy, so several copies of one token form one `Nx` bundle (FR-RL-016). The new open item MUST be shared like any award, and other ledgers accept it only from senders they trust, like any award (their editor list, SC-019); with an editor list, a player who is not on it cannot add items.
- **Acceptance criteria:** Given the link of a token and the name Bob, when the master looter presses HINZUFÜGEN, then BEUTE lists the token under OPEN ITEMS held by Bob. When it is added twice more, then BEUTE shows one `3x` row that rolls like FR-RL-016. Given no link or a name not in the raid, then nothing is added and the state line says why. Given text that only looks like a link, then nothing is added. Given a player who is not on the editor list, when they press HINZUFÜGEN, then nothing is added and they are told why.
- **Evidence:** `RaidLedger/tests/add_item.spec.lua::FR-RL-033 a shift-clicked token is added as an open item held by the named raider`, `::FR-RL-033 the added bundle rolls like any open token bundle`, `::FR-RL-033 without a link or with a name outside the raid nothing is added`, `::FR-RL-033 an empty name keeps the item with yourself, and the open item is shared`, `::FR-RL-033 a raider who is not an editor cannot add items`; layout: `RaidLedger/tests/busy_raid_layout.spec.lua::FR-RL-033 the add-item dialog fits over a busy BEUTE tab in German` (sketch `RaidLedger-busy-add-item.svg`). Offline only; the shift-click into the box is not verified live.
  Live evidence (live: session `5d344d8b877e`, bridge run `b3b42c4b933f`, 2026-11-24, plan `examples/RaidLedger-raid-feedback-2026-11-17-acceptance.json`): the `+` button opened the ITEM HINZUFÜGEN dialog (screenshot `step-trades_and_add_item.png`). The shift-click into its item box and HINZUFÜGEN are not verified live (a plan cannot shift-click a link).

### FR-RL-034 - A late roll can be allowed
- **Status:** Verified Live
- **Source:** Raid feedback, 2026-11-17 ("wenn jemand mal zu spät gerollt hat und wir das erlauben, muss man auch bei Enhance die Punkte mitangeben können"). User decision 2026-11-24: allow it in the roll log (OQ-RL-11).
- **Statement:** A `/rnd` that arrives after a roll ended MUST be kept in that roll's log with the note `zu spät` instead of being dropped. It does not count. Late rolls are kept for the most recently ended roll until the next roll starts; free BoE, disenchanter and token-bundle rolls take none. A late roll counts in the first round, so after a tie-break it does not change the winner. The master looter or an editor MUST be able to right-click such a roll and choose ZULASSEN (or `/ledger count <name> allow`); the roll then counts like an in-time roll and MAY be changed with MAIN SPEC, OFF SPEC or ENHANCED ... (points 0-50), like any other roll. The winner MUST then be decided again and announced; for an award already handed out this works like a correction in VERGABEN (announced with "(corrected)", the tally moves). A late re-roll of a player who already rolled stays a `re-roll`.
- **Acceptance criteria:** Given a roll that ended with Alice 80, when Bob rolls 90 (1-100) afterwards, then the roll log shows Bob 90 `zu spät` and Alice still wins. When ZULASSEN is chosen on Bob's roll, then Bob wins and the raid hears it. Given Alice 100 and Bob's late roll of 110 (21-120), when it is allowed, then Bob wins with 110 (main spec 21-120); when it is then set to ENHANCED with 5 points, it counts 95 and Alice wins again. When the next roll starts, then a later `/rnd` is not added to the old roll's log.
- **Evidence:** `RaidLedger/tests/late_roll.spec.lua::FR-RL-034 a roll after the end is logged as too late and does not count`, `::FR-RL-034 right-click ALLOW counts the late roll and the winner is decided again`, `::FR-RL-034 an allowed late enhanced roll takes its points`, `::FR-RL-034 a new roll ends the time for late rolls on the old one`, `::FR-RL-034 a late roll on an award already handed out is allowed in VERGABEN` (sketch `RaidLedger-late-roll-menu.svg`). Offline only.
  Live evidence (live: session `5d344d8b877e`, bridge run `b3b42c4b933f`, 2026-11-24, plan `examples/RaidLedger-raid-feedback-2026-11-17-acceptance.json`): Test's `/rnd 21-120` after the roll was logged as too late (status line "Test hat zu spät gewürfelt (97)"); `/ledger count Test allow` announced "der späte Wurf von Test zählt (97)" and `/ledger count Test enh 5` "zählt als Main-Spec 6-105 (82)". The right-click menu was not clicked live.

### FR-RL-035 - Enhanced rolls are checked against the players' EP
- **Status:** Not implemented
- **Source:** Raid feedback, 2026-11-17 ("vielleicht auch noch Weg, um zu sehen, ob die Punkte, die die Leute nutzen, auch stimmen"). User decision 2026-11-24: check in the addon (OQ-RL-12).
- **Statement:** The raid lead MUST be able to paste the players' EP balances from the guild website into RaidLedger before the raid, like the invite list. During the raid RaidLedger MUST subtract the X of each enhanced main-spec award from that player's balance. When an enhanced roll uses more points than the player has left, the roll log MUST mark it (for example `20 EP, hat 10`) and offer the correction with ENHANCED ... set to the points the player has. RaidLedger MUST NOT change the roll on its own (the player is told and decides). Without an imported list nothing is marked, as today. The paste is untrusted input: malformed lines MUST be dropped, values bounded (SC-019).
- **Format:** `UNKNOWN`. The website has no EP export yet; it needs a change in raid-website, which is outside this repository.
- **Acceptance criteria:** Given imported balances Bob 10 and Alice 50, when Bob rolls 110 (21-120), then his roll is marked as using 20 EP with 10 left and the correction to 10 points is offered; Alice's 21-120 roll is not marked. Given Alice won an enhanced award with 20 EP, then her next roll with 31-130 is marked (30 left). Given no imported list, then no roll is marked. Given a malformed import line, then it is dropped and the others are kept.
- **Evidence:** None yet.

### FR-RL-036 - The win announcement says when the item count decided
- **Status:** Implemented (offline)
- **Source:** Raid feedback, 2026-11-17 ("bei grünem Item, was aus der Tasche verrollt wurde, wurde bei selbem Roll kein Stechen angesagt"). User answer 2026-11-24: one of the two players already had an item that raid, so the fewer-items rule decided and no tie-break was due; the announcement did not say so.
- **Statement:** When a roll of the same spec with the same or a higher value than the winner's loses only because that player has more items this raid, the win announcement MUST name the best such player and roll and say that they have more items this raid. A real tie (same spec, same item count, same roll) still starts a tie-break.
- **Acceptance criteria:** Given Bob already won an item this raid, when Alice and Bob both roll 57 main spec on a bag item, then no tie-break starts, Alice wins, and the raid hears that Bob (57) has more items this raid. Given neither has an item, when both roll 57, then a tie-break starts.
- **Evidence:** `RaidLedger/tests/bag_roll_tie.spec.lua::a tie on a green item rolled from the bags starts a tie-break`, `::FR-RL-036 the same roll lost on the item count is named in the announcement`. Offline only.

> **Numbering note (2026-11-30):** FR-RL-037 to FR-RL-041 and OQ-RL-13/14 were first written as FR-RL-031 to FR-RL-035 and OQ-RL-8/9. They were renumbered when the unmerged branch `raidledger-feedback-2026-11-17` (which already used those IDs) was brought into this working copy without git. The offline results below (354/354) were measured before that. On the combined code `forge spec examples/RaidLedger` passed 376/376 on 2026-11-30 (user's machine), after two spec updates: `tests/token_bundles.spec.lua::FR-RL-016 an open token bundle nobody rolled on goes back to OPEN ITEMS` now expects the hand-outs FR-RL-031 allows (DE gives one copy, the other stays open) instead of the locked buttons of the 2.10.1 fix, and `tests/access.spec.lua` expects the version 2.11.0.

### FR-RL-037 - Whisper invites can be open to everyone
- **Status:** Implemented (offline)
- **Source:** User decisions, 2026-11-30: take over AutoInvite's open whisper invite into RaidLedger, so AutoInvite can be switched off; a player who asks while the raid is full gets an answer.
- **Statement:** The whisper invite switch of FR-RL-020 MUST have three settings, cycled by one click (OFF, LIST, ALL, OFF): off (nothing saved, the default), list (`setup.whisperInvites = true`, as FR-RL-020 already saves it) and everyone (`whisperInvites` and `setup.whisperOpen` true). The labels are `WHISPER INVITES: OFF`, `WHISPER INVITES: LIST`, `WHISPER INVITES: ALL` (deDE `FLÜSTER-EINLADUNG: AUS`, `FLÜSTER-EINLADUNG: LISTE`, `FLÜSTER-EINLADUNG: ALLE`). A ledger of RaidLedger 2.10 or older with the switch on therefore shows LIST without any migration. With `"list"` RaidLedger MUST behave exactly as FR-RL-020. With `"open"`, a whisper of the word MUST also invite a sender (taken from the event, SC-019) who is not on the invite list, when the player may invite and the sender is not in the group, not already invited and not already queued. Such a player MUST be added to the RAID tab's member list, marked as not from the website list (role `?`, shown in grey), and goes through the same invite queue as INVITE ALL. A listed bench player still needs BENCH: YES, also with `"open"`. When the raid already has 40 members, nobody MUST be invited; with `"open"` the sender MUST get one whisper `The raid is full.` (deDE `Der Raid ist leider voll.`), at most once per sender per 60 seconds. With `"list"` every whisper stays without an answer (FR-RL-020). `/ledger whisper off|list|open` MUST set the mode, `/ledger whisper word <word>` the word; anything else prints the usage. Players invited this way are recorded for attendance like everyone else; the `RS2;ROSTER` format does not change.
- **Security:** The sender comes from `CHAT_MSG_WHISPER` only (SC-019). The full-raid answer is limited per sender so a stranger cannot make the ledger whisper in a loop.
- **Acceptance criteria:** Given nothing saved, then the switch shows `WHISPER INVITES: OFF`; clicks show LIST, ALL and OFF again, and `whisperInvites`/`whisperOpen` are true/nil, true/true and nil/nil. FR-RL-020's checks pass, with the label LIST where they expected ON. Given ALL, when the stranger Fremder whispers ` INV `, then Fremder is invited once, also when he whispers again, he appears in the member list with role `?`, and no whisper is sent. Given ALL and a bench player without BENCH: YES, then the bench player is not invited. Given ALL and 40 raid members, when Fremder whispers `inv` twice within 60 seconds, then nobody is invited and exactly one `The raid is full.` whisper goes to Fremder. Given LIST and 40 raid members, then no whisper is sent. Given a raid member without rights, then nobody is invited and nothing is whispered. Given a German client with a full list, then `forge.layoutIssues` finds nothing.
- **Evidence:** Code: `RaidLedger/Raid.lua` (`onWhisper`, `setWhisperMode`, `/ledger whisper`). Specs: `forge spec examples/RaidLedger` 333/333 passed on 2026-11-30 (user's machine), among them `RaidLedger/tests/whisper_invites.spec.lua` (seven `FR-RL-037` tests after FR-RL-020's; FR-RL-020's label check now expects LIST), `RaidLedger/tests/raid_layout.spec.lua::FR-RL-037 the German whisper switch fits with LISTE and ALLE`. Offline only: no plan step can whisper the client.

### FR-RL-038 - Item rules hand an item to a fixed player
- **Status:** Implemented (offline)
- **Source:** User decisions, 2026-11-30: take over AutoInvite's automatic hand-out of the Shadowfrost Shard (item 50274) into RaidLedger; such hand-outs count for nobody. No rule that sends all epic items to a collector (OQ-RL-13). Planning 2026-11-30: the rules get a small window of their own, opened from an ITEM RULES button in SETTINGS, because the SETTINGS panel has no room for a list.
- **Statement:** SETTINGS MUST have an ITEM RULES button (deDE `BEUTEREGELN`) that opens a small window beside the ledger. In it an editor sets rules of the form item -> player: the item by shift-clicking its link into the item box or by its ID, the player by name or `+ TARGET`; ADD saves it, one rule per item, a new one replaces it. Each rule is listed (`<item link> -> <name>`) with a button that removes it. The window has an on/off control (`RULES: ON|OFF`, off by default) and an announce control (`ANNOUNCE: ON|OFF`, on by default). Rules and both controls are saved in `RaidLedgerDB.rules`; they are not shared with other ledgers and do not end with NEW RAID. While rules are on, and the player is the master looter and may edit (Access.lua), opening a corpse MUST hand every item that has a rule to its player with `GiveMasterLoot`, through the same hook as any hand-out, so the award is recorded only once the server's loot message confirms it (FR-RL-015). Such an award MUST be state `given` without a spec, also when the player is the master looter himself (it is then no open item), and is marked `rule = true`; it counts in no tally and is exported as `given` with spec `-`; the `RS2;LOOT` format does not change. A rule MUST NOT touch an item that is being rolled, has a winner, was set aside for a later roll, park, DE or bank, or is already being handed out. When the rule's player is not a master-loot candidate, the item MUST stay in BEUTE and chat says why, once per item. While rules are on, an item in BEUTE that a rule has not handed out yet MUST show `RULE -> <name>` (deDE `REGEL -> <Name>`) in its status column. With announce on, the award is announced as any other; with it off, only the player's own chat says it. `/ledger rule add <link or ID> <name>`, `/ledger rule del <ID>`, `/ledger rule on|off`, `/ledger rule announce on|off` and `/ledger rules` MUST do the same as the window.
- **Security:** Only the master looter's own ledger acts on rules, and only for an editor. Rules never come from addon messages or chat. Test mode (FR-RL-041) never hands out by rule.
- **Acceptance criteria:** Given rules off, a rule 50274 -> Tank and a corpse with a Shadowfrost Shard, then nothing is handed out and no `RULE ->` shows. Given rules on, when the master looter opens a corpse with a shard and a crest, then `GiveMasterLoot` is called once, for the shard's slot and Tank; after the loot message one award exists: recipient Tank, state `given`, no spec, confirmed, `rule`; the crest stays in BEUTE. Then the export line contains `;50274;Tank;given;-;-;-;-` and `/ledger tally` counts no items. Given Tank is not a candidate, then nothing is handed out, the shard shows `RULE -> Tank` and chat names Tank. Given a roll running on the shard, when the corpse is opened again, then the rule does not act. Given a player who is not an editor, then no rule acts. Given a rule for the master looter himself, then his award is `given` and no OPEN ITEMS show. Given the window, when item 20513 and Heiler are added, then row 1 shows `<link> -> Heiler`; its remove button deletes it; the controls switch rules off and announcing off. Given a German client with six rules and long names, then `forge.layoutIssues` finds nothing in the window and in SETTINGS.
- **Evidence:** Code: `RaidLedger/Rules.lua`; in `RaidLedger.lua` `ns.ruleHooks`, the rule exception in `recordAward` (`rule`), the quiet announcement in `announceAward` and the call in `LOOT_OPENED`; `RULE -> name` in `LootTab.lua`; the ITEM RULES button in `Access.lua`. Specs: `RaidLedger/tests/item_rules.spec.lua`, `RaidLedger/tests/rules_deDE.spec.lua`; `forge spec examples/RaidLedger` 354/354 passed on 2026-11-30 (user's machine). Not covered offline: a master looter who is not the party's (`GetLootMethod` returns another looter), and shift-click into the item box (`ChatEdit_InsertLink`, not emulated). ASSUMPTION: the Shadowfrost Shard is of epic quality and so reaches master loot at the guild's loot threshold (OQ-RL-14); to be checked live. Live (window only): session `3821fdb84f18`, 2026-12-02, `examples/RaidLedger-item-rules-acceptance.json` passed 8/8 on the German client: rule `[Ruhestein] -> Heiler` added through the window, `REGELN: AN`, `ANSAGEN: AUS`, saved in `RaidLedgerDB.rules`. The plan uses the Hearthstone (6948), because a rule on the Abyssal Crest (20513, an earlier run `f2449040ea0b`) would hand the master_loot fixture's item away in other plans. The hand-out by rule at a corpse is not run live. Frames are registered with the test bridge (`tests/bridge_frames.spec.lua`).

### FR-RL-039 - Counted items per raid (Shadowfrost Shards)
- **Status:** Implemented (offline)
- **Source:** User question, 2026-11-30: "can you track the number of shards per raid?"
- **Statement:** RaidLedger MUST count, per raid, the awards of the counted items: item 50274 (Shadowfrost Shard) and every item that has a rule (FR-RL-038). Every award of such an item counts, whether a rule, a roll or a manual hand-out gave it; removed awards (state `deleted`) do not. While the current raid has such awards, the SPIELER list heading MUST read `TALLY THIS RAID  |  <n>x <item link>` (several items separated by commas); a saved raid selected in VERLAUF MUST show the same after its `TALLY OF THIS RAID (<n>)` heading. `/ledger counted` MUST print, for the raid shown in VERGABEN, one line per counted item with its total and the recipients, most first (`<link>: 2 (Tank 1, Tester 1)`). The count is computed from the awards, so it follows corrections, re-assignments, synced and shared awards with no extra saved data and no new addon message. It never changes a tally or the export.
- **Acceptance criteria:** Given shard awards to Tank and Tester in this raid, then SPIELER shows `TALLY THIS RAID  |  2x <shard>` and `/ledger counted` prints `<shard>: 2 (Tank 1, Tester 1)`. Given Tank's award removed, then it shows `1x`. Given NEW RAID, then the new raid's heading is plain `TALLY THIS RAID`, and the saved raid selected in VERLAUF shows `1x <shard>`. Given no counted item awarded, then no suffix shows.
- **Evidence:** Code: `rules.count`, `rules.countedSuffix`, `rules.countedLines` in `RaidLedger/Rules.lua`; the headings in `TallyTab.lua` and `HistoryTab.lua`. Specs: `RaidLedger/tests/item_rules.spec.lua` (`FR-RL-039` tests); 354/354 passed on 2026-11-30 (user's machine). Offline only.

### FR-RL-040 - Boss names for corpses and awards
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-11-30: take over AutoInvite's loot list per boss. RaidLedger already keeps each corpse's NPC ID (`npc`) and exports it, but shows it nowhere. Planning 2026-11-30: headings inside the BEUTE and VERGABEN lists would shift the rows that many specs click by number (`RaidLedgerItemRow1`, `RaidLedgerHistory1`), so the name goes into the rows' tooltips and a chat list first; headings in the lists are `DEFERRED` (VERGABEN got them as a switch in FR-RL-042).
- **Statement:** The tooltip of every row in BEUTE (drops and open items) and in VERGABEN (current and saved raids) MUST end its item lines with `From: <boss>` (deDE `Von: <Boss>`). `/ledger bosses` MUST list the shown raid's awards per boss in chat, in the order of each boss's first award, with each item and recipient. The name MUST come, in this order: for the Blood Prince Council and the gunship, which consist of several creatures, from a built-in Icecrown Citadel table; else from the name the client gave the creature whose loot was taken (the dead target or mouseover unit, or the `destName` of its `UNIT_DIED` combat log line), kept in `RaidLedgerDB.npcNames` by NPC ID so it is in the client's language; else from the same table; else `NPC <id>`. Names are kept only for creatures whose loot was taken. Loot that comes from no corpse (no dead target or mouseover unit: the gunship's and Valithria's chests) MUST belong to the boss of the last boss fight when that fight ended at most 5 minutes before the loot was opened; a boss fight is a living `boss1`-`boss4` unit, or a player's or group member's living target that is in the table or classified `worldboss`; a dead boss targeted for its loot MUST NOT count as a fight. Such loot keeps that boss's NPC ID in a new award field `boss`, which is neither exported nor shared; without a recent boss fight its source is `Other` (deDE `Sonstiges`) unless the latest creature death gives one. The export, the awards' `npc` field and the addon messages MUST NOT change.
- **Acceptance criteria:** Given a dead target 36612 named `Lord Mark'gar`, when its loot is listed, then the row's tooltip contains `From: Lord Mark'gar` and `npcNames[36612]` is that name. Given that item handed to Alice, then her award's tooltip in VERGABEN contains the same line and the export line contains `;36612;21281;Alice;` and no boss name. Given a corpse 36627 without a name, then `From: Rotface`; given creature 15209 without a name, then `From: NPC 15209`; given Prince Valanar (37970), then `From: Blood Prince Council`. Given Valithria as `boss1` and her chest opened 2 minutes after, then `From: Valithria Dreamwalker` and the award has `boss = 36789` and no `npc`; 10 minutes after, then `From: Other`. Given Lord Mark'gar's corpse targeted long after the kill, when a chest is opened, then `From: Other`. Given those awards, then `/ledger bosses` prints `Lord Mark'gar: 1 item(s)` and `Valithria Dreamwalker: 1 item(s)`. Given a German client, then Prince Valanar shows `Von: Blutprinzenrat`, an unnamed Rotface `Von: Modermiene`, a learned name wins for Rotface, and `forge.layoutIssues` finds nothing.
- **Evidence:** Code: `RaidLedger/Bosses.lua`, hooks in `RaidLedger.lua` (`ensureWindowSource`, `UNIT_DIED`, `boss` on entries and awards), tooltips in `LootTab.lua` and `AwardsTab.lua`. Specs: `RaidLedger/tests/boss_names.spec.lua` (9 tests, among them `::FR-RL-040 a dead boss targeted for its loot starts no boss fight`, which found that a targeted corpse restarted the chest window) and `RaidLedger/tests/boss_names_deDE.spec.lua` (2 tests). `forge spec examples/RaidLedger`: 325/325 passed on 2026-11-30 (user's machine); `forge check` passed. Live on the German client with Addon Forge's `boss_loot` fixture: session `bb3589938035` (Blood Prince Council, gunship chest) and on 2026-12-02 sessions `64e410aa63fd`, `37a65e8d1459`, `94e4ac512b37`: an award from every other boss carried its NPC ID and was grouped under its German name (Lord Mark'gar, Lady Todeswisper, Fauldarm on the screenshot), and the Deathbringer's Cache and Cache of the Dreamwalker awards carried `boss` 37813 and 36789. The fixture starts each chest's boss fight by targeting the living boss, not by a `boss1` unit. ASSUMPTION: the IDs of the gunship's creatures (36948, 36939, 37540, 37215) and the German names of the grouped bosses (`Kanonenschiffsschlacht`, `Blutprinzenrat`) are correct; ASSUMPTION: Valithria's and the gunship's fights show a `boss1` unit or a target in the table. Both to be checked live.

### FR-RL-041 - A test mode for rolls
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-11-30: take over AutoInvite's test mode (`/ainv test`) into RaidLedger. Planning 2026-11-30: test mode runs only outside a group, so no chat, addon message or master-loot hand-out can reach other players, with far fewer guards in the core.
- **Statement:** `/ledger test` MUST start a test mode for editors, outside a group only; `/ledger test off`, joining a party or raid, `/reload` and logout MUST end it. While it runs, the window header MUST show `TEST MODE` (deDE `TESTMODUS`) and a `+ TEST ROLLS` button (deDE `+ TESTWÜRFE`), and BEUTE MUST list three test items. The button (also `/ledger test rolls`) MUST add a fixed set of made-up rolls to the running roll through the same roll handling as real `/rnd` results: main spec, off spec, an enhanced range and a second roll of one player, which is ignored as a re-roll; without a running roll it says to start one. Test mode MUST put the current raid's awards, session, tally corrections and disenchanter aside and bring them back unchanged when it ends; test awards count on from the real award number, which also comes back. While it runs, EXPORT MUST build nothing and say so, and NEW RAID, reopening or deleting a saved raid, inviting (INVITE ALL, whisper invites) and the calendar event MUST be refused. Test mode MUST NOT start while the loot list holds anything.
- **Acceptance criteria:** Given a ledger with 2 real awards, when an editor outside a group starts test mode, then the header shows TEST MODE and + TEST ROLLS, BEUTE lists the test items, and the current raid has no awards. When a roll starts and test rolls are added, then the roll list shows them, the re-roll is ignored, and after 30 seconds `Testcharlie won (104).` (enhanced main spec). When the item is given to the winner, then one test award exists with number 3, no chat message, addon message or `GiveMasterLoot` call happened, the export is empty with `No export in test mode.`, and NEW RAID is refused. When test mode ends, then the 2 real awards, the award counter and the export lines are as before. Given a party, or a player who is not an editor, then test mode does not start. Given test mode, when the player joins a party or reloads, then it ends and the saved data holds the 2 real awards only. Given the window in test mode, then `forge.layoutIssues` finds nothing.
- **Evidence:** Code: `RaidLedger/TestMode.lua`; in `RaidLedger.lua` the roll handling as `roster.applyRoll`, `ns.testHooks` (put aside and bring back, add test items) and guards in `startNewRaid`, `core.export`, `askReopen`, `askDelete`; guards in `Raid.lua` (`startInvites`, `onWhisper`, `createCalendarEvent`) and the export status in `AwardsTab.lua`. Specs: `RaidLedger/tests/test_mode.spec.lua` (9 tests); `forge spec examples/RaidLedger` 342/342 passed on 2026-11-30 (user's machine). The roll log is checked in the saved award (6 rolls, the re-roll marked); `findText("ROLLS (6", true)` found no visible heading in test mode offline; the live screenshot of session `efa9f9403bf7` (2026-12-02) shows the heading `WÜRFE (6)` with the five counted rolls and Testalpha's re-roll marked ignored, so the offline miss is the emulator's. German texts are not covered by a spec yet. Offline only. Live: session `efa9f9403bf7`, 2026-12-02, `examples/RaidLedger-test-mode-acceptance.json` passed 5/5 on the German client (`TESTMODUS`, `+ TESTWÜRFE`, `Testcharlie hat gewonnen (104).`). Not run live: ending test mode, and the refusals (export, NEW RAID, invites). The header label and + TEST ROLLS are registered with the test bridge (`tests/bridge_frames.spec.lua`).

### FR-RL-042 - VERGABEN can group the awards by boss
- **Status:** Implemented (offline)
- **Source:** User request, 2026-11-30 ("could you also add grouping by boss"), the part of FR-RL-040 that was `DEFERRED`. To keep every existing list and spec as it is, the grouping is a switch that is off by default.
- **Statement:** The VERGABEN list header MUST have a `BOSS` button (`RaidLedgerGroupByBoss`) left of NEW RAID or CURRENT RAID, highlighted while the grouping is on, and `/ledger byboss [on|off]` MUST do the same (without an argument it switches). The setting is saved (`RaidLedgerDB.groupByBoss`) and applies to the current raid and to a saved raid shown from VERLAUF, and to BEUTE (FR-RL-043). Off (the default), the list is unchanged: every award, newest first. On, the list MUST show a heading line `<boss> (<awards>)` per boss, in the order the bosses were first looted, each followed by that boss's awards, oldest first; the boss is the one FR-RL-040 shows (`Other` without one). A heading MUST NOT select anything when clicked and shows no tooltip. The list heading keeps counting awards, not lines.
- **Acceptance criteria:** Given awards #1 and #2 from Lord Marrowgar, #3 from Rotface and #4 without a source, then by default line 1 is #4. When BOSS is clicked, then the lines read `Lord Marrowgar (2)`, #1, #2, `Rotface (1)`, #3, `Other (1)`, #4, the heading reads `AWARDS (4)` and the setting is saved. Given a click on a heading, then no award is selected and no Lua error occurs; a click on #1 selects it. After `/reload` the list is still grouped; `/ledger byboss off` restores newest first. Given a German client with 30 awards from ten bosses, then `forge.layoutIssues` finds nothing with the grouping off and on.
- **Evidence:** Code: `awardLines`, `drawList` and the BOSS button in `RaidLedger/AwardsTab.lua`. Specs: `RaidLedger/tests/boss_grouping.spec.lua`, `RaidLedger/tests/boss_grouping_deDE.spec.lua`; `forge spec examples/RaidLedger` 381/381 passed on 2026-11-30 (user's machine). Offline only.

### FR-RL-043 - BEUTE follows the boss grouping
- **Status:** Implemented (offline)
- **Source:** User question, 2026-11-30 ("kann ich diese Unterteilung auch in BEUTE haben?"). The BEUTE header has no room for another button next to `+` and LEEREN, so one switch serves both lists.
- **Statement:** While the grouping of FR-RL-042 is on, the BEUTE list MUST show a heading `<boss> (<rows>)` (gold) per boss above that boss's drops, in the order the drops are listed, and the same under OPEN ITEMS for the open items. An open token bundle MUST stay one row (it rolls together, FR-RL-016) and is listed under the boss of its first copy. Headings select nothing and show no tooltip; the BEUTE heading keeps counting items. While the grouping is off, BEUTE is unchanged. The BOSS button in VERGABEN and `/ledger byboss` switch both lists; their tooltip and messages say so.
- **Acceptance criteria:** Given drops from Lord Marrowgar (2) and Rotface (1) and open items (a token bundle whose first copy is Marrowgar's, a ring from Rotface), then by default no boss heading shows. With the grouping on, each boss heading is followed by that boss's drops; under `OPEN ITEMS (3)` follow `Lord Marrowgar (1)`, `2x <token>`, `Rotface (1)`, `<ring>`, and the heading reads `LOOT (3)  |  3 OPEN`. A click on a boss heading selects nothing; a click on a drop selects it, without Lua errors. The BOSS button in VERGABEN turns the grouping of BEUTE off again.
- **Evidence:** Code: `byBoss` and `lootLines` in `RaidLedger/LootTab.lua`. Specs: `RaidLedger/tests/loot_grouping.spec.lua`; `forge spec examples/RaidLedger` 385/385 passed on 2026-11-30 (user's machine). Offline only.

### FR-RL-044 - The first roll counts, and only 1-100
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-15 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** A player's first `/rnd` during a roll MUST count and every re-roll MUST be ignored. Only rolls of 1-100 (99 for off spec) and the enhanced ranges of FR-RL-047 count; any other range is ignored.
- **Verification:** `roll_rules.spec.lua`, `loot_flow.spec.lua`, `edge_cases.spec.lua`

### FR-RL-045 - Ties are broken among the tied players
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-15 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** A shared top result MUST start a tie-break that only the tied players may roll in, announced to the group; a tie-break that ties again repeats. A tie needs the same spec, tally and roll.
- **Verification:** `roll_rules.spec.lua`, `roll_specs.spec.lua`

### FR-RL-046 - Main spec first, then fewest items
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** A main-spec roll (`/rnd 100`) MUST beat any off-spec roll (`/rnd 99`). Within a spec the player with fewer items this raid MUST win, then the higher roll. Main spec and off spec keep separate tallies.
- **Verification:** `roll_specs.spec.lua`

### FR-RL-047 - Enhanced main-spec rolls
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** A main-spec roll of 1+X..100+X with X from 1 to 50 MUST count as an enhanced roll (the website's rule X = min(EP, 50)); the addon trusts the range and the website deducts the points.
- **Verification:** `roll_specs.spec.lua`

### FR-RL-048 - Tokens have their own tally
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** Tokens MUST NOT count in the item tally; token rolls rank by a separate token tally (fewest tokens first).
- **Verification:** `roll_specs.spec.lua`, `fairness.spec.lua`

### FR-RL-049 - The tally belongs to one raid
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The tallies MUST start empty with each new raid (NEW RAID), and removed awards do not count.
- **Verification:** `roll_specs.spec.lua`

### FR-RL-050 - Announcements reach the group
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-15 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** Roll starts, results and awards MUST be announced to the raid in a raid, to the party in a party, and in local chat when alone.
- **Verification:** `edge_cases.spec.lua`, `fairness.spec.lua`

### FR-RL-051 - The recipient can always be corrected
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The master looter MUST always be able to change an award's recipient (`/ledger set`, or in the window), and the tallies follow the correction.
- **Verification:** `corrections_export.spec.lua`, `reassign_tally.spec.lua`

### FR-RL-052 - The roll time is set by the raid
- **Status:** Implemented (live: a 3 s roll named the winner in every RaidLedger and RaidWishlist plan on 2026-12-02, for example runs `f0d59594ddc1`, `c71b519a55e9`)
- **Source:** User decision, 2026-10-17 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The roll and tie-break lengths MUST be configurable (`/ledger timer <s> [tie s]`, default 30 and 15 seconds, saved; roll 3-300 seconds, tie-break 5-120), and reminders come at half and a quarter of the time.
- **Verification:** `roll_timer.spec.lua`
- **Note:** The shortest roll was 10 s until 2026-12-02. The owner lowered it to 3 s so that live acceptance plans that do not test timing finish sooner (Addon Forge speed-ups); in a raid the default 30 s stays.

### FR-RL-053 - A free roll for unwanted bind-on-equip items
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-17 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** When nobody rolls on a bind-on-equip item, the master looter MUST be offered a free roll for any character: only `/rnd 100` counts, the highest roll wins whatever the tallies, and the award counts for nobody.
- **Verification:** `boe_free_roll.spec.lua`

### FR-RL-054 - Passes and roll corrections
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-17 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The master looter MUST be able to strike a roll as a pass (the next-best roll then wins, also after the award) and recount a roll as main spec, enhanced (with corrected points), off spec or not counted.
- **Verification:** `pass_and_correct.spec.lua`

### FR-RL-055 - Editors run the ledger
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-19 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The ledger MUST accept awards, rolls and corrections only from the editors on its shared list; off the list a ledger only watches. An empty list means everyone may change the ledger.
- **Verification:** `access.spec.lua`

### FR-RL-056 - Identical tokens roll together
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-19 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** Identical tokens from one corpse MUST be one row with their count and one roll, which the best N rollers win (one copy each); with fewer rollers than copies the copies go round (FR-RL-059).
- **Verification:** `token_bundles.spec.lua`

### FR-RL-059 - Token copies go round
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-12-02: "Wenn viele Tokens aufeinmal verrollt werden, sollte ein Spieler auch mehr als 1 Token bekommen können." Rolling 3 copies with one roller left two copies without a winner. The user chose "reihum", and the rule should be easy to change.
- **Statement:** When a token bundle (FR-RL-016, FR-RL-056) has fewer valid rollers than copies, the copies MUST go round in the roll order: every roller gets one, then again from the best roll, until no copy is left (2 rollers, 5 copies: the best gets 3, the second 2). A tie MUST be broken only where it decides who gets one copy more: with R rollers and C copies, between places C mod R and C mod R + 1 (with more rollers than copies that is the last copy, as before). The win announcement names each winner once, with `xN` when they get more than one copy. Each hand-out gives one copy and the next copy's winner follows in the same order. The rule lives in one function (`roster.shareCopies`), so a different rule changes only that function and its specs. Only a bundle nobody rolled on stays open with no winner (FR-RL-031).
- **Acceptance criteria:** Given three copies and two rollers Alice (90) and Bob (50, off spec), when the roll ends, then the raid hears `3x <item> won by Alice (90) x2, Bob (50).`, and three hand-outs go to Alice, Bob, Alice. Given three copies and one roller, then that roller gets all three. Given three copies and two rollers tied at 80, then a tie-break decides who gets two. Given three open copies rolled by Alice (90) and Bob (80), then Alice holds two and Bob one, and no copy stays in BEUTE.
- **Evidence:** `RaidLedger/tests/token_bundles.spec.lua::FR-RL-059 fewer takers than tokens: the copies go round`, `::FR-RL-059 one taker gets every copy`, `::FR-RL-059 a tie is broken only where it decides one copy more`; `RaidLedger/tests/open_token_leftover.spec.lua::FR-RL-059 open copies go round to the rollers`. Offline only.

### FR-RL-060 - Parts of the addon register as modules
- **Status:** Implemented (offline)
- **Source:** User feedback, 2026-12-02: "wäre schön wenn das addon aus modulen bestehen würde ... damit es auch einfach ist das addon zu erweitern". Discussed with a second model; the user then chose: "mir geht es nur darum dass RaidLedger leicht erweiterbar ist" (no split into separate addon folders, no load on demand).
- **Statement:** RaidLedger MUST offer one way to add a part: `RaidLedger:RegisterModule(name, spec)` (`Modules.lua`). `spec` MAY name chat commands (`commands`, `/ledger <command>`), help lines (`help`), addon message kinds (`messages`, each `fn(fields, sender)`), a tab (`tab`, as `ns.addTab` takes it) and `onLoad(api)`, which runs once the saved data is loaded (at once for a part registered later). `RaidLedger:ModuleDB(name)` gives a part its own table in `RaidLedgerDB.modules`, which test mode puts aside like the raid's data (FR-RL-041). The register MUST refuse, with an error naming the part and the clash, a second part of the same name, a command or message kind that is already taken, a message kind the core or `Access.lua` reads (`A`, `L`, `Q`, `W`, `T`, `D`, `HQ`, `H`, `HW`, `E`), and a part that needs a newer `RaidLedger.API` than this one. A part's message handler gets a message only after `Access.lua` read it, and MUST check its sender itself (`api.trusts`) and drop malformed fields (Addon Forge SC-019). These parts register their commands, help lines and message kinds this way: `Trades.lua` (message kind `X`, before a special case in the core), `Bosses.lua`, `Minimap.lua`, `TestMode.lua` and `Raid.lua` (as `RaidSetup`; its tab stays an `ns.addTab` call); their behaviour stays the same. No part moves into its own addon folder and nothing loads on demand (the user's choice above).
- **Acceptance criteria:** Given a part that registers the command `hello` and the message kind `ZZ`, when a player types `/ledger hello` or a group member sends `ZZ;1`, then the part's functions run, and `/ledger help` lists its help line. Given a part that registers `trade` again, or the message kind `A`, then the register raises an error that names the part. Given test mode starts, then `RaidLedger:ModuleDB` gives an empty table, and the part's data is back after test mode ends. Given the existing specs, then they pass unchanged.
- **Evidence:** `RaidLedger/tests/modules.spec.lua` (4 tests); `forge spec RaidLedger` 743/743 in enUS and deDE on 2026-12-02, every existing spec unchanged; `forge check` passed. Offline only.

### FR-RL-057 - The website export
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** The ledger MUST export its awards in the `;`-separated RS2 format for the guild website, oldest first, with deleted awards as tombstones and the spec and roll range of each.
- **Verification:** `corrections_export.spec.lua`, `roll_specs.spec.lua`

### FR-RL-058 - The ledger is shared with the group
- **Status:** Implemented (offline)
- **Source:** User decision, 2026-10-16 (the core loot rules, listed here on 2026-12-02 for Addon Forge FR-14.5).
- **Statement:** Awards and corrections MUST be shared with the other RaidLedger users in the group, and a ledger that lost its awards gets them back from the group.
- **Verification:** `shared_ledger.spec.lua`

## Non-Functional Requirements

### NFR-RL-001 - Saved data stays small enough
- **Status:** Not implemented
- **Statement:** The saved raids MUST NOT slow down login or `/reload` noticeably. The size the 3.3.5a client handles comfortably in one SavedVariables file is `UNKNOWN`; since the player picks the number of raids (OQ-RL-1), a live check with a large ledger (25 raiders, many saved raids, 250 awards each) MUST find a default and the point where the settings show a warning about slow loading.
- **Evidence:** None yet. The live check with a large ledger and the slow-loading warning are still to do.

### NFR-RL-002 - New features in their own files
- **Status:** Not implemented
- **Source:** Planning 2026-11-30: `RaidLedger.lua` already works around Lua 5.1's limit of 200 local variables per function (its `roster` table holds "the core's functions that do not fit in the main chunk's 200 locals").
- **Statement:** The code of FR-RL-038 and FR-RL-039 MUST live in `Rules.lua`, FR-RL-040 in `Bosses.lua` and FR-RL-041 in `TestMode.lua`, loaded after `RaidLedger.lua` and before `Access.lua` in `RaidLedger.toc`. They MUST reach the core only through `ns` (functions the core exports, such as a hand-out by rule or the test-mode guards), and `RaidLedger.lua` MUST NOT gain more than a few such entry points. `forge check` MUST report no new unknown globals.
- **Evidence:** None yet.

## Message Kinds and Import Formats

Every addon message (prefix `FLLedger`, RAID or PARTY channel, sender in the group) and import format the addon accepts. Each is dropped when malformed (a field that is not what the format says: never repaired, never read as 0) or when it comes from a sender the addon does not trust; specs named `MSG-... malformed` and `MSG-... unauthorized` show both (Addon Forge FR-14.6). Hardened on 2026-12-02 after those specs found malformed lines that were kept.

### MSG-RL-1 - A: an award
- **Status:** Implemented (offline)
- **Accepted from:** an editor's ledger in the group (any ledger without an editor list).
- **Fields:** session, origin, award number, revision, time and item ID numbers, recipient and winner names (no `|`), HH:MM.

### MSG-RL-2 - L: an award's roll log
- **Status:** Implemented (offline)
- **Accepted from:** an editor's ledger in the group.
- **Fields:** session, origin, award number, part numbers, rolls.

### MSG-RL-3 - Q: a sync request
- **Status:** Implemented (offline)
- **Accepted from:** a group member asking for itself.
- **Fields:** session, the asker's own name.

### MSG-RL-4 - W: a wishlist
- **Status:** Implemented (offline)
- **Accepted from:** the group member whose list it is.
- **Fields:** export time, version, item:spec:enhanced:priority entries.

### MSG-RL-5 - T: a tally correction
- **Status:** Implemented (offline)
- **Accepted from:** an editor's ledger in the group.
- **Fields:** session, a name, four whole counts, time.

### MSG-RL-6 - D: the disenchanter
- **Status:** Implemented (offline)
- **Accepted from:** an editor's ledger in the group.
- **Fields:** session, a name.

### MSG-RL-7 - X: a trade
- **Status:** Implemented (offline)
- **Accepted from:** a group member's ledger (OQ-RL-8).
- **Fields:** session, receiver, item ID, time.

### MSG-RL-8 - HQ: who runs the addons
- **Status:** Implemented (offline)
- **Accepted from:** a group member asking for itself.
- **Fields:** the asker's own name.

### MSG-RL-9 - H: a ledger's hello
- **Status:** Implemented (offline)
- **Accepted from:** a group member.
- **Fields:** a version number (at most 16 characters) and 0/1 for editor.

### MSG-RL-10 - HW: a wishlist's hello
- **Status:** Implemented (offline)
- **Accepted from:** a group member.
- **Fields:** a version number (at most 16 characters).

### MSG-RL-11 - E: the editor list
- **Status:** Implemented (offline)
- **Accepted from:** an editor (anyone while the list is empty).
- **Fields:** time, names.

### MSG-RL-12 - RS2;INV: the invite list pasted from the website
- **Status:** Implemented (offline)
- **Accepted from:** the raid lead or an assistant acts on it.
- **Fields:** RS2;INV;raid ID;raid name;size[;date;time], then name lines.

## Open Questions

- **OQ-RL-1** Answered 2026-11-06: the player chooses how many raids to keep, with no fixed upper limit (FR-RL-023).
- **OQ-RL-2** Answered 2026-11-06: a new tab (FR-RL-024).
- **OQ-RL-3** Answered 2026-11-06: yes (FR-RL-025).
- **OQ-RL-4** Answered 2026-11-06: always tell the player and let them decide (FR-RL-026).
- **OQ-RL-5** Answered 2026-11-06: yes, and the correction is shared (FR-RL-027).
- **OQ-RL-6** Answered 2026-11-06: yes (FR-RL-028).
- **OQ-RL-7** Answered 2026-11-06: only in the player's own ledger (FR-RL-028).
- **OQ-RL-8** Answered 2026-11-24: every raid member who runs RaidLedger (FR-RL-032).
- **OQ-RL-9** Answered 2026-11-24: only raid loot in the current ledger (FR-RL-032).
- **OQ-RL-10** Answered 2026-11-24: an item link and a HINZUFÜGEN button in BEUTE (FR-RL-033).
- **OQ-RL-11** Answered 2026-11-24: keep late rolls in the roll log and allow them there (FR-RL-034).
- **OQ-RL-12** Answered 2026-11-24: check EP in the addon from an imported website list (FR-RL-035).
- **OQ-RL-13** Answered 2026-11-30: no rule that sends all epic items to a collector; the shard count (FR-RL-039) is wanted instead (FR-RL-038).
- **OQ-RL-14** Open: is the Shadowfrost Shard handed out by master loot at the guild's usual loot threshold (FR-RL-038 ASSUMPTION)? To be answered by the first live run or raid.
