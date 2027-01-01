# Putting another motorcycle in place of a GTA VI bike

Read [vehicle-modding.md](vehicle-modding.md) first: the build order, meshlets, lamps, the packs and the launcher are the same. This
file has what is different on two wheels. Example throughout: a Honda CBR600RR (a GTA V model) on the Dinka Double-T.
**Seen** = seen by the user in the game; **files** = read from the game's files or drawn from them; everything else says so.

## Every bike gets this

The user's standing order for each motorcycle conversion. Do all of it without being asked; a bike that misses one isn't finished.

- [ ] **Mirror delete:** one of the mirror options takes the mirrors off and puts nothing there. Hide only the mirror and its glass, the indicators stay ("Moving the game's parts", "A 'delete' entry").
- [ ] **Tail tidy with plate delete:** one of the plate options shows no plate and a short bracket, lamp and indicators whole ("Tail tidy").
- [ ] **Aftermarket exhausts of the source model** replace the donor's exhausts in the shop: every one the pack has, each with its flame at its own mouth ("Exhausts from another game, as shop parts"). Only the places left over keep a GTA exhaust.
- [ ] **All other GTA shop parts of the donor fit the new bike:** screens, mirrors, caps, plate mounts, guards, mudguards, forks, seats, sprockets, moved to where the new model has that part. What can't fit looks stock, and the user is told which.
- [ ] **Every entry of the paint menu paints something:** respray, frame material, engine material (full, head and bolts, fins), calipers, mirrors, chain. Each piece of the source gets its paint ID ("Paint"); check each entry once in a loud colour, on `_hi`, `_mid` and far.
- [ ] **The source's liveries** work as shop liveries, and the donor's customizable patterns have index pictures of our own.
- [ ] Shadow, damage, lamps, dash, hands and the seat numbers for the wheelie poses, as below.

## The short rules

1. **Keep the game's own shop parts.** Motorcycle parts are close to universal. A mirror, screen, exhaust, handguard, mudguard, fork, gas cap or
   plate mount made for the game's bike mostly fits the imported one after a move of a few centimetres. Move the part, don't model a new one.
2. **Put every piece of the imported bike on the bone the shop hides.** Else the new part shows together with the old one.
3. **What doesn't fit looks stock.** Never a floating or doubled part, never an entry removed: it is chosen, and the bike keeps its own piece.
4. **Bodywork in the livery material, all other paint in the other one.** Else no livery shows, ever (see Liveries).
5. **Decide what is fairing, frame and engine from photos of the real bike**, not from the source model's groups.
6. A design never goes into the body. Without a livery the bike is one colour, as sprayed. A livery brings only its black and its logos; the rest stays the sprayed colour.
7. Discs, chain, sprocket and a lit dash: keep the donor's (see "What the source hasn't got"). Look for them before the first build, not after.
8. The rider's hands stay where the donor's bars are. Move the source's grips there and look at both hands.
9. One entry for each bike in the launcher.
10. **Check every piece on `_mid` too.** Close up, with a rider on it, the game shows the `_mid` body, not `_hi`.
11. Say which shop entry is which: name it in the shop itself, or tell the player (see Names in the shop).

## What a bike has that a car hasn't, and the other way round (files, Double-T)

- No damage cage, every slot 33 zero: the car checks for the cage, patches and damage coordinates don't apply. Meshlet numbers do.
- No doors, cabin or glass from two sides to get right. The rider's hands follow the donor's bars and pegs, so the source
  is moved to those, not the other way round.
- Mount points for parts: `chassis` for most, `forks_mod_attach` (forks, brake calipers, front mudguard), `handlebars_mod_attach` (handguards),
  `swingarm_mesh` (rear mudguard), `wheel_lr` (sprocket). A part's own zero is its mount, not the bike's: add the mount's place before comparing.

## Which bone for which piece

| Piece of the bike | Bone | Shop entry it answers to |
|---|---|---|
| mirrors, their glass | `mirror_l/_r`, `mirrorglass_l/_r` | mirrors |
| screen | `windscreen` | windshields |
| silencer (its rear part) | `exhaust_01_mtrbk_skinbone` | exhausts |
| front and rear seat | `seat_dside`, `seat_pside` | seats |
| gas cap | `fuel_cap_mesh` | the "fuel tank" entries: they are caps |
| plate bracket, indicators, lens on it | `fairing_01_mtrbk_skinbone` | plate position (rear fairing) |
| front mudguard | `spring_fender_f` | front mudguards |
| rear mudguard, swingarm | `mudguard_r`, `swingarm_mesh` | rear mudguards |
| fork legs, calipers | `forks_l`, `caliper_f` | forks |
| lamps | left and right on their own bones | - |

`scripts/car-tools/prep/bike-parts.py` does this for the CBR (cut by connected pieces, then by place). Afterwards count the triangles for
each bone against the stock bike: a bone the shop hides must not be empty.

- **Hide only what the new part replaces** (seen: the front blinkers went away with every aftermarket mirror, because they sat on the mirror's bone and list). For mirrors that is `mirrorglass_l/_r` here.
- **`taillight_l_glass` is the tail lamp's own red lens**, not a loose cover. Hidden with a tail tidy it leaves a pale square under the lamp (seen: "weird square artifact"). Never on a list.

## Moving the game's parts

`prep/move-parts.cs`: shift, tilt about a point and scale, on all three details of a part (`name`, `name_mid`, `name_hi`), in place. Size and
flags of the file stay. Shop parts are fragments (kind 3), the drawable is at +0x18; one of the Double-T's seats is a plain drawable (kind 2), so
a part keeps the kind of the entry it replaces. Then `part`, `hide` and `label` lines in `<bike>.parts` for `squeecars`.

The CBR600RR's moves (metres, y forward, z up), as a first guess for the next sport bike:

| Parts | Move |
|---|---|
| mirrors 01, 02, 04 | 0, -.012, +.060; hide only mirror and glass, not the front indicators |
| windshields 01, 02 | tilt -6.5 degrees at (0, .749, .348), then 0, +.035, +.016; width x .83 |
| exhausts 03, 07, 09 | tilt -10 degrees at (0, -.36, .15), then +.03 up |
| plate mounts 02, 03 | 0, -.02, +.100 and +.125 |
| handguards | .044 to the middle, +.057, +.027 |
| gas caps 03, 01, 02 | tilt +18 degrees at (0, .21, .473), then 0, -.045, +.005; x 1.22 |
| forks, calipers, front and rear mudguards, sprockets | none |
| seats 01, 01, 04 | don't fit: see below |

- **A part that looks stock:** shrink it to 0.2 % about a point inside the bike and give it a list with one harmless empty bone (`exhaust_2`). The bike's own
  piece stays, the shop entry still works.
- **Tail tidy (no plate):** the number plate is a shared part of its own on the bone `plate_r`. A plate mount whose list has `plate_r` too shows none: the game does
  it itself on the SFB1000 and the Blista. The third plate mount of the Double-T is that now, cut back to the arms that hold the tail lamp.

  **Two plates to get rid of:** the bike's (`plate_r` in the part's `hide` line) and the part's own hook, the bone `mod_plate_r` in all its levels. Put that one deep in the tank (`mkparts.py`). Forgotten on the 636: the plate still hung there (seen).
- **A part has bones of its own, and they must move with it.** The exhaust's flames come out of its `mod_exhaust` bones, the plate hangs from `mod_plate_r`, lamps glow at theirs. Moving only the
  mesh leaves the flames in the old place (seen: they came from under the tail lamp). `move-parts.cs` moves both; `flame` in its list gives the pipe's mouth for a shortened exhaust.

- **An exhaust under the seat** needs three things at once: the pipe parallel to the underside of the tail, the muffler thin enough for the room there, and its mouth in the opening. Measure the tail's ceiling in slices
  (y, height, width) and compare it with the pipe's own slices. `slim`, `thin` and `drop` in `move-parts.cs` narrow the muffler round its own middle line and lower it, the joint in front stays. A turn and a shift alone left it
  either hanging low or in the tail lamp (seen in V3).
- **A "delete" entry** (no mirrors): the part shrunk to .1 % inside the fairing, and its list still hides the bike's own mirror.

## What the source hasn't got

A GTA V bike draws its discs and sprocket into the wheel and often has no chain at all (seen: "no chain!!"). The donor's own can stay, with its animation and its wear
(`scripts/car-tools/opensix-keep.patch`):

| Switch | What it does |
|---|---|
| `OPENSIX_KEEP=bikedisc_f,bikedisc_r,hub_f,sprocket,chain_no_move,chain_skinbone,chain_spring,kicksstand,fuel_cap_mesh` | these bones keep the donor's pieces |
| `OPENSIX_KEEP_MOVE=bone:tilt:at:by:scale` | the same, moved to fit (the gas cap; it looked scuffed as the source's own) |
| `OPENSIX_DASH=size,up,forward` | the donor's working cluster, turned to the source's dials (48 degrees on the CBR) and sized |

Take the source's own discs and chain out, else both show.

- **The live dash has to be on every detail level.** It was on `_hi` only, and the rider sat before a dead, painted one (seen in V3: "gauge cluster doesnt function"). With `OPENSIX_DASH` the converter
  now puts it on each level and finds the painted dials there by name. The coarser level also carries a few loose backing triangles; sized up they lie across the bodywork, so they are left out.
  Take the source's painted digits out too, or they show through the live ones. (V4: files and renders, not seen in the game yet.)

## Paint

**What the shop paints (files).** The paint ID decides which shop entry reaches a piece, not the bone:

| Shop entry | IDs | On the CBR |
|---|---|---|
| respray | 0 to 5, 107 to 111, 153, 154 | fairings, tank, tail; front mudguard is 108 (ID 2 stayed black in every spray) |
| frame material | 6 | frame, subframe, swingarm, passenger pegs |
| engine material (full, head and bolts, fins) | 13 to 22, 25 | 22 covers, 15 headers, 25 bolts and rearsets; 21 the chain, so it can be gold |
| calipers | 32 | front calipers |
| mirrors | 122, 123 | - |
| nothing | 11, 26, 112, 126 | what must stay as it is |

A piece of plain metal without an ID can never be painted (seen: "frame materials no longer works"). Go through every entry of the shop's paint menu once and name the piece it has to colour.

Fairing IDs of the Double-T: 0 nose, 1 tail, 2 front mudguard, 4 tank, 110 upper side fairing, 111 lower side fairing. 6 frame, 7 subframe, 46 seat, 59 forks, 61 swingarm on the stock bike.
A panel that is black only in the factory's design stays a fairing ID; the livery makes it black.

## Liveries

The general rules are in [vehicle-modding.md](vehicle-modding.md#wraps-and-liveries). On a bike:

- The livery's bodywork is material 0 of `double_hi` and `double_mid`, with IDs 0 to 5, 8, 107 to 111 only. The frame's paint (material 1) uses the same program and never takes a livery
  (seen: the stock bike's frame stays plain with Dinka Racer).
- Sides, top and nose shouldn't share places on the sheet. **Cut the bodywork along its middle and give each half a side view of its own**; the top and the nose go with their half.
  A mudguard behind another panel gets moved to an empty corner (`shift` in the layout file).
- Draw in the bike's side view, then bake through the finished model's own coordinates (`prep/livery-bake.py`): each spot takes its colour by where it is in space, so a stripe runs from the
  tank into the fairing without a break. On the tank keep the design below its shoulders, else it runs together around the gas cap (seen: "like a black ball").
- **Logos: trace them from a picture of the real one**, not from a similar font (outline to a list of points, drawn at 4096 pixels a metre). Text reads forwards on both sides, a wing's tips point to the rear on both.
- **One piece of vinyl over two panels:** first measure where the panels meet in the side view and give the bake that line as a curve, not one height. A straight line left strips of the other panel's colour along the seam (seen: a white spike
  between tank and fairing). Then let both polygons run on a few centimetres under the seam and cross it at the same two places. Zoom in on the seam from both sides, on white paint.
- **Flat tops and the sheet:** in a side projection the top of the tank is a few rows of the sheet, shared with whatever lies at the same height. Black for the side came out as specks round the fuel cap (seen). Pieces round the cap get an
  ID with an empty place of its own on the sheet (108 here, painted like the rest), and the last rows below the flat stay without a design, so a wedge ends in a clean line.
- **A logo on a patch** stays inside it with a border all round. Judge that on the finished model: the tail is slanted, and it looks larger there than in the drawing.
- Two pieces at the same depth (belly fairing and engine cover) make a ragged edge that changes with the camera. Move the outer one out by 2 mm.
- Keep every panel's coordinates inside 0 to 1 on the sheet. What lies outside shows plain paint. Two halves as large as they fit on one 4096 picture give sharp small text; 2048 did not (seen).
- **Two entries for one design are cheap:** Dinka Racer with the logos, Grease Nation Racer without. Same art, two pictures.
- **Read every word on both sides of every livery** before a pack goes out, tank and belly from the side: a source's sheet can cut a name at a panel's edge (four of the RSV4's five: "ilia" on the tank). Draw such a name whole: take the one
  complete word of the same source as a mask, lay it on a flat frame at a spot of the panel, and count how much of it lies on that panel (`rsv4-v1\whole.py`, `place.py`: must say 1.000).
- **Overlays under the player's own designs:** `livery-records.cs` takes the game's repeating patterns out of field 4363C5D0 (8F7EB896 scales, 3C5A2849 stripes and arrows, 908F7F0A). 790E7AE7 there is an empty one and stays.
- **The game's other liveries** are drawn for its own bike and land where the maps put them. Expect them to look off.

## Names in the shop

The shop's words are looked up by a text key. `own-names.txt` (key of the bike, text key, words, the vehicle's number) changes them for that bike only. Two ways to know the key:

- It is known: "Stock Mirrors" is `9919D7E9` (now "OEM"), "Wire Mount Mirrors" `7D00780D` ("Mirror Delete" on the ZX-6R; not seen in the game yet).
- It isn't: write `@` and the **item's** number instead (`@3E8D7A0A`, the pointed mirrors, "Mirror Delete"). `scripts/own-car-names.luau` asks the running game's item list for that part's own text, so the words follow the part.
  It takes only keys from its list of mirror texts; for another kind of part add those. If the game gives no answer, the shop keeps its own name and the log says `no text of its own found`. **It gave none**
  (the user's `vise.log`, "Mirror Delete"): this way doesn't work. The part's label number (73B59518) is in no language file either. So: read the words in the shop, look up their key, or tell the player which entry is which.

## A second bike: Kawasaki ZX-6R (2005) on the Carbon RS

From a RIDE 6 model, not a GTA V one. V1 seen in the shop (a clip): shadow, dash, hands, exhaust flame, plate, liveries and material colours work. What was different from the CBR:

- **The donor's livery record is shared.** On the Carbon RS the frame and under-tail sit in the same shader record as the bodywork, so "a record of livery IDs only" finds none. `opensix-bike.patch` takes the one that is
  mostly bodywork and sends all other paint to another record. Look where every ID ended up, for each geometry.
- **A geometry holds about 60,000 vertices.** More metal than that spills over into the wrong record. `OPENSIX_BUDGET=1.75,1.52` (every level's share of the donor's triangles, then the closest level's); merge equal vertices first.
- **The dials bone lies at the donor's origin:** `OPENSIX_DASH_AT=x,y,z,reach` says where the cluster is.
- **Full-colour designs read texture slot 30** (files). A sheet of our own goes there on every level, `_mid` and far too.
- **The number plate:** give the source model a plate face (`vehicle_licenseplate.sps`, two triangles) where the game's plate should hang. The converter moves `plate_r`, its lamp and its solid there and leaves the face out. Without it the
  plate cut through the bike's own hanger. The bone isn't turned: compare the slopes first (21.6 degrees against 25 here).
- **Exhausts from another game, as shop parts:** build each as a small vehicle of its own, take its files in place of the game's part, and give them the flame's place (`mod_exhaust` 1 cm inside the mouth), the part's centre (file +60)
  and its sphere (+80 and drawable +20). One pipe under the tail takes the left entry; the right entry's models are shrunk away and hide nothing.
- **Forks have their own slot (97ADA064)** in the hide lists. The Carbon's forks hide the brake caliper as well, because its caliper part comes with them; if that part is shrunk away, the forks hide only the leg.
- **Last step: `prep/meshlet-owners.py check`, body and parts.** The converter without `opensix-crx.patch` leaves the meshlet numbers out: the model draws and casts no shadow. CBR600RR V4 has that fault too (213,031 of 214,364 triangles).
- **Check the front mudguard against the donor's, not against the model's own wheel** (seen: the tyre came through). Measure the inside radius from the `wheel_lf` bone: the Carbon's guard has 328 mm in the middle and 297 at 4 to 6 cm out,
  RIDE's had 307 and 285, as its tyre is smaller. Move the shell outward from the axle and fade that out before the fork mounts.
- **The donor can be two-tone:** on the Carbon IDs 0 and 1 (nose, tail) take a second colour and stay black under a plain spray, while 4, 108, 110 and 111 take the spray (seen). One-colour bodywork: use 4 in place of 0 and 1.
- **A race design may bring its number along:** pieces beside the paint in the design's list (type 86CDF3DF, UNK_MEMBER_0x61E1E572). They show as a dark ghost number on your own art (seen). `liverydrop <design> <items>` takes them out.
- **Mirror delete:** shrink one mirror pair away and keep its hide lines.
- Tools: `prep/reshape-parts.cs` writes parts whose every vertex and bone a script has moved (a screen follows a profile along its length, not only a shift).

## A third bike: Honda CBR1000RR (Fireblade) on the SFB 1000

A GTA V model with a RIDE 6 bike of the same type as second source (paint, one exhaust). Body, shop parts and the full-colour designs were seen in the game's shop and look right; the rest is from the files and from renders.

- **One design sheet of our own.** The bodywork is cut into new charts (4096, texture slot 30) and each design is baked onto it, from either model. `opensix-sheet.patch`, `OPENSIX_PAINT_SHEET=1`: the painted panels keep that
  sheet's cuts on every level as they are simplified. Without it, lettering tears along the seams on `_mid` and far. Islands under 1.5 cm2 are left out of it: holding their cuts costs triangles and shows nothing.
- `OPENSIX_BUDGET` takes a **third value for the far body**. With small charts it needs more (4 here) than the 1.75 of the others.
- **Stickers in layers** in a GTA V model (decal shaders over the paint) are baked one over the other in the source's order, else white backgrounds win.
- **Presets are the bikes in traffic** (type 51019114, items in UNK_MEMBER_0xE89B8540). Most wear no livery, some a *pattern*. `preset <preset> <from|-> <to>` in the `.parts` gives them one. In the place of another item it costs nothing;
  as one more (`-`) the vehicles' information grows by 1.1 MB each time.
- **A second kind of design, the patterns** (shop: "Customizable Liveries"; slot 46268FEE, their paint in material 89BCCC12). They are drawn for the donor's own panels and land on yours as patches. The player picks their colours. Copying
  a full-colour livery's record over theirs made the **whole bike black** (seen). Keep each record as it is and give it only an **index picture** of your own at +16 (8AA8268C): R 128 everywhere, G 0, B 8 + 16 x n for colour n
  (hard edges, BC7, no empty places). The colours are entries 16 + n of the record's palette; the ones at +8 are entries n. Use the numbers the game's own picture for that record uses, 0 to 2 or 1 to 4. `livery-records.cs`:
  `<record>=~<picture>`; it also takes out the game's pattern of scales (8F7EB896EFF2D002 at +8) and its logos (+24). `livery-pictures.cs`: a raw file named `.idx`. Three-tone versions of the finished liveries come out by
  sorting their colours into 0, 1, 2. The Carbon RS has them too: not done for the ZX-6R. The Double-T wasn't looked at.
- **A design on every bike by default belongs in the bodywork.** Without a livery there is no picture on the paint at all. V1.2 tried it with items: the livery's paint in the stock *default sticker* (item 0C5CF9A9, slot 2B768E01) does
  **not** show, and a livery given to spawned bikes is thrown off by the first respray (both seen). V1.3: the lettering's faces get a **paint number of their own that no shop entry repaints**. `prep/lettering-ids.py` gives the faces
  under a design's white and grey places the IDs 200 and 201 in every body and level (they must be faces of their own, no corner shared with the panel: it stops if one is); `livery-records.cs` `id200=1 id201=3` gives those numbers the
  white and the grey of IDs 1 and 3 (car paints: they **shine silver**, seen; `=126` is a flat black, what the Fireblade has now) in the model's own table (12 bytes a number, and 256 short places after it). They stay in the livery's material with their place on the sheet, so any livery covers them. Only a transparent one
  ("Finish Line") lets them through. Take the forced liveries out again: `preset <preset> <item> -`, `default <slot> <item> -`.
- **What throws the default sticker out** is a piece of type 51AAB7C1 in a livery, with A814E988 + an item (F9C5B06D) or B5B07125 + a slot (EE36D320). Bikes that spawn by chance get theirs from the vehicle's own definition
  (FC1C7000, 1725B490): on the SFB 1000 it always picked one of the twelve patterns.
- **The shop crashes at `+0xfd193` and `+0x3e439b4`** (scrolling through lettering colours on the Fireblade, through the player's own designs on the 636) are holes in the game's own texture streaming: a request for parts that were asked for
  already, and a list of requests shorter than the game counted. The loader closes both (`crates/larp-hle/src/texstream.rs`; the play log says "texture streaming: ..." at the start and counts how often). Pictures of one colour are kept at
  64 x 64, streamed parts 0 (`livery-pictures.cs`): the game loads those whole.
- **No words twice.** The bodywork's own black lettering shows through a design in the player's colours only where that design leaves the sprayed colour bare, never through a finished livery. **Which number is the bare one differs per design**
  (RSV4: 0, 1 or 4; 636 race shapes: 1 or 2) and the game's records don't say it: spray the bike one loud colour, scroll the list and see which part keeps it. Any other number under the letters hides them (seen: "RSV4" as a solid white bar). So take the source livery's own names out of the index picture wherever the bodywork
  has some, and stickers too: in three tones they are blank rectangles. Put the bare number under the letters and a thin rim of it round them (thinner on the small ones of the tail), else black letters vanish on a dark ground. Check those designs with the body's
  letters drawn on top; renders without them hid it (seen in game: "Kawasaki" under "Ninja", "RSV4" twice). A big initial or word that is the design itself stays.
- **Styles that share a picture spray different numbers** (Moto-Racer 1, 2, 3: 0, 2, 1), so a plate of the bare number under the letters is right for one of them and a solid blob in the others (seen). Draw the letters into the index picture instead: number 1 with a
  rim of 0, or 0 on 1 where the ground is mostly 1. Render each style with its own colours and its own sprayed number, not one of them.
- **Also look at each livery's borders, not only its words:** baked ones came out ragged on the nose, with screws and scraps of cut-off stickers. Redraw such an edge as one line in the side view (position of each dot, not the sheet).
- **Designs in the player's own colours are 2048, not 4096**, as every one of the game's is; of 4096 the game has almost none. `livery-pictures.cs` halves them by taking every second dot (a mix of two numbers would be a third colour).
  That took the picture file from page 1.98 to 1.85 of 2.09 million (21 bits): room for one more bike.
  **At 2048 with hard edges they look ragged close up on foot** (seen, RSV4). So the RSV4's and the 636's are `.idx4` now: full 4096, borders smoothed first. Page 1.94; the crash that spoke for 2048 is closed in the loader.
- **Smooth every baked design before it goes in the picture file** (`prep/smooth-designs.py`): the bake leaves staircase edges and specks, and the game shows each one from a metre away. Finished designs get an edge one dot wide.
  Index pictures get smoothed borders with a mix only between neighbouring numbers (the game's own do that); between 0 and 2 a mix would be colour 1. Look at the result at 1:1 beside the old one: wider smoothing eats small lettering.
- **Every design in the player's colours must show the swatch.** Each record takes one number as the sprayed colour, one as the picked one, the rest is fixed, and the same picture can have them swapped in the next style. A number nobody uses is a dead swatch
  (RSV4, seen: Streamline Racer had sprayed + fixed white only; Torpedo Shark was all one number, so style 1 did nothing and style 2 painted the whole bike). The numbers in the record (`C8972740` and on) do **not** say which is which; don't read them so.
  Way out: give such a record the colours of one that was seen to work, `<record>=~<picture>@<other record>` in `livery-records.cs`. On the Alvino: B1C5F66C = 0 sprayed, 1 white, 2 picked; 8A69F66C = 0 picked, 1 black, 2 sprayed.
  Where 0 and 2 meet, draw a thin line of 1 (4 dots): a mix of them would be 1 anyway, in specks. Check in the shop on an odd spray (the user's off-white showed it at once): two swatches per style.
- **The donor's name is a sticker** (item 0C5CF9A9, slot 2B768E01, "SFB1000" on both sides), as are the numbers of some patterns. `liverydrop <item> <pieces> [slot]` with the item's slot takes them out; `design` puts something else there.
- **Hide lists of mirrors** hang in slots of their own (5A323121 left, 70E8DE62 right). The builder knows them now.
- **Tail tidy:** all three plate mounts have `plate_r` in their lists; the third is cut to a short bracket with its two indicators, and its own `mod_plate_r` lies inside the tank.
- **The game's own names stay** for shop parts and liveries (seen); labels change nothing. White lettering is "Doodle Rouge" there, 2024 "Nagasaki Solar", 2020 "Ikaros", matte black "Raptorade Racer", plain "Finish Line".
- **A livery of a real bike paints its base colour too.** Left open, that colour is whatever the player sprayed (the 2020 livery on a blue bike was blue, seen). Fill the whole sheet, alpha 255 everywhere. A red that looks like the shop's
  Cherry Pie is (177, 5, 23) on the sheet; a blue part of 41 already looks pink in the shop's light (seen). Check by rendering over a green spray.
- **A vehicle has more name labels than the shop's two.** Search the text files for the donor's name (`textfind`): the Scooter Bros app and "Jason's ..." use another one than the maker's list.
- **Shop parts can't have pictures** ("no shader drawing a colour map on bone-indexed geometry"): an exhaust from another game is metal IDs only (15, 13, 31, 17, 9).
- Where the game's parts went (metres, y forward, z up): mirrors out .020, back .036, down .006; caps scaled .86, tilted 9 degrees; rear mudguards turned 9 degrees about the axle; plate mounts 01 and 02 up .010; front mudguards, forks and
  sprockets not at all; screens and seats need a profile along their length (`reshape-parts.cs`).
- **The exhausts came out of the converter without meshlet numbers, the body too.** `meshlet-owners.py mend`, then `check`, body and parts.

## A fourth bike: Aprilia RSV4 X-Trenta (2022) on the Alvino V1

From RIDE 6, like the Fireblade before it; same order of work. New here:

- **The X-Trenta is a track bike.** It has no mirrors, plate hanger, indicators, tail lamp or headlights. The first four came from the 2021 RSV4 road bike of the same game (same chassis, they fit as they are); the lamps are slim LED lenses of our own
  in the nose slots. Look for a road sister of a race model before inventing parts.
- **An exhaust's exact place** is in the RIDE 6 header part: its bone `BONE_MUFFLER_001`. Put the silencer's own origin there, no fitting by eye. Headers and silencer go in as one shop part, because the donor's exhaust entries hide the whole system
  (`exhaust_01_mtrbk_skinbone` and `_engineRev`). Pictures aren't possible there: each triangle gets the metal ID nearest to its picture's colour.
- **Liveries of a sister model** (four of the 2021 RSV4) onto this bodywork: each point takes the colour of the nearest surface of the other bike that faces the same way, and the pieces that exist on one of them only (wings, nose) are painted by zone.
- **Lettering in the bodywork when the source has it only as a picture:** `rsv4-v1\letters.py` (work folder on the PC, not in the repository) traces the letters of a see-through design (contours, simplified to half a pixel, triangulated), lays them .5 mm over the panels
  with the sheet's coordinates, and the converter treats them as pieces of the body: 2,083 triangles. After the port, whole pieces lying in the letters get ID 200 (`rsv4-v1\lettids.py`; by connected piece, not by face: small panel faces can lie
  wholly inside a letter). `id200=127` is the flat black here; **look the number up per donor** (5015ED7C: 126 on the SFB 1000, 127 on the Alvino).
- **Which record is the picture's:** in the livery's 44CC9D8C record it is the hash in `5EB5E655` (F27F06AD -> B28037CE); that one goes to `livery-records.cs`, in the dependency file `3078A2A8`. This donor has 832 paint numbers in a row; the first 256 are the bike's.
- **Index pictures:** decode the donor's own ones first and use only the numbers they use: five of its eight have two colours (0, 1), two have three, one uses 0 to 4.
- **A bike with pictures must be in the launcher's list** (`Squeegeeta.ps1`, `Set-SqOwnPicture`, `alvinov1=own\.rsv4`), else its liveries stay out. Test-StoryMods looks.
- **The Alvino's name** has five labels: 37526505, 2D6D913B, B4B2C12F, AA04CA1B and the story's 3CAF4E67 ("Giorgio's").
- Where the game's parts went: mirrors, plate mounts 01 and 02, guards, mudguards and sprockets not at all; caps tilted 12.6 degrees and 7.5 cm back; screens narrowed and shortened along their edge; pads up .012; forks back by .0085 to .0165 with
  the height (their tubes then meet the new upper tubes); tidy = mount 03 pressed to a quarter of its length. `rsv4-v1\moves.py`.
- **`own-packs.bin` doubles with every vehicle that has shop parts** (one copy of the vehicles' information for every mix): 314 MB with five, 639 with six, 1.3 GB with seven. Disk only, it is read piece by piece. Worth changing before the eighth.
  (A second model for a vehicle that has one already adds half as much: the two are never in one mix. 965 MB with the 636.)

## A fifth bike (ZX-6R 636 on the Carbon RS, December 31)

From RIDE 6 like the RSV4; the second model for one donor. Not yet seen in the game. What was new:

- **Two models on one donor:** both are rows of the same drop-down (`carbonrs=own.zx6r`, `carbonrs=own.zx636`). The builder must not mix them: each edits the same lists, and it stopped with "Model list mismatch". `squeecars` leaves such mixes out now.
- **Which body for which livery:** the road bike is the model; the race body's three designs were baked onto it by position. The race fairing has no lamps or side vents, so what lay there ("Ninja" on the right side) was drawn again, smaller, where the road fairing is whole.
- **Flat black on the Carbon RS is number 126** (also 49, 80, 127, 128). Its paint file (`D3A441B7`) is not like the other donors': number 14 has another third value, and the list of places is empty. `livery-records.cs` takes `id200=126:bare` for that.
- **Its 24 patterns share 16 index pictures**, and `liverydrop` with slot 46268FEE takes the numbers out of five of them. The donor's name stickers are three items (31790EDF, 5A06DFFA, 07C8BB7F) in slot 2B768E01; emptying those also clears the liveries that bring them along.
- **The port's own slot-30 coordinates were right at every level**; writing them again (`uv30.py`) only tore faces at the seams.
- **Fork reflectors** get the donor's bones `reflector` and `reflector_glass`: its front mudguards hide those, and the forks' `hide` lines name them too.
- **A screen onto another nose** (`zx636-v1\moves.py`, `scr.py`): along the bike rear edge to rear edge and nose to nose, across by the half widths, up by the smoothed height difference of the two glasses. A polynomial through the heights curls at the top edge, where there is nothing to fit.
- **Seats and pads:** same idea with three profiles along the bike (half width, edge height, middle height), the donor part's and the new bike's (`shell` in `moves.py`).

## Where a lamp's glow is drawn

Not at the lamp's bone or glass: the class registry has a list of points for every lamp, and the converter moves them all by the same step as the lens. That is wrong when the new lamp has another shape. Seen on the RSV4: the Alvino's one high beam
in the middle became a lens in each lamp, and its glow sat halfway between them, on the painted nose. Print the points of the donor and the boxes of the new lenses (`rsv4-v1\hl2.py`), then set them in the `.parts` file:
`light <lamp> x,y,z;x,y,z...` (metres, as many as the game has or fewer; `squeecars`). One lamp may have points on both sides, the game's own tail lamp does.

## Seats and tank for the wheelie poses

The rider's poses in a wheelie (knee on the back seat, stood on it, sat on the tank) need the new model's real surfaces. The bones don't give them: the back seat's bone was 7 cm over the pad on one bike and 4 cm under it on another,
and the collision hulls are up to 13 cm off.

1. `python scripts/car-tools/prep/seat-shape.py <full-detail body>` prints the profile over the middle of the bike and four numbers: `step` (y of the back seat's front edge), `seat` (z of the rider's cushion before it),
   `pad` (z of the back seat where boots go), `tank` (y and z of its top). Check them against the profile.
2. Add a line under the donor in `scripts/mods/stuntzmode/bike_seats.luau`: `["own.<key>"]={...}`. The donor is known by its rear seat bone, which a converted bike keeps.
3. In the game, vise.log says "seats of this bike measured (own.<key>)". "estimated" means the line wasn't found; poses still work, a few centimetres off.

## In the game, once each

Every mirror, screen, exhaust, cap, plate, handguard, mudguard and fork: one piece, in place, from both sides. Tail tidy: no plate, the lamp whole. Flames at the pipe's mouth of each exhaust. Blinkers with each mirror. Both hands on the grips. Discs, chain, dash lit and moving. Frame and engine material each in a loud colour. Seats: unchanged. Respray without livery: all fairings one colour,
frame and engine not. Each livery on red and on white: only black and logos added. Each livery close, at 10 m and from far. Lamps left and right. Wheelie, lean, get on and off.

## A pack for a friend

To send a finished vehicle to somebody without our launcher: [friend-packs.md](friend-packs.md).
