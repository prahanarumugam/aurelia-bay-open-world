import json,struct,math,random
from pathlib import Path
import numpy as np
root=Path('world/meridian/chunks');items={}
for p in root.glob('*.pmt'):
 b=p.read_bytes();x,z=struct.unpack_from('<HH',b,4);items[x,z]=(p,b,json.loads(b[4368:]))
counts=[0,0,0]
for (x,z),(path,blob,data) in items.items():
 x0,z0=x*500-8000,z*500-8000;cx,cz=x0+250,z0+250
 if -1000<cx<1700 and abs(cz)<1500:continue
 if 2200<cx<3250 and 1200<cz<4200:continue
 # Replace the added ecology deterministically when rerun.
 trees=data['trees'][:26];rocks=[];shrubs=[];rng=random.Random(x*3749+z*127+9821)
 rows=[r for j in range(z-1,z+2) for i in range(x-1,x+2) if (i,j) in items for r in items[i,j][2]['roads']]
 roads=np.array([r[:7] for r in rows]) if rows else np.empty((0,7))
 h=np.frombuffer(blob[12:4368],dtype='<f4').reshape(33,33)
 for i in range(150):
  px,pz=rng.uniform(8,492),rng.uniform(8,492);ix,iz=int(px/15.625),int(pz/15.625);u,v=px/15.625-ix,pz/15.625-iz
  y=float(h[iz,ix]*(1-u)*(1-v)+h[iz,ix+1]*u*(1-v)+h[iz+1,ix]*(1-u)*v+h[iz+1,ix+1]*u*v)
  if y<18:continue
  gx,gz=x0+px,z0+pz
  if len(roads):
   dx,dz=roads[:,3]-roads[:,0],roads[:,5]-roads[:,2];t=np.clip(((gx-roads[:,0])*dx+(gz-roads[:,2])*dz)/np.maximum(.01,dx*dx+dz*dz),0,1);distance=np.hypot(gx-roads[:,0]-t*dx,gz-roads[:,2]-t*dz)
   if np.any(distance<roads[:,6]*.5+7):continue
  if any((gx-b[1])**2+(gz-b[3])**2<45**2 for b in data['buildings']):continue
  slope=max(abs(float(h[iz,ix+1]-h[iz,ix])),abs(float(h[iz+1,ix]-h[iz,ix])))/15.625
  if i<65 and slope<.7:
   cluster=.5+.5*math.sin(gx*.004+math.sin(gz*.006))*math.cos(gz*.005)
   if cluster>.25:trees.append([gx,y,gz,rng.uniform(.9,1.9),rng.random()*math.tau]);counts[0]+=1
  elif i<95:
   rocks.append([gx,y-.2,gz,rng.uniform(.65,2.4),rng.random()*math.tau]);counts[1]+=1
  else:
   shrubs.append([gx,y,gz,rng.uniform(.12,.29),rng.random()*math.tau]);counts[2]+=1
 data['trees']=trees;data['rocks']=rocks;data['shrubs']=shrubs
 payload=json.dumps(data,separators=(',',':')).encode();path.write_bytes(struct.pack('<4sHHI',b'PMT1',x,z,len(payload))+blob[12:4368]+payload)
print('Landscape additions trees, rocks, shrubs',counts)
