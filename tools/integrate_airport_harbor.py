import json,struct,math,shutil
from pathlib import Path
import numpy as np
root=Path('world/meridian/chunks');backup=Path('OpenWorldProject/SourceData/pre_airport_harbor');backup.mkdir(parents=True,exist_ok=True);data={};blobs={}
for p in root.glob('*.pmt'):
 if not (backup/p.name).exists():shutil.copy2(p,backup/p.name)
 b=(backup/p.name).read_bytes();x,z=struct.unpack_from('<HH',b,4);data[x,z]=json.loads(b[4368:]);blobs[x,z]=b
keys={'airport_terminal','airport_tower','airport_hangar','airport_jet','cargo_container','cargo_container_red','harbor_quay','harbor_crane'}
for d in data.values():
 d['buildings']=[r for r in d['buildings'] if r[0] not in keys and not (2200<r[1]<2600 and 2050<r[3]<3450)]
 # Coastal road decks must stay above the sea surface.
 for r in d['roads']:
  changed=False
  for end,cols in [(0,[9,10]),(3,[11,12])]:
   delta=max(0,4.0-r[end+1]);r[end+1]+=delta
   for c in cols:r[c]+=delta
   changed |= delta>0
  if changed:r[7]='bridge'
def tile(x,z):return (min(31,max(0,int((x+8000)//500))),min(31,max(0,int((z+8000)//500))))
def height(x,z):
 tx,tz=tile(x,z);h=np.frombuffer(blobs[tx,tz][12:4368],dtype='<f4').reshape(33,33);fx,fz=(x+8000-tx*500)/15.625,(z+8000-tz*500)/15.625;ix,iz=min(31,int(fx)),min(31,int(fz));u,v=fx-ix,fz-iz
 return float((h[iz,ix]*(1-u)+h[iz,ix+1]*u)*(1-v)+(h[iz+1,ix]*(1-u)+h[iz+1,ix+1]*u)*v)
def put(name,x,y,z,yaw=0):data[tile(x,z)]['buildings'].append([name,x,y,z,1,1,1,yaw])
def road(points,width,kind,datum):
 length=0
 for a,b in zip(points,points[1:]):
  dist=math.hypot(b[0]-a[0],b[1]-a[1]);n=math.ceil(dist/20)
  for i in range(n):
   x,z=a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n
   xx,zz=a[0]+(b[0]-a[0])*(i+1)/n,a[1]+(b[1]-a[1])*(i+1)/n
   h,hh=datum(x,z),datum(xx,zz);r=[x,h,z,xx,hh,zz,width,kind,length,h,h,hh,hh,height((x+xx)/2,(z+zz)/2)];data[tile((x+xx)/2,(z+zz)/2)]['roads'].append(r);length+=dist/n
put('airport_terminal',2480,28,2680)
put('airport_tower',2540,28,2900)
for z in [2200,3070,3240]:put('airport_hangar',2470,28,z,math.pi/2)
for z in [2550,2660,2770]:put('airport_jet',2580,28,z,math.pi/2)
road([(2480,2050),(2370,2050),(2370,3350)],12,'collector',lambda x,z:28.11)
road([(2370,2500),(2420,2500),(2420,2860),(2370,2860)],12,'collector',lambda x,z:28.11)
road([(-990,-1080),(-1280,-1080),(-1280,-1330)],11,'bridge',lambda x,z:4.0)
for z in [-1130,-1260]:
 put('harbor_quay',-1300,.8,z)
 put('harbor_crane',-1330,4,z,math.pi/2)
 for ix in range(4):
  for iz in range(4):
   for level in range(1+(ix+iz)%3):
    put('cargo_container' if (ix+iz)%2 else 'cargo_container_red',-1260+ix*4,4+level*2.6,z-28+iz*14,math.pi/2)
# Additional cargo depot on existing industrial land.
for ix in range(4):
 for iz in range(3):put('cargo_container',-820+ix*4,21.1,-1160+iz*14,math.pi/2)
for (x,z),d in data.items():
 payload=json.dumps(d,separators=(',',':')).encode();(root/f'{x:02}_{z:02}.pmt').write_bytes(struct.pack('<4sHHI',b'PMT1',x,z,len(payload))+blobs[x,z][12:4368]+payload)
print('Integrated airport, coastal road decks, two container quays, and connected access roads')
