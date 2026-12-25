import bpy,sys,colorsys,numpy as np
sys.path.insert(0,'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools')
from streams import load
from mathutils import Vector
W='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/'; car,f,out=sys.argv[sys.argv.index('--')+1:][:3]; T=[l.split() for l in open(W+'mat-%s.txt'%car)]; bpy.ops.wm.read_factory_settings(use_empty=True); M={}
order=['6F30EF9F','2A13D29A','4010D266','DE85C472','8F58F18C','80335341','BA1BC026','E5194973','EA45BDF1','C274C82D','42725904','5015ED7C','653CD1A7','68631CB6','1F8AA87A','2DDF822E']
col=[(1,0,0),(0,.35,1),(0,.9,.1),(1,.9,0),(1,.4,.9),(.95,.5,.1),(.5,.1,.7),(.1,.8,.8),(.55,.3,.1),(.6,.9,.5),(.4,.4,.4),(.05,.05,.05),(1,1,1),(.2,.2,.6),(.9,.7,.6),(.3,.5,.2)]
for x in load(W+f):
    if not any(e[0]==24 and e[2]==4 for e in x['el']): continue
    b=x['s'][24].copy().view(np.uint8).reshape(-1,4); t=x['t']; i=b[t[:,0],3]; me=bpy.data.meshes.new('m'); me.from_pydata(x['p'].tolist(),[],t.tolist()); o=bpy.data.objects.new('m',me); bpy.context.collection.objects.link(o); S={}
    for q in np.unique(i):
        h=T[q][1]
        if h not in M: m=bpy.data.materials.new(h); m.diffuse_color=(*(col[order.index(h)] if h in order else (.75,.75,.75)),1); M[h]=m
        if h not in S: me.materials.append(M[h]); S[h]=len(S)
    lut=np.zeros(256,int); 
    for q in np.unique(i): lut[q]=S[T[q][1]]
    me.polygons.foreach_set('material_index',lut[i].astype(np.int32)); me.polygons.foreach_set('use_smooth',[True]*len(t))
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.light='FLAT' if len(sys.argv)>99 else 'STUDIO'; sc.display.shading.color_type='MATERIAL'; sc.render.resolution_x=1500; sc.render.resolution_y=900; sc.view_settings.view_transform='Standard'
co=bpy.data.cameras.new('c'); cam=bpy.data.objects.new('c',co); bpy.context.collection.objects.link(cam); sc.camera=cam; co.type='ORTHO'; co.ortho_scale=float(sys.argv[-1]) if sys.argv[-1].replace('.','').isdigit() else 2.35; sc.render.image_settings.file_format='JPEG'
for n,d in (('r',(6,0,.1)),('q',(4,5,2.2))):
    cam.location=d; cam.rotation_euler=(Vector((0,0,.1))-Vector(d)).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=out+'_'+n+'.jpg'; bpy.ops.render.render(write_still=True)
