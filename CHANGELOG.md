# Changelog

## 1.03 (2026-12-01)

A bug-fix release. Controls and save files are unchanged: 1.02 career and Create-a-Wrestler saves
carry over as they are.

### Matches
- **The count-out starts over when everyone is back in.** A wrestler who stepped out for less than
  a second left the referee watching the floor, and on the next trip out the count reached one
  almost at once.
- **Nothing is taped with instant replays switched off.** Every match still recorded its last eight
  seconds for a replay that would never play.

### Career
- **The World title shot goes to the number one in the rankings**, as the rankings screen says,
  even when that is your tag partner. Your partner can now win the World title, or challenge you
  for yours.
- **An unlock survives a restart while the unlocks file can't be written.** The results page
  reported the unlock and a successful save, but after a restart it was gone. The career save now
  holds on to it until the unlocks file can be written.
- **A damaged career save is no longer offered under Continue.** An incomplete or damaged save
  (or one from a newer version) could open the hub and then fail to book the next show. The menu
  now says the save couldn't be read, and a copy of it is kept in the save folder
  (`career.json.unreadable-…`) before a new career replaces it.
- **An interrupted save is never swapped for an older one.** If the game stopped while replacing a
  save, a copy from the game's working-title days could be put in its place at the next start, and
  a save cut short by a crash could be read as a real one.

### For developers
- The `--balance` soak credits damage to the move that dealt it. Every hit used to be booked to the
  move before it, the first one as `?`. Wrestlers emit `damaged(victim, attacker, move_id, amount)`
  as damage lands.
- Soak win-loss records count every entrant of a tag match, by team, and a double count-out is a
  draw for all four.
- `tools/test.sh` stops with the importer's log and exit status when the asset import fails, instead
  of running the tests against stale imports. `tools/test_test_sh.sh` checks it.
- `tools/move_sheet.sh` keeps each time label with its own frame when a capture fails.
  `tools/test_move_sheet.sh` checks it.
- The props no longer keep a copy of the props scene for the whole session, which was reported as
  leaked objects at exit.
- 24 new tests cover the fixes above, including a career saved by 1.01.

## 1.02 (2026-11-10)

A new look and a round of bug fixes. Controls are unchanged, and 1.01 career and Create-a-Wrestler
saves carry over as they are: created wrestlers have an average face until you edit them.

### New look
- **Wrestlers are remodelled.** Defined muscles, hands with fingers, boots with soles (and bare feet
  for barefoot wrestlers), and faces with eyelids, brows, noses, lips and ears. Mullet, mohawk,
  flattop and long hair have combed strands.
- **Everyone has their own face.** Each wrestler on the roster has a different jaw, chin, nose,
  brow, cheeks, eyes and lips, and the feminine body type now has a feminine face.
- **The ring is rebuilt.** Padded turnbuckles, lettering on the apron, a logo on the canvas, steel
  steps, tiled floor mats and a sectioned barricade.
- **New chair and table.** A tubular folding chair, and a table that breaks into jagged pieces.
- **The arena is rebuilt.** A stage with LED columns and a curtained entrance, a lit ramp, a
  lighting truss with moving lights, banners, railings, a commentary desk and a timekeeper's table.

### Matches
- **Skipping an entrance can no longer lock up a tag match.** If the entrance was skipped while a
  partner was climbing onto the apron, that partner's first tag-in sent them straight back out. A
  CPU then never came in, and the match could not end.
- **The final bell stops everyone.** A partner stepping through the ropes as the match ended kept
  walking on the last input, out of the ring and into the barricade, and a winner in that spot
  never celebrated.
- **A stomp on a falling opponent no longer gets them up early.** Hitting someone before they
  reached the mat left them down for a fraction of a second instead of the full time.
- **A running attack gives up the wake-up protection**, like every other attack.
- **A reversed finisher gets no finisher treatment.** The slow motion, flash and crowd pop played in
  the middle of the counter.
- **Menu buttons are not moves.** Closing the pause menu with pad B made the wrestler sprint off,
  and skipped an entrance in progress. The button that skipped an entrance was performed at the
  bell.
- **Nobody acts before the bell.** A CPU wrestler could taunt for momentum and wander off in a
  short gap after rolling into the ring.
- **The CPU drops a chair when its opponent is down.** It could hold on to it and wander.
- **Ringside double teams stand clear of the apron on every side**, not only one.
- **The referee stands still at the ropes during a count-out**, instead of walking on the spot.

### Career
- **Unlocks are no longer lost.** If the unlocks file couldn't be written, the game announced the
  unlock anyway and it was gone after a restart. It is now saved as soon as it can be, and the
  title unlocks go to whoever holds the belt.
- **A lost unlock no longer breaks a career.** A career that includes a hidden wrestler, or is
  played as one, unlocks them again when it loads.
- **Saves are written safely.** Career, created-wrestler and unlock saves are replaced only once
  the new file is complete, so a failed write leaves the old save whole.
- **The failed-save warning stays** after going to the ring and back, with its **Retry save** row.
- **The victory jingle plays on the results page.** It was silent if the jingle had already finished.

### Create-a-Wrestler
- **A new FACE tab** shapes the jaw, chin, nose, brow, cheeks, eyes and lips.
- **Backspace on a full name removes the last letter**, not the one before it.
- **The hub shows only the current lineup.** Wrestlers left over from a tag lineup could reappear,
  one standing inside another.

### Sound and graphics
- **Crowd pops keep their burst of camera flashes.** It was cut off after one frame.
- **Changing an option no longer un-maximizes the window.**

### For developers
- The wrestler is meshed on a 2.5 mm grid (sparse, multi-threaded) with separate triangle budgets
  for the head and hands. `wrestler.glb` is about 22 MB and a full asset build takes about 2 minutes.
- `blender/preview.py` renders clay views of the body; the showcase scene has a free camera and can
  show the ringside props.
- The regenerated-model check compares meshes as geometry, so Blender renumbering vertices no
  longer rewrites the assets. An existing model that can't be read is replaced instead of failing
  the build.
- `tools/test.sh` fails when a script can't be loaded. A test file that didn't parse used to be
  skipped while the run still reported success.
- 28 new tests cover the fixes above, face shapes and the FACE tab.

## 1.01 (2026-11-06)

A bug-fix release. Controls and save files are unchanged: 1.0 career and Create-a-Wrestler saves
carry over as they are.

### Matches
- **Wrestler height no longer throws off ring exits and climbs.** Tall wrestlers sank into the
  floor and short ones floated above it while rolling out of the ring, climbing back in, going
  over the top rope or climbing a turnbuckle, then snapped into place at the end. Every height
  now follows the same path to the floor, the apron and the top rope. (#8)
- **No more dip after landing on the floor.** A wrestler knocked over the top rope or thrown with a
  rope toss briefly dropped about a metre below the floor before popping back up, and every throw
  that leaves the opponent down slid them a short way on landing. They now land and stay put.
- **Double teams at ringside play on the floor.** A double suplex started from a tie-up under the
  ring played out under the canvas. (#13)
- **Irish whips outside the ring stay outside.** A whip on the floor could aim at an in-ring
  turnbuckle and snap the wrestler across the ring onto it. (#14)
- **Pausing freezes entrances.** Wrestlers kept walking to the ring, and the next entrance started,
  while the match was paused. (#18)
- **Moves near the ropes stay on one side of them.** Ground attacks and running grapples could pull
  an opponent through the ropes, between the ring and the floor. (#2)
- **Tag-team count-outs are scored correctly.** After a tag, a count-out win could be recorded as a
  draw. (#1)

### Career
- **Failed saves are no longer silent.** If the career can't be saved (for example, the save folder
  can't be written), you now see a warning and can retry. Save & quit only leaves once the save has
  worked, and throwing away unsaved progress needs a confirmed **Discard progress**. A retried save
  never counts a match result twice. (#16)
- **A restarted career plays its opening story.** Starting a new career in the same session skipped
  the introduction. (#19)
- **A post-match promo no longer skips the next show's story.** (#5)
- **Pay-per-view cards book each wrestler once.** A simulated title loser could be booked a second
  time on the same show. (#6)

### Create-a-Wrestler
- **A failed save or delete leaves your roster alone.** If the wrestler file can't be written, edits
  and deletions no longer half-apply. A failed delete keeps you in the editor with a message, so you
  can try again. (#15)

### Sound and graphics
- **Quick menu changes no longer silence the music.** Switching screens while a theme was still
  fading in could leave the new theme inaudible. (#17)
- **The crowd's fan boxes face outward.** (#7)
- **Cyber face plates get their metallic shine.** (#10)

### For developers
- `tools/export.sh` fails when Godot's import or export fails, instead of reporting success and
  keeping an old build. (#3)
- `tools/build_assets.sh` fails when a Blender generator raises an error or the import fails. (#4)
- The regenerated-model check no longer ignores changes that only fix triangle winding. (#9)
- GitHub Actions runs the test suite and a 10-minute simulated soak on every push to `main` and every pull request.
- New tests cover root motion at every wrestler height, landings, save failures, music fades,
  paused entrances and ringside moves.

Numbers in brackets are GitHub issues.

## 1.0 (2026-10-28)

First release.
