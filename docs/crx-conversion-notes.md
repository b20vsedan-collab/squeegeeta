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
