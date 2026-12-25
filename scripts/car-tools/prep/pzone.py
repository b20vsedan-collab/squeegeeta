import xml.etree.ElementTree as E,re,collections,sys
car,base=sys.argv[1],sys.argv[2]; U='UNK_MEMBER_0x'; D={}
C=E.parse('work/vinfo/common_vehicle.xml').getroot(); R=E.parse('work/vinfo/%s_vehicleinfo.xml'%car).getroot(); s=lambda i:re.sub(r'\s+',' ',E.tostring(i,'unicode')).replace(U,'').replace(' value=','=').replace('UNK_TYPE_0x','')
for r in (C,R):
    for i in r.iter('Item'):
        n=i.find('name')
        if i.get('type') and n is not None: D.setdefault(n.text,[]).append(i)
b=[i for i in D[base] if i.get('type')[-8:]=='0CAEF606'][0]
for e in b.find(U+'61E1E572'):
    for i in D.get(e.text,[]): print(s(i)[:int(sys.argv[3]) if len(sys.argv)>3 else 420])
    if e.text not in D: print(e.text,'NOT FOUND')
