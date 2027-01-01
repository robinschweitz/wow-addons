# RaidRecorder

Schreibt einen kompletten Raid mit, damit er hinterher ausgewertet und als
Testfall für RaidLedger verwendet werden kann. Das Addon zeichnet nur auf: es
sendet keine Nachrichten und klickt nichts. Anforderungen:
`forge/RaidRecorder-requirements.md`.

## Installation

Den Ordner `RaidRecorder` (ohne `tests`) nach
`...\WoW_3.3.5a_rising-gods.de\Interface\AddOns\RaidRecorder\` kopieren und WoW
neu starten.

## Was passiert im Raid

- Beim Beitritt zu einer Raidgruppe oder beim Betreten einer Raidinstanz
  startet die Aufzeichnung von selbst. Kampflog (`Logs\WoWCombatLog.txt`) und
  Chatlog (`Logs\WoWChatLog.txt`) des Clients werden dabei eingeschaltet.
- Eine Minute nach Verlassen von Raid und Raidinstanz endet sie. Die beiden
  Logs werden wieder ausgeschaltet, wenn RaidRecorder sie eingeschaltet hat.
- `/reload`, Ausloggen oder ein Verbindungsabbruch setzen dieselbe Aufzeichnung
  fort. Wer innerhalb von 30 Minuten wieder in den Raid kommt, schreibt in
  dieselbe Aufzeichnung weiter.
- **Gespeichert wird nur bei `/reload` oder beim Ausloggen.** Nach einem
  Absturz fehlt alles seit dem letzten `/reload`. Nach längeren Kämpfen in der
  Raidinstanz erinnert das Addon daran (höchstens alle 10 Minuten). Das
  Kampflog auf der Platte bleibt auch bei einem Absturz erhalten.

- Alle Aufzeichnungen eines Accounts stehen in einer Datei. Zusammen bleiben sie
  unter 250.000 Zeilen, sonst könnte WoW die Datei nicht mehr laden. Ist das
  erreicht, wird die älteste gelöscht und der Chat sagt es.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/rrec` oder `/rrec status` | Zeigt, ob und seit wann aufgezeichnet wird |
| `/rrec start` | Startet von Hand. Endet dann nur mit `/rrec stop` |
| `/rrec stop` | Beendet. Bis zum Verlassen des Raids startet nichts automatisch |
| `/rrec mark <Text>` | Setzt eine Markierung, z. B. `/rrec mark Vergabe falsch` |
| `/rrec list` | Listet die gespeicherten Aufzeichnungen |
| `/rrec clear` | Löscht alle gespeicherten Aufzeichnungen außer der laufenden |
| `/rrec keep <n>` | Wie viele Raids gespeichert bleiben (Standard 5) |
| `/rrec auto an/aus` | Automatischer Start |
| `/rrec whispers an/aus` | Flüsternachrichten aufzeichnen (Standard an) |
| `/rrec combatlog an/aus`, `/rrec chatlog an/aus` | Logs des Clients mit einschalten |
| `/rrec hint an/aus` | Erinnerung an `/reload` |

## Was aufgezeichnet wird

Pro Event eine Zeile: `time() TAB GetTime() TAB EVENT TAB arg1 TAB ...`.
Tabulatoren, Zeilenumbrüche und `\` in Texten stehen als `\t`, `\n`, `\\`.

- Würfe und Systemmeldungen, Beute- und Goldmeldungen (`CHAT_MSG_SYSTEM`, `CHAT_MSG_LOOT`, `CHAT_MSG_MONEY`)
- Raid-, Raidwarnungs-, Gruppen- und Flüsterchat, Addon-Nachrichten
- Bosse: Rufe und Emotes, Tode von NPCs (`UNIT_DIED` mit NPC-ID), Kampfbeginn und -ende
- Plündermeister: `LOOT_OPENED` mit Leiche, allen Slots (`LOOT_SLOT`) und Kandidaten (`LOOT_CANDIDATES`), Vergaben (`GIVE_MASTER_LOOT`), Plündermethode und Beuteschwelle (`LOOT_METHOD`)
- Plündern als Gruppe: `START_LOOT_ROLL` mit Link und Item-Infos, eigene Wahl (`ROLL_ON_LOOT`), Bestätigungen; die Ergebnisse stehen in `CHAT_MSG_LOOT`
- Handel: Partner, Gegenstände beider Seiten, Gold, Annahme, Abschluss
- Raid-Aufbau bei jeder Änderung (`ROSTER`: Name:Rang:Gruppe:Klasse:online:Plündermeister)
- Zone und Instanz (`ZONE`), Namen von Weltobjekten wie Truhen aus dem Tooltip (`TOOLTIP_OBJECT`)
- Eigene Aktionen: gesendeter Chat, Addon-Nachrichten, `/rnd`, Einladungen, Plündermethode

## Auswerten

Die Aufzeichnungen stehen in
`...\WTF\Account\<KONTO>\SavedVariables\RaidRecorder.lua` unter
`RaidRecorderDB.sessions`, die älteste zuerst. Jede hat Kopfdaten (Beginn, Ende,
Spieler, Realm, Instanz) und in `lines` die Zeilen im Format oben.

**Datenschutz:** Die Datei enthält Chat und, solange `/rrec whispers an` gilt,
auch private Flüsternachrichten. Vor dem Weitergeben prüfen.
