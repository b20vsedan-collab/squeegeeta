# The black design, drawn over a side photo of the bike (pixels of the photo) and carried to the model's side view by matching points.
ref_ = [(293,176),(360,122),(423,208),(669,238),(389,265),(620,258),(500,158),(455,250)]
mod_ = [(636,208),(775,113),(878,250),(1300,298),(792,367),(1215,320),(992,150),(930,322)]
import numpy as np_
A_ = np_.array([(1, x, y) for x, y in ref_], float); M_, *_ = np_.linalg.lstsq(A_, np_.array(mod_, float), rcond=None); print('PHOTO FIT', np_.abs(A_ @ M_ - np_.array(mod_)).max(1).round(1).tolist())
to_ = lambda pts: [tuple(np_.array((1, x, y)) @ M_) for x, y in pts]
# The tank by its own points (it sits a little longer on the model), the seam to the fairing kept where the fairing's fit has it.
tr_ = [(293,176),(360,122),(423,208),(500,158),(462,198),(490,201)]; tm_ = np_.array([(636,208),(775,113),(878,250),(992,150)] + to_([(462,198),(490,201)]), float); w_ = np_.array([1,1,1,1,2,2.])[:,None]
T_, *_ = np_.linalg.lstsq(np_.array([(1, x, y) for x, y in tr_], float) * w_, tm_ * w_, rcond=None); print('TANK FIT', T_.round(2).tolist())
tank_ = lambda pts: [tuple(np_.array((1, x, y)) @ T_) for x, y in pts]
FRONT = ['bodyshell']
SHAPES = [
 ('matte', ['bodyshell', 'carenagem'], [(745,338),(795,370),(850,366),(1000,345),(1100,341),(1190,332),(1200,420),(1080,460),(1060,560),(1012,668),(1003,652),(985,628),(975,560),(968,500),(945,435),(850,384),(780,372)]),
 # tank: the long panel along the top, red left round it
 ('graphic', FRONT, tank_([(383,127),(402,126),(425,131),(452,143),(470,152),(484,165),(492,175),(492,180),(476,180),(458,176),(440,162),(423,152),(408,139)])),
 # tank: the band below it, from its point down and forward, cut by the red lines
 ('graphic', FRONT, tank_([(377,154),(400,161),(425,170),(447,178),(462,198),(440,199),(425,184),(410,173)])),
 ('graphic', FRONT, to_([(476,190),(497,185),(530,196),(530,204),(500,203),(490,201)])),
 # fairing: the band goes on under the seam, forward to a point
 ('graphic', FRONT, to_([(443,201),(470,197),(482,204),(510,205),(535,209),(585,221),(622,236),(660,240),(660,262),(618,260),(585,250),(560,236),(535,228),(500,230),(460,239),(425,251),(389,265),(376,274),(384,258),(405,232),(440,228),(520,223),(461,215),(452,209)])),
 # fairing: the black edge under the red spear
 ('graphic', FRONT, to_([(389,267),(420,257),(455,248),(500,245),(548,245),(545,250),(500,250),(455,254),(420,263),(395,272)])),
 # nose: the point above the headlight, from the edge under the mirror to a tip between screen and lamp
 ('graphic', FRONT, [(1172,126),(1190,137),(1214,158),(1242,189),(1270,226),(1238,196),(1210,171),(1190,155),(1172,145)]),
 ('graphic', ['rabeta'], [(150,88),(270,118),(372,172),(388,210),(330,196),(235,142)]),
]
