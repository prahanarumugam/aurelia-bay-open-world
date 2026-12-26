import json,struct,math,collections
from pathlib import Path
root=Path('world/meridian');tiles={};types=collections.Counter();errors=[]
for p in (root/'chunks').glob('*.pmt'):
 b=p.read_bytes();magic,x,z,size=struct.unpack_from('<4sHHI',b);assert magic==b'PMT1' and len(b)==4368+size
 h=struct.unpack_from('<1089f',b,12);assert all(math.isfinite(v) for v in h);tiles[x,z]=h
 d=json.loads(b[4368:]);types.update(r[0] for r in d['buildings'])
seams=0
for (x,z),h in tiles.items():
 for dx,dz in [(1,0),(0,1)]:
  if (x+dx,z+dz) not in tiles:continue
  other=tiles[x+dx,z+dz]
  assert all(h[i*33+32]==other[i*33] for i in range(33)) if dx else h[-33:]==other[:33]
  seams+=1
g=json.loads((root/'traffic_graph.json').read_text());seen={0};q=[0]
while q:
 n=q.pop()
 for ei in g['adj'][str(n)]:
  a,b,*_=g['edges'][ei];v=b if a==n else a
  if v not in seen:seen.add(v);q.append(v)
assert len(seen)==len(g['nodes'])
report={'chunks':len(tiles),'matching_seams':seams,'buildings':dict(types),'reachable_nodes':len(seen),'edges':len(g['edges'])}
Path('OpenWorldProject/Documentation/full_map_audit.json').write_text(json.dumps(report,indent=2));print(json.dumps(report))
