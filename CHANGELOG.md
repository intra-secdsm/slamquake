# Changelog

## 1.10 (2026-12-23)

Everything on screen is rebuilt: the wrestlers, the ring, the crowd, the props and all five arenas.
Characters, costumes and controls are the same, and 1.09 career, Create-a-Wrestler and settings files
carry over as they are.

**You need a GPU:** this version is made for a graphics card with Vulkan. Built-in graphics start on Low.

### Wrestlers
- **New bodies.** Larger than life, with believable anatomy: big arms, shoulders and legs on the heavy
  wrestlers too, and carved muscles on the lean ones. Skin has pores, veins and creases, and hands close
  into real fists.
- **Real gear.** Laced boots, padded knees and elbows, wristbands and shirts are separate garments now.
  Costume designs run on from the tights to the boots and pads.
- **Championship belts fit every waist,** also over a shirt.
- **Hair and beards are made of strands** that catch the light, in every style.
- **New faces** with lashes, teeth and deeper eyes. Wrestlers blink, wince, frown and shout.

### Ring and props
- The ring has a printed canvas, a skirt with the game's logo, taped ropes and steel posts.
- **New steel chair and table.** The table breaks into splintered pieces that stay in sight, and its legs
  tip over. The mats at ringside are thinner.

### Arenas and crowd
- **All five arenas are rebuilt** with real materials, moving lamps and beams, boards with running
  messages, and torches and drums that burn.
- **The crowd is made of people.** Men, women and children in shirts, jackets and caps clap, cheer, pump
  their fists and hold up hand-lettered signs.
- **The ring is bright and the house is dark,** so the wrestlers stand out. Ring lamps cast softer shadows.
- **A clear view.** Roofs, lamps and walls no longer hide the wrestlers when the camera pulls back.

### Loading
- **The loading screen says what is going on.** A meter runs under the box art, and so do the latest rumours from
  backstage. Splines are reticulated.
- **The game starts faster,** on Low most of all. Only the first start of a new version takes longer, while your graphics
  driver gets to know it. The meter keeps moving.
- **No more hiccups in the first match.** Pyro, hits and everything else are ready before the menu opens.
- Changing the Graphics option goes through the loading screen, too.

### Performance
- **Graphics: Low** also uses lighter wrestlers and simpler fans.
- **Laptops start on Low.** High needs a graphics card now, so on built-in graphics the game picks Low by itself,
  also when 1.09 had saved High. You can change it in Options.
- The game is a bigger download: about 215 MB in place of 75 MB.

### For developers
- `tools/build_assets.sh` has the new targets `body`, `hair`, `textures` and `crowd`. It refuses names it doesn't
  know, and `--quick` is gone.
- `--low` starts any scene with Low graphics. `look_lineup.tscn` takes `--arena`, `--labels=0` and `--anim=rest`,
  and like `env_shots.tscn` in every setup, `--from`, `--to` and `--fov`.
- `tools/export.sh` compiles the shaders into the builds, which takes a desktop session or `xvfb`. A new shader has to be
  listed in two places (see `docs/ART_PIPELINE.md`), and tests tell you if you forget.
- `--load_times` prints how long each step of the loading takes.
- 32 more tests cover the garments, belts, materials, lighting, camera view, broken table, loading, Low graphics and who
  starts on it.
- `docs/ART_PIPELINE.md` describes how all of it is made.

## 1.09.1 (2026-12-22)

Three bug fixes. Nothing else has changed, and 1.09 career, Create-a-Wrestler and settings files
carry over as they are.

### Fixes
- **Esc and B no longer crash the game on the first page of the career.** They lead back to the main
  menu.
- **One push of an analog stick is one step in the menus.** It could jump several wrestlers, letters
  or settings at once.
- **The game no longer hangs when you quit soon after its first start.** This happened mostly on
  computers with eight processor threads or fewer. Closing it that early can still take a few seconds.

### For developers
- A new test and two more cases of the start-up test cover these fixes.

## 1.09 (2026-12-18)

Six new wrestlers join the roster, each with a finisher, entrance theme and victory pose of their
own. Created wrestlers get their new hairstyles, patterns and gear. Controls are unchanged, and
1.08 career, Create-a-Wrestler and settings files carry over as they are.

### New wrestlers
- **Otis Graves, "The Night Porter"** (brawler) wears a patchwork mask, a bloodied button-up and
  long, stringy hair. His finisher is **Clock Out**, a delayed DDT.
- **Vesper Crow, "The Bell Keeper"** (powerhouse) finishes with **Death Knell**, a delayed jumping
  piledriver, and walks out to a gothic choir.
- **Marisol Vega, "The Golden Hour"** (high-flyer) finishes with **Full Bloom**, a vaulting
  neckbreaker.
- **Rex Redline, "The Human Hot Rod"** (showman) finishes with **Overdrive**, a double-pump snap
  suplex.
- **Amara Flint, "The Living Foundry"** (powerhouse) finishes with **Hammer Fall**, a turning
  powerslam, and walks out to industrial rock.
- **Lucien Frost, "The Perfect Fracture"** (technician) finishes with **Cold Front**, a rocking
  gutwrench suplex, and walks out to an icy electronic theme.
- Every new finisher has its own sound and broadcast camera shot, and every new wrestler has their
  own entrance walk, victory pose and titantron graphic.

### Create-a-Wrestler
- **Six new hairstyles:** Stringy, Raven, Rosette, Hotrod, Crucible and Glacier.
- **New gear:** the Patchwork mask, a *Bloodied button-up* shirt under Attire, and five new
  patterns (Cathedral, Marigold, Speedway, Magma and Prism).
- **Three new entrance themes** (Beneath the Belfry, Pour the Steel and Black Ice) and five new
  titantron graphics.
- All six new finishers can be given to created wrestlers.

### Career
- The rankings now hold all 14 built-in wrestlers, and there are six tag teams to face instead of
  three.

### For developers
- 2 new tests cover Otis's mask and shirt and the contact during Clock Out. Roster tests now count
  the roster instead of expecting eight wrestlers.

## 1.08 (2026-12-18)

Better-looking wrestlers and livelier crowds. Bodies, skin, eyes and hair are reworked, the ring has
new lighting, and the fans in every arena look and cheer differently. Created wrestlers can give
their facial hair its own colour. Controls are unchanged, and 1.07 career, Create-a-Wrestler and
settings files carry over as they are.

### Wrestlers
- **Resculpted bodies.** Shoulders, arms, chest and abs have more definition, and shoulders,
  elbows, wrists and knees bend more smoothly, with fewer folds under raised arms.
- **Rounder bellies.** Big guts no longer fold at the navel, and abs fade as the belly grows.
- **Skin looks less like plastic,** with softer highlights. Irises, brows and eyelids are shaded.
- **Hair and beards show their strands.**

### Create-a-Wrestler
- **Facial hair can have its own colour.** Head → *Facial hair colour* offers *Match hair* or any of
  the 14 hair colours. Saved wrestlers keep matching their hair.

### Arenas
- **New ring lighting:** an angled key light with rebalanced fill and rim lights, and softer
  shadows across the wrestlers.
- **Livelier crowds.** Fans vary in build, hair, shirts, shoes, wrist tape and faces. Some wear
  numbered jerseys, shorts, face paint or the venue's colours. They clap, glance around and blink,
  and hold up crown and number-one signs as well as the old ones.
- **The house lights sweep the seats** instead of the empty floor, and turn back before the
  entrance. The upper tiers are dimmer.

### For developers
- `tools/character_shots.sh <dir>` takes seven repeatable wrestler captures for comparing builds.
- `look_lineup.tscn` takes `--venue`, `--face` and `--effort`. `env_shots.tscn` takes
  `--setup=stands [--venue=...] [--roar]` for a close look at the front rows.
- 12 new tests cover the changes above.

## 1.07 (2026-12-16)

Smarter CPU pins and an experimental preview of full-body falls. This is the first public release
since 1.06, so it also brings everything in the 1.06.1 to 1.06.4 test builds below: springboards,
sculpted belts, faces that wince and tire, two new finishers and restyled menus. Career,
Create-a-Wrestler and settings files from 1.06 and the test builds carry over as they are.

### CPU wrestlers
- **The CPU no longer wastes pins.** It skips covers under the ropes, which the referee would break
  at once, and covers on a tag wrestler who isn't legal. The rules for pins are unchanged.

### Experimental: full-body falls
- **Start the game with `-- --contact-falls` to try them.** Falling wrestlers bend the ropes, land
  on top of other wrestlers and knock loose chairs and table pieces around. Instant replays show
  the same falls.
- Without the flag, falls work as before. *Ragdoll falls* must be on in Options. Damage and
  recovery times don't change. Very fast contacts can be missed, and wrestlers can overlap as they
  settle.

### For developers
- `tools/screenshot.sh res://dev/env_shots.tscn` takes
  `--setup=contact --contact=ropes|body|debris [--contact-falls] [--at=SECONDS]`.
- 8 new tests cover the changes above.

## 1.06.4 (2026-12-16)

CPU wrestlers now use the apron: they springboard, pull opponents out to ringside and suplex them
back in. Also a fix for tag partners getting stuck in the ring. Controls are unchanged, and 1.06.3
career, Create-a-Wrestler and settings files carry over as they are.

### On the apron
- **CPU wrestlers springboard off the top rope.** They step out while you're down and launch as you
  get up, high-flyers most of all. They can mistime it, and some wait too long. Dodge the jump,
  knock them off the apron or suplex them back inside.
- **They also pull opponents to ringside and suplex them in from the apron** when the chance is
  there.
- **A springboard can now target an opponent who is getting up,** for players too. Land before they
  are steady on their feet and you miss.

### Tag matches
- **A partner the referee is sending back to the apron is left alone.** Grabs and other locked-on
  moves, from CPU wrestlers and players alike, go to the legal opponent instead. Opponents used to
  keep attacking the illegal partner, who could not leave the ring. Wide strikes can still hit them.

### For developers
- Soak reports show how many corner dives, springboards and apron dives hit or missed.
- `tools/screenshot.sh res://dev/env_shots.tscn` takes `--setup=cpu_springboard`.
- Tests ignore Jolt's harmless job-limit warning, which appeared at random on a busy machine.
- 7 new tests cover the changes above.

## 1.06.3 (2026-12-14)

Springboard attacks from the apron, a mat that gives under heavy landings, and the broadcast look
carried through every menu. Controls are unchanged apart from the new springboard input, and
1.06.2 career, Create-a-Wrestler and settings files carry over as they are.

### Springboards
- **From the apron, hold toward the ring and press Punch or Kick** to spring off the top rope
  and back inside. Punch drops an elbow and Kick a splash on a downed opponent. Either one hits a
  standing opponent with a crossbody. Release the direction to dive to the floor as before.
- The landing spot is fixed once you jump, so an opponent who gets up or moves can make you miss.
- The pause move list shows the new input.

### The ring
- **The canvas and its centre print compress and rebound under heavy landings,** and wrestlers
  lying on the mat move with it. Two landings can overlap, and instant replays show the same flex.
- In-ring crossbodies shake the mat when the diver touches down, not at the moment of contact.

### Menus
- **Angled broadcast panels on every menu:** the title screen, match setup, options, credits,
  Create-a-Wrestler, name entry, career pages, pause, move list and post-match choices.
- **Press Start can be clicked.** Each option explains what it does, and the volume settings
  show a level meter.
- Create-a-Wrestler shows a live preview as you browse saved wrestlers and roster copies. Click
  the editor tabs, or switch them with Q/E or LB/RB.
- Career records show your rank, wins and losses, and points. Long records and rankings scroll,
  and Back stays on screen.

### For developers
- `tools/screenshot.sh res://dev/env_shots.tscn` takes `--setup=springboard`
  `[--move=elbow|splash|crossbody]`.
- 8 new tests cover the changes above.

## 1.06.2 (2026-12-14)

Wrestlers that blink, wince, shout and tire as a match goes on, new finishers for Roxy Ravage and
Mister Midnight, and a sound and camera move of its own for every finisher. Controls are unchanged,
and 1.06.1 career, Create-a-Wrestler and settings files carry over as they are.

### Faces and fatigue
- **Wrestlers blink, wince when they're hit and shout** on strikes, dives, taunts and in the
  victory pose. Beards and moustaches move with the jaw.
- **Fatigue shows.** Breathing gets faster and deeper as a wrestler wears down, eyelids grow heavy,
  and an exhausted wrestler sways and staggers on the spot. Sweat builds up over the match.
- The closing shot keeps each winner's sweat and fatigue from the match.

### Hair and loose gear
- **Long hair, mullets and ponytails swing and settle** as wrestlers move and turn their heads,
  along with Quetzal Neón's crest, Overclock's hair and headband tails.
- Instant replays show the same expressions, breathing and hair movement as the live match.

### Finishers
- **Roxy Ravage has a new finisher, Riot Spiral,** a spinning lariat, in place of Wipeout.
- **Mister Midnight has a new finisher, Last Chime,** a delayed vertical suplex held with a one-arm
  salute, in place of Checkmate.
- Both fit wrestlers of every height and can be picked in Create-a-Wrestler. Created wrestlers keep
  the finisher they already have.
- **Every finisher has its own impact sound and live camera move,** timed to the moment of contact.
  The Thunder Bomb keeps its bass boom.

### For developers
- `tools/synth_sfx.py` generates the nine new finisher sounds.
- 8 new tests cover the changes above.

## 1.06.1 (2026-12-14)

Sculpted championship belts, and the title screen now shows the version. Controls are unchanged,
and 1.06 career, Create-a-Wrestler and settings files carry over as they are.

### Championships
- **The World and tag titles are now sculpted 3D belts** instead of a design painted on the
  waist. The World title has a gold shield with a star over an enamel globe and ruby accents; the
  tag titles have silver octagonal plates with paired stars and blue stones.
- Both have bevelled, engraved plates, side medallions, stitching and snap fasteners on a leather
  strap. They fit every body type, build and gut, and stay rigid as the champion bends and twists.
- Champions still hand the belt to the referee at the bell and get it back in the victory reveal.

### Title screen
- **The footer shows the build version** in place of the old "playtest build" note.

### For developers
- `tools/build_assets.sh belts` builds the belts. They are a new target in the default build.
- 2 new tests cover the belts, and 1 covers the title footer.

## 1.06 (2026-12-13)

Five arenas with lighting that follows the match, a fight on the apron and a new end to every
match: a closing shot with victory poses. Also a new match HUD, crowd reactions to near falls and
optional ragdoll falls. Existing controls are unchanged, and 1.05 career, Create-a-Wrestler and
settings files carry over as they are.

### Arenas and lighting
- **Five venues:** the Local Gymnasium, the Underground, the Beachfront Stadium, the Television
  Arena and the Championship Spectacular. Each has its own set, crowd size and colours.
- **Pick an arena in match setup.** Highlighting *Arena* pulls the camera back to show the venue
  with your wrestlers in the ring, and left and right tour all five. The choice lasts until the
  game closes.
- **Career books its own venues.** Weekly shows start in the gym and move to the TV arena after the
  first month. Grudge matches alternate between the Underground and the beach by month, and title
  matches go to the Championship Spectacular. Existing careers pick this up without any save
  changes.
- **The lighting follows the match.** Crowd heat drives the house lights and walkouts wash the
  stage. Finishers and two-counts dim the lights around the ring, a late kick-out brings them back
  up, and the winner gets a gold rim light. *Reduce flashes* keeps all of it steady.

### On the apron
- **Apron dives.** At the middle of any side, hold outward and tap Grapple to step out onto the
  apron. Punch drops an elbow and Kick a splash onto a downed opponent on the floor; either one
  launches a crossbody at a standing opponent. A missed dive hurts, and landing on the table can
  break it.
- **Apron counters.** From inside, strike a wrestler braced on the apron to knock them to the floor,
  or grapple to suplex them back into the ring. From the apron, hold toward the ring and grapple to
  pull an opponent over the ropes, then follow up with a dive.
- In tag matches only the legal wrestler can step out, and partners waiting at their corner can't
  be attacked there.

### End of the match
- **A closing shot after the replay** frames the winner, or both tag partners, at centre ring in a
  signature victory pose. On title nights the title card, belts and confetti arrive on the
  fanfare's held chord. Draws keep the wide shot.
- **The crowd reacts to near falls.** At two they lean in and lower their signs, a late kick-out
  brings them to their feet, and a title win sends a wave up the stands.

### Match HUD and camera
- **A new HUD** with segmented health bars that show recent damage, player and CPU badges, and a
  momentum meter that counts down during a SPECIAL. In tag matches the legal wrestler is on top,
  with a smaller panel showing the partner's apron status.
- **The pin count is on screen:** the defender's name, their kick-out progress and the referee's
  count.
- **The live camera frames dives from the climb to the landing,** widens for tag saves and tilts
  down for action at ringside.
- **New in Options: *Reduce camera shake* and *Reduce flashes*.** Both start off and save
  separately.

### Wrestlers
- **Ragdoll falls** (in Options, on by default): arms and legs react to knockdowns, dropkicks,
  tackles, falls over the ropes and table landings. Turn it off for the original animations.
- **Finishers, the double suplex and pins now fit wrestlers of every height,** from the shortest
  to the tallest created wrestler.

### Menus
- **The versus lineup** shows team colours, player assignments and championship belts. A wrestler
  picked twice in a tag match previews the alternate gear they will wear.
- **Career results** highlight rank, record, points, title changes, title defences and unlocks.

### Fixes
- Dust no longer appears as a visible cloud while its particles warm up.
- The game no longer leaves a loading resource behind at exit after opening the main menu.

### For developers
- `tools/build_assets.sh arena` builds the four new venues along with the TV arena.
- `--tour` makes the CPU soak test cycle through the arenas between matches.
- A smoke test starts the game in a separate process and fails if anything is leaked at exit.
- 56 new tests cover the changes above.

## 1.05 (2026-12-13)

Bigger entrances, harder-hitting impacts and a new instant replay, plus fixes for a stalled no-DQ
match and a repeated get-up. Controls are unchanged, and 1.04 career and Create-a-Wrestler saves
carry over as they are.

### Entrances
- **Walkouts follow the beat of each wrestler's theme.** The theme starts from its opening beat;
  the lights, pyro and nameplate hit on the second beat, and the walk starts on the beat after the
  last burst.
- **The camera sweeps across the stage, then tracks the walk down the ramp.** In tag matches it
  keeps both partners in frame.
- **A new nameplate slides in,** coloured to match the wrestler and sized to fit a team name.
- **Champions are introduced last,** with a gold crown on the nameplate, their title on the
  Titantron and an extra beat on stage. A wrestler who holds both the world and tag titles wears
  the tag belt in tag matches.
- **Each of the ten wrestlers has a Titantron screen of their own.** Roxy Ravage's hurricane and
  Mister Midnight's clock are new, and Create-a-Wrestler offers both.
- Flame jets line the stage on either side of the aisle and burn as tapered flames.
- Skipping an entrance clears the lights, pyro and nameplate at once.

### Impacts
- **Strikes throw sparks and sweat in the direction of the blow.** Blocked hits stay clean.
- **Throws raise dust where the wrestler lands,** including throws to the floor. A big landing
  sends a ripple through the ropes, and a wrestler whipped into the corner shakes the ropes on both
  sides of the turnbuckle.
- **Finishers land with a shockwave** in the attacker's colour. The flash, the crowd's roar and the
  camera shake now come on contact, so a reversed finisher gets none of them. The flash is lighter,
  so the landing stays visible.

### Instant replay
- **The replay shows the winning finisher,** slowing to 0.28× at the landing. Without a finisher
  on the pinned wrestler, it shows the cover and slows to 0.5× at the referee's third slap.
- **A replay camera follows the wrestlers through the lift and landing,** then switches to a
  higher angle for the cover.
- **The replay plays back the hits, sounds, rope motion, chairs and tables** in time with the
  picture. A caption shows the move name and playback speed.
- Press **Enter** or **A** to skip the replay. Skipping leaves the live crowd and music playing.

### Fixes
- **The navel no longer shows through a championship belt.**
- **A no-DQ match can no longer stall with both wrestlers brawling on the floor.** CPU wrestlers
  now head back to the ring after 10 to 16 seconds outside.
- **The leg drop and the powerslam no longer play a second get-up** for the attacker after they
  stand up.

### For developers
- The asset tests check that every move ends in the pose its next state starts from.
- Rope motion updates the existing mesh in place instead of rebuilding it.
- 21 new tests cover the changes above.

## 1.04 (2026-12-12)

A new look for the whole roster, livelier movement and new sounds for the arena. Controls are
unchanged, and 1.03 career and Create-a-Wrestler saves carry over as they are: created wrestlers
keep their looks, themes and move sets.

### New look
- **Every wrestler on the roster has signature ring gear.** Thunder Mack has a swept mullet, a
  headband and a horseshoe moustache. Zip Volta has a fanned mohawk and a mirrored visor. Bruno
  Kessler has vented headgear and a strongman singlet. Quetzal Neón has a sculpted feather crest and
  a laced mask. Silas Wren has a chess kit with a rook crest. Kai Breakwater has layered beach hair
  and sunset board shorts. Overclock has a mechanical eyepiece, swept locks and a circuit-lit arm.
  Nova Reyes has a high ponytail and starburst gear. Roxy Ravage has a pink undercut and
  broken-heart gear, and Mister Midnight a crescent crown and a starry mask. Heights, stats and
  moves are unchanged.
- **Create-a-Wrestler has the new pieces:** the hairstyles, the Quetzal and Eclipse masks, the
  visor and optic, new face paint and patterns, and an iris size control.
- **The ring has a woven canvas** with dark binding, corner accents and a centre logo the arena
  lights no longer wash out.
- **The crowd are cheering fans** with heads, arms and jerseys, holding up signs with hearts, bolts
  and stars that move with their hands.

### Movement
- **Each of the ten wrestlers stands, walks, runs and walks to the ring in their own way.** Created
  wrestlers move like the roster wrestler closest to their fighting style.
- **Hurt wrestlers look it.** At 30% health or less a wrestler changes stance and gets up with more
  effort. The time it takes is unchanged.
- **Feet stay planted.** Walks and runs match each wrestler's height and speed, and speeding up
  from a walk into a run keeps the same foot on the mat.
- **Combos flow through hitstop.** A quick second punch now chains reliably: presses made during
  the freeze on a hit are kept. Jabs and crosses connect at the fist, head and body hits get
  different reactions, a blocked hit makes the guard flinch, and a tackle and a dropkick each have
  their own fall. Damage, reach and timing are unchanged.
- **Both wrestlers keep moving through a tie-up,** and a throw late in it still works.

### Sound
- **Strikes and throws sound different from each other:** jabs, crosses, kicks, knees, chops,
  slams, suplexes and stomps each have their own sound, and throws are heard where the wrestler
  lands. The crowd dips for a moment on a hard hit.
- **The crowd reacts to the match.** It chants as the match heats up, gasps at two, roars at a
  late kick-out and boos a disqualification or a draw. Reactions follow the Crowd volume slider.
- **Roxy Ravage and Mister Midnight have entrance themes of their own,** "Hurricane Warning" and
  "The Last Hour", and created wrestlers can walk out to them too.
- **The winner leaves to their own music.** Each of the 13 themes has a short victory ending, title
  matches end with a championship fanfare, and the career results page keeps the winner's music.
- The soundtrack is mixed in stereo, and a limiter keeps a bell, a big hit, the music and the
  crowd from clipping together.

### Fixes
- **Controls respond as soon as the bell rings after a full entrance.** The entrance kept
  listening for a skip, so a button held at the bell (such as Run) didn't work.
- **The referee's five-second count on an illegal tag partner is enforced.** A held button or a
  buffered move could keep the partner in the ring; now the partner walks back to the corner, climbs
  down from a turnbuckle and drops a chair first. Reserves stay on the apron until both teams have
  made their entrances.
- **The arrows on the Tag Team and Copy rows can be clicked** to change the wrestler. Clicking the
  label still switches the player or opens the editor.
- **Deleting a created wrestler no longer changes the other picks** in singles and tag setups.

### For developers
- `tools/build_assets.sh` has three new targets, `crest`, `overclock` and `headliners`, for the
  sculpted head and gear pieces. They rebuild byte-identical, as the other targets do.
- The animation library grew from 125 to 171 clips: per-wrestler idles, walks, runs and walkouts,
  tired idles and get-ups, and new hit reactions and falls. The manifest records each stride length.
- `tools/synth_sfx.py` and `tools/synth_music.py` synthesize the new sounds, the two new themes and
  the victory endings. All 65 WAVs rebuild byte-identical, and all are CC0.
- Save tests create their temporary folders before listing them.
- 39 new tests cover the changes above.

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
