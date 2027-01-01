-- Texts are keyed by their English wording, which is also the fallback: any
-- client that is not German shows the key itself. German clients (deDE) get the
-- table below. Keep format specifiers (%s, %d) in the same order.
local _, ns = ...
local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L

if GetLocale() ~= "deDE" then return end

-- Window
L["EXPORT"] = "EXPORT"
L["MASTER LOOT ITEMS"] = "BEUTE DES PLÜNDERMEISTERS"
L["MASTER LOOT ITEMS  (%d OPEN)"] = "BEUTE DES PLÜNDERMEISTERS  (%d OFFEN)"
L["with %s"] = "bei %s"
L["Open the master loot window\nPlayers can then use /rnd"] = "Beutefenster als Plündermeister öffnen\nDann können alle /rnd würfeln"
L["AWARD SELECTED LOOT"] = "AUSWAHL VERGEBEN"
L["Select an active roll"] = "Einen Gegenstand auswählen"
L["No player rolls recorded"] = "Noch keine Würfe"
L["RECIPIENT NAME"] = "EMPFÄNGER"
L["RECORD AWARD"] = "ERFASSEN"
L["PARK"] = "PARKEN"
L["ROLL"] = "WÜRFELN"
L["ASSIGN"] = "ZUWEISEN"
L["START ROLL"] = "WÜRFELN STARTEN"
L["LATER ROLL AT ..."] = "SPÄTER WÜRFELN BEI ..."
L["CLOSE"] = "SCHLIESSEN"
L["ALL (%d)"] = "ALLE (%d)"
L["PASS"] = "PASST"
L["ROLLS"] = "WÜRFE"
L["ROLLS (SCROLL)"] = "WÜRFE (SCROLLEN)"
L["  (corrected)"] = "  (korrigiert)"
L["%s has no counted roll on award #%d."] = "%s hat keinen gezählten Wurf in Vergabe #%d."
L["award #%d is not with a player; change it by hand."] = "Vergabe #%d liegt bei keinem Spieler; bitte von Hand ändern."
L["Award #%d: no valid roll is left; decide who gets it (DE, BANK or another recipient)."] =
    "Vergabe #%d: kein gültiger Wurf mehr; bitte entscheiden (DE, BANK oder anderer Empfänger)."
L["Award #%d: %s and %s tie; decide who gets it."] = "Vergabe #%d: Gleichstand zwischen %s und %s; bitte entscheiden."
L["MAIN SPEC"] = "MAIN-SPEC"
L["ENHANCED..."] = "ENHANCED ..."
L["OFF SPEC"] = "SECOND-SPEC"
L["DOES NOT COUNT"] = "ZÄHLT NICHT"
L["passed"] = "gepasst"
L["not counted"] = "zählt nicht"
L["[Loot] %s - %s passes."] = "[Loot] %s - %s passt."
L["[Loot] %s - %s's roll does not count."] = "[Loot] %s - der Wurf von %s zählt nicht."
L["[Loot] %s - %s's roll counts as %s (%d)."] = "[Loot] %s - der Wurf von %s zählt als %s (%d)."
L["%s has no counted roll on the selected item."] = "%s hat keinen gezählten Wurf auf den gewählten Gegenstand."
L["a free BoE roll only takes /rnd 100; pass or none only."] = "ein freier BoE-Wurf nimmt nur /rnd 100: nur pass oder none."
L["usage: /ledger pass <name>"] = "Aufruf: /ledger pass <Name>"
L["usage: /ledger count <name> ms|fr|os|none|allow|enh <0-50>"] = "Aufruf: /ledger count <Name> ms|fr|os|none|allow|enh <0-50>"
L["Points for %s's enhanced roll (1+X to 100+X, X 0-50; 0 = plain main spec):"] =
    "Punkte für den Enhanced-Wurf von %s (1+X bis 100+X, X 0-50; 0 = normaler Main-Spec):"
L["  - corrected, rolled %s"] = "  - korrigiert, gewürfelt: %s"
L["/ledger pass <name> - the player passes: the next-best roll wins"] =
    "/ledger pass <Name> - der Spieler passt: der nächstbeste Wurf gewinnt"
L["/ledger count <name> ms|fr|os|none|allow|enh <0-50> - change how a roll on the selected item counts (allow: a late roll)"] =
    "/ledger count <Name> ms|fr|os|none|allow|enh <0-50> - ändern, wie ein Wurf auf den gewählten Gegenstand zählt (allow: ein später Wurf)"
L["GROUP %d"] = "GRUPPE %d"
L["RECENT AWARDS"] = "LETZTE VERGABEN"
L["CLEAR"] = "LEEREN"
L["GIVEN"] = "VERGEBEN"
L["HELD BY YOU"] = "BEI DIR"
L["HELD"] = "BEIM PM"
L["MANUAL"] = "MANUELL"
L["REMOVED"] = "ENTFERNT"
L["OPEN"] = "OFFEN"
L["CLICK AN AWARD FOR ITS ROLLS OR TO CHANGE ITS RECIPIENT  |  /ledger help"] = "VERGABE ANKLICKEN: WÜRFE ANSEHEN, EMPFÄNGER ÄNDERN  |  /ledger help"
L["WEBSITE EXPORT  (%s LOOT)"] = "EXPORT FÜR DIE WEBSEITE  (%s LOOT)"
L["NEW RAID"] = "NEUER RAID"
L["BACK"] = "ZURÜCK"
L["AWARDS (%d)"] = "VERGABEN (%d)"
L["%d HELD BY YOU  |  SCROLL FOR MORE"] = "%d BEI DIR  |  SCROLLEN FÜR MEHR"
L["SCROLL FOR MORE"] = "SCROLLEN FÜR MEHR"
L["#%d  %s  |  %s  ->  %s  (%d rolls)"] = "#%d  %s  |  %s  ->  %s  (%d Würfe)"
L["No awards recorded in this ledger."] = "Noch keine Vergaben erfasst."
L["NOW: %s (%s)"] = "JETZT: %s (%s)"
L["NOW: %s"] = "JETZT: %s"
L["RESTORE + SET"] = "WIEDERHERSTELLEN"
L["CHANGE RECIPIENT"] = "EMPFÄNGER ÄNDERN"
L["GIVE + RECORD"] = "GEBEN + ERFASSEN"
L["WINNER: %s (%d)"] = "GEWINNER: %s (%d)"
L["%d rolls  |  %ds remaining"] = "%d Würfe  |  noch %ds"
L["%d player rolls recorded"] = "%d Würfe erfasst"
L["ROLLS FOR AWARD #%d  (%d, SCROLL)"] = "WÜRFE ZU VERGABE #%d  (%d, SCROLLEN)"
L["ROLLS FOR AWARD #%d"] = "WÜRFE ZU VERGABE #%d"
L["  (tie-break %d)"] = "  (Stechen %d)"
L["  - ignored: %s"] = "  - ignoriert: %s"
L["  - won"] = "  - gewonnen"
L["re-roll"] = "zweiter Wurf"
L["not in tie-break"] = "nicht im Stechen"
L["Awarded without a /rnd roll"] = "Ohne /rnd-Wurf vergeben"
L["Rolls were not recorded\nfor this older award"] = "Zu dieser älteren Vergabe\nwurden keine Würfe erfasst"
L["%d ROLLS"] = "%d WÜRFE"
L["Unknown item"] = "Unbekannter Gegenstand"

-- Tooltips
L["%s this raid: items %d MS / %d OS, tokens %d MS / %d OS"] = "%s in diesem Raid: Items %d MS / %d OS, Tokens %d MS / %d OS"
L["  (token)"] = "  (Token)"
L["Award #%d: %s (%s)"] = "Vergabe #%d: %s (%s)"
L["Award #%d: %s"] = "Vergabe #%d: %s"
L["Roll %d, %s"] = "Wurf %d, %s"
L["spec unknown"] = "Spec unbekannt"

-- Raid announcements
L["main spec"] = "Main-Spec"
L["off spec"] = "Second-Spec"
L["1 item"] = "1 Item"
L["%d items"] = "%d Items"
L["1 token"] = "1 Token"
L["%d tokens"] = "%d Tokens"
L[" and "] = " und "
L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec (enhanced: 1+X to 100+X, X up to 50), /rnd 99 off spec."] =
    "[Loot] %s - jetzt /rnd! %d Sekunden. /rnd 100 Main-Spec (Enhanced: 1+X bis 100+X, X höchstens 50), /rnd 99 Second-Spec."
L["[Loot] %s - nobody wanted it."] = "[Loot] %s - wollte niemand."
L["NOBODY"] = "NIEMAND"
L["%d MS / %d OS items"] = "%d MS / %d OS Items"
L["%d MS / %d OS tokens"] = "%d MS / %d OS Tokens"
L["[Loot] %s - tie between %s (%d)! %s: /rnd again, %d seconds."] = "[Loot] %s - Gleichstand zwischen %s (%d)! %s: nochmal /rnd, %d Sekunden."
L["[Loot] %s won by %s (%d) - %s%s, %s so far."] = "[Loot] %s gewonnen von %s (%d) - %s%s, bisher %s."
L[" %s (%d) has more items this raid."] = " %s (%d) hat in diesem Raid mehr Items."
L["[Loot] %s - %d seconds left."] = "[Loot] %s - noch %d Sekunden."
L["[Loot] %s is parked with %s until it is rolled."] = "[Loot] %s wird bis zum Auswürfeln von %s verwahrt."
L["[Loot] %s goes to %s%s%s."] = "[Loot] %s geht an %s%s%s."
L["corrected"] = "korrigiert"
L["pick it up from %s"] = "bei %s abholen"

-- Status line
L["%d-second raid roll started."] = "%d-Sekunden-Wurf gestartet."
L["Select a master-loot item before starting a roll."] = "Vor dem Würfeln einen Gegenstand aus der Beute auswählen."
L["Gave #%d to %s; waiting for the loot message."] = "#%d an %s gegeben; warte auf die Beutemeldung."
L["Giving %s to %s; waiting for loot confirmation."] = "%s an %s vergeben; warte auf die Beutebestätigung."
L["Award #%d confirmed: %s received the item."] = "Vergabe #%d bestätigt: %s hat den Gegenstand erhalten."
L["Award #%d now goes to %s."] = "Vergabe #%d geht jetzt an %s."
L["Award #%d removed; the export keeps it as deleted."] = "Vergabe #%d entfernt; der Export führt sie als gelöscht."
L["Award #%d goes to %s (%s)."] = "Vergabe #%d geht an %s (%s)."
L["Restore the award before parking it."] = "Die Vergabe erst wiederherstellen, dann parken."
L["Award #%d is open, held by %s until it is rolled."] = "Vergabe #%d ist offen; %s verwahrt sie bis zum Auswürfeln."
L["Select a loot item to park."] = "Einen Gegenstand zum Parken auswählen."
L["%s cannot receive this item (not a master-loot candidate)."] = "%s kann diesen Gegenstand nicht erhalten (nicht in der Plündermeister-Liste)."
L["Enter the new recipient's name."] = "Namen des neuen Empfängers eingeben."
L["Select a loot roll before recording an award."] = "Vor dem Erfassen einen Gegenstand auswählen."
L["Choose or enter a recipient name."] = "Empfänger anklicken oder Namen eingeben."
L["Award #%d recorded for %s."] = "Vergabe #%d für %s erfasst."
L["No awards to export yet."] = "Noch keine Vergaben zum Exportieren."
L["Export selected: press Ctrl+C and paste it into the raid website's loot import."] = "Export markiert: Strg+C drücken und im Loot-Import der Raid-Webseite einfügen."
L["Start a new raid for the whole group? Every ledger in the group keeps the current raid under HISTORY."] =
    "Neuen Raid für die ganze Gruppe beginnen? Jedes Ledger der Gruppe behält den aktuellen Raid unter VERLAUF."
L["Start a new raid? The current raid is kept under HISTORY."] = "Neuen Raid beginnen? Der aktuelle Raid bleibt unter VERLAUF erhalten."

-- Chat
L["no award #%s."] = "keine Vergabe #%s."
L["award #%d exists %d times. Write which one you mean:"] = "Vergabe #%d gibt es %d-mal. Schreib dazu, welche du meinst:"
L["give a name or target the recipient."] = "Namen angeben oder den Empfänger anvisieren."
L["%s's ledger holds another raid; it is kept under HISTORY. Yours stays the current raid."] =
    "Das Buch von %s gehört zu einem anderen Raid; er wird unter VERLAUF gespeichert. Dein Raid bleibt der aktuelle."
L["%s's ledger holds another raid. Make it your current raid? Yours is kept under HISTORY."] =
    "Das Buch von %s gehört zu einem anderen Raid. Zu deinem aktuellen Raid machen? Deiner bleibt unter VERLAUF erhalten."
L["now following %s's raid; asked the group for its awards."] = "folgt jetzt dem Raid von %s; die Gruppe wurde nach dessen Vergaben gefragt."
L["now following %s's raid; yours is kept under HISTORY."] = "folgt jetzt dem Raid von %s; deiner bleibt unter VERLAUF erhalten."
L["new raid: the award ledger is empty; the last raid is kept under HISTORY."] = "neuer Raid: das Buch ist leer; der letzte Raid bleibt unter VERLAUF erhalten."
L["raid of %s deleted from your ledger."] = "Raid vom %s aus deinem Buch gelöscht."
L["the raid of %s is the current raid again."] = "der Raid vom %s ist wieder der aktuelle Raid."
L["HISTORY keeps the last %d raids."] = "VERLAUF behält die letzten %d Raids."
L["usage: /ledger keep <number> (at least 1)"] = "Aufruf: /ledger keep <Anzahl> (mindestens 1)"
L["Continue the raid of %s? The current raid is kept under HISTORY."] = "Den Raid vom %s fortsetzen? Der aktuelle Raid bleibt unter VERLAUF erhalten."
L["Delete the raid of %s from your ledger? Other players keep their copy."] = "Den Raid vom %s aus deinem Buch löschen? Die anderen Spieler behalten ihre Kopie."
L["usage: /ledger set <#> [name]"] = "Aufruf: /ledger set <#> [Name]"
L["usage: /ledger del <#>"] = "Aufruf: /ledger del <#>"
L["usage: /ledger spec <#> ms|fr|os|none|enh <0-50>"] = "Aufruf: /ledger spec <#> ms|fr|os|none|enh <0-50>"
L["usage: /ledger raid <id>"] = "Aufruf: /ledger raid <ID>"
L["award #%d counts for %s."] = "Vergabe #%d zählt für %s."
L["no tally"] = "zählt nicht"
L["asked the group's ledgers for this raid's awards."] = "die Bücher der Gruppe nach den Vergaben dieses Raids gefragt."
L["not in a group: nothing to sync."] = "nicht in einer Gruppe: nichts abzugleichen."
L["tokens this raid:"] = "Tokens in diesem Raid:"
L["no items counted this raid yet."] = "in diesem Raid noch keine Items gezählt."
L["%s: %d main spec, %d off spec%s"] = "%s: %d Main-Spec, %d Second-Spec%s"
L[" (tokens)"] = " (Tokens)"
L["raid ID %s."] = "Raid-ID %s."
L["BoE"] = "BoE"
L["[Loot] %s - free BoE roll for any character! /rnd 100, %d seconds."] = "[Loot] %s - freier BoE-Wurf für jeden Charakter! /rnd 100, %d Sekunden."
L["[Loot] %s - free BoE roll won by %s (%d)."] = "[Loot] %s - freier BoE-Wurf gewonnen von %s (%d)."
L["%d-second free BoE roll started."] = "%d-Sekunden-BoE-Wurf gestartet."
L["a roll is already running for this item."] = "für diesen Gegenstand läuft bereits ein Wurf."
L["Nobody rolled on %s. Post it again now as a free BoE roll for any character? (Later: select it and /ledger free)"] =
    "Niemand hat auf %s gewürfelt. Jetzt als freien BoE-Wurf für jeden Charakter erneut posten? (Später: auswählen und /ledger free)"
L["NOW"] = "JETZT"
L["LATER"] = "SPÄTER"
L["/ledger free - post the selected item again: free BoE roll for any character (/rnd 100)"] =
    "/ledger free - gewählten Gegenstand erneut posten: freier BoE-Wurf für jeden Charakter (/rnd 100)"
L["roll timer: %d seconds, tie-break: %d seconds."] = "Wurfzeit: %d Sekunden, Gleichstand: %d Sekunden."
L["usage: /ledger timer [seconds] [tie-break seconds] (roll %d-%d, tie-break %d-%d), or /ledger timer reset"] =
    "Aufruf: /ledger timer [Sekunden] [Gleichstand-Sekunden] (Wurf %d-%d, Gleichstand %d-%d) oder /ledger timer reset"

-- /ledger help
L["/ledger - show or hide the ledger"] = "/ledger - Buch zeigen oder verbergen"
L["/ledger start - start a %d s /rnd roll for the selected item"] = "/ledger start - %d s /rnd-Wurf für den gewählten Gegenstand starten"
L["/ledger timer [seconds] [tie-break seconds] - roll lengths for new rolls; /ledger timer reset"] =
    "/ledger timer [Sekunden] [Gleichstand-Sekunden] - Wurfzeiten für neue Würfe; /ledger timer reset"
L["/ledger set <#> [name] - change the recipient of award #, or to your target"] = "/ledger set <#> [Name] - Empfänger von Vergabe # ändern (ohne Name: dein Ziel)"
L["/ledger del <#> - remove award # (exported as deleted)"] = "/ledger del <#> - Vergabe # entfernen (Export: gelöscht)"
L["/ledger spec <#> ms|fr|os|none|enh <0-50> - set which tally award # counts for"] = "/ledger spec <#> ms|fr|os|none|enh <0-50> - festlegen, wofür Vergabe # zählt"
L["/ledger tally - items per player this raid (main spec / off spec)"] = "/ledger tally - Items pro Spieler in diesem Raid (Main-/Second-Spec)"
L["/ledger raid <id> - set the website raid ID"] = "/ledger raid <ID> - Raid-ID der Webseite setzen"
L["/ledger export - show the website export"] = "/ledger export - Export für die Webseite zeigen"
L["/ledger sync - ask the group's other ledgers for this raid's awards"] = "/ledger sync - andere Bücher der Gruppe nach den Vergaben fragen"
L["/ledger newraid (or CLEAR) - start the next raid, the last one is kept under HISTORY; add confirm to skip the question"] =
    "/ledger newraid (oder LEEREN) - nächsten Raid beginnen, der letzte bleibt unter VERLAUF; mit confirm ohne Rückfrage"
L["/ledger keep <number> - how many finished raids HISTORY keeps"] = "/ledger keep <Anzahl> - wie viele beendete Raids VERLAUF behält"
L["/ledger clear - drop all active rolls;  /ledger reset - the window back to the middle, normal size and scale"] =
    "/ledger clear - alle offenen Würfe verwerfen;  /ledger reset - Fenster mittig, in normaler Größe und Skalierung"

-- Disenchant and guild bank
L["DE"] = "DE"
L["BANK"] = "BANK"
L["DISENCHANT"] = "ENTZAUBERN"
L["DISENCHANT (%s)"] = "ENTZAUBERN (%s)"
L["GUILD BANK"] = "GILDENBANK"
L["[Loot] %s will be disenchanted (%s)."] = "[Loot] %s wird entzaubert (%s)."
L["[Loot] %s goes to the guild bank (%s)."] = "[Loot] %s geht in die Gildenbank (%s)."
L["Award #%d: %s (%s)."] = "Vergabe #%d: %s (%s)."
L["Select a loot item first."] = "Zuerst einen Gegenstand auswählen."
L["Disenchant: give it to the name in the box (or keep it); counts for nobody"] =
    "Entzaubern: an den Namen im Feld geben (sonst an dich); zählt für niemanden"
L["Guild bank: give it to the name in the box (or keep it); counts for nobody"] =
    "Gildenbank: an den Namen im Feld geben (sonst an dich); zählt für niemanden"

-- Members' wishlists
L["WL %d"] = "WL %d"
L["  [WL #%d]"] = "  [WL #%d]"
L["On %d wishlists:"] = "Auf %d Wunschlisten:"
L["  %s - %s, #%d%s"] = "  %s - %s, #%d%s"
L[", enhanced"] = ", Enhanced"
L["On nobody's wishlist."] = "Auf keiner Wunschliste."

-- Raid setup (Raid.lua, taken over from RaidSync)
L["RAID"] = "RAID"
L["RAID SETUP"] = "RAID-AUFSTELLUNG"
L["Paste the website's invite list (Raid > Aufstellung > Einladungen für Addon):"] =
    "Einladungsliste der Webseite einfügen (Raid > Aufstellung > Einladungen für Addon):"
L["READ"] = "EINLESEN"
L["INVITE ALL"] = "ALLE EINLADEN"
L["RETRY MISSING"] = "FEHLENDE ERNEUT"
L["BENCH: NO"] = "ERSATZBANK: NEIN"
L["BENCH: YES"] = "ERSATZBANK: JA"
L["SORT GROUPS"] = "GRUPPEN SORTIEREN"
L["ATTENDANCE FOR THE WEBSITE"] = "TEILNAHME FÜR DIE WEBSEITE"
L["open"] = "offen"
L["invited"] = "eingeladen"
L["in raid"] = "im Raid"
L["declined"] = "abgelehnt"
L["not found"] = "nicht gefunden"
L["in another group"] = "in anderer Gruppe"
L["offline"] = "offline"
L["no answer"] = "keine Antwort"
L["bench"] = "Ersatzbank"
L["Raid #%d %s: %d / %d in the raid"] = "Raid #%d %s: %d / %d im Raid"
L["No invite list read yet."] = "Noch keine Einladungsliste eingelesen."
L["  inviting..."] = "  lädt ein..."
L["Paste the website's invite list first."] = "Zuerst die Einladungsliste der Webseite einfügen."
L["That is not the website's invite list."] = "Das ist keine Einladungsliste der Webseite."
L["skipped line: %s"] = "Zeile übersprungen: %s"
L["%d characters read for raid #%d."] = "%d Charaktere für Raid #%d eingelesen."
L["Read the website's invite list first."] = "Zuerst die Einladungsliste der Webseite einlesen."
L["Only the raid lead or an assistant can invite."] = "Nur Raidleiter oder Assistenten können einladen."
L["Nobody left to invite."] = "Niemand mehr einzuladen."
L["Inviting %d characters."] = "Lade %d Charaktere ein."
L["All invites sent."] = "Alle Einladungen verschickt."
L["Nobody seen in the raid yet."] = "Noch niemand im Raid gesehen."
L["Attendance selected: press Ctrl+C and paste it into the raid website's roster import."] =
    "Teilnahme markiert: Strg+C drücken und im Aufstellungs-Import der Raid-Webseite einfügen."
L["Sorting groups only works in a raid, as raid lead or assistant."] = "Gruppen sortieren geht nur im Raid, als Raidleiter oder Assistent."
L["%d players moved (tanks, healers, the rest)."] = "%d Spieler verschoben (Tanks, Heiler, Rest)."
L["Groups are already sorted."] = "Die Gruppen sind schon sortiert."
L["/ledger setup - invites, groups and attendance (RAID button)"] = "/ledger setup - Einladungen, Gruppen und Teilnahme (Knopf RAID)"
L["/ledger invite [missing] - invite the website's list (or retry the missing)"] =
    "/ledger invite [missing] - Liste der Webseite einladen (oder die Fehlenden erneut)"
L["/ledger groups - sort raid groups: tanks, healers, the rest"] = "/ledger groups - Raidgruppen sortieren: Tanks, Heiler, Rest"
L["/ledger attendance - export who was in the raid for the website"] = "/ledger attendance - Teilnahme für die Webseite exportieren"
L["The group did not become a raid: everyone must be level 10 or higher."] =
    "Die Gruppe wurde kein Schlachtzug: alle müssen mindestens Stufe 10 sein."

-- Minimap button
L["Click: open or close the ledger"] = "Klick: Ledger öffnen oder schließen"
L["Drag: move this button"] = "Ziehen: Knopf verschieben"
L["usage: /ledger minimap on|off"] = "Aufruf: /ledger minimap on|off"
L["minimap button shown."] = "Minimap-Knopf wird angezeigt."
L["minimap button hidden; /ledger minimap on brings it back."] = "Minimap-Knopf ausgeblendet; /ledger minimap on holt ihn zurück."
L["/ledger minimap on|off - show or hide the minimap button"] = "/ledger minimap on|off - Minimap-Knopf zeigen oder verbergen"

-- Rolls on items in the bags
L["usage: /ledger roll <item link> (or Alt+click the item in your bags)"] =
    "Aufruf: /ledger roll <Itemlink> (oder das Item in den Taschen mit Alt+Klick)"
L["only the master looter or the raid lead can start rolls."] = "nur der Plündermeister oder die Raidleitung kann Würfe starten."
L["%s is already being rolled."] = "Auf %s wird schon gewürfelt."
L["item %s is not in your bags."] = "Item %s ist nicht in deinen Taschen."
L["/ledger roll <item link or ID> - roll an item from your bags (or Alt+click it in your bags)"] =
    "/ledger roll <Itemlink oder ID> - auf ein Item aus deinen Taschen würfeln lassen (oder Alt+Klick in den Taschen)"

-- Calendar event from the invite list
L["CALENDAR EVENT"] = "KALENDER-TERMIN"
L["The invite list's date or time is not valid (YYYY-MM-DD;HH:MM)."] =
    "Datum oder Uhrzeit der Einladungsliste ist ungültig (JJJJ-MM-TT;HH:MM)."
L["This invite list has no date: export it again on the website."] =
    "Diese Einladungsliste hat kein Datum: bitte auf der Webseite neu exportieren."
L["The raid on %s is already over; the calendar only takes future events."] =
    "Der Raid am %s ist schon vorbei; der Kalender nimmt nur künftige Termine."
L["CREATE EVENT (%d)"] = "TERMIN ERSTELLEN (%d)"
L["%d invites ready: click CREATE EVENT (or /ledger calendar again) to add the event."] =
    "%d Einladungen bereit: TERMIN ERSTELLEN klicken (oder nochmal /ledger calendar), um den Termin anzulegen."
L["The calendar event is still being created."] = "Der Kalender-Termin wird gerade erstellt."
L["Creating the calendar event: inviting %d characters (about %d seconds)..."] =
    "Erstelle den Kalender-Termin: lade %d Charaktere ein (etwa %d Sekunden)..."
L["INVITING %d/%d..."] = "LADE EIN %d/%d..."
L["%d characters could not be invited (not found?)."] = "%d Charaktere konnten nicht eingeladen werden (nicht gefunden?)."
L["The calendar event is in the calendar: confirmed by the server."] =
    "Der Kalender-Termin steht im Kalender: vom Server bestätigt."
L["The calendar event did not show up in the calendar; check it with the calendar button."] =
    "Der Kalender-Termin ist nicht im Kalender aufgetaucht; bitte im Kalender nachsehen."
L["Raid #%d - invites from RaidLedger"] = "Raid #%d - Einladungen von RaidLedger"
L["Calendar event \"%s\" on %s created with %d invites."] = "Kalender-Termin \"%s\" am %s mit %d Einladungen erstellt."
L["%d characters not invited: the calendar takes 100 per event."] =
    "%d Charaktere nicht eingeladen: der Kalender nimmt 100 pro Termin."
L["/ledger calendar - calendar raid event from the invite list, everyone on it invited"] =
    "/ledger calendar - Kalender-Raidtermin aus der Einladungsliste, alle darauf eingeladen"

-- Calendar sync with the website (FR-RL-095)
L["signed up"] = "angemeldet"
L["unsure"] = "unsicher"
L["can't come"] = "kann nicht"
L["SYNC CALENDAR"] = "KALENDER ABGLEICHEN"
L["SYNCING..."] = "GLEICHE AB..."
L["SET STATUSES (%d)"] = "STATUS SETZEN (%d)"
L["ANSWERS FOR THE WEBSITE"] = "ANTWORTEN FÜR WEBSEITE"
L["Calendar: SYNC CALENDAR invites the missing, then sets the statuses."] =
    "KALENDER ABGLEICHEN lädt Fehlende ein und setzt dann die Status."
L["SYNC CALENDAR sets everyone's status in the event."] =
    "KALENDER ABGLEICHEN setzt den Status aller im Termin."
L["The calendar is still being synced."] = "Der Kalender wird gerade abgeglichen."
L["Looking for the calendar event..."] = "Suche den Kalender-Termin..."
L["Inviting %s..."] = "Lade %s ein..."
L["No calendar event for this list found: create it with CALENDAR EVENT first."] =
    "Kein Termin zu dieser Liste gefunden: zuerst mit KALENDER-TERMIN anlegen."
L["The calendar event did not open; try again."] = "Der Kalender-Termin ließ sich nicht öffnen; bitte nochmal versuchen."
L["The calendar event is no longer open: click SYNC CALENDAR again."] =
    "Der Termin ist nicht mehr offen: KALENDER ABGLEICHEN nochmal klicken."
L["You may not change this event: its creator has to make you a moderator."] =
    "Du darfst diesen Termin nicht ändern: der Ersteller muss dich zum Moderator machen."
L["%d invited. Now click SET STATUSES (%d)."] =
    "%d eingeladen. Jetzt STATUS SETZEN (%d) klicken."
L["Checking the statuses..."] = "Prüfe die Status..."
L["Calendar synced: %d invited, no status to set."] = "Kalender abgeglichen: %d eingeladen, kein Status zu setzen."
L["Calendar synced: %d invited, %d of %d statuses set."] = "Kalender abgeglichen: %d eingeladen, %d von %d Status gesetzt."
L["The game client blocked setting statuses: set them by hand in the calendar."] =
    "Der Spielclient hat das Setzen der Status blockiert: bitte im Kalender von Hand setzen."
L["Check the missing ones in the calendar and set them by hand if needed."] =
    "Die fehlenden im Kalender prüfen und bei Bedarf von Hand setzen."
L["Declined in game: %s (export the answers for the website)."] =
    "Im Spiel abgesagt: %s (Antworten für die Webseite exportieren)."
L["%d invites, %d accepted, %d declined."] =
    "%d Einladungen, %d Zusagen, %d Absagen."
L["Calendar answers selected: press Ctrl+C and paste them into the raid website's calendar import."] =
    "Kalender-Antworten markiert: Strg+C drücken und im Kalender-Import der Raid-Webseite einfügen."
L["Invite the missing into the existing calendar event; then a second click sets every status from the website's list"] =
    "Fehlende in den bestehenden Kalender-Termin einladen; ein zweiter Klick setzt dann alle Status nach der Liste der Webseite"
L["Who answered what in the calendar event, for the website's calendar import"] =
    "Wer im Kalender-Termin was geantwortet hat, für den Kalender-Import der Webseite"
L["/ledger calendar sync - invite the missing into the existing calendar event, then click SET STATUSES"] =
    "/ledger calendar sync - Fehlende in den bestehenden Kalender-Termin einladen, dann STATUS SETZEN klicken"
L["/ledger calendar export - the calendar answers for the website"] =
    "/ledger calendar export - die Kalender-Antworten für die Webseite"

-- Raid feedback 2026-10-19: token bundles, tooltips
L["WINNERS: %s"] = "GEWINNER: %s"
L["[Loot] %dx %s won by %s."] = "[Loot] %dx %s gewonnen von %s."
L["[Loot] %s - %d left: nobody wanted it."] = "[Loot] %s - %d übrig: wollte niemand."
L["This raid's awards appear here: click one for its rolls or to change it."] =
    "Hier stehen die Vergaben dieses Raids: anklicken zeigt die Würfe oder ändert die Vergabe."
L["Close the ledger (/ledger opens it again)"] = "Schließen (/ledger öffnet es wieder)"
L["The website export of this raid's awards (RS2 LOOT)"] = "Export der Vergaben dieses Raids für die Webseite (RS2 LOOT)"
L["Who gets the item: click a name or a roll, or type one"] = "Wer das Item bekommt: Namen oder Wurf anklicken oder eintippen"
L["Give this award to the name in the box"] = "Diese Vergabe an den Namen im Feld geben"
L["Give the selected item to the name in the box and record it"] = "Das ausgewählte Item an den Namen im Feld geben und erfassen"
L["Record the selected item for the name in the box (the loot window is closed)"] =
    "Das ausgewählte Item für den Namen im Feld erfassen (das Beutefenster ist zu)"
L["Start the roll for this open item"] = "Das Würfeln für dieses offene Item starten"
L["Hand the item to the name in the box (or keep it) until it is rolled later"] =
    "Das Item dem Namen im Feld geben (oder selbst behalten), bis später darauf gewürfelt wird"
L["The whole raid by group: click a name to pick them"] = "Der ganze Raid nach Gruppen: Namen anklicken wählt ihn aus"
L["Click: recipient. Right-click: pass or count the roll differently."] =
    "Klick: Empfänger. Rechtsklick: passen oder den Wurf anders werten."
L["Click: recipient"] = "Klick: Empfänger"
L["New raid: starts an empty award list; this raid is kept under HISTORY"] = "Neuer Raid: beginnt leere Vergaben; dieser Raid bleibt unter VERLAUF erhalten"
L["Back to the current raid's awards"] = "Zurück zu den Vergaben des aktuellen Raids"
L["CURRENT RAID"] = "AKTUELLER RAID"
L["RAID %s (%d)"] = "RAID %s (%d)"

-- VERLAUF tab (raid history)
L["HISTORY"] = "VERLAUF"
L["KEEP"] = "BEHALTEN"
L["No finished raids yet. NEW RAID keeps the current raid here."] = "Noch keine beendeten Raids. NEUER RAID legt den aktuellen hier ab."
L["SELECTED RAID"] = "AUSGEWÄHLTER RAID"
L["SHOW AWARDS"] = "VERGABEN ZEIGEN"
L["CONTINUE"] = "FORTSETZEN"
L["DELETE"] = "LÖSCHEN"
L["SHARE"] = "TEILEN"
L["Send this raid's awards to the group: their ledgers and wishlists keep it under their history"] = "Die Vergaben dieses Raids an die Gruppe senden: deren Bücher und Wunschlisten behalten ihn im Verlauf"
L["not in a group: nothing to share."] = "nicht in einer Gruppe: nichts zu teilen."
L["sharing the raid of %s: %d awards, about %d seconds."] = "teile den Raid vom %s: %d Vergaben, etwa %d Sekunden."
L["%s shared the raid of %s; it is kept under HISTORY."] = "%s hat den Raid vom %s geteilt; er bleibt unter VERLAUF erhalten."
L["FINISHED RAIDS (%d)"] = "BEENDETE RAIDS (%d)"
L["FINISHED RAIDS (%d, SCROLL)"] = "BEENDETE RAIDS (%d, SCROLLEN)"
L["%d awards"] = "%d Vergaben"
L["1 award"] = "1 Vergabe"
L["Select a raid on the left"] = "Links einen Raid auswählen"
L["Show its awards and export, continue it, or delete it."] = "Vergaben und Export zeigen, fortsetzen oder löschen."
L["recorded by %s  |  %s  |  raid ID %s"] = "erfasst von %s  |  %s  |  Raid-ID %s"
L["reset by %s"] = "zurückgesetzt von %s"
L["%s started a new raid for the whole group at %s; your raid is kept under HISTORY."] = "%s hat um %s einen neuen Raid für die ganze Gruppe begonnen; dein Raid bleibt unter VERLAUF."
L["new raid for the whole group: the award ledger is empty; the last raid is kept under HISTORY."] = "Neuer Raid für die ganze Gruppe: die Vergaben sind leer; der letzte Raid bleibt unter VERLAUF."
L["TALLY OF THIS RAID (%d)"] = "ZÄHLUNG DIESES RAIDS (%d)"
L["MS %d  OS %d"] = "MS %d  OS %d"
L["tok. MS %d  OS %d"] = "Tok. MS %d  OS %d"
L["Keep at least 1 raid."] = "Mindestens 1 Raid behalten."
L["Finished raids: their awards, tallies and exports; continue or delete one"] = "Beendete Raids: Vergaben, Zählung und Export; fortsetzen oder löschen"
L["How many finished raids are kept; the oldest go first. Press Enter to save."] = "Wie viele beendete Raids erhalten bleiben; die ältesten gehen zuerst. Mit Enter speichern."
L["Open this raid's awards in AWARDS: correct them there or build its export"] = "Die Vergaben dieses Raids unter VERGABEN öffnen: dort korrigieren oder exportieren"
L["Continue this raid (e.g. on a second evening): it becomes the current raid, the current one is kept here"] = "Diesen Raid fortsetzen (z. B. am zweiten Abend): er wird der aktuelle, der aktuelle bleibt hier"
L["Delete this raid from your ledger only; other players keep theirs"] = "Diesen Raid nur aus deinem Buch löschen; die anderen behalten ihn"
L["Back to the loot"] = "Zurück zur Beute"
L["Ctrl+C copies the export; paste it into the website's loot import"] =
    "Strg+C kopiert den Export; auf der Webseite beim Beute-Import einfügen"
L["The player passes: the next-best roll wins"] = "Der Spieler passt: der nächstbeste Wurf gewinnt"
L["Count it as main spec (1-100)"] = "Als Main-Spec werten (1-100)"
L["Count it as enhanced main spec: asks for the points"] = "Als Enhanced Main-Spec werten: fragt nach den Punkten"
L["Count it as off spec (1-99)"] = "Als Second-Spec werten (1-99)"
L["The roll does not count"] = "Der Wurf zählt nicht"
L["Rolls on the selected item. Click: recipient. Right-click: pass or count differently."] =
    "Würfe auf das ausgewählte Item. Klick: Empfänger. Rechtsklick: passen oder anders werten."
L["Open: %s holds it until it is rolled. Click it, then ROLL."] =
    "Offen: %s verwahrt es bis zum Auswürfeln. Anklicken, dann WÜRFELN."
L["Raid setup: the website's invite list, invites, raid groups and attendance"] =
    "Raid-Aufbau: Einladungsliste der Webseite, Einladungen, Raidgruppen und Anwesenheit"
L["Paste the website's invite list here (Ctrl+V), then READ"] =
    "Die Einladungsliste der Webseite hier einfügen (Strg+V), dann EINLESEN"
L["Read the pasted invite list"] = "Die eingefügte Einladungsliste einlesen"
L["Invite everyone on the list who is not in the raid yet"] = "Alle von der Liste einladen, die noch nicht im Raid sind"
L["Invite again whoever was offline, declined or did not answer"] =
    "Alle nochmal einladen, die offline waren, abgelehnt oder nicht geantwortet haben"
L["Also invite the players the website put on the bench"] = "Auch die Spieler einladen, die die Webseite auf die Bank gesetzt hat"
L["Create a calendar raid event for the list's date and time, everyone on it invited"] =
    "Einen Kalender-Raidtermin zu Datum und Uhrzeit der Liste anlegen, alle darauf eingeladen"
L["Who was in the raid, for the website's roster import"] = "Wer im Raid war, für den Roster-Import der Webseite"
L["Ctrl+C copies the text; paste it into the website"] = "Strg+C kopiert den Text; auf der Webseite einfügen"
L["Sort the raid groups: tanks, healers, then the rest"] = "Raidgruppen sortieren: Tanks, Heiler, dann der Rest"

-- Editors and addon users (SETTINGS)
L["SETTINGS"] = "EINSTELLUNGEN"
L["EDITORS: MAY START ROLLS, AWARD AND CORRECT"] = "EDITOREN: DÜRFEN WÜRFELN LASSEN, VERGEBEN, KORRIGIEREN"
L["The raid leader is always an editor. Click a name to remove it. Shared with the group."] =
    "Die Raidleitung ist immer Editor. Klick auf einen Namen entfernt ihn. Wird mit der Gruppe geteilt."
L["ADD"] = "HINZUFÜGEN"
L["+ TARGET"] = "+ ZIEL"
L["CHECK"] = "PRÜFEN"
L["LOOT: GROUP"] = "BEUTE: GRUPPE"
L["LOOT: MASTER"] = "BEUTE: PLÜNDERMEISTER"
L["LOOT: MASTER (%s)"] = "BEUTE: PLÜNDERMEISTER (%s)"
L["LOOT: OTHER"] = "BEUTE: ANDERE"
L["! LOOT: GROUP > MASTER"] = "! BEUTE: GRUPPE > PLÜNDERMEISTER"
L["! LOOT: MASTER > GROUP"] = "! BEUTE: PLÜNDERMEISTER > GRUPPE"
L["! LOOT: OTHER > MASTER"] = "! BEUTE: ANDERE > PLÜNDERMEISTER"
L["Click to switch between master loot and group loot; drag to move"] =
    "Klick wechselt zwischen Plündermeister und Gruppenplündern; ziehen verschiebt"
L["LOOT BUTTON: ON"] = "BEUTE-KNOPF: AN"
L["LOOT BUTTON: OFF"] = "BEUTE-KNOPF: AUS"
L["Show a button when the loot method does not fit a boss fight"] =
    "Zeigt einen Knopf, wenn die Beuteart nicht zum Bosskampf passt"
L["usage: /ledger lootbutton on|off|show"] = "Verwendung: /ledger lootbutton on|off|show"
L["/ledger lootbutton on|off|show - the loot method button"] =
    "/ledger lootbutton on|off|show - der Knopf für die Beuteart"
L["WHISPER INVITES: LIST"] = "FLÜSTER-EINLADUNG: LISTE"
L["WHISPER INVITES: ALL"] = "FLÜSTER-EINLADUNG: ALLE"
L["WHISPER INVITES: OFF"] = "FLÜSTER-EINLADUNG: AUS"
L["Whisper invites: OFF, LIST (players on the invite list) or ALL (everyone who whispers the word in the box)"] =
    "Flüster-Einladung: AUS, LISTE (Spieler von der Einladungsliste) oder ALLE (jeder, der dir das Wort aus dem Feld flüstert)"
L["The raid is full."] = "Der Raid ist leider voll."
L["whisper word: %s"] = "Flüster-Wort: %s"
L["usage: /ledger whisper off|list|open  or  /ledger whisper word <word>"] =
    "Verwendung: /ledger whisper off|list|open  oder  /ledger whisper word <Wort>"
L["/ledger whisper off|list|open, /ledger whisper word <word> - whisper invites"] =
    "/ledger whisper off|list|open, /ledger whisper word <Wort> - Flüster-Einladung"
L["The word players whisper you for an invite (empty: inv)"] =
    "Das Wort, das Spieler dir für eine Einladung flüstern (leer: inv)"
L["Green: RaidLedger  |  blue: RaidWishlist only  |  grey: no addon  |  gold: editor  |  !: another raid (hover)"] =
    "Grün: RaidLedger  |  blau: nur RaidWishlist  |  grau: kein Addon  |  gold: Editor  |  !: anderer Raid (zeigen)"
L["raid unknown (an older RaidLedger)"] = "Raid unbekannt (ein älteres RaidLedger)"
L["no raid yet"] = "noch kein Raid"
L["not on the master looter's raid"] = "nicht auf dem Raid des Plündermeisters"
L["! %d not on the master looter's raid"] = "! %d nicht auf dem Raid des Plündermeisters"
L["Not in a group: your ledger is yours."] = "Nicht in einer Gruppe: dein Ledger gehört dir."
L["Master looter: you edit for now."] = "Plündermeister: du darfst vorerst ändern."
L["You are an editor."] = "Du bist Editor."
L["You only watch: not an editor."] = "Du schaust nur zu: kein Editor."
L["ADDON IN THE GROUP (%d/%d)"] = "ADDON IN DER GRUPPE (%d/%d)"
L["nobody"] = "niemand"
L["new raid group: the editor list starts again with the raid leader and the master looter."] =
    "neue Raidgruppe: die Editoren beginnen wieder nur mit Raidleitung und Plündermeister."
L["%s leads the raid and stays an editor."] = "%s leitet den Raid und bleibt Editor."
L["%s is the master looter and stays an editor."] = "%s ist Plündermeister und bleibt Editor."
L["Only the editors may change the ledger: %s."] = "Nur Editoren dürfen ändern: %s."
L["usage: /ledger allow|deny <name>"] = "Aufruf: /ledger allow|deny <Name>"
L["editors: %s"] = "Editoren: %s"
L["%s shared the editors: %s"] = "%s hat die Editoren geteilt: %s"
L["target a player to add them."] = "einen Spieler ins Ziel nehmen, um ihn hinzuzufügen."
L["not in a group."] = "nicht in einer Gruppe."
L["Who in the group runs RaidLedger or RaidWishlist, and this window's options"] =
    "Wer in der Gruppe RaidLedger oder RaidWishlist nutzt, und die Optionen dieses Fensters"
L["Add the name in the box as an editor (the first one also adds you)"] =
    "Den Namen im Feld als Editor hinzufügen (beim ersten wirst du auch Editor)"
L["Add your target as an editor"] = "Dein Ziel als Editor hinzufügen"
L["Ask the group again which addons they run"] = "Die Gruppe nochmal fragen, wer welches Addon nutzt"
L["Click: no longer an editor"] = "Klick: kein Editor mehr"
L["Name of a new editor; Enter adds it"] = "Name eines neuen Editors; Enter fügt ihn hinzu"
L["/ledger allow|deny <name> - add or remove an editor;  /ledger editors - list them"] =
    "/ledger allow|deny <Name> - Editoren hinzufügen oder entfernen;  /ledger editors - Editoren zeigen"
L["/ledger settings - who runs the addons, and the window's options"] = "/ledger settings - wer die Addons nutzt, und die Fensteroptionen"
L["/ledger rules - who may edit, who gets the loot and which rolls count"] = "/ledger rules - wer ändern darf, wer die Beute bekommt und welche Würfe zählen"

-- Tabs (UI rework 2026-10-19)
L["Pick a tab above  |  /ledger help"] = "Oben einen Reiter wählen  |  /ledger help"
L["EMPTY"] = "LEEREN"
L["SELECTED ITEM"] = "AUSGEWÄHLTES ITEM"
L["FREE BOE ROLL"] = "FREIER BOE-WURF"
L["SO FAR"] = "BISHER"
L["OPEN ITEMS (%d)"] = "OFFENE ITEMS (%d)"
L["%d WINNERS"] = "%d GEWINNER"
L["%ds LEFT"] = "NOCH %ds"
L["LOOT (%d)  |  %d OPEN"] = "BEUTE (%d)  |  %d OFFEN"
L["LOOT (%d)"] = "BEUTE (%d)"
L["ROLLS (%d, SCROLL)"] = "WÜRFE (%d, SCROLLEN)"
L["ROLLS (%d)"] = "WÜRFE (%d)"
L["No rolls yet: players type /rnd"] = "Noch keine Würfe: alle würfeln mit /rnd"
L["Nobody wanted it: roll again, free BoE roll, DE or BANK."] = "Wollte niemand: nochmal würfeln, freier BoE-Wurf, DE oder BANK."
L["Open item: start its roll."] = "Offenes Item: Würfeln starten."
L["Not rolled yet: start the roll."] = "Noch nicht gewürfelt: Würfeln starten."
L["ROLL AGAIN"] = "NOCHMAL WÜRFELN"
L["Select an item on the left"] = "Links ein Item auswählen"
L["Then ROLL starts the /rnd roll; the rolls appear below."] = "Dann startet WÜRFELN den /rnd-Wurf; die Würfe stehen darunter."
L["Start a %d-second /rnd roll for this item (announced in raid chat)"] =
    "Einen %d-Sekunden-/rnd-Wurf für dieses Item starten (wird im Raidchat angesagt)"
L["Post it again as a free BoE roll for any character (/rnd 100, highest wins, counts for nobody)"] =
    "Als freien BoE-Wurf für jeden Charakter neu posten (/rnd 100, der Höchste gewinnt, zählt für niemanden)"
L["Empty the loot list (the awards stay)"] = "Die Beuteliste leeren (die Vergaben bleiben)"
L["SELECTED AWARD"] = "AUSGEWÄHLTE VERGABE"
L["COUNTS AS"] = "ZÄHLT ALS"
L["NOTHING"] = "NICHTS"
L["MAIN"] = "MAIN"
L["ENHANCED"] = "ENHANCED"
L["FOCUS"] = "FOKUS"
L["OFF"] = "SECOND"
L["The award counts in the winner's main-spec tally, with points: asks for them"] =
    "Die Vergabe zählt als Main-Spec-Item des Gewinners, mit Punkten: fragt danach"
L["A focus award: shown in SPIELER, counts against nobody; set by hand it uses up no focus win"] =
    "Fokus-Vergabe: steht unter SPIELER, zählt gegen niemanden; von Hand gesetzt verbraucht sie keinen Fokus"
L["Count it as a focus roll (101-200): adds 100"] = "Als Fokus-Wurf werten (101-200): plus 100"
L["Focus wins (shown only)"] = "Fokus (nur Anzeige)"
L["FR %d"] = "FR %d"
L["MS: main spec, OS: off spec, tok.: tokens, FR: focus wins (shown only)"] =
    "MS: Main-Spec, OS: Second-Spec, Tok.: Tokens, FR: Fokus-Gewinne (nur Anzeige)"
L[", focus %d"] = ", Fokus %d"
L["CHANGE"] = "ÄNDERN"
L["REMOVE"] = "ENTFERNEN"
L["AWARDS (%d, SCROLL)"] = "VERGABEN (%d, SCROLLEN)"
L["Select an award on the left"] = "Links eine Vergabe auswählen"
L["Here you change its recipient, its tally, or remove it."] = "Hier änderst du Empfänger und MS/OS oder entfernst sie."
L["  |  roll %d"] = "  |  Wurf %d"
L["Remove award %s? The export keeps it as removed; CHANGE RECIPIENT restores it."] =
    "Vergabe %s entfernen? Der Export behält sie als entfernt; EMPFÄNGER ÄNDERN stellt sie wieder her."
L["The award counts in the winner's main-spec tally"] = "Die Vergabe zählt als Main-Spec-Item des Gewinners"
L["The award counts in the winner's off-spec tally"] = "Die Vergabe zählt als Second-Spec-Item des Gewinners"
L["The award counts in no tally"] = "Die Vergabe zählt nirgends"
L["The award's new recipient; click a roll below to pick its player"] = "Neuer Empfänger; ein Klick auf einen Wurf unten übernimmt den Spieler"
L["Restore the award for the name in the box"] = "Die Vergabe für den Namen im Feld wiederherstellen"
L["Park it with the name in the box (or its holder) until it is rolled"] =
    "Beim Namen im Feld (oder beim jetzigen Besitzer) verwahren, bis verlost wird"
L["Remove the award (the export keeps it as removed)"] = "Die Vergabe entfernen (der Export behält sie als entfernt)"
L["Back to the awards"] = "Zurück zu den Vergaben"
L["Items main spec"] = "Items Main-Spec"
L["Items off spec"] = "Items Second-Spec"
L["Tokens main spec"] = "Tokens Main-Spec"
L["Tokens off spec"] = "Tokens Second-Spec"
L["TALLY THIS RAID"] = "ITEMS PRO SPIELER"
L["TOK. OS"] = "TOK. OS"
L["TOK. MS"] = "TOK. MS"
L["ITEMS OS"] = "ITEMS OS"
L["ITEMS MS"] = "ITEMS MS"
L["PLAYER"] = "SPIELER"
L["Nobody in the group and no awards yet."] = "Niemand in der Gruppe und noch keine Vergaben."
L["SELECTED PLAYER"] = "AUSGEWÄHLTER SPIELER"
L["- / + corrects a counter (e.g. loot from before the ledger). Shared, not exported."] =
    "- / + korrigiert eine Zahl (z. B. Beute von vor dem Addon). Wird geteilt, nicht exportiert."
L["RESET CORRECTIONS"] = "KORREKTUR ZURÜCKSETZEN"
L["Select a player on the left"] = "Links einen Spieler auswählen"
L["TALLY"] = "SPIELER"
L["Click: open this award (change its tally there)"] = "Klick: diese Vergabe öffnen (dort MS/OS ändern)"
L["One less (a correction; the awards stay)"] = "Einen weniger (Korrektur; die Vergaben bleiben)"
L["One more (a correction; the awards stay)"] = "Einen mehr (Korrektur; die Vergaben bleiben)"
L["Remove this player's corrections: the tally comes from the awards only"] =
    "Korrekturen dieses Spielers entfernen: es zählen nur noch die Vergaben"
L["Roll (s)"] = "Wurf (s)"
L["Tie-break (s)"] = "Gleichstand (s)"
L["APPLY"] = "ÜBERNEHMEN"
L["WINDOW"] = "FENSTER"
L["MINIMAP: ON"] = "MINIMAP: AN"
L["MINIMAP: OFF"] = "MINIMAP: AUS"
L["RESET WINDOW"] = "FENSTER ZURÜCKSETZEN"
L["Scale"] = "Skalierung"
L["SYNC AWARDS"] = "VERGABEN ABGLEICHEN"
L["How long a roll runs; reminders come at half and a quarter of it"] =
    "Wie lange ein Wurf läuft; Erinnerungen kommen nach der Hälfte und einem Viertel"
L["How long a tie-break runs"] = "Wie lange ein Gleichstand-Wurf läuft"
L["Use these lengths for the next rolls (a running roll keeps its time)"] =
    "Diese Längen für die nächsten Würfe nehmen (ein laufender Wurf behält seine Zeit)"
L["Show or hide the minimap button"] = "Den Minimap-Knopf zeigen oder verstecken"
L["Move this window back to the middle of the screen, at its normal size and scale"] =
    "Dieses Fenster wieder in die Bildschirmmitte setzen, in normaler Größe und Skalierung"
L["Make the window larger (up to 150%)"] = "Das Fenster größer machen (bis 150%)"
L["Make the window smaller (down to 60%)"] = "Das Fenster kleiner machen (bis 60%)"
L["Drag to resize the window"] = "Ziehen, um die Fenstergröße zu ändern"
L["window scale: %d%%."] = "Fensterskalierung: %d%%."
L["usage: /ledger scale <%d-%d> (percent)"] = "Aufruf: /ledger scale <%d-%d> (Prozent)"
L["/ledger scale <percent> - make the window smaller or larger; drag its lower right corner to resize it"] =
    "/ledger scale <Prozent> - Fenster kleiner oder größer; die rechte untere Ecke ziehen ändert die Größe"
L["Ask the group's other ledgers for this raid's awards (e.g. after a crash)"] =
    "Die anderen Ledger der Gruppe nach den Vergaben dieses Raids fragen (z. B. nach einem Absturz)"
L["RESULT"] = "WURF"
L["%d HELD BY YOU"] = "%d BEI DIR"
L["The loot to roll: start rolls, see every roll, hand items out"] = "Die Beute zum Verlosen: Würfeln starten, alle Würfe sehen, Items vergeben"
L["Every award of this raid: change recipient or tally, remove, export for the website"] =
    "Alle Vergaben dieses Raids: Empfänger oder MS/OS ändern, entfernen, für die Webseite exportieren"
L["Items and tokens per player this raid (what the fewest-items rule ranks by), with corrections"] =
    "Items und Tokens pro Spieler in diesem Raid (danach wird bei gleicher Spec gereiht), mit Korrekturen"

-- Raid feedback 2026-10-26: disenchanter roll
L["Disenchanter roll"] = "Entzauberer-Wurf"
L["[Loot] Disenchanter roll: /rnd 100 now, %d seconds. The winner disenchants this raid's unwanted items."] =
    "[Loot] Entzauberer-Wurf: jetzt /rnd 100, %d Sekunden. Der Gewinner entzaubert die ungewollten Items dieses Raids."
L["%d-second disenchanter roll started."] = "%d-Sekunden-Entzauberer-Wurf gestartet."
L["[Loot] %s is the disenchanter for this raid (%d)."] = "[Loot] %s ist der Entzauberer dieses Raids (%d)."
L["[Loot] Nobody rolled to disenchant; DE gives items to the name in the box."] =
    "[Loot] Niemand hat fürs Entzaubern gewürfelt; DE gibt Items an den Namen im Feld."
L["%s disenchants this raid: DE gives items to them."] = "%s entzaubert in diesem Raid: DE gibt die Items an sie/ihn."
L["a disenchanter roll is already running."] = "ein Entzauberer-Wurf läuft schon."
L["finish the running roll first."] = "erst den laufenden Wurf beenden."
L["Disenchant: give it to %s, this raid's disenchanter; counts for nobody"] =
    "Entzaubern: an %s geben, den Entzauberer dieses Raids; zählt für niemanden"
L["Roll the raid's disenchanter: everyone may /rnd 100, the winner gets every DE item"] =
    "Den Entzauberer des Raids auswürfeln: alle dürfen /rnd 100, der Gewinner bekommt jedes DE-Item"
L["/ledger deroll - roll the raid's disenchanter (/rnd 100); DE then gives items to them"] =
    "/ledger deroll - den Entzauberer des Raids auswürfeln (/rnd 100); DE gibt Items dann an ihn"

-- Window feedback 2026-10-26: BEUTE in two steps, VERGABEN only corrects
L["click a roll or ALL, or type a name"] = "Wurf oder ALLE anklicken, oder Namen tippen"
L["GIVE TO ..."] = "VERGEBEN AN ..."
L["GIVE TO %s"] = "VERGEBEN AN %s"
L["ROLL IT"] = "AUSWÜRFELN"
L["DISENCHANTER: %s"] = "ENTZAUBERER: %s"
L["%s won (%d)."] = "%s hat gewonnen (%d)."
L["Nobody wanted it."] = "Wollte niemand."
L["Already rolled: nobody wanted it."] = "Schon gewürfelt: wollte niemand."
L["Open item, not rolled yet."] = "Offenes Item, noch nicht gewürfelt."
L["Not rolled yet."] = "Noch nicht gewürfelt."
L["Open: %s holds it."] = "Offen: %s hat es."
L["BACK TO LOOT"] = "ZURÜCK IN BEUTE"
L["Back to BEUTE as an open item with whoever holds it: roll it again or hand it out there"] =
    "Zurück in BEUTE als offenes Item bei dem, der es hat: dort neu würfeln oder anders vergeben"

-- Raid feedback 2026-10-26, second pass: later roll, chosen disenchanter
L["LATER ROLL"] = "SPÄTER WÜRFELN"
L["CHOOSE"] = "WÄHLEN"
L["Choose the raid's disenchanter from the raid, without a roll"] = "Den Entzauberer des Raids aus dem Raid wählen, ohne Wurf"
L["[Loot] %s is the disenchanter for this raid."] = "[Loot] %s ist der Entzauberer dieses Raids."
L["usage: /ledger de <name>"] = "Aufruf: /ledger de <Name>"
L["/ledger de <name> - make <name> the raid's disenchanter without a roll"] =
    "/ledger de <Name> - <Name> ohne Wurf zum Entzauberer des Raids machen"
L["Who gets the item?"] = "Wer bekommt das Item?"
L["Who keeps it until the roll?"] = "Wer behält es bis zum Würfeln?"
L["Who disenchants this raid?"] = "Wer entzaubert in diesem Raid?"
L["Roll it later: pick who keeps it until then. A unique item you already have goes straight from the corpse to them."] =
    "Später würfeln: wählen, wer es bis dahin behält. Ein Unique-Item, das du schon hast, geht direkt aus der Leiche an diese Person."

-- Raid feedback 2026-11-17: add raid loot by hand (FR-RL-033)
L["ADD ITEM"] = "ITEM HINZUFÜGEN"
L["ADD"] = "HINZUFÜGEN"
L["Shift-click the item, then type who has it:"] = "Item mit Shift-Klick einfügen, dann eintragen, wer es hat:"
L["Shift-click an item into the item box first."] = "Erst ein Item mit Shift-Klick ins Itemfeld einfügen."
L["%s is not in the raid."] = "%s ist nicht im Raid."
L["Add an item by hand that RaidLedger did not see on a corpse (for example tokens)"] =
    "Ein Item von Hand hinzufügen, das RaidLedger an keiner Leiche gesehen hat (zum Beispiel Tokens)"
L["Shift-click the item here (from your bags or a chat link)"] = "Das Item hier mit Shift-Klick einfügen (aus der Tasche oder einem Chat-Link)"
L["Who has the item (empty: you)"] = "Wer das Item hat (leer: du)"
L["Add one open copy held by that player; press again for more copies"] =
    "Eine offene Kopie bei diesem Spieler hinzufügen; nochmal drücken für weitere Kopien"

-- Raid feedback 2026-11-17: late rolls can be allowed (FR-RL-034)
L["too late"] = "zu spät"
L["ALLOW"] = "ZULASSEN"
L["The roll came too late: count it anyway"] = "Der Wurf kam zu spät: trotzdem zählen"
L["[Loot] %s - %s's late roll counts (%d)."] = "[Loot] %s - der späte Wurf von %s zählt (%d)."
L["%s has no late roll on the selected item."] = "%s hat keinen späten Wurf auf den ausgewählten Gegenstand."
L["%s has no late roll on award #%d."] = "%s hat keinen späten Wurf auf Vergabe #%d."
L["%s rolled too late (%d): right-click the roll to allow it."] = "%s hat zu spät gewürfelt (%d): Rechtsklick auf den Wurf lässt ihn zu."

-- The audit log, PROTOKOLL (FR-RL-075; it replaced the HANDEL tab of FR-RL-032)
L["LOG (%d)"] = "PROTOKOLL (%d)"
L["LOG OF THIS RAID (%d)"] = "PROTOKOLL DIESES RAIDS (%d)"
L["LOG OF THIS RAID (%d, SCROLL)"] = "PROTOKOLL DIESES RAIDS (%d, SCROLLEN)"
L["LOG OF THIS RAID (%d OF %d)"] = "PROTOKOLL DIESES RAIDS (%d VON %d)"
L["LOG OF THIS RAID (%d OF %d, SCROLL)"] = "PROTOKOLL DIESES RAIDS (%d VON %d, SCROLLEN)"
L["TRADE"] = "HANDEL"
L["AWARD"] = "VERGABE"
L["CORRECTION"] = "KORREKTUR"
L["DISENCHANTER"] = "ENTZAUBERER"
L["EDITORS"] = "EDITOREN"
L["SHOW: ALL"] = "ZEIGEN: ALLE"
L["SHOW: TRADES"] = "ZEIGEN: HANDEL"
L["SHOW: AWARDS"] = "ZEIGEN: VERGABEN"
L["SHOW: CORRECTIONS"] = "ZEIGEN: KORREKTUREN"
L["SHOW: OTHER"] = "ZEIGEN: SONSTIGES"
L["SEARCH"] = "SUCHEN"
L["token MS"] = "Token MS"
L["token OS"] = "Token OS"
L["%s removed (was %s)"] = "%s entfernt (war %s)"
L["%s added by hand, held by %s"] = "%s von Hand hinzugefügt, liegt bei %s"
L["%s held by %s"] = "%s liegt bei %s"
L["%s open, held by %s"] = "%s offen, liegt bei %s"
L["%s disenchanted by %s"] = "%s entzaubert von %s"
L["%s to the guild bank (%s)"] = "%s an die Gildenbank (%s)"
L["%s -> %s (held by %s)"] = "%s -> %s (liegt bei %s)"
L[" (changed)"] = " (geändert)"
L["disenchanter: %s"] = "Entzauberer: %s"
L["items of %s: %s"] = "Items von %s: %s"
L["Changed by %s at %s."] = "Geändert von %s (%s)."
L["%m/%d %H:%M"] = "%d.%m. %H:%M"
L["Raid of %s since %s"] = "Raid von %s seit %s"
L[", reset by %s"] = ", zurückgesetzt von %s"
L["New raid, no loot yet"] = "Neuer Raid, noch keine Beute"
L["RULES"] = "REGELN"
-- The REGELN tab (FR-RL-093)
L["Who may edit, who gets the loot and which rolls count"] = "Wer ändern darf, wer die Beute bekommt und welche Würfe zählen"
L["Master looter"] = "Plündermeister"
L["Gets the loot when the loot method switches to master loot."] = "Bekommt die Beute, wenn auf Plündermeister umgestellt wird."
L["Roll mode"] = "Würfelart"
L["Which rolls count, until the next NEW RAID."] = "Welche Würfe zählen, bis zum nächsten NEUER RAID."
L["Roll time"] = "Wurfzeit"
L["How long a roll and a tie-break run, in seconds."] = "Wie lange Wurf und Stechen dauern, in Sekunden."
L["rules: collector %s, shards %s, blood %s"] = "Regeln: Sammler %s, Splitter %s, Blut %s"
L[" (hand-outs not announced)"] = " (Vergaben nicht angesagt)"
L["%s shared the item rules: collector %s, shards %s, blood %s."] = "%s hat die Gegenstandsregeln geteilt: Sammler %s, Splitter %s, Blut %s."
L["%s gave it to %s at %s."] = "%s hat es an %s gegeben (%s)."
L["Nothing changed in this raid's ledger yet. Every RaidLedger in the raid shares its changes."] =
    "Noch keine Änderung in diesem Raid. Jeder RaidLedger im Raid teilt seine Änderungen."
L["No line matches the filter or the search."] = "Keine Zeile passt zum Filter oder zur Suche."
L["Show only lines that contain this text: a player, a name or an item"] =
    "Nur Zeilen mit diesem Text zeigen: ein Spieler, ein Name oder ein Gegenstand"
L["Show every line, or only trades, awards, tally corrections or the rest (disenchanter, editors, item rules)"] =
    "Alle Zeilen zeigen oder nur Handel, Vergaben, Korrekturen oder den Rest (Entzauberer, Editoren, Regeln)"
L["What changed in this raid's ledger, who did it and when: trades, awards, tally corrections, the disenchanter, the editors and the item rules (the log changes nothing)"] =
    "Was sich in diesem Raid geändert hat, wer es war und wann: Handel, Vergaben, Korrekturen, Entzauberer, Editoren und Regeln (das Protokoll ändert nichts)"

-- Boss names (FR-RL-040). ASSUMPTION: the German encounter names below; a
-- learned client name wins for every boss but the grouped ones.
L["From: %s"] = "Von: %s"
L["Other"] = "Sonstiges"
-- FR-RL-078: one boss per item, and TOKENS & MATERIALS
L["TOKENS & MATERIALS"] = "MARKEN & MATERIAL"
L["%s (picked; table: %s)"] = "%s (gewählt; Tabelle: %s)"
L["Looted from: %s"] = "Geplündert von: %s"
L["Paladin, Priest, Warlock"] = "Paladin, Priester, Hexenmeister"
L["Warrior, Hunter, Shaman"] = "Krieger, Jäger, Schamane"
L["Rogue, Death Knight, Mage, Druid"] = "Schurke, Todesritter, Magier, Druide"
L["NPC %d"] = "NPC %d"
L["no awards to list by boss."] = "keine Vergaben, die nach Boss aufgelistet werden können."
L["%s: %d item(s)"] = "%s: %d Item(s)"
L["/ledger bosses - the shown raid's loot per boss"] = "/ledger bosses - die Beute des angezeigten Raids pro Boss"
L["Lord Marrowgar"] = "Lord Mark'gar"
L["Lady Deathwhisper"] = "Lady Todeswisper"
L["Gunship Battle"] = "Kanonenschiffsschlacht"
L["Deathbringer Saurfang"] = "Todesbringer Saurfang"
L["Festergut"] = "Fauldarm"
L["Rotface"] = "Modermiene"
L["Professor Putricide"] = "Professor Seuchenmord"
L["Blood Prince Council"] = "Blutprinzenrat"
L["Blood-Queen Lana'thel"] = "Blutkönigin Lana'thel"
L["Valithria Dreamwalker"] = "Valithria Traumwandler"
L["Sindragosa"] = "Sindragosa"
L["The Lich King"] = "Der Lichkönig"

-- Test mode (FR-RL-041)
L["TEST MODE"] = "TESTMODUS"
L["+ TEST ROLLS"] = "+ TESTWÜRFE"
L["Add made-up rolls to the running test roll (start it with ROLL)"] =
    "Erfundene Würfe zum laufenden Testwurf hinzufügen (vorher WÜRFELN starten)"
L["test mode is already on (/ledger test off ends it)."] = "der Testmodus läuft schon (/ledger test off beendet ihn)."
L["only editors can use test mode."] = "nur Editoren können den Testmodus nutzen."
L["test mode works only outside a group."] = "der Testmodus geht nur außerhalb einer Gruppe."
L["clear the loot list first (CLEAR), then start test mode."] = "erst die Beuteliste leeren (LEEREN), dann den Testmodus starten."
L["test mode on: nothing is shared or exported; /ledger test off brings your raid back."] =
    "Testmodus an: nichts wird geteilt oder exportiert; /ledger test off holt deinen Raid zurück."
L["test mode is not on."] = "der Testmodus ist nicht an."
L["test mode off: your raid's awards are back."] = "Testmodus aus: die Vergaben deines Raids sind zurück."
L["test mode ended: you joined a group."] = "Testmodus beendet: du bist einer Gruppe beigetreten."
L["Start a roll first (ROLL), then add test rolls."] = "Erst einen Wurf starten (WÜRFELN), dann Testwürfe hinzufügen."
L["usage: /ledger test [on|off|rolls]"] = "Verwendung: /ledger test [on|off|rolls]"
L["/ledger test [on|off|rolls] - test mode: try rolls without a raid"] =
    "/ledger test [on|off|rolls] - Testmodus: Würfe ohne Raid ausprobieren"
L["not in test mode: end it first (/ledger test off)."] = "nicht im Testmodus: erst beenden (/ledger test off)."
L["No export in test mode."] = "Kein Export im Testmodus."

-- Item rules and counted items (FR-RL-038, FR-RL-039)
L["Items that go to a fixed player by master loot, e.g. Shadowfrost Shards"] =
    "Items, die per Plündermeister fest an einen Spieler gehen, z. B. Schattenfrostsplitter"
L["RULE -> %s"] = "REGEL -> %s"
L["RULES: ON"] = "REGELN: AN"
L["RULES: OFF"] = "REGELN: AUS"
L["ANNOUNCE: ON"] = "ANSAGEN: AN"
L["ANNOUNCE: OFF"] = "ANSAGEN: AUS"
L["Item"] = "Item"
L["Player"] = "Spieler"
L["Shift-click an item or type its ID. Rule items count for nobody."] =
    "Item per Shift-Klick oder als ID eintragen. Regel-Items zählen für niemanden."
L["Remove this rule"] = "Diese Regel entfernen"
L["No rules yet."] = "Noch keine Regeln."
L["Rules act only while this is on, you are the master looter and an editor"] =
    "Regeln wirken nur, wenn dies an ist und du Plündermeister und Editor bist"
L["Announce rule hand-outs in raid chat, or tell only you"] = "Regel-Vergaben im Raidchat ansagen oder nur dir zeigen"
L["The item: shift-click it, or type its item ID"] = "Das Item: per Shift-Klick oder als Item-ID"
L["Who gets it"] = "Wer es bekommt"
L["Use your target's name"] = "Den Namen deines Ziels nehmen"
L["Add the rule (an item has one rule; a new one replaces it)"] =
    "Regel hinzufügen (ein Item hat eine Regel; eine neue ersetzt sie)"
L["usage: /ledger rule add <item link or ID> <name>"] = "Verwendung: /ledger rule add <Item-Link oder ID> <Name>"
L["rule: %s goes to %s."] = "Regel: %s geht an %s."
L["no rule for that item."] = "keine Regel für dieses Item."
L["rule removed: %s."] = "Regel entfernt: %s."
L["Rule: %s cannot receive %s (not a master-loot candidate); it stays in BEUTE."] =
    "Regel: %s kann %s nicht erhalten (kein Plündermeister-Kandidat); es bleibt in BEUTE."
L["item rules are on."] = "Beuteregeln sind an."
L["item rules are off."] = "Beuteregeln sind aus."
L["rule hand-outs are announced."] = "Regel-Vergaben werden angesagt."
L["rule hand-outs are told only to you."] = "Regel-Vergaben werden nur dir gezeigt."
L["usage: /ledger rule add <item link or ID> <name> | del <ID> | on | off | announce on|off"] =
    "Verwendung: /ledger rule add <Item-Link oder ID> <Name> | del <ID> | on | off | announce on|off"
L["no counted items in the shown raid."] = "keine gezählten Items im angezeigten Raid."
L["/ledger rule add <item> <name> | del <ID> | on | off, /ledger rules - item rules"] =
    "/ledger rule add <Item> <Name> | del <ID> | on | off, /ledger rules - Beuteregeln"
L["/ledger counted - counted items (Shadowfrost Shards) of the shown raid, per player"] =
    "/ledger counted - gezählte Items (Schattenfrostsplitter) des angezeigten Raids, pro Spieler"

-- The collector and the shard rule (FR-RL-066, FR-RL-038)
L["COLLECT: ON"] = "SAMMELN: AN"
L["COLLECT: OFF"] = "SAMMELN: AUS"
L["Collector"] = "Sammler"
L["SHARDS: ON"] = "SPLITTER: AN"
L["SHARDS: OFF"] = "SPLITTER: AUS"
L["Shards"] = "Splitter"
L["Empty: you. Gets every item but the shards as an open item, rolled later."] =
    "Leer: du. Bekommt alle Items außer Splitter, gewürfelt wird später."
L["Gets the Shadowfrost Shards; they count for nobody."] =
    "Bekommt die Splitter; sie zählen für niemanden."
L["Hand every item in BEUTE to one player as an open item, while you are the master looter"] =
    "Jedes Item in BEUTE als offenes Item an einen Spieler geben, solange du Plündermeister bist"
L["Who collects (empty: you)"] = "Wer sammelt (leer: du)"
L["Announce shard hand-outs in raid chat, or tell only you"] = "Splitter-Vergaben im Raidchat ansagen oder nur dir zeigen"
L["The shard rule acts only while this is on, you are the master looter and an editor"] =
    "Splitter- und Blut-Regel wirken nur, wenn dies an ist und du Plündermeister und Editor bist"
L["Who gets the Shadowfrost Shards"] = "Wer die Schattenfrostsplitter bekommt"
L["Collector: %s cannot receive %s (not a master-loot candidate); it stays in BEUTE."] =
    "Sammler: %s kann %s nicht erhalten (kein Plündermeister-Kandidat); es bleibt in BEUTE."
L["collector is on: loot goes to %s."] = "Sammeln ist an: Beute geht an %s."
L["collector is off (it would be %s)."] = "Sammeln ist aus (Sammler wäre %s)."
L["/ledger collect on|off|me|<name> - every item in BEUTE to one player, as open items"] =
    "/ledger collect on|off|me|<Name> - jedes Item in BEUTE als offenes Item an einen Spieler"
L["/ledger rule add 50274 <name> | del 50274 | on | off - the Shadowfrost Shard rule"] =
    "/ledger rule add 50274 <Name> | del 50274 | on | off - die Schattenfrostsplitter-Regel"

-- Awards grouped by boss (FR-RL-042)
L["BOSS"] = "BOSS"
L["Group BEUTE and VERGABEN by boss (click again: as before)"] = "BEUTE und VERGABEN nach Boss gruppieren (nochmal klicken: wie vorher)"
L["usage: /ledger byboss [on|off]"] = "Verwendung: /ledger byboss [on|off]"
L["BEUTE and VERGABEN are grouped by boss."] = "BEUTE und VERGABEN sind nach Boss gruppiert."
L["BEUTE and VERGABEN are listed as before."] = "BEUTE und VERGABEN stehen wieder wie vorher."
L["/ledger byboss [on|off] - group BEUTE and VERGABEN by boss"] = "/ledger byboss [on|off] - BEUTE und VERGABEN nach Boss gruppieren"

-- Name menu (FR-RL-061)
L["Nobody in the group."] = "Niemand in der Gruppe."
L["Pick a member of your group (or type any name)"] = "Ein Gruppenmitglied auswählen (oder einen Namen eintippen)"

-- Raid picker (FR-RL-062)
L["Pick a player:"] = "Spieler wählen:"
L["Pick a player from the whole raid, by group"] = "Einen Spieler aus dem ganzen Raid wählen, nach Gruppen"

-- Chest bosses by hand (FR-RL-063)
L["Which boss did this drop?"] = "Welcher Boss hat das fallen lassen?"
L["(no boss)"] = "(kein Boss)"
L["Click: choose the boss of these items"] = "Klick: den Boss dieser Items wählen"

-- Trade the winner (FR-RL-066)
L["TRADE (%d)"] = "HANDELN (%d)"
L["Trade the winner: opens a trade and puts every item you hold for them in the window"] =
    "Mit dem Gewinner handeln: öffnet den Handel und legt alle Items, die du für ihn hast, ins Fenster"
L["You hold this item yourself: nothing to trade."] = "Das Item hast du selbst: nichts zu handeln."
L["You hold no won items for %s."] = "Du hast keine gewonnenen Items für %s."
L["%s is not in your group."] = "%s ist nicht in deiner Gruppe."
L["%s is too far away to trade."] = "%s ist zu weit weg zum Handeln."
L["%d won items for %s are in the trade window: check them and accept."] =
    "%d gewonnene Items für %s liegen im Handelsfenster: prüfen und annehmen."
L["%d items for %s are not in your bags: put them in by hand."] =
    "%d Items für %s sind nicht in deinen Taschen: bitte von Hand hineinlegen."
L["%d items for %s did not go into the trade window: put them in by hand (split them off a stack into a free bag slot first)."] =
    "%d Items für %s kamen nicht ins Handelsfenster: bitte von Hand hineinlegen (vom Stapel zuerst in einen freien Taschenplatz teilen)."
L["%s won more than 6 items from you: trade again for the rest."] =
    "%s hat mehr als 6 Items bei dir gewonnen: für den Rest noch einmal handeln."
L["/ledger trade [name] - trade a winner the items you hold for them"] =
    "/ledger trade [Name] - einem Gewinner die Items handeln, die du für ihn hast"
L["/ledger tracetrades - print each trade step to your chat (why a trade is not logged)"] =
    "/ledger tracetrades - jeden Handelsschritt in deinen Chat schreiben (warum ein Handel nicht protokolliert wird)"

-- The shard rule owns its shards in BEUTE (raid feedback 2026-12-04)
L["Goes to %s by the shard rule (SHARDS: OFF to hand it out yourself)."] =
    "Geht per Splitter-Regel an %s (SPLITTER: AUS, um ihn selbst zu vergeben)."

-- The blood rule for the Shadowmourne quest (FR-RL-068)
L["Blood"] = "Blut"
L["Empty: like Shards. Festergut's and Rotface's Acidic Blood (Shadowmourne quest)."] =
    "Leer: wie Splitter. Ätzendes Blut von Fauldarm und Modermiene (Schattengram-Quest)."
L["Who gets the Acidic Blood of Festergut and Rotface (empty: the shard player)"] =
    "Wer das ätzende Blut von Fauldarm und Modermiene bekommt (leer: der Splitter-Spieler)"
L["Goes to %s by the blood rule (SHARDS: OFF to hand it out yourself)."] =
    "Geht per Blut-Regel an %s (SPLITTER: AUS, um es selbst zu vergeben)."
L["only Shadowfrost Shards and the Acidic Bloods have a rule; the collector takes everything else."] =
    "nur Schattenfrostsplitter und das ätzende Blut haben eine Regel; alles andere nimmt der Sammler."
L["/ledger rule add 50226|50231 <name> | del 50226 - the Acidic Blood rule (Festergut, Rotface)"] =
    "/ledger rule add 50226|50231 <Name> | del 50226 - die Blut-Regel (Fauldarm, Modermiene)"
-- Item rules reset by NEW RAID (FR-RL-069); a hand-out nobody answered (FR-RL-065)
L["the item rules are back to their defaults (collector and shard rule off, no names)."] =
    "Beuteregeln sind zurückgesetzt (Sammeln und Splitter-Regel aus, keine Namen)."
L["[Loot] %s could not be handed to %s after %d tries; hand it out by hand."] =
    "[Loot] %s konnte nicht an %s gegeben werden (%d Versuche); bitte von Hand vergeben."
-- Who gets loot by rule: BEUTE's first line (FR-RL-070) and TELL THE RAID (FR-RL-071)
L["Collector: %s   Shards: %s   Blood: %s"] = "Sammler: %s   Splitter: %s   Blut: %s"
L["off"] = "aus"
L["none"] = "keiner"
L["TELL THE RAID"] = "IM RAID ANSAGEN"
L["[Loot] Master looter: %s, collector: %s, shards: %s, blood: %s, rolls: %s."] =
    "[Loot] Plündermeister: %s, Sammler: %s, Splitter: %s, Blut: %s, Würfelart: %s."
L["Say in the group's chat who gets the loot: master looter, collector, shards and blood"] =
    "Im Gruppenchat ansagen, wer die Beute bekommt: Plündermeister, Sammler, Splitter und Blut"
-- The roll mode (FR-RL-073)
L["normal"] = "Normal"
L["enhanced"] = "Enhanced"
L["focus"] = "Fokus"
L["focus roll"] = "Fokus-Wurf"
L["no focus left"] = "kein Fokus mehr"
L["ROLLS: NORMAL"] = "WÜRFE: NORMAL"
L["ROLLS: ENHANCED"] = "WÜRFE: ENHANCED"
L["ROLLS: FOCUS"] = "WÜRFE: FOKUS"
L["roll mode: %s."] = "Würfelart: %s."
L["usage: /ledger rollmode normal|enhanced|focus"] = "Verwendung: /ledger rollmode normal|enhanced|focus"
L["/ledger rollmode normal|enhanced|focus - which rolls count (enhanced: 1+X to 100+X, focus: 101-200)"] =
    "/ledger rollmode normal|enhanced|focus - welche Würfe zählen (Enhanced: 1+X bis 100+X, Fokus: 101-200)"
L["Which rolls count: NORMAL /rnd 100 and 99; ENHANCED also 1+X to 100+X; FOCUS also 101-200, 2 won per player and raid"] =
    "Welche Würfe zählen: NORMAL /rnd 100 und 99; ENHANCED auch 1+X bis 100+X; FOKUS auch 101-200, 2 Gewinne pro Spieler und Raid"
L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec, /rnd 99 off spec."] =
    "[Loot] %s - jetzt /rnd! %d Sekunden. /rnd 100 Main-Spec, /rnd 99 Second-Spec."
L["[Loot] %s - /rnd now! %d seconds. /rnd 100 main spec, /rnd 99 off spec, /rnd 101-200 focus (2 per raid)."] =
    "[Loot] %s - jetzt /rnd! %d Sekunden. /rnd 100 Main-Spec, /rnd 99 Second-Spec, /rnd 101-200 Fokus (2 pro Raid)."
L[" Only main-spec roll: %s keeps the points."] = " Einziger Main-Spec-Wurf: %s behält die Punkte."
-- Whether the winner has the item, in VERGABEN (FR-RL-072)
L["%s has the item."] = "%s hat das Item."
L["%s still holds it for %s."] = "%s hat es noch für %s."
-- When an item was looted (FR-RL-087)
L["Looted: %s"] = "Erbeutet: %s"
L["Recorded: %s"] = "Eingetragen: %s"

-- The group's raid (FR-RL-088) and SYNC (FR-RL-089)
L["%m/%d"] = "%d.%m."
L["Last raid is from %s. Start a new raid?"] = "Der letzte Raid ist vom %s Neuen Raid starten?"
L["the lock of the raid of %s has expired: a new raid starts."] = "Die ID des Raids vom %s ist abgelaufen: ein neuer Raid beginnt."
L["Checking which raid the group is on..."] = "Prüfe, welchen Raid die Gruppe hat ..."
L["SYNC"] = "SYNC"
L["Ask the group for all awards of this raid again (after a logout or a lost connection)"] =
    "Die Gruppe noch einmal nach allen Vergaben dieses Raids fragen (nach einem Logout oder Verbindungsabbruch)"
L["sync: no other editor's ledger answered."] = "Abgleich: kein Ledger eines anderen Bearbeiters hat geantwortet."
L["sync done: %d awards new or changed, %d in this raid."] = "Abgleich fertig: %d Vergaben neu oder geändert, %d in diesem Raid."

-- The master looter of the raid (FR-RL-086)
L["MASTER LOOTER: %s"] = "PLÜNDERMEISTER: %s"
L["Click: RULES, who hands out and who gets the loot"] = "Klick: REGELN, wer die Beute verteilt und wer sie bekommt"
L["(automatic)"] = "(automatisch)"
L["the raid leader"] = "der Raidleiter"
L["Who gets master loot when the loot method button switches to it. (automatic): the raid's last master looter."] =
    "Wer Plündermeister wird, wenn der Beute-Knopf darauf umstellt. (automatisch): der letzte Plündermeister des Raids."
L["Now: %s"] = "Jetzt: %s"
L["the master looter can only be chosen in a raid."] = "Der Plündermeister kann nur in einem Raid gewählt werden."
L["master looter of the raid: %s (from the next switch to master loot)."] =
    "Plündermeister des Raids: %s (ab dem nächsten Umstellen auf Plündermeister)."
L["%s set the raid's master looter: %s."] = "%s hat den Plündermeister des Raids festgelegt: %s."
L["loot method not changed: %s is not in the raid or offline. Choose a master looter in RULES or with /ledger looter."] =
    "Plündern nicht umgestellt: %s ist nicht im Raid oder offline. Wähle unter REGELN oder mit /ledger looter einen Plündermeister."
L["usage: /ledger looter <name>|auto"] = "Verwendung: /ledger looter <Name>|auto"
L["/ledger looter <name>|auto - who gets master loot in this raid (auto: the last master looter)"] =
    "/ledger looter <Name>|auto - wer in diesem Raid Plündermeister wird (auto: der letzte Plündermeister)"
-- Drop-downs with choices in words (FR-RL-091)
L["NORMAL: 100 and 99"] = "NORMAL: 100 und 99"
L["ENHANCED: also 1+X to 100+X"] = "ENHANCED: auch 1+X bis 100+X"
L["FOCUS: also 101-200, 2 wins per raid"] = "FOKUS: auch 101-200, 2 Gewinne pro Raid"
L["OFF: invite nobody"] = "AUS: niemanden einladen"
L["LIST: players on the invite list"] = "LISTE: Spieler von der Einladungsliste"
L["ALL: everyone who whispers the word"] = "ALLE: jeder, der das Wort flüstert"
-- The looks (FR-RL-092)
L["LOOK: %s"] = "DESIGN: %s"
L["BLUE"] = "BLAU"
L["CLASSIC"] = "KLASSISCH"
L["How RaidLedger looks, only for you: BLUE, flat like ELVUI, or CLASSIC like Blizzard's own windows"] =
    "Wie RaidLedger aussieht, nur bei dir: BLAU, flach wie ELVUI oder KLASSISCH wie Blizzards eigene Fenster"
L["usage: /ledger look blue|elvui|classic"] = "Verwendung: /ledger look blue|elvui|classic"
L["/ledger look blue|elvui|classic - how RaidLedger looks"] = "/ledger look blue|elvui|classic - wie RaidLedger aussieht"
-- Asking the leader for another loot method (FR-RL-094)
L["master loot"] = "Plündermeister"
L["group loot"] = "Plündern als Gruppe"
L["the loot method is already %s."] = "Die Beuteart ist schon %s."
L["%s does not run RaidLedger and has to switch the loot method by hand."] =
    "%s hat kein RaidLedger und muss die Beuteart von Hand umstellen."
L["asked %s to switch to %s."] = "%s gebeten, auf %s umzustellen."
L["%s asked for %s."] = "%s hat %s angefragt."
L["the loot method did not change. %s has to switch it by hand."] =
    "Die Beuteart hat sich nicht geändert. %s muss sie von Hand umstellen."
L["Click to ask the group leader for master loot or group loot; drag to move"] =
    "Klick: den Gruppenleiter um Plündermeister oder Plündern als Gruppe bitten; Ziehen verschiebt den Knopf"
L["usage: /ledger loot master|group"] = "Verwendung: /ledger loot master|group"
L["/ledger loot master|group - switch the loot method, or ask the group leader to"] =
    "/ledger loot master|group - die Beuteart umstellen oder den Gruppenleiter darum bitten"
