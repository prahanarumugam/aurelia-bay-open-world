import json,math,struct,numpy as np
from pathlib import Path
root=Path('world/meridian');g=json.loads((root/'traffic_graph.json').read_text());todo=set(range(len(g['nodes'])));groups=[]
while todo:
 q=[todo.pop()];group=[]
 while q:
  n=q.pop();group.append(n)
  for ei in g['adj'].get(str(n),[]):
   e=g['edges'][ei];v=e[1] if e[0]==n else e[0]
   if v in todo:todo.remove(v);q.append(v)
 groups.append(group)
groups.sort(key=len,reverse=True);pts=np.array(g['nodes']);main=groups[0];patch={}
for group in groups[1:]:
 a=pts[group,None,:];b=pts[None,main,:];horizontal=np.sqrt(((a[:,:,[0,2]]-b[:,:,[0,2]])**2).sum(2));dy=np.abs(a[:,:,1]-b[:,:,1]);cost=np.where((dy/np.maximum(horizontal,.1)<.09)&(horizontal>8),horizontal,np.inf);i,j=np.unravel_index(cost.argmin(),cost.shape)
 if not np.isfinite(cost[i,j]):raise RuntimeError('No safe connector')
 start,end=pts[group[i]],pts[main[j]];length=float(np.linalg.norm(end-start));count=math.ceil(length/15)
 for k in range(count):
  p=start+(end-start)*k/count;q=start+(end-start)*(k+1)/count
  tile=(int(((p[0]+q[0])/2+8000)//500),int(((p[2]+q[2])/2+8000)//500));row=[*p,*q,8,'bridge',k*length/count,p[1],p[1],q[1],q[1],min(p[1],q[1])-3]
  patch.setdefault(tile,[]).append(row)
 print('Connector',start.tolist(),end.tolist(),'length',round(length))
for (x,z),rows in patch.items():
 path=root/'chunks'/f'{x:02}_{z:02}.pmt';blob=path.read_bytes();d=json.loads(blob[4368:]);d['roads']+=rows;payload=json.dumps(d,separators=(',',':')).encode();path.write_bytes(struct.pack('<4sHHI',b'PMT1',x,z,len(payload))+blob[12:4368]+payload)
