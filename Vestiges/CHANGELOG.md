# Changelog

## 1.11.1 (2026-12-26)

- A real vestige set aside because of copies passed on under its author's name is shared with other players again once those copies are gone. Until now it never was.

## 1.11.0 (2026-12-25)

- **Players with a surname are recognised.** The game names a sender "First Surname", which Vestiges did not match with the author "First-Surname": new vestiges were refused until another player passed them on, and `/vg delete` was ignored by others. Both now work at once between up-to-date players.
- A vestige or death still waiting to leave when you switch characters now reaches others at once, instead of being refused.
- Vestiges passed on under a false name can no longer push out the ones received from their real author, nor fill your saved data without limit. Impossible dates are refused.
- Your own vote no longer counts twice on your screen.
- Your saved data is kept and repaired at the first login: double votes become one (the latest), and vestiges their author had erased go. Vestiges still travel to and from players on an older version, as before.
- Lua errors are no longer hidden: they reach the game's error display (and addons such as BugSack), so they can be reported.

## 1.10.1 (2026-12-20)

- Opening the world map in combat no longer makes the game report that Vestiges tried to call a protected function ("ADDON_ACTION_BLOCKED").
- Right-clicking a vestige you hid, on the world map, shows it again: the map was taking that click and zooming out instead.

## 1.10.0 (2026-12-15)

- **New look on the world map**: vestiges are now small engraved steles instead of the old hearthstone icon. Gold for other adventurers' and your own, pale blue for the Keeper's, faded for the ones you hid. The best-rated ones are bigger and glow.
- The discovery window shows the same stele, in the color of its author.
- The minimap button has a new icon: the rune, bigger and clearer. The add-on list and the add-ons menu show it in a round golden seal.

## 1.9.0 (2026-12-12)

- **Italiano**: vestiges now read in Italian too, with their own grammar (il, lo, l', la; al, allo, dell'…). The Forever client has no other language left to add.

## 1.8.5 (2026-12-12)

- Opening the world map no longer makes the game warn "assertion failed!" (visible with error-catching addons such as BugSack). The same fault could leave some vestiges and deaths off the map the first time it opened.
- The addon's name in the add-on list is no longer gold, like the other addons.
- The minimap button, the add-on list and the add-ons menu now show the addon's own logo, redrawn to stay recognisable at that small size.

## 1.8.4 (2026-12-12)

- A Keeper vestige you had disparaged before 1.7.0, then shown again with `/vg unhide`, no longer hides itself again at the next login.
- Saved data now carries a version number, and each upgrade of it runs once. A save from a newer version of the addon is left as it is.

## 1.8.3 (2026-12-11)

- New Keeper vestige in Dustwallow Marsh, at the entrance of Bloodfen Burrow: *"Cave ahead but if only I had a quest..."*. With the bridge in Swamp of Sorrows and the waterfall in the Hinterlands, the three clues of Cortello's Riddle now each have their vestige.
- The Darkshore library book vestige now points the right way: the Nar'thalas Almanac lies down the stairs of the Ruins of Mathystra. It reads *"Try looking down and then seek a book"*.
- Four Keeper vestiges moved to their exact spot, checked in game: Thandol Span (Arathi Highlands), the Hinterlands waterfall, the Scholomance entrance (Western Plaguelands) and the Darkshore book.

## 1.8.2 (2026-12-10)

- The Swamp of Sorrows vestige now sits on the ornate bridge, right above the clue of Cortello's Riddle, and says what it is: *"If only I had a quest... but try looking down"*. The clue only matters with the quest in hand.
- The Teldrassil deadly fall vestige moved away from the ramp of Aldrassil. The addon cannot tell the top of the ramp from the ground below it, so the warning showed up at the foot of the tree too.

## 1.8.1 (2026-12-10)

- Seven Keeper vestiges moved to their exact spot, checked in game: four in Tirisfal Glades (including the library book in Brill) and three in Silverpine Forest.
- The Shadowvale vestige (Tirisfal Glades) now waits at the entrance of the cellar instead of deep inside, so you find it before going down.

## 1.8.0 (2026-12-09)

Phrases now read naturally in every language, 13 new words, and votes reach everyone.

**Natural phrasing**
- Every word now carries a small grammar card in each language, and templates ask for the form they need. English gets its articles: "If only I had a key...", "Could this be an NPC?", "Praise the Horde", "Seek a hidden passage".
- French, Spanish, Portuguese and German drop the "Label: word" style for real agreement: "Gare au troll", "Si seulement j'avais de la chance…", "Cuidado con el agua", "Glória à Horda", "Hätte ich nur einen Helden…", "Hütet euch vor dem tiefen Wasser" (gender, elision, contractions, German cases and adjective endings).
- Korean particles follow the word: "적을 찾아라", "여기 영웅이 잠들다". Korean warnings now read "함정 주의".
- Russian keeps its "Label: word" style for now (it would need every word declined), and Traditional Chinese needed nothing.
- A word with no fitting form (a verb, a set phrase, a plural subject) keeps the plain template, so every combination still reads. The composer shows each template as it will read.
- Only word numbers travel, as before: nothing changes on the network, and older versions keep their plainer wording.
- The Keeper's vestiges benefit too: "Seek a rare enemy", "Be wary of the deadly fall".

**New words**
- Creatures: goblin, Scarlet Crusade. People: warrior, priest, paladin, druid, shaman, warlock (every class now exists). Things: water. Places: graveyard. Concepts: danger, help, thanks ("Thanks!").
- Translated in every client language. Clients from 1.6.9 to 1.7.7 show a stand-in word of the same kind until they update.

**Votes reach everyone**
- Players who were offline when you voted now get your vote too. Your client repeats your own votes for the zone you are in, when you arrive there and when another Vestiges user arrives there: at most 12 votes, once every 20 minutes per zone, in the slow lane of the channel.
- The latest vote wins. Each vote carries its time, so a vote heard twice, late or out of order never undoes a newer one. Changing your mind works as before.
- A vote that arrives before its vestige is no longer lost: it waits (up to a week) and counts as soon as the vestige arrives. One player cannot keep more than 40 votes waiting, all players together 400.
- Still one vote per character and per vestige, and still no way to vote in someone else's name: a vote is only ever accepted from the voter themselves (the game vouches for the sender), never relayed by others. Scores never travel, each client counts the votes itself.
- Compatible with older versions: a new vote still leaves once, live, in the old format, so clients before 1.8.0 count it as before. They ignore the repeats.
- Unchanged: engraving, discovery, hiding, erasing and Keeper vestiges (their votes stay on your computer).

## 1.7.7 (2026-12-09)

- New word for your vestiges: "dungeon", in Places and situations, translated in every client language. Clients older than 1.7.7 show it as "secret" until they update; clients older than 1.6.9 cannot read it.
- Dungeon entrances now say "dungeon" in their Keeper vestiges:
  - Uldaman (the Badlands): "Dungeon! but if only I had group...".
  - Maraudon (Desolace): "Dungeon ahead therefore group?", moved to a position checked in game.
  - Scholomance (Western Plaguelands): "Could this be dungeon? or illusion?".
- Unchanged: engraving, discovery, hiding, erasing, sharing and translations.

## 1.7.6 (2026-12-08)

- Uldaman entrance (the Badlands): the Keeper vestige now reads "Adventure! but if only I had group...", and sits at the entrance as checked in game.
- Onyxia's Lair entrance (Dustwallow Marsh): the Keeper vestige now reads "Boss! but if only I had key...", and sits at the entrance as checked in game.
- Valley of Trials (Durotar): Keeper vestige moved to a position checked in game.
- Both new messages use words already in the phrase book, so every client language shows them.
- Traditional Chinese: no stray comma any more after a first part that ends in ！ or ？ ("首領！但是…" instead of "首領！，但是…").
- Unchanged: engraving, discovery, hiding, erasing, sharing and translations.

## 1.7.5 (2026-12-08)

- Wailing Caverns (the Barrens): the Keeper vestige no longer just says "Group?" at the entrance. It now points at the hidden quest givers in the cave above it: "Seek hidden passage and then quest!".
- Rocklance and Geopriest Gukk'rok (the Barrens): Keeper vestiges moved to positions checked in game.
- Unchanged: engraving, discovery, hiding, erasing, sharing and translations.

## 1.7.4 (2026-12-07)

- "Don't show this vestige again" now works in place: a quiet grey link on the left, in line with the vote buttons, under the author line. One click and it reads "Vestige hidden · Undo"; click it again to take it back. The rest of the popup stays as it is, so you can still appraise or disparage, and it closes on its own a few seconds later. No more separate Undo button, nothing under the vote buttons.
- Disparaging a Keeper vestige hides it the same way, with the same link to undo.
- Appraise and Disparage both stay red and clickable after a vote; the one you chose keeps its glow lit, the way the game marks a selected button. Click the other to change your mind.
- `/vg demo` shows a made-up player vestige, `/vg demo keeper` a made-up Keeper vestige, to see the discovery popup anywhere. Their buttons and the link look and react as on a real vestige but save nothing and send nothing.
- Unchanged: everything else.

## 1.7.3 (2026-12-07)

- The discovery popup looks tidier: the red icon next to the close button is gone. "Don't show again" is now a quiet grey link under the vote buttons, lighter when you hover it. Same effect, same Undo.
- Unchanged: everything else.

## 1.7.2 (2026-12-07)

- Logging off before your new vestige has left: it now counts as "not sent yet" until it really leaves, even if its delay ran out while you were away. Before, `/vg mine` showed it as sent and `/vg delete` sent an erase nobody needed.
- Your saved vestige leaves a few seconds after you are back in the open world, as before, and is never handed out by a sync before that.
- Unchanged: engraving, discovery, hiding, erasing, sharing and translations.

## 1.7.1 (2026-12-07)

- Erase your own vestiges, for every player:
  - `/vg mine` lists your active vestiges, newest first, with their distance and whether they have left yet;
  - `/vg delete N` erases number N of that list, `/vg delete` alone your nearest one (within 30 yd). The game asks you to confirm first.
- Erased in the first 2 to 4 minutes, before it is sent: it simply never leaves, and nobody ever sees it.
- Erased later: players online lose it at once. Only the author can erase a vestige (the server vouches for who sends each message), and every up-to-date client then refuses it, even from a player who still relays it. When your client sees someone still passing your erased vestige around, it tells them again.
- Players on 1.7.0 or older ignore erasures and keep the vestige until it fades on its own (21 days, 60 if well appraised): everyone should update.
- Every new text is translated into the 8 languages of the client.
- Unchanged: engraving, discovery, hiding, sharing.

## 1.7.0 (2026-12-07)

- Never show a vestige again: a small icon next to the close button of the discovery popup hides that vestige for you alone. Nothing is sent to other players, and its author's reputation is not touched (that is what Disparage is for).
- A hidden vestige no longer opens on the spot and the detector no longer leads to it, but it stays in your collection and on your world map, greyed out.
- Changed your mind? Three ways back:
  - **Undo** in the popup, for 8 seconds after the click;
  - **right-click** the greyed vestige on the world map;
  - `/vg hidden` lists them, `/vg unhide` shows the last one again (`/vg unhide 3`: number 3), `/vg unhide all`: all of them.
- Keeper vestiges keep both buttons. Disparaging one hides it the same way, with the same Undo (before, it vanished for good). Those you disparaged with an older version are now hidden, so you can bring them back.
- Every new text is translated into the 8 languages of the client.
- Unchanged: engraving, discovery, sharing.

## 1.6.15 (2026-12-06)

- Three more Keeper vestiges moved to positions checked in game, all in Elwynn Forest: Northshire Abbey, the apples by Thunder Falls and a library book in the Tower of Azora.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.14 (2026-12-06)

- Captain Sanders' footlocker (Westfall) only opens for players on his treasure hunt, so its Keeper vestige no longer promises a treasure: "If only I had quest... but try murloc".
- Five more Keeper vestiges moved to positions checked in game: in Westfall (Alexston Farmstead, the top of the Sentinel Hill tower, Captain Sanders' footlocker) and in Duskwood (the south road to Stranglethorn Vale and a library book).
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.13 (2026-12-06)

- Nothing shows any more while you are on a flight path: no detector arrow, no discovery popup, no mass grave warning. Vestiges you fly over stay undiscovered, so you can still find them on foot. Engraving is not possible in flight either.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.12 (2026-12-04)

- Snagglespear (Mulgore) can appear in two places, so his Keeper vestige now stands at a spot checked in game and also hints at a treasure: "Could this be rare enemy? and then could this be treasure?".
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.11 (2026-12-01)

- Five more Keeper vestiges moved to positions checked in game: four in Durotar (Warlord Kolkanis, Watch Commander Zalaphil, Death Flayer and Felweaver Scornn) and a library book in Ratchet, in the Barrens.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.10 (2026-12-01)

- Two more Keeper vestiges moved to positions checked in game, in Darkshore (Shadowclaw and Lord Sinslayer).
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.9 (2026-12-01)

- 19 new words, in every language (113 words):
  - Creatures: harpy, centaur, quilboar, wolf, bear, undead, ogre, troll, naga, dragon, elemental, demon.
  - Objects: mailbox, mount.
  - Places: mine, camp, tower, bridge, high level.
- New words appear at the end of their menu. A player still on 1.6.8 reads them with a stand-in of the same kind ("enemy", "loot", "secret"); 1.6.7 and older do not receive vestiges that use them: everyone should update.
- Threggil and Fury Shelda (Teldrassil): Keeper vestiges moved to positions checked in game.
- Unchanged: engraving, discovery, sharing.

## 1.6.8 (2026-12-01)

- New word in the Creatures menu: "trogg", in every language (94 words).
- Magosh (Loch Modan) can be hard to find, so his Keeper vestige now points at a chest instead: "Likely chest however be wary of trogg".
- Three more Keeper vestiges moved to positions checked in game, in Loch Modan (Grizlak, Shanda the Spinner, and the chest above).
- Ready for future words: a vestige using a word your version does not know yet is no longer dropped. It reads with a stand-in of the same kind: "enemy" for a new creature, "adventurer" for a person, "loot" for an object, "caution" for a tactic, "secret" for a place, "mystery" for an idea. Works from this version on.
- Players on 1.6.7 or older do not receive vestiges that use "trogg" (nothing breaks, they just do not see them): everyone should update.
- Unchanged: engraving, discovery, sharing.

## 1.6.7 (2026-11-30)

- Four more Keeper vestiges moved to positions checked in game, all in Dun Morogh: three rare enemies (Edan the Howler, Timber, Hammerspine) and the Thunderbrew inn in Kharanos.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.6 (2026-11-30)

- Five more Keeper vestiges moved to positions checked in game: three in Westfall (Defias, rare and elite enemies) and two in Duskwood (a rare spider and a rare enemy).
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.5 (2026-11-30)

- Foe Reaper 4000 (Westfall) can appear in several places, so its Keeper vestige no longer points at it: it now stands near a treasure and says "Defias! and then treasure?".
- Gruff Swiftbite (Elwynn Forest) and Master Digger (Westfall): Keeper vestiges moved to positions checked in game.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.4 (2026-11-30)

- Fedfennel's Keeper vestige (Elwynn Forest) now stands at a spot checked in game, near a chest, and its message now hints at the chest: "Gnoll ahead and then could this be chest?".
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.3 (2026-11-30)

- Morgaine the Sly and Narg the Taskmaster: their Keeper vestiges now stand where they were checked by hand in game, on the way in, instead of the automatic position.
- The list of retired Keeper vestiges now ships with the addon, so the founder's workshop (Vestiges Atelier, not published) can no longer bring them back by mistake.
- Unchanged: engraving, discovery, sharing and translations.

## 1.6.0 - 1.6.2 (2026-11-29 to 2026-11-30)

- The detector's arrow is back: within 200 yd, a small golden arrow and the distance lead you to the nearest undiscovered vestige, and hide in the last 15 yd, where you find it by eye. Without the arrow (since 1.5.1), vestiges were too hard to find.
- The discovery popup no longer shows a square golden glow around its icon. The rune icon stays.
- Unchanged: reading range (10 yd), sharing and translations.

## 1.5.5 - 1.5.12 (2026-11-28 to 2026-11-29)

Feedback from the first players:
- Nothing is sent live any more, so nobody can use the addon to track players, even on PvP servers: a new vestige leaves 2 to 4 minutes after you engrave it, a death 10 to 15 minutes later. Pending ones are kept across a reload or a logout, and are never handed out by a sync before they leave.
- Sync reaches every vestige of a zone. Before, a sync always sent back the same 14 best vestiges, deaths last, and a newcomer could never get the rest. Now each side compares a short summary of the zone, only the differences travel, vestiges not sent lately come first, deaths are mixed in, and a newcomer asks again every 20 seconds while there is still something to learn. A player asking for a sync no longer silences the players who answer them.
- The minimap icon tooltip no longer says 1 vestige discovered when you have discovered none. The count is now a lifetime count: it no longer counts your own vestiges, and no longer goes down when vestiges fade. `/vg purge` resets it.
- The minimap icon is centred in its round frame and sits at the same distance from the minimap as other addons' icons.

## 1.5.0 - 1.5.4 (2026-11-27)

- Vestiges now speaks every language of the WoW: Forever client: English, French, German, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean and Traditional Chinese. Interface, phrases and help are translated. Only word numbers travel, so a German player and a Korean player read the same vestige, each in their own language.
- Clearer words: "rare enemy" and "elite enemy" instead of "rare" and "elite", "Maybe: ...?" for doubts, French elision ("Pas d'ennemi").
- Minimap icon: left-click to engrave, right-click for your stats, drag it around the minimap. `/vg minimap` hides or shows it.
- Commands are English only: `/vg compass` is now `/vg detector`.
- Keeper vestiges about rare and elite enemies stand about 35 yd away on the most likely way in (towards villages, roads and away from mountains), so you read them before the fight.
- 1.5.1 tried the detector without its arrow, with the distance only (brought back in 1.6).
- 66 Keeper vestiges in 20 zones.

## 1.4.0 - 1.4.2 (2026-11-27)

- New Keeper vestiges: fixed treasures and hidden spots from Forever guides, a danger warning on the road from Darkshire to Stranglethorn Vale, a handful of library books in low-level zones and a deadly fall.
- At most 3 rare enemies per zone, so treasures and secrets weigh as much: 11 Keeper vestiges about rares were retired.
- New word: "book" (93 words).

## 1.2.0 - 1.3.4 (2026-11-26 to 2026-11-27)

- Discovery like a treasure: vestiges are invisible on the world map until you find them. Within 200 yd you sense the nearest undiscovered one and the detector lights up; within 10 yd: *New vestige discovered*, your collection grows, and only then does it appear on your map.
- The arrow turns smoothly and follows the map's geometry. Walking away from a vestige you discovered re-arms it, so you can find it again.
- Keeper vestiges are placed from map coordinates, built from cross-checked public data (Forever client maps first): rare enemies, Forever secrets (a hint, never the answer), dungeon entrances, the Horde start of the Cozy Sleeping Bag chain and a few light-hearted ones. 64 Keeper vestiges in 1.3.4.
- New words: "nothing to see", "napping".
- `/vg where` prints your position, to report a misplaced vestige. `/vg demo` shows the discovery popup.
- Capitals fixed after a conjunction: "but be wary of ambush", while words keep theirs ("and then Horde!").

## 1.1.0 (2026-11-26)

- The Keeper's vestiges: hand-placed vestiges ship with the addon, so the world is never empty on day one. They are signed "Left by the Keeper of Vestiges" and tinted pale blue.
- They never travel on the network. Disparaging one hides it for you only, and each one steps aside on its own once players have engraved 3 vestiges within 60 yd.
- A small public API for the founder's workshop (Vestiges Atelier), a separate addon that is never published.

## 1.0.0 (2026-11-26)

First version, for WoW: Forever 1.60.x.

- Engrave: `/vg` opens the composer. Phrases are built from templates, conjunctions and words: no free text, so no insults and nothing to moderate.
- Discover: a golden compass points to the nearest vestige. Walk onto it and the message appears.
- Appraise or disparage: well-rated vestiges last 60 days instead of 21, heavily disparaged ones fade away.
- Graves: each death in the open world leaves a skull in the colours of the class on the world map. Where many adventurers fell, a mass grave warning greets the next traveller.
- World map: every known vestige and grave, with tooltips.
- Every language at once: only word numbers travel on the network (French and English at launch).
- Fair play: open world only (nothing is sent inside instances), no combat data, authors vouched for by the server, 12 active vestiges per player, trial accounts can read but not engrave.
