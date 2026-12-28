# blender -b source.blend --python forza-dump.py : every triangle of the model with its object's name, for forza-cabin.py
import bpy,numpy as np,json
rows=[];names=[]
for o in bpy.data.objects:
    if o.type!='MESH':continue
    me=o.data;me.calc_loop_triangles();n=len(me.loop_triangles)
    if not n:continue
    mw=np.array(o.matrix_world)
    v=np.empty(len(me.vertices)*3,'f');me.vertices.foreach_get('co',v);v=v.reshape(-1,3)@mw[:3,:3].T+mw[:3,3]
    t=np.empty(n*3,'i');me.loop_triangles.foreach_get('vertices',t);l=np.empty(n*3,'i');me.loop_triangles.foreach_get('loops',l)
    uvs=[]
    for u in me.uv_layers[:4] if len(me.uv_layers) else []:
        a=np.empty(len(me.loops)*2,'f');u.data.foreach_get('uv',a);uvs.append(a.reshape(-1,2)[l].reshape(-1,3,2))
    while len(uvs)<4:uvs.append(np.zeros((n,3,2),'f'))
    rows.append((v[t].reshape(-1,3,3),np.stack(uvs,1),np.full(n,len(names))));names.append((o.name,[c.name for c in o.users_collection],[m.name for m in me.materials if m]))
np.savez('test/int33/src.npz',p=np.concatenate([r[0] for r in rows]),uv=np.concatenate([r[1] for r in rows]),o=np.concatenate([r[2] for r in rows]))
json.dump(names,open('test/int33/names.json','w'))
