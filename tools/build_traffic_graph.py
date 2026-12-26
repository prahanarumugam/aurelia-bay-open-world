import json,struct,collections,math
from pathlib import Path
root=Path('world/meridian');roads=[];seen=set()
for p in (root/'chunks').glob('*.pmt'):
 b=p.read_bytes();d=json.loads(b[4368:])
 for r in d['roads']:
  if r[7]=='runway':continue
  k=tuple(round(float(r[i]),2) for i in (0,1,2,3,4,5))
  if k in seen:continue
  seen.add(k);roads.append(r)
nodes=[];lookup={};edges=[];adj=collections.defaultdict(list)
def node(p):
 k=(round(p[0],1),round(p[2],1))
 for index in lookup.get(k,[]):
  if abs(nodes[index][1]-p[1])<.25:return index
 index=len(nodes);nodes.append(list(p));lookup.setdefault(k,[]).append(index);return index
# Split intersecting road segments, retaining grade separation.
bins=collections.defaultdict(list)
for i,r in enumerate(roads):
 for x in range(math.floor(min(r[0],r[3])/40),math.floor(max(r[0],r[3])/40)+1):
  for z in range(math.floor(min(r[2],r[5])/40),math.floor(max(r[2],r[5])/40)+1):bins[x,z].append(i)
splits=[{0.,1.} for r in roads];checked=set()
for ids in bins.values():
 for i in ids:
  for j in ids:
   if j<=i or (i,j) in checked:continue
   checked.add((i,j));a=roads[i];b=roads[j];ux,uz=a[3]-a[0],a[5]-a[2];vx,vz=b[3]-b[0],b[5]-b[2];det=ux*vz-uz*vx
   if abs(det)<1e-7:continue
   dx,dz=b[0]-a[0],b[2]-a[2];t=(dx*vz-dz*vx)/det;u=(dx*uz-dz*ux)/det
   if -.00001<=t<=1.00001 and -.00001<=u<=1.00001 and abs(a[1]+t*(a[4]-a[1])-b[1]-u*(b[4]-b[1]))<1.5:
    splits[i].add(max(0,min(1,t)));splits[j].add(max(0,min(1,u)))
for r,ts in zip(roads,splits):
 ts=sorted(ts)
 for t,u in zip(ts,ts[1:]):
  p=[r[k]+t*(r[k+3]-r[k]) for k in range(3)];q=[r[k]+u*(r[k+3]-r[k]) for k in range(3)]
  if math.dist(p,q)<.3:continue
  a,b=node(p),node(q);idx=len(edges);edges.append([a,b,r[6],r[7]]);adj[str(a)].append(idx);adj[str(b)].append(idx)
out={'nodes':nodes,'edges':edges,'adj':dict(adj)}
(root/'traffic_graph.json').write_text(json.dumps(out,separators=(',',':')))
print('Connected graph',len(nodes),'nodes',len(edges),'edges',sum(len(v)>2 for v in adj.values()),'junctions')
