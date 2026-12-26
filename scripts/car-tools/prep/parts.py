import bpy,sys,os,numpy as np
from mathutils import Vector
src,name,out=sys.argv[sys.argv.index('--')+1:][:3]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.sollumz.import_assets(directory=os.path.abspath(src)+os.sep,files=[{'name':name+'.yft.xml'}]); bpy.context.view_layer.update(); S=bpy.context.scene; V=[];
ob=[]
for o in bpy.data.objects:
    if o.type=='EMPTY' or '.col' in o.name or o.type!='MESH' or 'wheel' in o.name or 'glass' in o.name: o.hide_render=True; continue
    ob.append(o); a={}
    for p in o.data.polygons: a[p.material_index]=a.get(p.material_index,0)+p.area
    V+=[(o,k) for k in a if a[k]>.1 and 'glass' not in o.data.materials[k].name]
g=bpy.data.materials.new('g'); g.diffuse_color=(.75,.75,.75,1); r=bpy.data.materials.new('r'); r.diffuse_color=(1,.02,.02,1)
nm=[(o.name,o.data.materials[k].name,k) for o,k in V]
for o in ob:
    for i in range(len(o.material_slots)): o.material_slots[i].material=g
S.render.engine='BLENDER_WORKBENCH'; S.display.shading.light='STUDIO'; S.display.shading.color_type='MATERIAL'; S.display.shading.show_xray=True; S.display.shading.xray_alpha=.55; S.render.resolution_x,S.render.resolution_y=560,330; S.render.image_settings.file_format='JPEG'
co=bpy.data.cameras.new('c'); cam=bpy.data.objects.new('c',co); bpy.context.collection.objects.link(cam); S.camera=cam; co.type='ORTHO'; co.ortho_scale=2.5; d=(4,2.4,1.5); cam.location=d; cam.rotation_euler=(Vector((0,-.05,.08))-Vector(d)).to_track_quat('-Z','Y').to_euler(); ims=[]
for n,(o,k) in enumerate(V):
    o.material_slots[k].material=r; S.render.filepath=out+'_%02d.jpg'%n; bpy.ops.render.render(write_still=True); o.material_slots[k].material=g; ims.append(S.render.filepath); print('N',n,nm[n][0],'|',nm[n][1])
C=5; R=-(-len(ims)//C); A=np.ones((R*330,C*560,4),np.float32)
for i,f in enumerate(ims):
    im=bpy.data.images.load(f); q=np.empty(560*330*4,np.float32); im.pixels.foreach_get(q); y=(R-1-i//C)*330; A[y:y+330,i%C*560:i%C*560+560]=q.reshape(330,560,4); os.remove(f)
im=bpy.data.images.new('s',C*560,R*330); im.pixels.foreach_set(A.ravel()); im.filepath_raw=out+'.jpg'; im.file_format='JPEG'; im.save()
