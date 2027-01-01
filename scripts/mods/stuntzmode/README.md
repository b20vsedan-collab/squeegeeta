# StuntzMode

Rider poses for wheelies in GTA VI's story mode. Our own add-on to [Twelve O'Clock](https://github.com/ywsav/twelve-oclock) by ywsav, which makes
the wheelies: **Twelve O'Clock has to be on, StuntzMode does nothing without it.** Nothing of Twelve O'Clock is in this repository.

With the wheel in the air:

| Button | Pose |
|---|---|
| Circle / B | Knee-knocker |
| Square / X | Stand up, both feet on the back seat |
| Triangle / Y | Spreader, up on the gas tank |
| Cross / A | One hand off (not in the spreader) |
| R3 | Sitting: no hands. Standing: flamingo, on one leg |
| R1 / RB | Middle finger (not in the spreader) |
| L1 / LB held | Clutch in: rev it with R2 and the wheel stays up, without drive (not in the spreader) |
| The same button again | Back out of it |

- Straight from one pose to another; into the spreader the rider jumps. The rider moves with the bike and watches the road ahead.
- None of the buttons kicks, brakes, draws a gun (L1 / LB) or jumps off the bike until you land.
- Every bike is measured as you ride it; the CBR600RR and the ZX-6R of the Cars tab have measured seats (`bike_seats.luau`).
- With Knee Down on, first person follows the rider's head.
- In a pose, first person looks along the road, and down enough to see the nose of the bike. The right stick looks around; about a second after you let go it is back on the road.

## Getting it

It is part of the launcher. **Update + reload** brings the newest one; there is no download of its own. On the Mods tab, turn on Twelve O'Clock, press
**Install / update** once, and leave StuntzMode on. Play puts it on top of Twelve O'Clock's script in the session's own copy, never in the download.
It is made for Twelve O'Clock 1.1.0, and the launcher stays at that version.

Files: `wheelie_stance.luau` (buttons, poses, first person), `wheelie_pose_math.luau` (the measuring and fitting), `bike_seats.luau`. How it is
attached: `Set-SqTwelveStance` in `scripts/StoryMods.ps1`. In the engine: `crates/larp-hle/src/fov.rs`, `wheelie_view.rs`, `clothes.rs`.
Licence: GPL-3.0-or-later, as the rest of this repository.
