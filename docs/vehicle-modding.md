# Putting another car in place of a GTA VI vehicle (Forza, GTA V, a downloaded model): what we know

Working notes, to become a skill ("here is a model, put it on this car"). Each line says how sure it is: **seen** in the
game, **built** (in the files and renders, not looked at in the game yet), **open** (not looked into).

The CR-X SiR (Forza Motorsport 7 on the Blista) took 35 builds. Its shape was right early; nearly all of the rest went on a few things that can
be checked in the files before a car is ever put in the game. **The checklist right below is those and the others: run all of it first.**

## Checklist before a car goes in the game the first time

Each has a number to reach. A car that fails one is not tried in the game "to see".

| # | Check | How | Good is | What it looked like when missed |
|---|---|---|---|---|
| 1 | Damage cage is the car's own | `damagecage.py`, last step | 99 % of points within 1 cm; the stock file gives itself back | A curb takes half the engine, lamps fold (V1-V31) |
| 2 | Damage coordinates don't wrap | `damagewrap.py body and every shop part` | Doors and panels 0; whole car under 5 in 1,000, only truly large faces | Trim pulled into strips across a door after a knock (V1-V33) |
| 3 | Doors have an inside | `forza-doors.py`, before `vehicle-port`; render the door open from behind | No see-through between skin and card, frame drawn from inside | Card seems to float beside the skin (V1-V33) |
| 4 | Every triangle names its meshlet | bits 21 to 31 of the triangle word = number of the meshlet that owns it, body and all parts | 0 wrong | No shadow, or holes in it (V1-V25) |
| 5 | Rigid damage records are places | slot 33, first word >= 0x8000: the other three are the corner's own x, y, z | off by under 0.2 mm | Lamps go flat or fly off (V1-V27) |
| 6 | Shop parts' solids lie inside the car | each part's solid at its real mount, in the car's space, against ground and body | none lower than the floor pan or ahead of the bumper | Bumps "hit" an invisible skirt (V1-V29) |
| 7 | Suspension is the donor's, moved whole | four assemblies shifted to the new track and wheelbase, link lengths unchanged | link lengths equal to the donor's | Wheels poke out, car on stilts |
| 8 | Engine bone inside the body | `engineblock` 0.75 m or more behind the nose, moved in the skeleton *and* in the cage's table | | Engine dies in light hits |
| 9 | Head room | `headroom.py`: seat bone to roof | 0.73 to 0.76 m | Head through the roof |
| 10 | Glass, lamps, labels | render front, rear, both sides, driver's view, night lamps; `_hi` *and* `_mid` | as the photos | Solid black glass, clear tail lamps, mirrored writing |
| 11 | Every paint area is the source's material | `forza-areas.py`; render one flat colour per ID: seats, both bumpers, side lamps, and the nose *without* its bumper | straight edges along the seams, no trim colour behind an opening or on a lens | Jagged seat colours, red behind the grille, a slab of trim over a lamp (V1-V34) |
| 12 | Swappable parts are on the bones the shop hides | vertices per bone, stock against ours; every bone in the parts' hide lists has geometry | none empty that the stock one fills | Old mirror and new mirror both there (CBR600RR) |
| 13 | The pack loads | upgrade test: redirects found, none missing | 0 missing | Cars missing altogether |

Order of the build, each step on the result of the one before:

1. Source to port input (`<car>.json`, `.bin`, colour maps): `forza-dump.py`, then the cabin (`forza-cabin.py`), then the doors (`forza-doors.py`), then the paint areas (`forza-areas.py`).
2. `vehicle-port` with the switches below.
3. Repairs on the solids (folded faces in the arch linings), bumper solids clear of the wings, masses and inertia, lamp boxes.
4. Shop parts fitted (`.parts`), then `damagewrap.py --fix` on parts made with an older converter.
5. Engine and suspension bones.
6. `damagecage.py`. **Nothing that moves a solid or a bone comes after it.**
7. `squeecars build`, the upgrade test, then the game.

Converter switches used for the CR-X (`opensix-crx.patch`, after the others): `SQ_SIR_DONOR=1` (rigid records as places, engine keeps its own damage patches,
bumper solids fitted to the wings), `SQ_CRX_FLOOR=1` (low solids brought up to the floor, lamps rigid on their own bones), `SQ_CRX_RIG29=1` (suspension moved
whole), `SQ_UNUSED_POSE=1` (unused bones at the donor's pose), `SQ_CABIN=1` (cabin parts by their own material), `OPENSIX_COLLISION=shape`,
`OPENSIX_TWOSIDED=on`. The names say CR-X because it was first; the bumper and floor numbers inside are the CR-X's and the Blista's (58 solids) and
**must be looked at for another car**. The meshlet numbers and the coordinates kept on their patch are always on.

## The way through

1. The model as XML (`scripts/car-tools/gtav2xml`) with its `handling.meta`, `vehicles.meta`, `carvariations.meta`,
   `carcols.meta` beside it. Ask for two photos of the real car, front and rear three-quarter.
2. The donor: the game's vehicle it replaces. Same class, near in wheelbase and seat height.
3. OpenSix with our patches (`opensix-materials`, `-xml`, `-cars`, `-fit`, `-paint`, `-areas`, `-parts`, `-crx`, in that order), `vehicle-port ... --pack-only`.
   What only a person can tell goes in `squee-fix.json` beside the model (below).
4. Render the *converted* body from front, rear, side, front lamp and tail lamp with stand-in wheels, against the photos.
5. `squeecars build`, then load the result with the car loader on a folder of hard links before installing it.
6. In the game: the list at the end.

## Every conversion, before it is called done (user, 12-25: "standard operating procedure")

1. **Looks and paint first.** Every painted part on the paint area it belongs to (next section), so that a respray, frame paint
   and the rest each colour what they should. No chrome unless the real one has it. Compare with the user's photos, side,
   nose and rear.
2. Seats: each seat point against the donor's (`prep/seats.py`: cushion height, distance to the backrest, front and rear).
3. Wraps: the donor's livery layout written into the body (`uvfit.py`, `OPENSIX_LIVERY_LAYOUT`).
4. Wheels: the donor's row stays, so shop wheels and suspension height go on working.
5. If simple: interior paint. "If it exists and it's simple to do, throw it in"; what has no match stays stock.
6. **Shop parts are swapped only when the user says which.** Then relabel them in the game or, if that can't be done, give a list:
   the menu's name = what it really is.
7. Tell the user which shop options do nothing on this model.
8. The damage cage last of all (`damagecage.py`, below), then curbs, every door open, and one real crash in the game.
9. Write what was learnt into this file while it is fresh, as a rule for any car, with how sure it is.

So far (built, own-14, **not seen in the game**): paint areas on all nine models. Not on an area of their own: the Civic's
textured interior, the SiR's fenders, the Integra's roof and fenders (they follow the main paint). Fireblade and CBR1000RR-R:
the whole fairing is one area. Wraps: the CBR600RR and the cars, not the other bikes.

## Paint areas (built)

- Each vertex of a body carries a material ID (slot 24, last byte). The vehicle's own table gives the ID its material.
- The paint shop's areas are items of type 6225734F in `<car>/vehicleinfo`: a name and a list of IDs (`prep/pzone.py <car>
  <base item>`; `pre5.py` also lists the IDs in no area, which never change colour).
- A source material named `... [ID n]` comes out with ID n (`opensix-paint.patch`).
- Without material names to go by, `OPENSIX_PAINT_AREAS=0,1,2,...` (`opensix-areas.patch`, the last one) splits the main paint by
  bone and loose piece into the listed IDs, only those the donor has (`prep/port-areas.sh`; bikes: `prep/bikeareas.py`).
  `prep/idbox.py` lists each ID with its size and place: look at it and at `matview.py`'s picture after every port.
- Cars share one numbering: 0 body, 1 bonnet, 2/3 bumpers, 4 roof (not blista2), 5 hatch, 59/60 front doors, 61/62 fenders, 63/64
  rear doors, 65/66 bumper trim, 69/71 mirrors, 74-77 handles; 41 dash, 42 wheel, 46-48 seats, 49 cabin, 52 headliner, 175 door
  cards, 184 pillars. Bikes share another (0 nose, 1 tail, 2 fender, 4 tank, 6 frame, 7 subframe, 46 seat, 59 forks, 61
  swingarm, 126 never painted; Street Glide also 3 rear fender, 5 side covers, 107/108 bags).
- An ID also brings the donor's *default* material: 113 on the Double-T is chrome (42725904), which nothing on a CBR is. 7 isn't.
- Double-T: main respray 0-5, 107-111, 153, 154 (nose 0, tail 1, fender 2, tank 4, sides 110, belly 111); main frame 6;
  subframe 113; swingarm 61; engine 13-25 and 63-91; forks 57, 59, 60; exhaust 17, 124; seat 46-48; grips 43; levers 24;
  caliper 32. Never repainted: 112 gloss black, 126 matte black plastic. Other vehicles have their own numbers.
- A design with a fixed colour (black flames, white lines) is cut into the panels and put on a never-repainted ID, or drawn
  with its own texture when it isn't black (`prep/cbr600.py`, `cbr600-design.py`: polygons traced on a side photo).

## Models that aren't from GTA V (built)

`prep/prepcar.py` with one file per car (`fk8.py`, `crx88.py`, `db8.py`): scale, turn, materials, bones, hinges, panels; lamps are
split into bowl, lens and colour; what is inside the wheel arches stays out of the collision.

## What goes wrong, and why

| What is seen | Cause | What is done |
|---|---|---|
| Tyre without a rim, a fat tyre with a small hole (seen) | The CRX had rims with the donor's wheel row and lost them in the build that wrote its own sizes (0.291/0.204) into it; why the game does that isn't known. Not the pack's shared file, as batch 146 said: without it they were still missing | Leave the donor's wheel row as it is. Built. (Smallest stock car wheel: radius 0.294, rim 0.206, sentinelclassic2) |
| Looks like a monster truck (seen) | A 1991 hatch's small wheels in tall arches, no rims, the donor's wider rear track standing out of the body | The donor's wheels (34 mm more radius, so that much less gap), each corner's bones moved to the model's track. Built |
| Driver's head through the roof (seen) | The driver sits on the donor's *seat bone*. Moving the whole body moves the bone with it, so nothing changes (batch 146's mistake) | `MoveHinges`: seat_dside_f, steeringwheel, pedals and passenger seat to the model's own bones, from 1 cm on for a car (it was only far ones). Built |
| No rims, or a car on stilts, on one player's car only (seen) | The game draws the rims and suspension *saved on that car*; ours was saved while the model was broken | Buy any rims and a height once in a shop. Nothing to fix in the model |
| Head at the roof though the seat bone is the model's own (seen) | A CR-X is low: 0.60 to 0.67 m from seat bone to roof, stock Blista 0.80 | `prep/headroom.py`; bone (and cushion) lowered to about 0.73-0.76, which alone did nothing: see *Seat mounts* below. Built |
| Black trim in the car's colour, dark only in the paint shop (seen) | The part is GTA V's second *paint*, and GTA VI's second paint follows the first on most cars. Every colour set in `carvariations.meta` with a black second colour says it is plastic | `squee-fix.json`: that material becomes one of the model's plain blacks. Built |
| Clear lens drawn amber (seen) | A clear cover over an indicator took the donor's amber glass | A cover's own colour wins. Built |
| Clear corner lens on a car sold with an amber one | The model is another market's version | `squee-fix.json`. Built |
| Rear glass stays when the hatch opens | `misc_a` to `misc_z` have no bone in GTA VI and went to the body | They go with the panel they hang from. Built |
| Stripes, arcs and patches in the side windows (seen, crx88) | The glass has a picture (the heated screen's lines, the dark edge) laid on by the texture coordinates; the game's side windows all lie on one empty strip of it (u 0.26-0.61, v 0.02), the model's were scattered over all of it | `BlankGlass` in `opensix-areas.patch` puts all glass on that strip (no heater lines on the rear screen). Built |
| Glass too clear | Tint goes by the window's group: 00 windscreen, 01 front sides, 02 rear screen, 03 rear sides | `"dark"` in `squee-fix.json` gives group 03. Built; it may break with the rear side window |
| A light bump opens bonnet, hatch and door (seen) | Probably: the hull's collision, laid on the whole shell, sat 15 cm inside the bonnet and 19 in the bumper (donor 5 and 10) | The hull keeps the donor's distance behind its panels, and the damage cage is the car's own (V32, seen): the cage was the cause |
| Pale, blotched paint (seen) | Vertex slot 24 is wear and material; the port took a panel edge's worn value | Wear 0 |
| Car too long, wheels out of the arches (seen) | The model was stretched to the donor's axles | The donor is made the model's length |
| Chrome tail lamps (seen) | GTA VI's lamp is a bare reflector, the colour is the lens over it | Covers become lenses |
| Strips of trim across an open door after a hit (seen) | Damage coordinates wrapped round their patch | `opensix-crx.patch`; `damagewrap.py`. Seen (V34) |
| Open door: skin and card apart, frame gone (seen) | Forza's doors have no inside | `forza-doors.py`. Seen (V34) |
| No modded car at all (seen) | The loader refuses `levels.o6tail` past 4 GB whole | `squeegta car-files`; `opensix-mods.log` says so |

`squee-fix.json`: `material` is a list of `object` (optional), `material` (both patterns for the whole name), `to` (another
material of the same model) and `box` (optional, low and high corner in the *source* model's metres); `dark` lists glass.

## Doors from a game where they never open (batch 190, seen in V34)

Forza's doors stay shut, so a door there is two loose shells: the outer skin and the cabin's card, up to 14 cm apart, **nothing between them**. The user
saw it as "the panel is misaligned": skin and card each in its place, with daylight between. The body's side of the opening is there in full (jambs, sill).

- `scripts/car-tools/prep/forza-doors.py` builds the rest from the car's own outlines: a band of body-coloured metal from the skin's edge, in, and round
  to the card's edge, and the window frame's faces again turned inward. Shut, none of it may show: rendered from both sides (CR-X: a few pixels).
- **The game draws `vehicle_mesh` from its front only**; the car paint shader is seen from behind too. That is why half of the skin seemed to be missing from inside
  and only a thin stick was left of the window frame. Anything thin that can be seen from both sides needs its faces twice.
- The same goes for a bonnet and a hatch from Forza: open them in a render before the game does.
- Render with the backs of faces left out, or the fault does not show at all (the port's own preview hides it).

## Which face gets which paint: ask the source's material, not its place (batch 191)

Splitting a painted part by bone, place or loose piece gives jagged borders, because faces do not end where a box does. The source already has the borders: each of its
materials ends at a seam. `scripts/car-tools/prep/forza-areas.py` matches every triangle to the Forza triangle it came from (they lie within 0.1 mm) and goes by that name.

- **Seats** (the shop's seat colours on the Blista: 46 to 48 together, 47 alone, 48 alone, 54 stitching): ridged centre `hon_ridges` 48, cloth sides and headrest `fabric` 47, back `blkleather` 46.
  One texture point for all of them, or single faces come out in another shade.
- **"Trim" is ID 12 and nothing else on the Blista.** Only what is seen as trim may have it: mouldings, lower bumper, skirts. Bumper frames, wheel arch liners, radiator background, jamb
  rubber and grille bars go on **ID 66**: the black plastic of the game's own bumpers, in none of the Blista's shop colours (nor is 136, a grey). 113 and 115 look the same but the shop paints them.
  Which IDs a car's shop colours hold: items of type 6225734F that its `vehicleinfo` names (its own and those of `common_vehicle`).
- **Look behind every shop bumper too.** The car's own bumper is hidden then, and what is behind shows through the openings. And the bumper's own file has a backing: change the ID byte
  (vertex slot 24, last byte), in all three detail files.
- **A lamp is every face of the lamp:** lens, bulb, reflector. The marker on the wing had its bulb and half its lens left in the trim colour. It hangs on the wing's bone, not the chassis.

## Damage coordinates (vertex slot 33), the whole of it

Eight bytes, four little-endian u16. Two layouts:

- **Soft** (first word under 0x8000): number of a damage patch, two coordinates on it (0 to 65535), a depth. A patch belongs to one bone; a door's vertices take
  the door's own patches (Blista: left 149 to 154, right 162 to 167), never a neighbour's, or the door tears open like a tent.
- **Rigid** (0x8000 + bone): the other three words are the vertex's place in the car, x, y, z, as (value + 4) x 65535 / 8. Copying a donor's three words puts the
  vertex where the *donor's* lamp was. Lamps are rigid on their own bones, both housings and lenses.
- **The two coordinates do not wrap.** The converter carries them on from the nearest donor vertex, and used to let them run past 65535 and start again at 0. A
  triangle with one corner on each side then spans the whole patch: invisible on a whole car, and after a knock its strip is pulled across the panel (the door
  trim in the user's pictures). CR-X V33: 301 such triangles on the left door and about 5,000 on the close body, 9,045 on the shop parts; stock doors have none.
  Now they stop at the edge (`opensix-crx.patch`), and `damagewrap.py` counts and mends them in finished files. **Seen in the game (V34).**
- A triangle whose corners lie on *different* patches is normal (one in ten on stock doors).

## Shadows and ray tracing (seen, V26)

The low 21 bits of a triangle word are three corners within its meshlet; **bits 21 to 31 must hold the meshlet's number**. The ray tracing side looks the meshlet up there.
A file without them draws perfectly and casts no shadow. Every tool that writes or copies triangles has to keep them.

## The damage cage: the step a reshaped car must not miss (batch 187)

Every car's plain (far) body file has a damage model at fragment `+A0`; `_mid`, `_hi` and bikes have none. It is a coarse cage of eight-cornered
cells. At the first damage, **however small**, the game places every solid and every tied bone from its cell and weights, and pulls the
cage towards lengths, areas and folds stored beside it. So a body that was resized, or whose solids follow another model, but which kept the
donor's numbers springs to the donor's shape at the first curb.

**Proved from the files:** on the stock Blista each of the 995 solid points and 214 tied bones lies exactly where its weights say. On the CR-X (V31)
the points were 9 cm off (median; worst 17) and bones up to 91 cm, and the stored panel areas, spans and skins were still a car 16 % longer.
**Seen in the game (V32 and V33, by the user):** with the cage made for the car's own shape, curbs no longer wreck it. This was the cause.

- Last step of a conversion, after everything that moves solids or bones: `scripts/car-tools/prep/damagecage.py stock.bin converted.bin out.bin` on the
  plain body file. It says how far off the points stay (CR-X: 99 % within 1 cm, worst 5.6) and which bones the cage cannot reach (untied, as many stock ones are).
  Its head has the whole layout. On the stock file it changes nothing beyond 1.4 mm. Our Civic (sugoi) and Integra (chavosxs) have a cage and **still need this**.
- OpenSix's resize scales the cage's corners by the car's length only. It leaves the weights, and the shapes at rest in the bent solids (`+F0`: `+30`, `+70`, `+80`, `+130`).
- The table of bones in it (`+20`) keeps each bone's place a second time. A bone moved in the skeleton alone is moved for the picture, not for damage: that is why
  V31's engine move changed nothing. Not for `seat_*`: with those on the skeleton the driver's head goes through the roof (V13).
- Damage rules: `data/damage/vehicle_damage_info`; the engine is hit in a box of fixed size about the bone `engineblock` (keep it 0.75 m or more behind the nose).
- After a resize look for NaN in `+F0` of the fragment (the panes' matrices): the resize divided by zero in an empty one.
- **Ruled out for the CR-X's curb damage**, so not to be tried again: speed of the hit, handling, group strengths and masses, wheel load and suspension (a 0.7 m drop is
  harmless), wheels against arches, shop parts, low solids, centres of mass. A hit's loss was the same fixed amount at 12 and at 34 m/s: a sign of a snap, not of force.
- When something hitches with one car only, look at our own scripts first: the hit recorder asked the game for 35 shop parts at once
  (`_IS_MOD_INSTALLED_ON_VEHICLE`), 1.6 s each time, on entering, on every hit and in the drop test. The CR-X's models are also 2 to 3 times a stock car's size.

## The cabin's own colours, dials and side of the road (batch 188, seen: "you got the car right")

A cabin comes out one dull gray when every trim part gets one of a few guessed flats, or a material ID whose colour the game picks. Take the source's colours instead:

- **Match by place, not by name.** The port cuts and joins parts, but corners keep their place: each cabin triangle's middle, against the source's, gives its source part
  and material (CR-X: all 29,000 within 0.01 mm). Try the source as it is, turned over (x to -x) *and* moved across: one right-hand-drive car had all three.
- **Forza's colours** are linear numbers. The car's own overrides are in its `.modelbin` (`ColorColorParam`, `ColorGroupColorParam`, `DiffuseColorGroupColorParam`); without
  one the default is in `media/base/cars/_library/materials.zip` (LZX with a 128 KB window: 34 slots, 0x20000; with 64 KB most files fail). Leather, suede and belts .007,
  hard plastic .0015, `fabric_001` (armrest, headliner cloth) .0704, visors .305. Turn them to sRGB for the colour map. So a real cabin is nearly black, not gray.
- **Fixed colours** are flat squares in the model's colour map (`vehicle_mesh`, with gloss in the spec map at half size). What the shop should still recolour keeps its ID:
  seats 46 to 48, and the door cards' cloth 47, so doors follow the seats.
- **Dials, switches, radio:** Forza's `*_gauges_diff` and `*_symbols_diff` go into the same map. Forza's texture height runs up, ours down (v = 1 - v). Blend symbols over
  the plastic's colour first. Two things hid them: the port drops the thin label pieces (put them back 0.6 mm off the surface), and **`gls_clear` over dials and radio is
  drawn as a solid panel** (leave it out). Drawn-on dial marks are then not needed.
- **Right-hand-drive source:** the parts do not all turn the same way. Dash, column and stalks: turned over. Dials, needles and their housing: *moved* across, or they read
  backwards. Pedals: moved to the driver's side. **Centre stack and console: turned over too** (a gap beside the centre vent is the sign that they were not; the user saw it).
  Labels keep their reading direction, and rows of like buttons their order (1 2 3, not 3 2 1). Re-angling the stack instead does not fit: the opening is lopsided.
- Look at the close file *and* `_mid` from the driver's seat. The port's `.preview.obj` has texture height running up.
- `scripts/car-tools/prep/forza-cabin.py` does it for the CR-X; `forza-dump.py` writes the source's triangles for it. It works on the port's input, so the later steps
  (repair, shop parts, suspension, `damagecage.py`) run again after it.

## Numbers

- A wheel's row in the vehicle record, 28 bytes: bone, width, radius, width, rim radius, rim x 0.127, rim x 0.64.
- Lens colours (slot 25, first byte): 0E and 10 red, 0A and 12 amber, 00 and 02 clear.
- Close, a car is `_hi`, on the street `_mid`, far off the plain name. Check a change in all three.
- Windows (slot 24, first byte): 5D/5E windscreen, 61/62 rear screen, 65/69 front sides, 67/6B rear sides.

## Hit shapes, wear, lamps, seats

- Damage from ordinary use (a speed bump, a door): the donor's hit shape stood outside our smaller body. The converter now keeps the
  hull within the model's own box, 1.5 cm to spare. **Fixed (seen).**
- Paint wear data, slot 24 bytes 0-2: 0 is new paint, 254 worn through (measured by area: 86 % of chavosxs's panels and 98 % of
  sugoi's are 0). For one build (own-14) 254 was written all over by mistake. Slot 25 byte 0 = 64. The paint's texture coordinates go on
  the texel most of the donor's paint uses, the blank one (blista2 0.00 0.99), not the middle of its bonnet's (0.14 0.50, in the picture).
  Both differed from the game's cars and from our bikes, which look right in the shop; that they are the chrome there is **not proven**.
- Seats on the bones `seat_base_lf` / `_rf`: then the shop's seats replace them.
- Anything on a lamp's bone is drawn as that lamp's chrome reflector. A cover there has to be a lens of its own colour (`SortGlass` takes them
  now), a white panel has to hang from another bone (the reverse panels: `bumper_r`).
- A black interior: IDs 41, 42, 46, 49 and 175 are leather and cabin plastic whose colour the game picks (tan); 113 is fixed dark plastic.
- **Seat mounts.** The car's rig puts each `seat_*_mover` bone at the *donor's* place, measured from its parent, whatever the model's file
  says, and the seat and the person hang from it. The CR-X's was 15.6 cm lower than the Blista's, so seat and driver sprang up by that and
  the head went through the roof, however far the seat bone was lowered. `HoldSeats` (`opensix-parts.patch`) now leaves every mover at the donor's
  place, from 2 mm on, and gives the difference to the seat below it. Found in the files; built for all four cars, **not seen in the game**.
  (An earlier theory, that the height comes from the clips, was wrong, and its VISE script `own-car-seats.luau` did nothing beside Emotes. It is gone.)

## Mod shop parts (built for the CR-X '88; its first build, seen: bumpers not for sale, bonnet invisible)

- A vehicle's metadata has *slots* (bumper, bonnet, rims, cargo ...), each a list of parts; *configs* and *presets* that say which it
  spawns with; and a *spec* listing what the shop offers. Shared parts (rims, tyres, calipers) are one unit across, sized by the wheel row.
- A part (type 0CAEF606: name, slot, label, models) points at model items (type 77F2B89E): the bone it hangs from (079BABA7), **the
  list of the car's bones hidden while it is fitted (2B490AB7)**, and the drawable (8605BF0E). Blista's `bumf_offr_*` hide `bumper_f`,
  `bumr_offr_*` hide `bumper_r`, `bonnet_01/02` hide `bonnet_mesh`: they take the bumper's place, they are not strips added to it.
- **Linked swaps** are that list made longer: the SiR front hides the bumper, plate, front lamps and both front wings and brings its own;
  the SiR rear also the tail lamps. The body's own pieces must be on bones of their own for it (`prep/crx88.py`: wings and front lamp
  covers on `wing_lf` / `wing_rf`, tail covers on `taillight_l` / `_r`); what is on `bodyshell` can't be hidden.
- **Which parts a shop sells** is a list of its own: the normal mod shop has bonnets, exhausts, skirts, splitters, diffusers, spoilers; `bumf_offr_*`
  and `bumr_offr_*` are in another shop's list and never show there. A part item with an empty flag list (5F648F4F) is always for sale. The
  SIR front is therefore sold as splitter 02 and the rear as diffuser 08: their model lists point at the bumpers' model items.
- **A part is made on a file of the same car.** The SiR parts on phoenix's and tulip's files used textures no Blista part has: the bonnet was
  invisible in the game. Now `blista2_dmg_mod_bumper_f_003`, `_r_003` and `bonnet_01`. They have fewer lamps (front: 4, rear: 4): the names of
  their bones are changed to the lamps wanted, and what is over only looks the part.
- **Full kits** (slot 9BBFB64C): an item with a label and one list (type F5E9D7DF) of parts and upgrades. `kit <list> <items>` in `.parts` takes items out.
- `.parts` lines: `part`, `hide` (takes the place of the game's whole list), `label` (a text key, below), `attach` (a model item's bone), `model` (what a shop item shows), `kit`, `seat`, `liverydrop` (a painted design or, with its slot as a third word, another item without its extra pieces, such as a race number), `preset` (what a bike or car in traffic wears), `modelreplace` (another of the game's models in one's place).
- The game reads the lists from one file for all vehicles, `lights_and_vehicleinfo` in packs.rpf's `vehicle_metadata` (each vehicle's
  own `<name>/vehicleinfo` is there too and isn't what is read). `squeecars` writes it with the longer lists: `own-packs.bin`.
- Lamps in a part light when their bones are named `<lamp>_mod` (`headlight_l_mod`, `indicator_lf_mod`, `taillight_l_mod` ...). A base with them:
  `phoenix_dmg_mod_bumper_f_001` (front) and `tulip_dmg_mod_bumper_r_001` (rear), class cars_muscle; `--rename` gives bones other names.
  A base with a single bone ("No geometry was written") can't be used; the hood is on the Phoenix's with its lamp bones renamed.
- A see-through cover belongs on the part's own bone; the converter gives it to the lamp behind it.
- A part's place is measured from the bone it hangs from (`chassis`: the car's own; `bonnet`: less the bone's place). Its damage values
  come from the car's own surface there (`OPENSIX_PART_DAMAGE`, `prep/mkdamage.py`), or it would bend as the base did.
- Room: an entry has a fixed number of pieces. A section takes one for its 64 KB blocks and one for the rest, so padding it to whole
  blocks makes room; the size doesn't matter. `squeecars` does it.
- `<pack>.parts` beside the pack names the part models, the hidden bones and the names in the shop; `prep/sirparts.sh` makes all of it.
- Names in the shop: labels through VISE (`own-names.txt`, `scripts/own-car-names.luau`), so with no VISE mod on they are the game's own again. The
  part item's 73B59518 is *not* the text's key. The keys are the hashes in the language file of the vehicle mods (78E15E94A3DA6455 in it):
  find the words the shop shows there. 04B3CE25 "Simple Splitter", 511F577B "Simple Diffuser". Every car shares them, so they change only
  while the player is with that car; `_SET_TEXT_LABEL` says no until the shop has loaded its texts, so it is tried until it takes.
  A line with `@` and an item's number in place of the text key lets the running game say which text that part has (see [motorcycle-modding.md](motorcycle-modding.md#names-in-the-shop)).
- Whatever must be seen by the driver (dash, seat, mirrors) has to be right on `_mid` as well as `_hi`: on the Double-T the rider is shown `_mid`.
- **A renamed bone must not leave its old name behind**: glass or a plate that still names a bone the file no longer has. The SIR front had two of
  those and was invisible in the game while the rear, which had none, showed (likely the cause, not proven).
- A part file has its own centre (+0x60) and sphere (+0x80) besides the model's: write both, or the game uses the donor part's.
- **A part must get the same move as the body.** The port scales and shifts a car to the donor's track (the '88: 1.025 wide, 0.0085 forward, -0.474
  up; the built body's boxes against the source's, bone by bone, say it). SIR parts placed on the unscaled '88 stood 2 to 4 cm in at the door and
  1 cm low at the tail (seen). With the move in, panels of the same real car fit within about 1 mm; what is left is bent onto the '88's own
  surface (`Skin` in `prep/sirparts.py`: neighbours for smooth panels, one smooth curve for pieces with ribs, outlines for a bonnet).
  Where a swap only changes one end of a panel, keep the car's own panel at the other end (the front wing behind y 0.87).
- `[lens]` in a source material's name makes the cover a lens wherever it is, not only near a lamp. A part has no shader for pictures: a
  textured piece on it comes out as chrome (ID 11). Give it a plain ID; 136 is the Blista's one light-ish grey plastic.
- The rest of the donor's own parts were made for the donor's body and don't fit ours.

## Wraps and liveries

Built for the CBR600RR (batches 194 and 195). The full-colour design showed in the game; the one over the sprayed colour (195) is not seen yet. "Seen" below is the stock Double-T in the user's pictures.

- **Only one material takes a livery.** The bodywork has a geometry and a shader record of its own; the frame's and the machine's paint use the same shader program with another record and
  never show one (seen). A converter that puts all paint into one record gets no livery at all (seen: nothing changed on the CBR). The material of a geometry is the u16 at `[model + 0x20][geometry]`.
  Switch `OPENSIX_LIVERY_PAINT=1` (`opensix-livery.patch`): painted parts with body IDs (0 to 5, 8, 107 to 111) go in the donor's record that has only those. Checked on the Double-T alone.
  **Check every other donor (Blista, Elegy, SFB1000, Sovereign) before switching it on:** which record has the body's IDs on the stock model? No record with only those: nothing changes.
- The last byte of slot 25 on that material is a small number for each panel (Double-T: nose 1 left, 7 right, tank 22 to 24 ...), 63 for none. The switch copies the donor's by place and side.
- **Three coordinate sets**, slots 29, 30, 31; a livery reads one of them. The tribal one reads slot 30 (its drawing on the stock bike is the same as a public photo). `OPENSIX_LIVERY_LAYOUT` names a file with
  the maps for left, right, top, front, rear; `uvfit.py` fits them on the donor. With `left` and `right` alone each half of the body keeps to its own view; the model has to come cut along its middle.
  `shift` moves an ID's panel to another place on the sheet.
- **From a livery to its picture:** shop item of slot `livery` -> list 61E1E572 -> record 44CC9D8C (40 bytes: name, 0, palette at +8, the rest alike) -> palette record B07176AB in the vehicle's own
  dependency file -> 4363C5D0 base index picture, 8AA8268C second index picture, 5985B36D full-colour picture; 64-bit names in `data/ttdb/vehicles/*.ttpf`.
- **Two kinds.** *Index*: flat colours that name paint layers (Double-T: Dinka Racer FA100B88 -> 43AB5231 -> B6F45C5EF81AE549; Grease 252DB801 -> 5B8C5C14 -> 1EF27A954028F24B). *Full colour*: an ordinary picture,
  BC1 sRGB 2048 x 2048 (tribal 50476F2E -> C24F5396 -> 0FE269C31FE631DA). With no mask its colours are fixed, a respray doesn't change them (seen: a white bike came out red).
- **A design over the sprayed colour needs both pictures**, the full-colour one and the index picture as its mask. The mask's red value: **0 = the car's paint, 128 = palette colour, 255 = the full-colour picture**
  (files). For a clean edge between them: green 255, blue 24. So: black and logos 255, everything else 0.
- **The palette record (files):** 208 bytes; the name of record k at block + 8 + k x 208; from the name: +8 mask, +16 second index picture, +24 full-colour picture, then its lists. To give a shop entry a design,
  copy the record of one that has a full-colour picture (tribal) over it, keep the entry's own name, and write the two picture names. The other entry stays the game's. `prep/livery-records.cs`; it replaces
  the exchange of two entries (`livery <one> <other>`), which cost the tribal one.
- **The picture:** new pictures under names of our own at the end of a .ttpf, so none of the game's changes. `prep/livery-pictures.cs` adds them and makes `own-picture.bin`, the runs of bytes that change or come
  behind the end (1 MB for four pictures of 4096 x 4096, BC7). **Take a file with free rows in its block table:** `ttdb_vehicles_loose_1_1` has 20, `loose_0_1` had 2 (a picture with its mask takes 8). With too few the data moves down by 256 or 512 bytes: `own-picture.bin` then
  starts with a run of a negative length, which says so, and stays small (5.6 MB for seven designs). `Set-SqOwnPicture` does the move, and back up in the logos' copy. **Not seen in the game yet.**
  **No block over 1024 pages (4 MB).** None of the 1,014,499 blocks in the game's 46 texture files is larger; OpenSix put the largest level of a 4096 picture into one of 4096 pages (16 MB). `opensix-blocks.patch` cuts it into four as the game does,
  `livery-pictures.cs` stops at a larger one, `prep/recut-picture.py` cuts up an `own-picture.bin` that is there already (same pictures, same index).
  Read the pictures back with the game's names afterwards. The launcher writes them into a copy (`Set-SqOwnPicture`), which the engine opens in place of the game's (`LARP_REAL_LOGOS`), with the real logos on or off. The game's file is only read. The picture
  belongs to all vehicles that use it: take one of the donor's own.
- Not known: which blue value picks which palette colour (from photos: 24 red, 8 blue, 40 with green 255 white; not certain), and whether cars take a design the same way. The records are of the same kind.
- GTA V models bring wraps as `<name>_sign_1`, `_2` ...; the converter can bake one in. As a shop entry: the way above.

**Hidden bones, the size of the vehicles' information.** Every list added took its block's whole size again: 39 lists made 26 MB into 47. `squeecars` adds all lists of a block at once now: 28.
`modeldrop <item> <models> <slot>` (made for the R34) lets a shop entry show nothing of its own, so that the vehicle keeps its stock part.

## R34 V2: fit the model, not the suspension (built)

- Keep native wheel centres, wheel-kit and suspension anchors unchanged. Correct the body-to-wheel relationship using measured arch clearance. R34 V1 was approximately 65 mm too high; V2 moved the visual shell, associated hulls, hinges and interior together. Refit the damage cage after moving the body. Compare against donor tyre clearance and collision envelopes, not just the displayed vehicle height.
- Seat cushion, seat-mount anchor and occupant anchor are distinct. Compare both sides independently, and measure headroom before exporting. Keep both occupant anchors and visible seat mounts aligned to the moved shell; distinguish the movable shifter head from the fixed boot/handbrake and bind doorcards to the respective door. Do not leave incompatible donor geometry on movable bones.
- On Elegy, front full bumpers must use the native front splitter menu and rear full bumpers the rear diffuser menu. Explicitly map each **item + slot + model** and hide/drop unused alternatives rather than leaving duplicate or donor-only visible parts. V2 uses the three existing aftermarket splitter entries for three full bumpers; the extra lip has no exposed menu row. A new row would require registration and testing, not just packing a model. Four rear diffuser alternatives, four side-skirt alternatives and two spoiler alternatives are packed; unsupported entries retain the OEM appearance.
- Verify all shop LODs and solids against the final car, not the old fit. V2 measurements: original suspension transforms unchanged, front arch rise 337–338 mm and rear 347 mm, paired seat headroom 759 mm, no sample-sign inversions in 5,346 cage samples, rigid record round-trip maximum 0.103 mm. Residual same-patch UV seams remain (569/427,938 body triangles; 523/145,105 shop triangles); this is not proof that every panel is damage-safe. Wheel-kit travel and damaged appearance require in-game verification.
- When packaging while a separate vehicle is being worked on, byte-compare the non-target redirects, payloads, shared configurations and picture cache against the currently installed version. The launcher should require matching old hashes, back up the original, validate the new hashes, and install atomically. Never overwrite an independently updated pack.

## R34 V3: front detail, roof and native material tables (built)

- The existing upper grille backing and lower blank core are separate surfaces. Clip original mesh strips to the upper opening; place original horizontal intercooler fins inside the lower opening rather than using a flat painted rectangle. Check **exported** hi/mid/low shop geometry: thin strips may disappear when the importer decimates toward the donor's budget. Tiled fin strips preserve more horizontal details. Each front bumper has a core; the street front's round fog lens uses the source lens geometry.
- Roof surface is its own material ID 4, independent of mirror IDs 69/71. For fixed exterior details the Elegy's unused 225–230 slots are assigned silver, red, amber, white, dark grille and metal grey. Palette values in a port manifest alone do **not** change donor-replacement color tables: apply the existing model-specific variation dependency in packs.rpf and verify the native names/indices. The Elegy variation dependency CB662B1A has five tables. Keep their other IDs untouched. Do not alter the shared common palette. The launcher must emit **all** redirects for the chosen vehicle mix, not first only. Non-R34 mixes retain their old shared-info redirect; R34 mixes add the independent variation redirect.
- Tail glass uses the native darker-red tint and amber on the inner indicator centre. Rear bumper lenses use white on the left and red on the right. Preserve emitter/damage bits. Shop bumpers have only the native opaque part shader, so lens appearance under actual lighting and lighting behavior need in-game validation.
- All 21 rebuilt shop models have identical V2 collision bounds; 36 other shop files are byte-identical. Native suspension anchors are unchanged; both driver/passenger measured headroom 0.759 m, zero inverted cage samples of 5,346. All 291 non-R34 redirects and payloads unchanged; the existing non-R34 vehicleinfo and image data are unchanged. Local model payload only, not tracked in Git.


## Bikes

[motorcycle-modding.md](motorcycle-modding.md): bones for shop parts, moving the game's own parts, tail tidy, paint and liveries on two wheels.

## Tuning files (open, first facts)

- GTA V: `handling.meta`. GTA VI: `data.rpf/data/vehiclehandling`, one entry per vehicle found by name, in sections (mass,
  flight, floating ...), missing ones taken from a parent. Only the centre of mass and the floating box are known by name.
- OpenSix Lite does not reach `data.rpf`, so a car of ours drives like its donor. A converter needs that way in and the
  members' names first. The CRX's file (986 kg, front drive, suspension +-10 cm, steering 39 degrees) is the test case.

## Other games as references (facts)

- Forza Motorsport 7: cars are zips with method 21 (Xbox LZX, OpenSix's `XMemLzx`), models `.modelbin`. RIDE 6: Unreal IoStore.
- For the user's own use on their PC: nothing from either goes into this repository.

## To look at in the game

Rims and tyre size; driver's head and hands on the wheel, first person too; every lamp by day and lit; trim after leaving the
paint shop and from across the street; glass from both sides; bonnet, hatch and both doors open on a car without a scratch, then again after a hit; a curb, one light bump, one hard one; shadow by day.


## 2026-12-28 — R34 V4 corrections (built and geometry-tested)

- Aggressive splitter (`elegy_bumf_offr_04a`): source has paired exterior lenses and inner air openings, not four indicators. Retain only the outer amber panes (subdivide matching original lens polygons; avoids partial triangles during LOD allocation), recess dark inner vent backs, remove reflective bulb/reflector material. Ray sampling against the original opening found its front backing at Y 2.163–2.179 m and painted lip at Y 2.18–2.26 m. Core now vertical at Y 2.166, x +/-0.333, z -0.077 to +0.094 on the shop model, with the lower backing recessed 28 mm. Other core variants retain V3 fit. Recessed grille supporting faces get dark ID 229 to reduce reflective artifacts. Front badge follows four original connected components (R, base, G, T), centered, with a 6 mm relief offset; red raised R face with silver GT/bezel, rather than an arbitrary Z cut. Rear lamp housings, surrounds and reflectors on OEM and all diffusers use their respective white/red IDs instead of chrome.
- Roof: clip original upper bodyshell triangles at central panel boundaries |X| <= 0.478 m, Y -0.912 to +0.217 (source coordinates), before compiling. No paint ID 4 on door arches/pillars; top projection verifies the narrow roof rails remain body color. Do not use a broad height-only selection.
- Engine: source `engineBay_a_LOD0 backfacingGeo` triangles 42–79 are the actual cap drawn over the engine; after matching triangle centroids to within 0.01 mm, remove all 38 (retaining the 50 wall/front faces). Top-down depth rendering with bonnet hidden showed the engine's visible pixel count increase 13,239 -> 54,358; source engine geometry is retained, not replaced by a new visual shell.
- Carbon/texture options: a material ID alone is insufficient. V3/V4 unpatched bonnet_mesh ID 1 vertices had one UV for every channel (28–31) in all LODs, because the porter samples a single donor paint texel to avoid smearing its atlas. Native Elegy hood shader 0 has continuous UVs on these channels. Fit its dominant top island (87.5–92.7% projected area) in XY, normalize R34 hood bounds to donor hood bounds, write UV streams 28–31 only for bone bonnet_mesh and material ID 1, including mid and far models. HI now has 1,302–1,309 distinct UV pairs per stream. This is a UV correction, not a new carbon texture or change to the game's menu. Actual carbon finish visibility still needs an in-game check.
- Tested 57 shop records, 21 rebuilt with original collision bounds, 0/5346 sampled cage sign failures; suspension anchors identical and both seat headroom 759 mm; 291 non-R34 redirects and payloads byte-identical; V3 shared pack/variation table and picture files identical. Rendered aggressive bumper, engine and roof directly from compiled geometry. Damage UV wraps nonzero (572/433189 body). V4 seven-file guarded install + rollback backup + repeat install + session hash tested in a disposable launcher directory. No model files in Git. New own.bin SHA256 `C88E8F3CA684C6DED707F11F0FE3424F75B7AD4FCDBA1D4C29394361F70DB8AF`. The visual artifacts, carbon weave, in-game damage and menu behavior still require gameplay confirmation.

### Model names in the phone and menus

The selected replacement model's display name is supplied through `Set-SqCarNames` in `scripts/StoryMods.ps1`, with the existing VISE text-label override. The donor's internal model ID is not renamed. Map all donor text-label hashes (manufacturer and short forms, including the duplicate phone/garage name), and suppress conflicting Real Florida names only when that replacement is selected. For `elegy=own.r34`: 0x6C96B42C -> Nissan R34 Skyline, 0x0BBA2261 and 0xF856EFDB -> R34 Skyline. Verified against the installed V4 list in a scratch stage, with CBR selected, stock Elegy restored, Real Florida conflict suppression, and VISE off. In-game appearance not yet confirmed.

## R34 V5 — open compartments, seat pose, hinge-safe spoilers (built)

- **Forza compartment source:** engineBay backfacingGeo has 88 source triangles: 0–41 upper side curtains, 42–79 horizontal concealment cap, 80–87 front face. The cap had to be removed in V4 to display the RB26. It was not a firewall or complete bay. V5 projects the cap's precise planform down to a shaped lower tray, uses its rear edge for the firewall and tapers lower wheelhouse walls inboard to clear the wheel sweep. Fixedblack uses the original engine-liner atlas texel. TrunkBay has 70 liner triangles (all present); floor 4–9; sides/front wall already present. Close its rear floor edge into the rear rim with eight inward-facing triangles, without replacing the luggage floor. Render both compartments with lids/wing omitted and use the actual compiled mesh: V4/V5 top check verifies engine visible (54,358/54,332 engine pixels) and enclosed tray. Oblique views and in-game appearance still need confirmation.
- **Occupant anchor:** stock Elegy steering-wheel-to-driver-anchor distance along Y is 0.3159 m; R34 V4 0.2359 m. Move only seat_dside_f and seat_pside_f 0.080 m rearward; maintain physical seat bases, mounts, steering wheel, driver/passenger symmetry. Both new anchors at Y -0.0964, Z 0.1278, cushion top beneath them at Z 0.1033 (24.4 mm clearance), headroom equal 0.770 m. Adjust the seat bone local matrix, inverse bind and cage point/weights together. Correct anchor-to-wheel offset rather than guessing by screenshots alone.
- **Spoiler slot 33:** stock Elegy aftermarket spoiler_01 and spoiler_02 at all three LODs have every damage record tagged 0x8000, encoding **part-local** position; V4 mistakenly had every vertex mapped to chassis/trunk patch 149. V5 restores native part-local rigid coordinates on all six upgrade resources; quantization error under 0.2 mm. The taller OEM R34 wing had saturated U/V edges on patch 149 (a stock narrow lip had no saturation); bind its vertices rigidly to the actual spoiler bone (0x8000 + skeleton index 25), using world/rest draw positions like the native body rigid records. This makes only the wing rigid rather than letting it stretch across the donor patch; trunk lid still uses native patch deformation. The original spoiler bone parents to boot, shop attach parents to boot_mesh; neither moved. The OEM wing will no longer bend via the donor patch; detach/hinge behavior still needs an in-game check. Do not indiscriminately change other body damage weights.
- **Regression checks:** 50 collision solids exactly unchanged in world coordinates against V4; suspension transform delta 0; sampled cage determinants 0/5346 wrong signs; both seat cushion ray intersections pass. 291 non-R34 resource redirects and payloads byte-identical. Shared customization bytes and pictures preserved; report only file-tested, not gameplay-tested. Launcher row guarded on all seven V4 input and V5 output hashes, verified install/backup/repeat/session hash in scratch. V5 own.bin SHA256 `051F398337CB2CAC29FA6350706C7109F33D32246AEE5BB7A473D50D51AD1AD1`. No runtime scripts, new collision solids, CBR/CRX, or wheelie changes.

### Stable launcher vehicle identity

The user does not want vehicle build numbers in the launcher, nor a second selection for a revised conversion. Keep one existing vehicle id + replacement key (e.g. elegy/r34, blista2/crx91, double/cbr600rr); use the real model name without a release suffix when building the pack. The launcher normalizes legacy trailing Forza V35 / V5-style suffixes when reading the names, not the stored hash-guarded pack list. Preserve actual model designations (V-Spec II, model year, etc.), existing choices, redirects and hashes. Future edits replace the same vehicle, not a new choice. Internal hash and backup history is for rollback only, not displayed to the player.

## A pack for a friend

To send a finished vehicle to somebody without our launcher: [friend-packs.md](friend-packs.md).
