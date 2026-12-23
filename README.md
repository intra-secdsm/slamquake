# SLAMQUAKE! Suplex Spectacular!

<img src="docs/art/SLAMQUAKE-Suplex-Spectacular-cover-v2.png" alt="Box art" width="420">

*Big muscles. Bigger egos. Earth-shattering slams.*

An original 90s-style arcade pro wrestling game: grapples, top-rope dives, rope rebounds,
turnbuckle slams, folding chairs and tables. Includes 1v1 arcade/practice, 2v2 tag team
(1–4 local players) and a career mode, across five arenas.

- **Engine:** Godot 4.7 (GDScript, Forward+, Jolt physics), project in [`game/`](game/)
- **Assets:** generated procedurally by Blender 5.2 Python scripts in [`blender/`](blender/)
- **Design:** [`docs/DESIGN.md`](docs/DESIGN.md) · **Art pipeline:** [`docs/ART_PIPELINE.md`](docs/ART_PIPELINE.md) · **Credits/licenses:** [`docs/CREDITS.md`](docs/CREDITS.md)

> **You need a GPU.** Version 1.10 has rebuilt visuals and is made for a PC with a graphics card and Vulkan. :D
> On built-in (laptop) graphics it starts on **Low** by itself, which newer chips can handle. If it is still too slow,
> [1.09.1](https://github.com/intra-secdsm/slamquake/releases/tag/v1.09.1) has the old, much lighter visuals.

![Quetzal Neón flies over the ropes at the Beachfront Stadium](docs/img/hero-1.10.jpg)
![Thunder Mack, Zip Volta, Bruno Kessler, Quetzal Neón and Silas Wren in the ring](docs/img/roster.png)
![Kai Breakwater, Overclock, Nova Reyes, Roxy Ravage and Mister Midnight in the ring](docs/img/roster2.png)

### New in 1.10: rebuilt visuals

The wrestlers, the ring, the crowd, the props and all five arenas have been rebuilt from scratch. Every
wrestler keeps their costume and colours, the controls are the same, and saved files carry over. A loading
screen with a progress meter now shows what the game is doing.

The same moves in 1.09 and 1.10:

![Four finishers, with a line sweeping from the 1.09 visuals to those of 1.10](docs/img/overhaul-in-motion.webp)

All sixteen wrestlers up close, before and after:

![Eight wrestlers up close in 1.09 and 1.10](docs/img/overhaul-portraits-1.jpg)
![The other eight wrestlers up close in 1.09 and 1.10](docs/img/overhaul-portraits-2.jpg)

The five arenas, before and after:

![The five arenas in 1.09 and 1.10](docs/img/overhaul-arenas.jpg)

More comparisons: [in action](docs/img/overhaul-action.jpg), [details](docs/img/overhaul-details.jpg),
[head to toe](docs/img/overhaul-wrestlers.jpg), [faces](docs/img/overhaul-faces.jpg) and
[the crowd, chair and table](docs/img/overhaul-ringside.jpg). Everything that changed is in the
[changelog](CHANGELOG.md).

The pictures of older versions below show the visuals of their time.

<details>
<summary>New in 1.09</summary>

Six new wrestlers: Otis Graves, Vesper Crow, Marisol Vega, Rex Redline, Amara Flint and Lucien Frost,
each with their own finisher, entrance and victory pose. Created wrestlers can use their new
hairstyles, masks, patterns and themes.

1.09.1 fixes three bugs: a crash when you left the first page of the career with Esc or B, a hang when
you quit soon after the first start, and analog sticks that jumped several choices at once in the menus.

![Otis Graves, Vesper Crow, Marisol Vega, Rex Redline, Amara Flint and Lucien Frost](docs/img/wrestlers-1.09.png)
![The six new finishers: Clock Out, Death Knell, Full Bloom, Overdrive, Hammer Fall and Cold Front](docs/img/finishers-1.09.png)

</details>

<details>
<summary>New in 1.08</summary>

Resculpted wrestlers with more natural skin, eyes and hair, new ring lighting, and crowds that clap,
look around and wear their own jerseys. Created wrestlers can colour their facial hair separately.

![Thunder Mack, Bruno Kessler, Nova Reyes and Kai Breakwater in 1.07 and 1.08](docs/img/wrestlers-1.08.png)
![Fans in the front rows at the Championship Spectacular](docs/img/crowd-1.08.png)
![Four created wrestlers with matching, white, auburn and pink facial hair](docs/img/facial-hair-colour.png)

</details>

<details>
<summary>New in 1.07</summary>

Springboard attacks off the top rope, sculpted championship belts, wrestlers who wince, shout and
tire, new finishers for Roxy Ravage and Mister Midnight, and a broadcast look for every menu. CPU
wrestlers fight on the apron too.

![Thunder Mack celebrates with the sculpted World title at the Championship Spectacular](docs/img/belt-victory.png)
![Thunder Mack at rest, wincing and shouting](docs/img/expressions.png)
![The Create-a-Wrestler attire tab with a live preview](docs/img/menu-attire.png)

Watch the [springboards](docs/img/springboards.webm), the [two new finishers](docs/img/finishers.webm)
and [Thunder Mack and Nova in motion](docs/img/expressions.webm) as they wince, shout and catch
their breath. There is also an experimental preview of
[full-body falls](docs/RAGDOLL.md#experimental-full-body-contacts).

</details>

<details>
<summary>New in 1.06</summary>

Five arenas with lighting that follows the match, dives and counters on the apron, and a closing
shot with a victory pose for every winner.

![Thunder Mack and Bruno Kessler square off at the Beachfront Stadium](docs/img/arena-beach.png)
![Zip Volta and Quetzal Neón pose at centre ring as tag team champions](docs/img/tag-victory.png)

Watch the [apron dives](docs/img/apron-moves.webm), the [apron counters](docs/img/apron-combat.webm),
the [closing shot](docs/img/closing-shot.webm) and [ragdoll falls](docs/img/ragdoll-ringside.webm).

</details>

### Before and after the 1.04 overhaul

In 1.04 every wrestler on the roster got signature ring gear, sculpted hair, masks and face paint,
the ring got a woven canvas, and the crowd became cheering fans with signs. The same scenes in 1.03
and 1.04:

![The first five of the roster in 1.03 and 1.04](docs/img/before_after_roster_104.png)
![The other five of the roster in 1.03 and 1.04](docs/img/before_after_roster2_104.png)
![The ring and the crowd in 1.03 and 1.04](docs/img/ringside_comparison.png)

Every wrestler up close (click for the full size):

| | |
|---|---|
| [<img src="docs/img/thunder_mack.png" alt="Thunder Mack before and after" width="400">](docs/img/thunder_mack.png) | [<img src="docs/img/zip_volta.png" alt="Zip Volta before and after" width="400">](docs/img/zip_volta.png) |
| [<img src="docs/img/bruno_kessler.png" alt="Bruno Kessler before and after" width="400">](docs/img/bruno_kessler.png) | [<img src="docs/img/quetzal_neon.png" alt="Quetzal Neón before and after" width="400">](docs/img/quetzal_neon.png) |
| [<img src="docs/img/silas_wren.png" alt="Silas Wren before and after" width="400">](docs/img/silas_wren.png) | [<img src="docs/img/kai_breakwater.png" alt="Kai Breakwater before and after" width="400">](docs/img/kai_breakwater.png) |
| [<img src="docs/img/overclock.png" alt="Overclock before and after" width="400">](docs/img/overclock.png) | [<img src="docs/img/nova_reyes.png" alt="Nova Reyes before and after" width="400">](docs/img/nova_reyes.png) |
| [<img src="docs/img/roxy_ravage.png" alt="Roxy Ravage before and after" width="400">](docs/img/roxy_ravage.png) | [<img src="docs/img/mister_midnight.png" alt="Mister Midnight before and after" width="400">](docs/img/mister_midnight.png) |

<details>
<summary>Before and after the 1.02 remodel</summary>

The wrestlers, ring and arena were rebuilt in 1.02: hands with fingers, defined muscles, combed
hair, a face of their own for every wrestler, and a new stage, ramp and ring. The same scenes in
1.01 and 1.03:

![Faces in 1.01 and 1.03](docs/img/before_after_faces.png)
![The roster in 1.01 and 1.03](docs/img/before_after_roster.png)
![An entrance in 1.01 and 1.03](docs/img/before_after_arena.png)

</details>

## Getting started

```bash
git lfs install            # once per machine (tools/setup.sh does this too)
git clone https://github.com/intra-secdsm/slamquake.git slamquake
cd slamquake
tools/setup.sh             # installs pinned Godot, Blender, git-lfs into ~/.local (no sudo)
tools/build_assets.sh      # optional: regenerate models/animations with Blender (see docs/ART_PIPELINE.md)
tools/test.sh              # run the test suite headlessly
godot --path game          # play
godot -e --path game       # open the editor
```

Pinned tool versions live in [`tools/versions.env`](tools/versions.env).
`tools/export.sh [Linux|Windows]` builds standalone executables into `build/`.
Run it in a desktop session, or install `xvfb` and `mesa-vulkan-drivers`: it compiles the shaders into the builds, for
which Godot needs a display and a Vulkan driver.

## Controls

| Action | Gamepad | Keyboard P1 | Keyboard P2 |
|---|---|---|---|
| Move | Left stick / D-pad | WASD | Arrows |
| Punch (tap repeatedly for a combo) | X | J | Num 1 |
| Kick (each wrestler's own kick; knocks down as a combo ender) | Y | I | Num 5 |
| Grapple: tie-up; from behind = their back grapple; vs a running opponent = back body drop | A | K | Num 2 |
| Run (hold; bounce off the ropes; punch/kick while running = their running attack) | B | L | Num 3 |
| Block (hold); **tap** just before a hit = parry, as a move starts on you = reversal; next to a downed opponent = **pin** | RB | Space | Num 0 |
| Taunt (builds momentum); with a SPECIAL = **finisher** | LB | U | Num 4 |
| Get up faster / kick out of a pin | mash any button | | |
| Pause | Start | Esc | Num Enter |
| Menus: move / change · confirm · back · change tab | D-pad or stick · A · B · LB/RB | Arrows · Enter · Esc · Q/E | |

**Every wrestler has their own moveset** (pause → [Move List](docs/img/menu-moves.png) shows it, and the on-screen help names
your moves). **In a tie-up:** punch, punch + direction, kick and kick + direction are four moves of
the wrestler's own (e.g. Thunder Mack: headbutt, body slam, vertical suplex, piledriver); run
(+ direction) = Irish whip into the ropes or a corner, grapple = shove away.
**Opponent down:** grapple = pick up, punch = their ground move (elbow/leg/knee drop), kick = stomp,
block = pin.
Whipped opponents coming back off the ropes can be clotheslined (punch/kick) or back body dropped (grapple).
**Using the ring:** hold a direction into the ropes for a moment to roll out to the floor (and into the
apron to roll back in). Whip an opponent toward nearby ropes from a tie-up to toss them over the top;
big hits near the ropes knock people out too. Grapple next to a corner to climb up, then punch/kick to
dive (crossbody onto a standing opponent, elbow drop/splash onto a downed one); strike a perched opponent
to knock them off. Grapple next to the chair to pick it up, punch to swing, grapple to drop it.
Land someone on the ringside table to smash it.

**[Apron dives](docs/img/apron-moves.webm)** — At the middle of any side, hold outward and tap
Grapple as you reach the ropes. Facing a downed opponent on the floor, press Punch for an elbow
drop or Kick for a splash. Either button launches a crossbody against a standing opponent.
Press Block or Grapple to step back inside, or wait 2.5 seconds. A missed dive hurts the attacker.

**[Springboards](docs/img/springboards.webm)** — From the apron, hold toward the ring and tap Punch or Kick to jump
onto the top rope and launch back inside. Punch drops an elbow and Kick lands a splash on
a downed opponent. Either hits an opponent who is standing or getting up with a crossbody; land
before they are steady on their feet and you miss. The landing is fixed once you commit, so
opponents can dodge. Release the direction to dive to the floor. CPU wrestlers springboard too,
high-flyers most of all. Catch them while they wait on the apron.

**[Apron counters](docs/img/apron-combat.webm)** — From inside the ring, strike a braced opponent
to knock them to the floor or tap Grapple at close range to suplex them back inside. From the
apron, hold toward the ring and tap Grapple to pull a nearby opponent over the ropes. You stay
on the apron for a follow-up dive. If nobody is in reach, you step back inside.

In tag matches, only the legal wrestler can set up a dive. Grapple at your corner still tags.

**Reading the [match HUD](docs/img/tag-hud.png)**

Each health segment represents 10 HP. The white trail shows recent damage. When you bank a
SPECIAL, the momentum bar turns gold and counts down the seconds left. In tag matches the legal
wrestler always appears above their partner. Your colour and player number stay with you after a tag.

During a [pin](docs/img/kick-out.png), watch the count at the bottom of the screen. If your name
appears there, mash any button to fill the bar before the third slap.

**Momentum and finishers:** landing offence, kicking out, parries, reversals and taunts fill the
momentum meter under your health bar (you also gain a little from taking punishment). A full meter
banks a **SPECIAL** for 20 seconds: you glow gold and hit a little harder. Press taunt in a tie-up, or
next to a dazed opponent, to hit your finisher. Kicking out right after a finisher is much harder.
Each finisher has its own impact sound and camera movement. [Watch Riot Spiral and Last Chime](docs/img/finishers.webm),
performed by Roxy Ravage and Mister Midnight. Both moves are available in Create-a-Wrestler.

**Reversals:** tap block just before a strike lands to parry it and leave the striker open; tap block
just as a tie-up move (or finisher, or Irish whip) starts on you to reverse it into a hip toss (or a
reversed whip). Mashing block never works: a press right after another one doesn't count.

**Tag team (2v2)** — On the [versus screen](docs/img/versus.png), pick *Tag Team*. Assign each slot to a human or the CPU
(press Enter/A on a slot to switch). Humans get input in slot order: P1 and P2 can use the keyboard,
P3 and P4 need gamepads 3 and 4. The legal wrestler fights while the partner waits on the far apron and
slowly recovers. **Tag** by pressing grapple next to your corner. Tagging out below half health is a
**hot tag**: your partner comes in with a burst of momentum. On the apron, push toward the ring to climb
in illegally; you get 5 seconds before the referee sends you back. Use that time to **break up a pin**
(strike the pinner) or to grab an opponent your partner has tied up for a **double suplex**. Only legal
wrestlers can pin, be pinned or be counted out, and the whole team wins or loses together.

Win by pinfall (pins under the ropes are broken). Normal rules add a 20-count count-out and
disqualification for chair shots; No DQ allows anything and has no count-outs.

Gamepad N always controls player N. F1 toggles the on-screen controls.

**The roster** (all original characters). Stats are power / speed / toughness / charisma (1–5, the
same 12-point budget for everyone); the CPU fights each one in character.

| Wrestler | Style | Finisher | Theme |
|---|---|---|---|
| Thunder Mack — "The Storm from South Street" | brawler | Thunder Bomb (powerbomb) | hard rock |
| Zip Volta — "100,000 Volts of High-Flying" | high-flyer | Volt Shock (jawbreaker) | electro |
| Bruno Kessler — "The Iron Wall" | powerhouse | Iron Drop (chokeslam) | heavy and slow |
| Quetzal Neón — "The Emerald Wings of Lucha" | high-flyer (masked) | Quetzal Rana (hurricanrana) | latin party rock |
| Silas Wren — "The Grandmaster of the Mat" | technician | Checkmate (exploder suplex) | baroque rock |
| Kai Breakwater — "Hang Ten. Hit Hard." | showman | Wipeout (spear) | surf rock |
| Overclock — "The Cybernetic Superstar" | powerhouse | System Crash (spinebuster) | industrial techno |
| Nova Reyes — "Brighter Than a Thousand Suns" | high-flyer | Supernova (fireman's-carry driver) | eurodance |
| Otis Graves — "The Night Porter" | brawler | Clock Out (delayed DDT) | grunge |
| Vesper Crow — "The Bell Keeper" | powerhouse | Death Knell (delayed jumping piledriver) | gothic choir |
| Marisol Vega — "The Golden Hour" | high-flyer | Full Bloom (vaulting neckbreaker) | funk |
| Rex Redline — "The Human Hot Rod" | showman | Overdrive (double-pump snap suplex) | stadium rock |
| Amara Flint — "The Living Foundry" | powerhouse | Hammer Fall (turning powerslam) | industrial rock |
| Lucien Frost — "The Perfect Fracture" | technician | Cold Front (rocking gutwrench suplex) | electronic |
| Roxy Ravage (career unlock) | brawler | Riot Spiral (spinning lariat) | heavy metal |
| Mister Midnight (career unlock) | technician | Last Chime (delayed vertical suplex) | organ and chimes |

**[Create-a-Wrestler](docs/img/menu-attire.png)** (main menu): start fresh or copy a roster wrestler, then edit the profile
(name, nickname, colour, entrance theme, pyro, titantron), body (type, height, build, muscle, gut,
skin), head (hair, facial hair, face paint, masks), attire (trunks, tights, singlet, top, bloodied button-up, patterns,
boots, pads, tattoos), every move slot including the finisher, and stats. The wrestler is previewed
live, moves play as you pick them, and names can be entered with a pad. Click a tab or use
Q/E or LB/RB to switch categories. Created wrestlers are saved
to `user://created_wrestlers.json` and can be picked anywhere a roster wrestler can.

In Career, open [Record & unlocks](docs/img/menu-record.png) for your rank, wins, losses and title reigns.
Use Up and Down to scroll long records.

**Arenas** — Highlight [Arena](docs/img/arena-setup.png) in match setup to see a wide view.
Use left and right to preview all five venues in singles or tag. The selection lasts for this session.
Career books its own venues based on the upcoming match and week, including in existing saves.

| Venue | Career booking |
| --- | --- |
| [Local Gymnasium](docs/img/arena-gym.png) | First month's weekly shows |
| [Television Arena](docs/img/arena-tv.png) | Later weekly shows and the default for exhibition |
| [Underground](docs/img/arena-underground.png) | Grudge matches in odd-numbered months |
| [Beachfront Stadium](docs/img/arena-beach.png) | Grudge matches in even-numbered months |
| [Championship Spectacular](docs/img/arena-spectacular.png) | World and tag title matches take priority over the usual booking |

The lights follow the crowd, shift toward the stage during walkouts and dim around the ring for
finishers and two-counts. A late kickout brings the house lights back up. Winners get a gold rim light.

**Career** (main menu): take a roster or created wrestler from the bottom of the rankings on
*Saturday Slamtime* to the World title. Each month is three weekly shows and then a pay-per-view.
Wins earn ranking points, and whoever is number one when a month starts challenges the champion at
that PPV. You also get a tag partner (two tag wins earn a tag title shot) and a rival each month,
with comic-style promo scenes and a no-DQ grudge match at the PPV. Champions wear their belts to the
ring. Unlocks: the *Champion* pyro for created wrestlers and two hidden wrestlers, Roxy Ravage and
Mister Midnight. The [results screen](docs/img/career-results.png) shows your world rank, win-loss
record, points gained or lost, title changes and new unlocks. The career saves after every show to `user://career.json`, and unlocks go to
`user://unlocks.json`.

**Presentation:** matches open with entrances (theme music, pyro, the titantron, a walk down the ramp);
press any button to skip. Every wrestler walks, runs and stands in their own way. The crowd chants
as a match heats up, [leans in at two and leaps up at a late kick-out](docs/img/crowd-reactions.webm), and the winner leaves to a short
reprise of their own theme (a fanfare on title nights). After a pinfall, the [instant replay](docs/img/replays.webm)
slows down at the winning team's finisher or the referee's third slap. Press **Enter** or **A** to skip.
Then the camera frames the winner at centre ring for a [signature victory pose](docs/img/closing-shot.webm).
On title nights the belts and confetti arrive with the fanfare. The [gold World title](docs/img/belt-world.png)
features a star over an enamel globe. The [silver tag titles](docs/img/belt-tag.png) carry twin stars.
Both have engraved metal plates and stitched leather straps.

**[Options](docs/img/menu-options.png)** shows a description of each setting and live meters for music, sound effects and crowd volume. It also controls fullscreen, graphics quality (Low at first on built-in graphics), the CRT filter, entrances,
replays and ragdoll falls. Settings are saved to `user://settings.cfg`. `user://` is `~/.local/share/slamquake/` on Linux and `%APPDATA%\slamquake\` on Windows.

**Ragdoll falls** starts on. It adds [limb movement and rebound](docs/RAGDOLL.md) to knockdowns,
falls over the ropes and table impacts. Turn it off in **Options** for the original animations.
The next match and its replays use the same setting.

The camera pulls back for [top-rope dives](docs/img/live-dive.png) and tag saves, then tilts down
for [ringside action](docs/img/ringside-camera.png). In **Options**, turn on **Reduce camera shake**
to stop impact jolts or **Reduce flashes** to tone down entrances, crowd flashes and big hits.
Both start off and save independently. Reduce flashes also stops the moving house lights and
holds the stage and ring lighting steady. Some bright effects remain.

## Testing

```bash
tools/test.sh                                                          # unit tests (GUT)
tools/test_test_sh.sh                                                  # checks test.sh itself (fails on a failed import)
tools/test_move_sheet.sh                                               # checks move_sheet.sh labels (no display needed)
godot --headless --fixed-fps 60 --path game res://dev/soak.tscn -- --seconds=600 --tour  # CPU matches across venues
tools/screenshot.sh res://dev/pose_lineup.tscn out.png 20 --poses=run@0,knockdown@0.4
```

On GitHub, CI ([`.github/workflows/tests.yml`](.github/workflows/tests.yml)) runs the unit tests and a
10-minute (simulated) soak with the pinned Godot on every push to `main` and every pull request.

## Repository conventions

- Binary assets (`.glb`, `.blend`, images, audio, fonts) are stored with Git LFS. See `.gitattributes`.
- Generated assets in `game/assets/generated/` are committed so the game opens without Blender.
  Regenerate them with the Blender scripts. Never hand-edit them.
- Work happens on milestone branches (`m1-asset-pipeline`, …) that merge to `main`. Each
  milestone is tagged (`v0.1`, `v0.2`, …).

## Milestones

| | Milestone | Status |
|---|---|---|
| M0 | Toolchain, repo, project skeleton, tests | ✅ |
| M1 | Blender → Godot asset pipeline (rig, wrestler, ring) | ✅ |
| M2 | Movement, strikes, camera, HUD | ✅ |
| M3 | Grapples, whips, rope rebounds, pinfalls: first full match | ✅ |
| M4 | Top rope, outside the ring, chair, tables, count-outs | ✅ |
| M5 | Momentum, finishers, reversals, game feel, AI | ✅ |
| M6 | Tag team, 4 local players | ✅ |
| M7 | Arena, crowd, entrances, menus, audio | ✅ |
| M8 | Roster of 8 + Create-a-Wrestler | ✅ |
| M9 | Career mode | ✅ |
| M10 | Polish & release builds | ✅ v1.0 |

## License

MIT: see [`LICENSE`](LICENSE). That covers the code, the generator scripts and everything they make
(models, animations, music, sound effects), the box art and the docs. Third-party software keeps its own
license. It's all listed in [`docs/THIRD_PARTY_NOTICES.md`](docs/THIRD_PARTY_NOTICES.md): mainly the Godot
Engine and the components built into it, plus the GUT test framework and its fonts. Credits are in
[`docs/CREDITS.md`](docs/CREDITS.md), and in-game under **Options → Credits & licenses**.
