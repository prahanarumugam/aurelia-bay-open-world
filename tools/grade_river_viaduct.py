import json,numpy as np,struct
from pathlib import Path
root=Path('world/meridian/chunks');chunks={p: (p.read_bytes(),json.loads(p.read_bytes()[4368:])) for p in root.glob('*.pmt')}
rows=[r for blob,d in chunks.values() for r in d['roads'] if r[7]=='bridge' and abs(r[2]-850)<.01 and 3390<=r[0]<=5300]
x=np.array([r[0] for r in rows]+[r[3] for r in rows]);y=np.array([r[1] for r in rows]+[r[4] for r in rows])
def deck(at):return float(np.max(y-.08*np.abs(x-at)))
changed=0
for path,(blob,d) in chunks.items():
 dirty=False
 for r in d['roads']:
  if r not in rows:continue
  for start,cols in [(0,(9,10)),(3,(11,12))]:
   height=deck(r[start]);delta=height-r[start+1];r[start+1]=height
   for c in cols:r[c]+=delta
  dirty=True;changed+=1
 if dirty:
  payload=json.dumps(d,separators=(',',':')).encode();path.write_bytes(struct.pack('<4sHHI',b'PMT1',*struct.unpack_from('<HH',blob,4),len(payload))+blob[12:4368]+payload)
print('Regraded river viaduct',changed,'segments to maximum 8 percent longitudinal grade')
