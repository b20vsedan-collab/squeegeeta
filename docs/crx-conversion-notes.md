# Vehicle conversion field notes

## CR-X SiR, Batch 164

Keep the 1991 Forza source as the only visible base. V1 was a merged model. Use it for configuration comparisons. The V8 rear, plate and suspension settings passed visual review. Preserve those and the shop mapping. Use matching OEM geometry for unsupported replacements. Inspect traffic with random options as well as garage previews.

### Geometry and materials

- For this export only, indices 47/49/50 and 52/54/55 contain the corners. Centroid classification produced a sawtooth. Clip triangles at source Y 1.620 m, interpolate normals and UVs, triangulate each half. Lower Y is amber. Keep 48/53 on the original headlamp path. Verify the indicator on and off. Audit classifies these by bone as light even with a textured material.
- Fender lens 73/76 sits partly behind the bezel. V9 places the honey surface just proud using a sloped profile. Check both wings in direct sun and shade.
- Window 7/9 trial adjustment is down 22 mm and outward 9 mm. Check closed, open, rolled down and damaged. Distinguish donor animated offsets from the exported mesh. Never reuse these indices or values on another model without measuring.
- Retain cloth seats, low gloss dash and door vinyl, leather wheel. Check normal and specular channels independently of diffuse.

### Physics and damage

Correct seated pose until impact means inspect transforms before lowering seats. Compare intact and damaged door pivots, seat movers and exhaust_pipe_break. The donor exhaust exits on the opposite side. Preserve shop hide rules before changing its parent. V8 already raised local collision minima on children 16/26/28. V9 keeps that clearance and changes only six named groups across base, mid and high. At group offset 40 the three half floats interpreted as strength and force transmission changed from 100/.25/.25 to 400/.0625/.0625. Experimental. Verify repeat curb passes, door cycles, then a real crash. Far model foreign damage ownership warnings remain on steeringwheel 394, exhaust 201 and seat bases 178/160. Inspect deformation patch ownership separately from collision shapes. Do not assume the pose is caused by emotes.

### Lighting investigation

OpenSix Gta6RayTracingBvh reads drawable .zbdr (15), dictionary (16) and fragment .zbft (17). No reference to that reader in the vehicle port path. This alone cannot establish why shadows are missing. Capture native Blista2 and replacement at equal sun angle and distance. Compare ground silhouette, self-shadow, reflections, plate and wheels separately. Check per-LOD opaque pass masks and whether the engine builds dynamic acceleration structures or requests a companion resource for this specific vehicle. Do not reuse an unrelated static BVH. No shadow fix verified.

### Release checks

Pack V9 own.bin SHA256 2BF0DA1995392E6C9ACBEA16FF176F71A49E7DB8633262A86A30FB09EA1C1F86. All four saved choices resolved to 172 redirects in staged launcher tests. The installer requires the locally staged pack, verifies hashes and backs up V8. Keep model assets outside Git.

## Batch 165, Forza V10

- V9 failed in game on corner tint, black fender and alternate bumper inserts, window position and exhaust displacement. Preserve the approved stance, rear styling, spoilers and hoods.
- Inspect final PART, GLASS, SLOT and ROLE rows after automatic conversion. AssignByPosition silently moved body inserts to replaceable wings and bumper. V10 explicitly keeps the five chassis honey surfaces and their clear-side reflector counterparts off those bones. The Forza sport reflector spans both bumper apertures behind their transparent covers. Check for spill with the stock bumper and floating inserts after detachment. V9 classified colored corners as light. V10 has ten lens pieces plus recessed colored backing. Verify illuminated and unlit.
- Slot 24 last byte on native mirror shells is 69 left and 71 right. Housing mask excludes reflective glass. Exterior plastic uses candidate 6 observed across native exterior parts. Confirm the actual Trim menu and default material in game. Forza material samples informed the slate dashboard, gray cards and cloth. Values are approximations. No new cabin controls.
- Moving the mesh alone failed. TransferGlass reassigned both panes to donor movers. Keep the original pane coordinates and window IDs 65/69 hex, pin to front doors through stillWindows. Check full opening, breakage and roll-down, which may be lost.
- Retained six V9 group changes. Exhaust now follows exhaust_midsec_mesh upstream of exhaust_pipe_break. Added that bone to the integrated rear exhaust hide recipe. Check aftermarket overlap and curb behavior. Far damage owner warnings remain for exhaust (200), seat bases (185/151), steering (336).
- High paint and trim use opaque bucket 0 and glass and lens use bucket 1. This does not establish shadow casting or ray tracing participation. No BVH generation or renderer change. Compare under identical sun, camera, stance and load state.
- V10 B51C47A6. 168 shop entries with 24 changed across three levels. All four choices passed 172 redirects. Local build order uses jobs10.py, manifest10.py with the extra exhaust hide, build10.py via run10.ps1 with port10, reinforce10.py, pack10c.ps1, verify10.py and staged migration tests. Do not ship intermediate pack10.

## Batch 166, Forza V11

- V10 front glass position and bumper lamp placement passed in game. Preserve both. Trim ID 6 failed. Candidate 12 in V11 needs a Trim menu test. Shadows and post-impact rider lift still open. V10 raised strength reduced damage but did not eliminate it. Distinguish rider anchors from shop furniture.
- The original source.blend has two SideSkirts collections sharing one plastic and frame pair (1380 and 214 vertices). No distinct aftermarket skirt models found. Preserve factory rockers. Three exhaust slots 07/11/36 now suppress extra Blista geometry while retaining midsection stock CR-X exhaust. Check hide interactions.
- SiR uses fully clear corners. Both optical layers now share each headlight case. Recessed ribbed reflectors and amber bumper covers need daylight and garage inspection. Darkened cabin palette approximates slate and charcoal.
- Native Blista2 shader 1 stream slot 20 contains the 16-bit bone indices. Engine mesh 112, belt 111 and fan 187 were absent from replacement geometry. Fitted donor parts with scale 1.12/.84/.78 and a hood slope adjustment. Removed overlapping chassis plastic in bay. Test opening with every hood.
- Front shop seat mounts raised 140 mm, lateral corrections +32/-18 mm. Steering pivot moved +50 mm X and -26 mm Z in vehicle space. Confirm wheel rotation and hands. Stock seat anchors unchanged. Local V11 864D8743, 177 shop entries, four staged choices each resolved 181 redirects. Use run11 to enable both collision floor and rig pass before reinforce11 and pack11.

## Batch 167, Forza V12

- V11 in-game feedback confirms exterior trim ID 12, lights, steering position and engine fit. Bumps still caused smoke, flattened corner lights and rider lift. Preserve normal rider anchors.
- Check addon mod_exhaust_1 and _2 relative to mod_attach_exhaust_rr even when an option has invisible geometry. V12 shifts the mount 933 mm left. Verified assembled X between -0.534 and -0.430 m, stock X -0.481 m, in all three LODs. Validate flames at runtime.
- Shop seat mounts only +25 mm over V11. Preserved steering and rider anchors. New fabric insets, dark bolsters, console and door finishes, static instrument markings. No live gauge integration.
- V11 internal collision minima were below chassis (-.310 m) at gas pedal (-.322), seats and exhaust (-.315). V12 raises those surfaces inside the body to -.250 and engine minimum to -.205. Strength and transmission trial now includes engineblock, radiator and headlight cases. Far damage ownership warnings persist. Do not assume this resolves rider lift or smoke. No shadow changes.
- V12 7BD75AB0. Local run12, reinforce12, pack12, verify12 and staged migration passed four choices with 181 redirects each.

## Batch 168, Forza V13

V12 feedback confirmed left preview but right driving flames, persistent bump damage, acceptable seat fit. Preserve steering, seat, stance and appearance. The converter's MoveBones scans for matching position values. Coincident bones can therefore move other records after collision BVH generation. In V12 collision child 55 followed mod_attach_exhaust_rr by 933 mm while its exhaust_pipe_break parent stayed put. Restored the child transform to its parent in all three entries. Zeroed the local addon mount and moved mod_exhaust_1/2 in the nine accessory skeletons, updating local matrices and inverse binds. Stock target (-.481,-1.846,-.176) m with twin points 36 mm either side.

Recompute global translations through parent rotations and compare against the indexed base fragment pose table. In this exact build it starts at 0x120c0 with 48-byte records. Never assume that offset on other builds. V12 had 37 discrepancies including 156 mm vertical differences for both seat movers, recline offsets, exhaust and suspension helpers. Local fix13.py corrects the indexed records using the skeleton. Wheel centers and rider positions are unchanged. verify13.py verified 354 entries and 9 addon files. Test actual driving flames, curb damage and head clearance separately. V13 8CAFB222, all four staged choices passed 181 redirects.

## Batch 169, Forza V14

V13 clipped the driver's head through the roof before damage. Its secondary seat base records were 0.155866 higher than V12. Do not assume animated mover records should match skeleton globals. V14 uses V12 secondary seat positions and retains V13 exhaust addons. verify14.py checked seat translations, inverse binds and the V13 global positions across all three files.
Raised chassis, dummy, arch liners and lower hull collision floors to -0.250 without moving wheels. Kept engine floor at -0.205. Assigned rigid bone indices to lamp and case vertices after damage mapping. These are experimental. Test a fresh spawn before impact, then repeat a small bump and check engine health, smoke, lamp depth and driver clearance. Check exhaust flames while driving separately from previews. Shadows remain open.
test14.ps1 verified 181 redirects for each of four choices. Local own.bin D9DF9DC1D8F2797B0F20ED8833230E5CA499D3F2A416F031C9496B0B85274792.

## Batch 170, Forza V15

Local pack 4AD131E14ACCAF370526C096849BA8777CB4962FE2E0795B9C79C70BB7B81C53. Includes V14. test15.ps1 passed 181 redirects each for four aliases. verify15.py confirmed rig and seat checks.
The porter flattened cabin textures into solid triangle colours. For this donor inspect slot 24 byte 3, then select the shader from donor geometry carrying that ID in the same resource. Do not generalize shader numbers across LODs or vehicles. Local build15.py splits stock upholstery into 46/47/48 and generates narrow seam geometry 54. Door inserts use 47. Other cabin surfaces use 41–45,49,55. inspect15.py found all 11 IDs after export with 962 high-detail vertices on shader 17 ID 54. Test upholstery type, colour, stitching and trim separately. No menu behavior confirmed.
Shadow investigation: audit15 counted 357 type 3 and two type 11 resources inside cars_compact, no separate type 17 zbft there. This does not settle runtime ray tracing. Local core15 limits the two-sided experiment to exterior paint. High detail went from 162624 to 195378 triangles. Compare body silhouette against donor at same time, distance and light, check point lights, flicker and performance before adopting. Once verified add to the shared converter and revisit existing vehicles including CBR600RR during requested reviews. Audit menu variants, random mod spawns and OEM fallbacks per donor before release.
Still check fresh headroom, bumps, engine smoke, flattened lamps, doors, muffler and driving flames versus preview. Damage owner warnings remain on steeringwheel, exhaust_midsec_mesh and both seat bases. No new driving exhaust changes. 30 skirt part entries do not prove distinct Forza styles.

## Batch 171, Forza V16

Live V15 hash 4AD131E1 confirmed with clipping and severe bump damage. The driver anchor was already 221 mm below the donor. Do not keep lowering the mesh. V16 retains V15 appearance, runs shape collision mode with length-adjusted donor inertia and fitted centers. Compared all 58 child masses per fragment with stock. Local pack 5DF9399095D9F980D3B545D2835F1A72894E809F874FDCAB7DEB00138BDC2B43.
VISE runtime guard only for active V16 and player in blista2. Tries a temporary seated root adjustment based on measured head height. Attempts to restore previous engine health on sudden drops with vertical velocity change and little horizontal delta. This heuristic can misclassify impacts and does not repair physical deformation. Inspect bin/vise.log [crx16] for activation, measured head and engine events. Verify actual native signatures, pose effect and bump behavior in game. Test16.ps1 181 redirects per alias, runtime staging and cleanup passed. sim16.py mocked Lua tests cover clipping, bumps, hard impact, existing damage and unrelated vehicle. No gameplay verification.

## Batch 172, Forza V17

The 18:00 launch still loaded V15. The 18:07 session loaded V16 and VISE reported active, head 0.608 with no confirmed adjustment and engine 1.000 -> 0.578 planar 1.20 vertical 0.04 correction false. User confirmed damage and door spikes. Keep seating unchanged. Check session hash and vise.log separately.
V17 local pack 08A5E3DAD26C42D7FA30B5F405AA67818C726992018C442ABFD8DDA1F1AD82AA. Changed ten wheel, brake disc and front liner group transmission fields from .25 to .015625 in all fragments, keeping strength. Rigid slot 33 on front door and mid exhaust geometry. doors17.py verified 8939/9294 high-detail door vertices, no mixed triangles or mismatched IDs. This sacrifices door skin denting. sim17.py replayed the recorded loss, preserved a severe impact and preexisting damage. Threshold-based correction may misclassify damage. Check [crx17] readbacks in game. test17.ps1 181 redirects for all four aliases and verified runtime staging/cleanup.
Partial shadow unresolved. shadow17.py vertical rays through the central footprint hit geometry across the full mesh at all levels. Shader subsets differ by LOD and this does not establish which meshes participate in runtime shadows. Do not roll this out to other vehicles yet.

## Batch 173, Forza V18

V17 user reports improved engine behavior including a side impact but exterior collapsing after damage. VISE earlier recorded 1.000 to 0.578 and immediate readback 0.578 despite successful setter call. Do not assume full recovery. Seat adjustment unconfirmed at 0.606 to 0.620.
V18 local pack 340FAFB46F34B613EA52633B1AB46ACA2D6674B642D5AAAF421CDA582C192685. Verified group changes only at 12,13,41,42,46–51 (door droop, wings, doors, mirrors, front windows). Strength 250 and transmission .03125. Engine and wheel group settings unchanged. Corner lenses and reflectors follow headlight. Exterior lens positions retained, reflector shader 11 became 2 and lamp anchors shifted ~4 cm. Verify appearance, light aim and opening after damage. Runtime tries additional named root and pelvis indices if root zero fails. sim18.py mocked both paths. test18.ps1 passed 181 redirects per alias and only V18 script staged. No game verification. Partial shadows remain open.

## Batch 174, Forza V19

V18 confirmed engine 1.000 to .578 and immediate readback .578. Two pose candidates unconfirmed. Neither runtime feature has been proved. Do not infer success from a setter returning. V18's damage nodes and duplicate (766 each) already followed the length adjustment.
V19 retains the Forza model and V18 group settings. Local core19 SQ_SIR_DONOR replaces the final fitted geometry with Blista vertices in vehicle space transformed by (.93,.98,.79) plus (0,-.05,.039) after wheelbase adjustment. Apply inverse new child matrices for local vertices, transform rest points too, skip added shells and floor clamp. The old collision JSON remains a pipeline input. Direct collision-off experiment increased hood vertices in the hull from 7 to 16. Reject that path. The fitted result matches stock 7. Driver and passenger doors use their own donor patches (149–154, 162–167), not a single rigid ID. Material ID and damage slot are separate.
Local acceptance19.py compared all 47 polygon layouts, four wheel floors, 55 group settings and both directions of hull overlap counts for nine parts in three files. Steering column and wheel have their own transforms. rest19.py checked rest vertex consistency. masks19.py checked patch sets. test19.ps1 passed 181 redirects per alias, pack 82EB20F3F7AC716748F397CD31951D7F6D0C965EC7DDA69A64E906590E377FB4. Only crx19 runtime staged. No gameplay verification. Shadow, clipping, lens depth, door motion and damage remain open until observed.

## Batch 175, Forza V20

V19 user reports doors improved, corner still flat after bump. V19 log engine 1.000 to .414, readback .414 despite successful call. Log a delayed sample in V20. Pose adjustment unconfirmed.
Stock Blista left case, lamp, glass have separate rigid owners 32890/32891/32892. V19 glass was on lamp. V20 build20.py separates the clear shell and offset ID 9 backing. Use run20.ps1 with both environment flags, then reinforce20.py. lampcheck20.py verifies all six owners at three detail levels. verify20.py checks matching V13 transforms (V19 had four shifted lamp bones). Door patches remain 149–154 and 162–167.
core20 FitSir adjusts arch clearance in vehicle space for both live and rest points. Static wheel vertex penetration up to 79 mm removed. radial20.py samples triangle interiors too. Front child 8 penetration 107 to 30 mm vs stock 2 mm. Other parts also overlap on stock. This is a geometric comparison, not proof of active contact. acceptance20.py passed 47 topology checks per file, selected overlap counts, wheel heights and 55 group settings. rest20.py passed. Test launcher 181 redirects per alias. Final pack20final staged in CRX-V20/pack20 E386D5574CDBE6F309C7A755548F2BBE8A4EE5182B027DEEC06A4CD92C795B7B. Gameplay, shadows and head clearance unverified.

## Batch 176, Forza V21

No CR-X runtime scripts. Never add health correction or pose overrides. Removed callbacks from V16–20 installers and cleared their five staged files on launcher setup. V20 logs show a drop to .414 followed by a delayed return to 1.000. This was not evidence of a damage fix.
The resized Blista chassis box at child 11 retained the original local Y extent even as its center and polygon geometry were shortened. core21 applies the missing .84264 length factor about its center. Exported length 3.625 m vs 4.302 m. Check all primitive bounds separately from polygons in future conversions. V21 preserves the V20 group settings, lamp assignments and door patches. All three exports checked, 181 redirects for each alias, cleanup tested on a temporary stage. Local pack 6523FBA34692A984206B56A0FBFE5C01F42247E9E676A470FEF3FBB32570C385. Bump behavior, lamp deformation, clipping and shadows remain unverified in gameplay.

## Batch 177, Forza V22

Vehicle data only. V21 had 21 of 58 part centers of mass outside local bounds, including headlight cases 19/20, radiator 31 and exhaust 16/55. Stock Blista has zero. Shape-only port preserved old centers and inertia after changing geometry. Stored composite volume 24.1925 vs sum 25.8277. Inspect actual final binary in each LOD.
Local build22.py closes both corner backing perimeters with 96 side triangles per side plus rear faces. core22 fits the two collision prisms along the clear lenses. Run run22.ps1 then reinforce22.py, copy the intermediate o6veh to forza22/prephysics.o6veh, then mass22.py. It transfers authored centers using local affine fits, integrates geometry where stock volume and inertia agree, uses analytic box inertia, preserves all child masses and wheel discs. Rebuild composite using transformed child centers, parallel axis theorem and inverse inertia. Preserve signed volumes (stock right archliner has negative winding). validate22.py confirms stock equations on all three outputs, zero outside, equal child transforms, only lamp collision points changed vs V21. verify22.py allows paired glass/lamp offsets below 0.3 mm. Door masks, rest copies and lamp owners passed. Test launcher 181 redirects per alias with no CR-X callback. Local pack 34737DDB135F273A0266D732E2A5CE96BC61A2DE745053114C5B354AE152D94A. No gameplay verification. Bump sensitivity, corner appearance after damage, clipping, incomplete shadows remain open.

## Batch 178, Forza V23

Session at 19:07:45 confirmed V22 loaded. User reports same problems. Static checks alone cannot demonstrate normal impact behavior. No new runtime scripts. Earlier Claude notes (2f27b25e) named penetration as a hypothesis, never verified. Compare actual depth both ways and check inner as well as outer geometry.
V20 through V22 had nine crossings and two reversed faces in left front inner wheel arch. Versions 15–19 did not have this defect, so it cannot explain all bump damage. V23 uses core23, unchanged Forza source, repair23.py offline for both inner arch surfaces and rest copies using a 4 mm inset, reinforce23.py then mass23.py. Refit bumper corners and lower edge of each lamp collision prism. report23.py found zero internal crossings on parts 3/4/8/19/20. Lamp housing against bumper vertex penetration dropped from 10.86/9.40 mm to zero. Bumper vs chassis 42.05 mm vs stock 43.43, vs wings 6.08/13.72 mm vs stock 13.67/13.57. Final assembly checks, door masks, rests, paired lamp transforms and 181 redirects per alias passed. Local pack 033FC794BA7AD86E3E864B62E4A2A1D9EE2B2C128B03203BDF06653D4BDAD279. Gameplay response and shadows remain unresolved. Don't request a dedicated relaunch on geometry results alone.

## Batch 179 - CR-X V24
Local test pack D0C64BA9. V23 failed in game. Refit two front bumper variants, diffuser 21 and splitter 33 in three detail levels. Routed lower chassis surfaces through the existing ID 12 body material. Preserved V23 physics corrections. No runtime changes. All four aliases passed 181 redirects each. Bump damage and shadow coverage in game remain unverified.

## Batch 180 - CR-X V25
Local test pack E700017F. Explicitly set SQ_CRX_FLOOR=1 and SQ_UNUSED_POSE=1 before vehicle-port. V24 omitted both. V25 keeps V24 body geometry and shop refits. All three final rigs and child bounds match V23. Checked 8,840 lamp vertex records across detail levels against rigid bone IDs. All four launcher aliases passed 181 redirects. No emulator changes. Bump damage and shadows remain unverified in game.

## Batch 181 - CR-X V26 from e8bb7256

Local pack 3B44DE95. Triangle bits 21 through 31 must store the meshlet index for the RT decoder. Sequential decoding missed this defect. Rechecked all body levels and 177 shop resources. Rigid front indicators 128 and 132. Refit front bumper and towing 06, diffuser 08 and 25 collision bounds. fit26.py checked 249 attachment bounds at 80 mm compression and 0.035 pitch slope. test26.ps1 passed 181 redirects for all four aliases. Verify shadows and bump damage in game. No runtime correction.

## Batch 182 - Double T and CR-X V27 from f57d5b64

User confirmed V26 CR-X shadow fixed in game. Bump damage continued. Preserve triangle owner bits 21 through 31 on all exports. bike27.py corrected both CBR600RR variants and checked indexed triangle lookup at every level. fit27.py refit 54 skirt collision children and tested four wheel positions through 120 mm travel and 25 degrees steering. This removes a measured overlap on accessory skirts. Actual impact source unknown. test27.ps1 verified both bike choices and 181 CR-X redirects for each alias. Local pack BAADD426. Check bike shadows and front impact behavior in game.

## Batch 183 - CR-X V28 from d2e1f81c

Local pack 0A4510DB. Corrected four bumper deformation cluster boxes, 1,652 engine assembly owner assignments and rigid slot 33 vehicle-space XYZ records on the body and accessories. Preserve RT triangle ownership. test28.ps1 passed all four aliases and both Double T variants. inspection/live28.py matched all 180 active model resources after decompression in the staged install. Check panel motion and actual engine health loss separately over bumps. In-game result pending. No emulator changes.

## Batch 184 - CR-X V29 from 7a89f72c

Local pack 6B30E7D3. Rebuilt SiR with four complete Blista suspension assemblies translated to CR-X track and wheelbase. Removed 16 mm wheel lift and preserved donor link lengths, wheel and disc offsets. verify29.py validated all 128 suspension bones and all 55 stock damage groups at three detail levels and unchanged 177 fitted parts. test29.ps1 passed V28 upgrade, four aliases and both Double T variants. inspection/live29.py matched all 180 decompressed resources. No emulator changes. Check bump damage, corner lenses and stance in game. Runtime result pending.

## Batch 185

V30 and the comparison of all builds: AGENTS.md, batch 185. The body's collision was not the difference between a build that broke and one that did not; the shop parts' own solid shapes stood outside the car.

## Batch 187 - CR-X V32

The damage cage was still the Blista's: weights of all solids and bones, panel areas, spans, folds, skins. Made again for the CR-X's shape. What it is, what is proved
and what has been ruled out: docs/vehicle-modding.md, "The damage cage". Local pack C1E1A4C1. Only the plain body file differs from V31. **Confirmed by the user in V33: no more heavy damage from curbs.**

## Batch 188 - CR-X V33

The cabin in Forza's own colours, with Forza's dials, radio and switch symbols; centre stack, console, dials and pedals on the left-hand-drive side. How, and what goes for
the next car: docs/vehicle-modding.md, "The cabin's own colours". Local pack 97897E3A. Solids and damage cage are V32's. Seats and steering wheel untouched. **Confirmed by the user.** Found next: doors.

## Batch 190 - CR-X V34

Two door faults the user found in V33. Open and undamaged: Forza's door has a skin and a card and nothing between; the edge and the frame's inside are now built (`forza-doors.py`).
After a hit: trim pulled into strips by damage coordinates that wrapped round their patch; the converter now stops at the edge and 70 shop part files were mended (`damagewrap.py`).
Triangles spanning a patch: left door 301 to 0, close body about 5,000 to 645 (long seat and floor faces), shop parts 9,045 to 730. Damage cage as good as V33's (99 % within 9.8 mm, worst 56).
Upgrade V33 to V34: 181 redirects, none missing. Local pack 3E3B3F9C. Rules for the next car: docs/vehicle-modding.md. **Confirmed by the user: "crx looks and feels great other than those things"** (batch 191). One black screen on the first start after it was a one-off.

## Batch 191 - CR-X V35

Paint areas by Forza's materials (`forza-areas.py`): seat centre 48, cloth 47, back 46, made-up piping gone; side marker all amber and on the wing's bone; frames, liners and grille
bars from ID 12 (trim) to 66 (fixed black). Sport bumper (dmg_mod_bumper_f_003): all of ID 12 is backing, to 66; bumper 002 the same except its outer strip. Only those six shop files
changed, only ID bytes. Cage, seats and solids as V34. Upgrade: 181 redirects, none missing. Local pack 201CDCFC. In-game result pending.
