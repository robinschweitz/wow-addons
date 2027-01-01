# 🛡️ WoW 3.3.5a — Guild Raid Addons

Purpose-built **World of Warcraft: Wrath of the Lich King (3.3.5a)** addons for running raids together with the guild's raid website. Game and website exchange **copy-and-paste text**: no external client, API key or live website connection is needed in game.

> **Client compatibility:** These addons target the **3.3.5a / Interface 30300** client, not modern retail WoW. RaidLedger and RaidWishlist speak **German in German clients** and English everywhere else.

## ✨ At a glance

| Addon | Who uses it | What it does | Open it |
| --- | --- | --- | --- |
| **[RaidLedger](#-raidledger)** | Raid lead / master looter | Invites the website's raid list, creates the raid's calendar event, sorts groups by role, exports attendance, runs the loot rolls (main/off spec, enhanced EP rolls, fewest-items-first, passes and roll corrections, free BoE rolls, rolls on items from your bags), records awards, trades, parked, disenchanted and guild-bank items, and exports the loot for the website. | `/ledger` or the minimap button |
| **[RaidWishlist](#-raidwishlist)** | Raid members | Imports the member's wishlist from the website, prompts (or rolls automatically) when a wished item is rolled, shows open items and who got what, and shares the wishlist with the raid lead. | `/wish` or the minimap button |
| **[RaidRecorder](RaidRecorder/README.md)** | Raid lead / analyst | Records a whole raid (rolls, loot, trades, chat, bosses) for analysis afterwards. It only records: it sends nothing. Its texts are German. Recordings contain chat and, unless switched off, whispers. | `/rrec` |
| **[InviteMailer](#%EF%B8%8F-invitemailer)** | Officers | Sends personalized in-game letters containing individual invite codes. | `/im` |

**RaidLedger replaces RaidSync**, which used to live here: it does everything RaidSync did (invites, groups, attendance, loot) and more. All four addons can be installed and enabled independently. The source, offline specs and live acceptance plans of RaidLedger and RaidWishlist live here and are tested with [Addon Forge](https://github.com/robinschweitz/addon-forge) (see [Testing and development](#-testing-and-development)).

## 📦 Installation

> **The `main` branch is the development state**, which may hold changes that are not released yet. Players take released versions only.

Guild members download RaidLedger and RaidWishlist as ready-made zips on the guild website's **Addons** page (one folder per zip). InviteMailer: take its folder from this repository.

1. Download the released zip from the guild website's **Addons** page, or from this repository's [Releases](https://github.com/robinschweitz/wow-addons/releases), and unzip it.
2. Copy **the individual addon folders** into your WoW installation's `Interface/AddOns/` directory: raid leads take `RaidLedger`, raid members `RaidWishlist`, officers who mail invite codes `InviteMailer`. Do **not** copy only their `.lua` files, and don't nest an extra `wow-addons` folder around them.
3. Check that your files look like this:

   ```text
   World of Warcraft/
   └── Interface/
       └── AddOns/
           ├── RaidLedger/
           │   ├── RaidLedger.toc
           │   ├── Locales.lua
           │   ├── RaidLedger.lua
           │   ├── UI.lua
           │   ├── LootTab.lua
           │   ├── AwardsTab.lua
           │   ├── TallyTab.lua
           │   ├── Raid.lua
           │   ├── Access.lua
           │   └── Minimap.lua
           ├── RaidWishlist/
           │   ├── RaidWishlist.toc
           │   ├── Locales.lua
           │   └── RaidWishlist.lua
           └── InviteMailer/
               ├── InviteMailer.toc
               └── InviteMailer.lua
   ```

4. Coming from RaidSync? Delete the old `Interface/AddOns/RaidSync` folder.
5. Restart WoW, choose **AddOns** at the character-selection screen, and enable the addon(s).

**Note:** The addons are designed for a particular guild raid website ([robinschweitz/raid-website](https://github.com/robinschweitz/raid-website)), which produces and reads the text formats below. The addons never contact a website on their own.

---

## ⚔️ RaidLedger

The raid lead's addon. `/ledger` or the minimap button opens it (drag the button to move it, `/ledger minimap off` hides it). Its window has five tabs, each using the full height so long loot lists stay readable; every button has a tooltip and everything works without chat commands. See [`RaidLedger/README.md`](RaidLedger/README.md) for every detail.

| Tab | What it is for |
| --- | --- |
| **BEUTE** (loot) | The loot list (this corpse's drops, then the open items waiting for a roll) and the selected item: **ROLL** / **FREE BOE ROLL**, every roll with what the roller has **so far**, the recipient, **GIVE + RECORD**, **PARK**, **DE**, **BANK** |
| **VERGABEN** (awards) | Every award; the selected one: counts as main spec / off spec / nothing, change or restore its recipient, park / DE / BANK / **REMOVE**, its roll log; **EXPORT** and **NEW RAID** |
| **SPIELER** (players) | Every raid member with items and tokens per spec, the numbers the fewest-items rule ranks by; **- / +** corrections per player, and their awards |
| **RAID** | Invites, raid groups, attendance, calendar event |
| **EINSTELLUNGEN** (settings) | Editors (who may change the ledger), who runs which addon, roll lengths, minimap button, window position, sync |

### Raid setup: invites, groups, attendance (formerly RaidSync)

1. On the website, open the raid's **Aufstellung → „Einladungen für Addon“** and copy the text.
2. In game open the **RAID** tab (or `/ledger setup`), paste it into the box and click **READ** (**EINLESEN**). The list shows every character with role and status. Reading the list also sets the website raid ID for the loot export.
3. Click **INVITE ALL** (**ALLE EINLADEN**). Invites go out in the website's order, about 0.3 s apart; a party becomes a raid as soon as someone joined. Known offline guild members are skipped; the bench only with **BENCH: YES**. Statuses: open, invited, in raid, declined, not found, in another group, offline, no answer, bench.
4. **RETRY MISSING** (**FEHLENDE ERNEUT**) invites everyone who declined or did not answer again.
5. **SORT GROUPS** (**GRUPPEN SORTIEREN**) puts tanks, then healers, then the rest into groups of five (raid lead or assistant). It is a simple role sort, not a composition planner.
6. At the end, **EXPORT** under „Teilnahme für die Webseite“ lists everyone seen in the raid, including late additions from the world chat and players who left again. Copy it (Ctrl+C) into the website's **Aufstellung** import.
7. **CALENDAR EVENT** (**KALENDER-TERMIN**, or `/ledger calendar`) prepares a raid event in the game calendar for the list's date and start time (realm time); **CREATE EVENT** (**TERMIN ERSTELLEN**) then adds it and invites everyone on the list, the bench too. The website adds date and time to the list for raids of a raid series; lists without them are still read, only the calendar event needs them.
8. **SYNC CALENDAR** (**KALENDER ABGLEICHEN**) invites who is missing in that event; **SET STATUSES (n)** (**STATUS SETZEN (n)**) then sets confirmed, standby and the website's answers, never over a player's own answer. **ANSWERS FOR THE WEBSITE** (**ANTWORTEN FÜR WEBSEITE**) exports the event's answers for the website.

```text
RS2;INV;42;ICC 25 Mittwoch;25;2026-11-05;20:00
Thorgar;TANK;Krieger;0
Aelira;HEAL;Priester;0
Standby;DD;Jäger;1

RS2;ROSTER;42;Raidleader;1760007200
Thorgar;WARRIOR;1760000010
Latejoin;PALADIN;1760001200
```

### Rolls and awards

- Select an item in the loot list and press **ROLL** (or `/ledger start`): a 30-second raid roll (lengths in **EINSTELLUNGEN** or `/ledger timer`). `/rnd 100` is **main spec**, `/rnd 99` **off spec**, an enhanced main-spec roll is **1+X to 100+X** with X = min(EP, 50). Main spec beats off spec; within a spec the player with the **fewest items this raid** wins, then the roll. Tokens have their own tally. Ties get a 15-second tie-break.
- **GIVE + RECORD** hands the item out through master loot; items you keep for later are followed through your trades. **PARK** leaves an item with a raider until it is rolled (unique items). **DE** and **BANK** send unwanted items to the enchanter or the guild bank character; they count for nobody.
- Beside the loot list the window lists the selected item's rolls with each roller's items so far. **Right-click a roll** to take a pass (the next-best roll wins) or to count it differently: main spec, off spec, not at all, or an enhanced roll with corrected points (110 from 21-120 with 10 instead of 20 EP becomes 100 from 11-110). This also works in a given-out award's roll log: the award then moves to the new winner.
- After a roll the winner is in the recipient box; click any roll to make that player the recipient, or **ALL (n)** for the whole raid by group.
- Identical tokens from one corpse are one **"3x"** roll: the best three rolls win. Group-loot wins ("X won: ...") are recorded too, without a spec, so they count for nobody until you set one.
- A bind-on-equip item nobody rolls on can be posted again as a **free BoE roll** for any character (`/rnd 100`, highest wins, counts for nobody).
- **Alt+click an item in your bags** (or `/ledger roll <link or ID>`) to roll it out later, e.g. after the loot window closed; the winner gets it by trade. Items that still wait for a roll stay in the loot list under **OPEN ITEMS** with their holder until they are rolled.
- Every award is announced to the raid and shared with other ledger users and the members' wishlist addons. Raiders' shared wishlists show as **WL n** on each drop and `[WL #rank]` on rollers.
- In **VERGABEN** select an award to see its rolls, change the recipient or what it counts as, or remove it (the export keeps it as deleted).
- In **SPIELER**, **- / +** correct a player's items or tokens per spec on top of the awards (e.g. loot from before the ledger ran); corrections count in the ranking, are shared with the group's ledgers, reset with a new raid and never go into the website export.
- Only the master looter and the **editors** set in **EINSTELLUNGEN** change rolls and awards; everyone else's ledger just follows. With two ledgers in the raid only the one that recorded an award announces it.

### Loot export

**EXPORT** (in **VERGABEN**) builds the website's loot import (`RS2;LOOT;...`, one line per award with roll, spec, range and winner). Copy it into the raid's **Loot-Import** on the website; the preview there lets staff check boss, recipient and award method before anything is saved. **NEW RAID** empties the ledger and the tally corrections for the next raid; export first.

---

## 🎯 RaidWishlist

The raid member's addon. See [`RaidWishlist/README.md`](RaidWishlist/README.md).

1. On your character page on the website, set main/second spec and Enhanced per wish and click **„Für Addon exportieren“**.
2. In game: `/wish import` (or **IMPORT**), paste, **IMPORT WISHLIST**.
3. When the raid lead rolls an item from your list, the window opens and a prompt offers **ROLL MS 21-120** (your spec and EP) or **SKIP**. **AUTO-ROLL** rolls for you, e.g. while you are away.
4. The window has four tabs, each a full-height list that scrolls with the mouse wheel: **WUNSCHLISTE** (your wishes with note and roll range), **OFFEN** (open items: on the corpse, with the master looter, parked with a raider) and **DIESER RAID** (who got what, with your item and token tally) and **BIS** (recommended items for your spec, with a button that puts one on your wishlist).
5. Your wishlist is shared with the raid lead's ledger (`/wish share off` stops that). The minimap button opens the window; drag it to move it, `/wish minimap off` hides it.
6. The window looks like RaidLedger's in its own color: the color button in its header (or `/wish color`) picks any color, right-click (or `/wish color reset`) goes back to green.

---

## ✉️ InviteMailer

**InviteMailer** automates personalized **in-game mail**, particularly for distributing distinct invite codes for a guild's loot-wishlist website. It sends one letter per recipient while the **WoW mailbox is open**.

### Send a batch of codes

1. Open an **in-game mailbox**.
2. Type `/im` (or `/invitemailer`) to open InviteMailer.
3. Edit the **Subject** and **Letter text** templates.
4. Paste a recipient list, **one character and code per line**.
5. Press **Start**. Keep the mailbox open until sending finishes.
6. Watch the **Sent / Failed** status and chat messages. If necessary, click **Load failed**, fix any incorrect names, and press **Start** again.

For example, the recipient list can be:

```text
Thorgar:ABCD-1234
Aelira:EFGH-5678
Frostlin:IJKL-9012
```

The parser also accepts `Name,Code`, `Name;Code`, and `Name Code` (a single whitespace separator) instead of `Name:Code`. Blank lines are ignored and malformed lines are reported as skipped. The template supports two placeholders:

| Placeholder | Replaced with |
| --- | --- |
| `{name}` | Character name on that line |
| `{code}` | The corresponding private invite code |

Example:

**Subject:** `Your invitation, {name}`

**Body:**

```text
Hi {name},

Your loot-wishlist invite code is: {code}

See you in the raid!
```

Each recipient gets the **same template**, with only their own name and code substituted.

### Sending behavior and safety checks

- It sends letters **sequentially**, allowing about **0.5 seconds between successful/result-confirmed sends**.
- It waits for the server's mail success/failure event, with a **15-second timeout** to classify an unanswered attempt as failed.
- The addon checks for at least **30 copper postage** before attempting each letter and prints the total planned postage before starting.
- Press **Stop** to pause sending. Closing the mailbox also pauses the operation. Mail cannot be sent with the mailbox closed.
- Clicking **Load failed** replaces the recipient editor with **only this run's failed entries**, useful for correcting names and retrying.
- On a successful send, it stores the recipient's name (case-insensitively) and code in `InviteMailerDB.sent`. **Later runs skip any previously successful recipient name**, even if their code in the pasted list has changed.
- Use `/im reset` to **clear that sent history** and allow resending to those names.

**Please read before bulk sending:** There is **no per-message confirmation prompt**; pressing Start initiates mail delivery. Validate the list and template first. The addon warns when the first expanded body exceeds **500 characters**, but does not guarantee delivery of an oversized body. A timeout is treated as a failure even if the server might have delivered that mail; verify uncertain results before retrying to avoid duplicates. Sent history is a convenience safeguard, **not** a delivery audit.

---

## ⌨️ Command reference

| Command | Effect |
| --- | --- |
| `/ledger` | Show or hide the ledger |
| `/ledger setup` | Raid setup: invites, groups, attendance |
| `/ledger invite [missing]` | Invite the website's list (or retry the missing) |
| `/ledger groups` | Sort raid groups: tanks, healers, the rest |
| `/ledger attendance` | Export who was in the raid |
| `/ledger start` | Start a 30-second roll for the selected item |
| `/ledger timer [seconds] [tie-break seconds]` | Roll lengths for new rolls (`/ledger timer reset`) |
| `/ledger pass <name>` · `/ledger count <name> ms\|os\|none\|enh <0-50>` | Take a pass or change how a roll counts (selected item or shown award) |
| `/ledger free` | Post the selected item again as a free BoE roll |
| `/ledger roll <link or ID>` | Roll an item from your bags (same as Alt+click on it) |
| `/ledger calendar` | Calendar raid event from the invite list, everyone invited |
| `/ledger calendar sync` / `export` | Sync the existing event with the website's list / the calendar answers for the website |
| `/ledger minimap on\|off` | Show / hide the minimap button |
| `/ledger set <#> [name]` | Change the recipient of award # (without a name: your target) |
| `/ledger del <#>` | Remove award # (exported as deleted) |
| `/ledger spec <#> ms\|os\|none` | Set what award # counts as |
| `/ledger allow\|deny <name>` · `/ledger editors` | Add or remove an editor; list them |
| `/ledger settings` | Editors and who runs the addons |
| `/ledger tally` | Items per player this raid |
| `/ledger export` | Show the loot export |
| `/ledger help` | All ledger commands |
| `/wish` | Show or hide the wishlist |
| `/wish import` · `/wish auto on\|off` · `/wish share on\|off` · `/wish minimap on\|off` · `/wish color [reset]` | Wishlist import, switches and window color |
| `/im`, `/invitemailer` | Toggle InviteMailer |
| `/im reset` | Forget InviteMailer's successfully mailed recipients so they may be sent mail again |

## 💾 Saved data and privacy

All addons use standard **WoW SavedVariables**:

| SavedVariable | Contains |
| --- | --- |
| `RaidLedgerDB` | Awards with their roll logs, the raid ID, tally corrections, editors, roll lengths, the imported invite list with statuses, the attendance seen in the raid |
| `RaidWishlistDB` | Your wishlist per character (with your EP balance from the last export), this raid's awards, switches |
| `InviteMailerDB` | Mail subject/body templates, recipient list (including invite codes), and successful-send history |

The addons **do not make network requests to the guild website**. Transfers happen through copy and paste. Members' wishlists (items, spec, Enhanced, order; not notes) are shared with the group over addon messages unless `/wish share off` is set. Treat pasted invite codes and SavedVariables backups as **sensitive**.

## 🧪 Testing and development

RaidLedger and RaidWishlist are developed here and tested with [Addon Forge](https://github.com/robinschweitz/addon-forge):

- **Offline specs** in `<Addon>/tests/*.spec.lua` run in Forge's headless 3.3.5a emulation, in German and English. The client and the website's zips never load them. GitHub runs them with Forge's static check on every push and pull request (`.github/workflows/forge.yml`, Forge pinned to one commit). Raid keys in specs need a real time (`"Alice-" .. (time() - 600)`, never `"Alice-99"`); `python tools/check_spec_sessions.py` finds the others, and GitHub runs it too.
- **Requirements and live acceptance plans** are in `forge/`: `<Addon>-requirements.md` lists every rule with its status and the spec that proves it; `<Addon>-*-acceptance.json` drive a real 3.3.5a test client on a local AzerothCore test realm.

With Addon Forge installed, from this folder:

```bash
forge test RaidLedger                                   # static check + offline specs
forge test RaidLedger --live --approve-fixtures         # also the live plans (test realm and client)
```

Run evidence goes to `.forge-runs/` and is never committed. No automated InviteMailer test suite is present in this repository.

## 🛠️ Troubleshooting

| Symptom | Check |
| --- | --- |
| The slash command does nothing | Confirm the addon folder and `.toc` are directly inside `Interface/AddOns/`; enable it at character selection; use the 3.3.5a client. |
| READ rejects the invite list | Paste the **entire** website text, starting with `RS2;INV;`. Lists from the old RaidSync website export (`RS1\|INV`) are not read; export again. |
| The ledger cannot invite | You must be party leader, raid leader or assistant. Check names, online status, free slots and **BENCH**. |
| The attendance export is empty | The ledger records raid members while it runs; it needs no invite list and no raid ID. |
| No loot is listed | Use **Master Loot**, be the master looter, check the loot threshold. |
| A wishlist is refused | Export it again on the website: the addon reads `WL2;` lists of the logged-in character. |
| InviteMailer won't start | Open a mailbox, check postage money, and check whether everyone in the list is already marked sent. |
| InviteMailer skips a changed code | It deduplicates by **recipient name**, not by code. Run `/im reset` only when deliberate resending is appropriate. |
| A mail attempt fails or times out | Review the error, correct the character name, and use **Load failed**; verify uncertain deliveries before retrying. |

## 📁 Repository layout

```text
.
├── RaidLedger/             the addon (what players install)
│   └── tests/              its offline specs (never loaded by the client)
├── RaidWishlist/
│   └── tests/
├── RaidRecorder/
│   └── tests/
├── InviteMailer/
│   ├── InviteMailer.lua
│   └── InviteMailer.toc
├── forge/                  requirements and live acceptance plans (Addon Forge)
├── .github/workflows/      offline checks on every push
└── README.md
```

---

Made for guild raid administration on **WoW 3.3.5a**. Contributions and bug reports are welcome via [GitHub Issues](https://github.com/robinschweitz/wow-addons/issues).
