# RaidWishlist

RaidWishlist is GPL-2.0-only. See [LICENSE](LICENSE).

The raid member's side of [RaidLedger](../RaidLedger) for WoW 3.3.5a
(Interface 30300). Members import their wishlist from the guild website, get a
one-click roll (or an automatic roll) when the raid lead rolls out a wishlisted
item, and see who got what this raid. The raid lead uses RaidLedger; the
two addons talk over addon messages (prefix `FLLedger`). Live acceptance plans:
`../RaidWishlist-acceptance.json` (prompt) and
`../RaidWishlist-auto-acceptance.json` (auto-roll).

Open it with `/wish` (or `/raidwish`), or with the minimap button (drag it to
move it around the minimap; `/wish minimap off` hides it). The window also
opens by itself when the raid lead starts a roll on an item from your list.

The window looks like RaidLedger's, in its own color: the color button in the
header (or `/wish color`) opens the color picker, right-click (or
`/wish color reset`) goes back to green. The color is shared by all your
characters; very dark picks are brightened so the text stays readable.
DESIGN in SETTINGS (or `/wish look classic`) switches to Blizzard's own
windows, tabs and red buttons; `/wish look flat` goes back.

The addon speaks German in German clients (deDE) and English everywhere else
(`Locales.lua`).

## The window

Four tabs (2.0.0, after the raid feedback "you cannot scroll down the
loot"), each a full-height list that scrolls with the mouse wheel; the corner
shows which entries you see ("18-30 / 30 (mouse wheel)"), the tabs count their
entries, and the window remembers the last tab:

| Tab | What it lists |
| --- | --- |
| **WUNSCHLISTE** | Your wishlist in rank order: item, note, roll range (or `ERHALTEN`) |
| **OFFEN** | Loot still waiting to be rolled, where it is and its status |
| **DIESER RAID** | Who got what this raid (item, recipient, spec) and your items so far; **<** / **>** show earlier raids |
| **BIS** | Recommended items for your spec, slot by slot (below) |

A roll on a wishlisted item opens the window on **OFFEN**. Every header button
and tab has a tooltip.

**Size and scale** (2.1.0, for high- and low-resolution clients): drag the
grip in the lower right corner to make the window larger, up to the screen's
edges (500 x 440 is the smallest); every list then shows more rows. **- / +**
beside it (or `/wish scale <percent>`) scale the whole window, 60-150%. Both
are saved for all your characters; `/wish reset` brings back the middle of the
screen, 500 x 440 and 100%.

## The BIS tab

**BIS** recommends Icecrown Citadel and Ruby Sanctum items for your spec: the
first item of a slot is the first choice, the ones below it are alternatives.
Each row says where the item drops and whether you wear it (`GETRAGEN`), have
it in your bags or bank (`IM BESITZ`) or already want it (`AUF DER LISTE`).
**HINZUFÜGEN** puts an item on your wishlist as main spec.

It is only a recommendation: you are asked to roll on an item only after you
added it. Three buttons at the top choose the list:

- **Spec**: your active talents decide (`erkannt`); a click goes through the
  specs of your class, and after the last one the tab follows your talents again.
- **PRE-BIS / BIS**: Icecrown Citadel normal, or Icecrown Citadel and Ruby
  Sanctum heroic.
- **10 / 25 SPIELER**: the items of that raid size.

The lists compare public sources (named in `BisLists.lua`); they know nothing
about your hit rating or your other gear. A slot without a fitting drop in the
chosen raid is not listed, which happens most with 10 players.

## Importing the wishlist

On the guild website, copy your wishlist export, click **IMPORT** (or
`/wish import`), paste it (Ctrl+V) and press **IMPORT WISHLIST**. An import
replaces the previous list. An export made for another character is refused,
so an alt never rolls on a main's list.

The website exports one character's list:

```text
WL2;<character>;<export time, Unix seconds>;<EP balance>
<item ID>;<ms|os>;<enhanced 0/1>;<rank>;<note>
```

```text
WL2;Thorgar;1792130000;70
50415;ms;1;1;BiS weapon
52027;ms;0;2;
50074;os;0;3;for my off spec
```

- `ms` rolls main spec (`/rnd 100`), `os` off spec (`/rnd 99`).
- `enhanced` 1 rolls main spec 1+X..100+X with X = min(EP balance, 50), the
  website's rule: with 70 EP that is 51-150, with 20 EP 21-120. Off spec
  cannot be enhanced. After an enhanced win the addon lowers its copy of the
  balance by X until the next export; the website deducts X from the raid's
  loot export.
- On the website, set spec and Enhanced per item on the character page and
  press "Für Addon exportieren".
- `rank` orders the list (1 first); the note is shown in the roll prompt.
- Lines that break these rules are skipped and counted in the import message.

## Editing in the addon

Click **EDIT** (or use `/wish edit`) to add an item without a website export.
Search the built-in WotLK raid catalogue by an English or German item name.
Choose a raid and item quality from the drop-down menus beside the search
field, then click a result to select it. Hover a result to see its normal item
tooltip.
Choose **MS** or **OS**, optionally enable Enhanced for MS, add a note, and
save. Results show the source raid and scroll with the mouse wheel. Manual
numeric item ID entry remains available as a
fallback. Click **SETTINGS** to set this character's current **Enhance points**
balance and chat roll reminders. Setting points replaces the previous balance
and clears locally tracked Enhanced spending; only Enhanced wins after that
count against it. **SAVE SETTINGS** saves the whole page, **CANCEL** drops every
change. Click an existing wishlist row to change or delete it; changing its
item ID replaces the item, and an item already on the list is refused. Manual and catalogue changes are shared with RaidLedger
just like an import.

### Raid catalogue data and attribution

The fixed catalogue contains 1,802 distinct epic and legendary item IDs (no
trash or world drops below epic) from Naxxramas, Obsidian
Sanctum, Eye of Eternity, Ulduar, Trial of the Crusader, Onyxia's Lair,
Icecrown Citadel and Ruby Sanctum. It is generated from the GPL-2.0
[AzerothCore WotLK world database at commit a34acdc9fce76de45986aed09677c79bdef2aa5d](https://github.com/azerothcore/azerothcore-wotlk/tree/a34acdc9fce76de45986aed09677c79bdef2aa5d/data/sql/base/db_world):
`item_template`, `item_template_locale`, creature and gameobject spawns and
templates, and their loot/reference templates. `Catalogue.lua` is the shipped
output; `tools/generate_raidwishlist_catalogue.py` reproduces it from that
source revision. The catalogue includes scripted encounter entries as well as
map-spawned creatures and raid chests.

## Rolling

When the raid lead's RaidLedger starts a roll on an item from your list,
a prompt appears at the top of the screen: **ROLL MS 21-120** (your wishlist's
spec and EP) or **SKIP**. It closes when the roll ends.

**AUTO-ROLL** (button, or `/wish auto on|off`) rolls for you instead, about a
second after the roll starts, for example while you are away from the keyboard.

Either way the addon rolls at most once per roll (the ledger only counts your
first roll) and joins a tie-break only if you are one of the tied players.
It answers a roll started by any raider's RaidLedger, also one that still
holds an older raid; only the newest raid fills **THIS RAID** and **OPEN**. It
also rolls on items you already received this raid (some items are wanted
twice); the prompt then says **already received**.

### Chat announcements without RaidLedger

Click **SETTINGS** to configure announcements from another loot addon or from
chat. The reminder is off until you switch it on there (**CHAT REMINDER**) or
with `/wish remind on`. Once on, RaidWishlist reacts when the master looter
posts an item from your wishlist in party chat, raid chat or a raid warning. No
keyword is needed by default; enter keywords (for example `roll, würfel`) to
react only to lines that contain one of them, and clear the field to need none
again. Every such line is a new roll: when the master looter posts the same
line again (for example `t [item] 2` for each copy), the prompt opens again,
or auto-roll rolls again. Without master loot (for example group loot for trash), "only the master
looter" means the raid lead and the assistants (in a party, its leader). This
restriction is configurable too. Keywords count
only outside item links, so `[Trollbane]` never counts as `roll`. RaidLedger's own
`[Loot]` announcements are ignored: RaidLedger starts its rolls directly.

## Open items

**OFFEN** (open items) lists loot that is still waiting to be rolled: items on the
corpse, items the master looter keeps for a later roll, and items parked with
another raider (e.g. unique items), with where they are and their status:
`OPEN`, `ROLLING NOW` or `WON: <name>`. Items on your wishlist are marked
`WISHLIST`. An item parked with you is not yours yet: you still get the prompt
or auto-roll when it is rolled.

**Roll in advance** (2.6.0): click an item in OFFEN to choose what to roll on
it: **MAIN SPEC 1-100**, **OFF SPEC 1-99**, **ENHANCED** (type 1-50 points,
rolls 1+X to 100+X) or **FOCUS 101-200**, or **NO ROLL** to clear it. Only the
rolls the raid's roll mode allows are offered (the raid lead sets it in
RaidLedger: normal, enhanced or focus; focus only while you have won fewer than
2 items with focus rolls this raid). The row shows your choice (`AUTO MS`).
When the master looter's RaidLedger rolls the item, RaidWishlist rolls your
choice by itself, also with auto-roll off and before your wishlist entry, and
for every copy of the item in this raid. A new raid clears all choices.

## This raid

**DIESER RAID** shows every award the raid lead's ledger shares: item,
recipient and spec, with removed awards greyed out. Your items and items on
your wishlist are highlighted; hover a row for the item tooltip. The header
shows your own tally this raid, items and tokens as separate lists (main spec
and off spec each), which decides close rolls. An item the master looter holds for you
counts as yours, and its wishlist entry shows **RECEIVED**.

After a login or `/reload` the addon asks the group for this raid's awards
(`/wish sync` asks again). A newer raid replaces the list automatically. When
`/wish sync` brings an older raid (for example last Monday's, held by another
raider's ledger), chat says so and a question offers to show that raid's loot
instead; a newer raid replaces it again later.

**Past raids** (2.5.0): a raid that a newer one replaces is kept with its
awards. **<** and **>** at the top of DIESER RAID step back to earlier raids
(the heading names the raid's date) and forward again; leaving the tab goes
back to this raid. Only this raid decides **RECEIVED**, the tally in the
header (hidden while an earlier raid is shown) and roll prompts. When the raid
lead's RaidLedger continues an older raid, a question asks whether to follow
it. A raid that a RaidLedger shares from its VERLAUF is kept as a past raid
too, and chat says who shared it. **SETTINGS** > **PAST RAIDS** > **Keep** sets
how many raids stay (20 by default, at least 1).

Disenchanted and guild-bank items show **DE** and **BANK**; they count for
nobody.

## Sharing your wishlist with the raid lead

Your wishlist (items, main or off spec, Enhanced, order) goes to the raid
lead's RaidLedger: after an import, after a login, and whenever a ledger
asks. The raid lead then sees how many raiders want a drop and who. Notes stay
private. `/wish share off` stops sharing; `/wish share on` starts it again.

## Commands

| Command | Effect |
| --- | --- |
| `/wish` | Show or hide the window |
| `/wish import` | Paste a wishlist export |
| `/wish edit` | Add a wishlist item without an export |
| `/wish auto on` / `off` | Roll automatically / show the roll prompt |
| `/wish sync` | Ask the raid lead's ledger for this raid's awards |
| `/wish share on` / `off` | Share your wishlist with the raid lead's ledger (on by default) |
| `/wish remind on` / `off` | Open the roll prompt for chat announcements (off by default) |
| `/wish remind all` / `master` | Chat roll reminders from all group members / only the master looter (default) |
| `/wish minimap on` / `off` | Show / hide the minimap button |
| `/wish color` / `color reset` | Pick the window color / back to the default |
| `/wish look flat` / `look classic` | The addon's own look / Blizzard's windows and red buttons (also in SETTINGS) |
| `/wish scale <percent>` | Window scale, 60-150% |
| `/wish reset` | Window back to the middle, default size and scale |
