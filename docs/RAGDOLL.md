# Ragdoll falls

[Watch the slow-motion comparison](img/ragdoll.webm) of a standard knockdown,
a dropkick and a shoulder tackle. The original is on the left. Watch the
wrists as the shoulders land and the timing of the legs as the boots settle.

[Watch the ringside preview](img/ragdoll-ringside.webm) for a clothesline
over the ropes and a paired toss through the folding table, filmed in slow
motion with a close camera.

In the main menu, open **Options → Ragdoll falls**. The setting starts
**On**, including for players with older settings files. Choose **Off**
to use the original animations and table break. Leaving Options saves
your preference to `user://settings.cfg`. It applies to the next match
and its replays. Career saves and graphics quality are unaffected.

## Scope

The original clip drives the hips, spine and head. The arms and legs follow
with inertia, gravity, limited joint swing and a damped rebound against a flat
surface at the wrestler's feet. One arm and the opposite leg brace more firmly.
The simulation blends out before the normal down pose. Gameplay still uses
the original damage, impact event, knockback and recovery clock.

On first use, the model samples the fall at 60 Hz and caches a private
animation for that clip, wrestler height and knockback speed rounded to the
nearest 0.5 m/s. Replay can seek that animation without running physics again.

## Ringside landings

Knock-offs, apron pulls, over-the-top strikes and rope tosses use the same floor and table contacts. The hips
compensate for the root turning after contact so the legs stay above the
floor. A visual adjustment keeps the head clear of the apron through recovery.

If the projected landing point is over an intact table, the body meets the
top at the existing impact event and follows it down for 0.16 seconds.
The match decides whether the table breaks and awards damage once. For a
paired slam already at ringside, a confirmed break adds limb recoil after
contact. The tabletop pieces can slide past one another as they fall.
Replay uses the recorded clip and debris transforms.

These are constrained poses with a flat contact plane. The ropes, other
wrestlers and loose fragments do not drive individual bones. If another wrestler
breaks the table mid-flight, the remaining fall switches to the floor
variant at the same playback time.

## Experimental full-body contacts

[Watch the side-by-side comparison at one-fifth speed](img/contact-falls.webm).
The left side uses the partial falls from 1.06.4. The right side adds live
contact. Watch the middle cable as the shoulders pass, the height of the
back across the second wrestler, and the loose pieces after the table breaks.

To play with the prototype, leave **Options → Ragdoll falls** on and launch
from the repository root with `godot --path game -- --contact-falls`. Omit
the flag to return to partial falls. There is no new saved preference.

For repeatable shots, use `ropes`, `body` or `debris` as the contact value.
Remove `--at` to let the match continue past the landing.

```sh
godot --path game res://dev/env_shots.tscn -- --setup=contact --contact-falls --contact=ropes --at=0.35
godot --path game res://dev/env_shots.tscn -- --setup=contact --contact-falls --contact=body --at=0.50
godot --path game res://dev/env_shots.tscn -- --setup=contact --contact-falls --contact=debris --at=0.95
```

### What moves

The existing fall supplies a moving target for 17 links from pelvis to
head, hands and boots. Each physics tick integrates gravity and damped
springs in world space, then limits joint swing and preserves bone lengths.
Only the rendered pelvis shifts. Damage, collision roots, table breaks,
paired timing and recovery stay with the match. Hitstop freezes the solver.
Replay stores the shift and local joint turns and interpolates them without
applying the impulses again.

- A falling body can bend a cable and be deflected by its current bend.
- Other wrestlers provide moving contact surfaces, including support under
  the back. A standing opponent keeps their own animation and balance.
- Loose chairs and table fragments use their rotated collision boxes and
  receive an impulse at the contact point. Held chairs are excluded.

### Limits to evaluate

This is an animation-driven active ragdoll. It cannot redirect a throw,
tangle a limb in a rope or knock another wrestler down. Joint samples can
miss fast crossings, and boxes approximate irregular fragments. The last
0.16 seconds return to the normal down pose, so bodies can overlap again
when the wrestlers finish in the same space. Test that handoff and the cost
of several simultaneous falls in tag matches before enabling it by default.
