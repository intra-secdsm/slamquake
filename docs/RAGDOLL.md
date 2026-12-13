# Partial ragdoll experiment

[Watch the slow-motion comparison](img/ragdoll.webm) of a standard knockdown,
a dropkick and a shoulder tackle. The original is on the left. Watch the
wrists as the shoulders land and the timing of the legs as the boots settle.

Run from the repository root to try the prototype in a match.

```sh
godot --path game -- --ragdoll-falls
```

Omit the flag for the original animations. This switch lasts for one launch
and writes nothing to settings or career saves.

## Scope

The original clip drives the hips, spine and head. The arms and legs follow
with inertia, gravity, limited joint swing and a damped rebound against a flat
surface at the wrestler's feet. One arm and the opposite leg brace more firmly.
The simulation blends out before the normal down pose. Gameplay still uses
the original damage, impact event, knockback and recovery clock.

On first use, the model samples the fall at 60 Hz and caches a private
animation for that clip, wrestler height and knockback speed rounded to the
nearest 0.5 m/s. Replay can seek that animation without running physics again.

This prototype cannot collide with opponents, ropes or props. Falls over the
ropes, paired throws and table spots keep their existing choreography.
Check the result at full speed as well as in slow motion before deciding
whether to extend it to those situations.
