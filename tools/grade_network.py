"""Grade the integrated road network and terrain as a reproducible offline build."""
import json,struct,math,shutil
from pathlib import Path
import numpy as np
root=Path('world/meridian');backup=Path('OpenWorldProject/SourceData/pre_road_grading')
backup.mkdir(parents=True,exist_ok=True)
for p in (root/'chunks').glob('*.pmt'):
 if not (backup/p.name).exists():shutil.copy2(p,backup/p.name)
graph_path=backup/'traffic_graph.json'
if not graph_path.exists():shutil.copy2(root/'traffic_graph.json',graph_path)
g=json.loads(graph_path.read_text());points=np.array(g['nodes']);edges=g['edges'];a=np.array([e[0] for e in edges]);b=np.array([e[1] for e in edges]);length=np.linalg.norm(points[a][:,[0,2]]-points[b][:,[0,2]],axis=1)
limits=np.array([.08 if e[3]=='bridge' else .15 for e in edges])*length
h=points[:,1].copy();original=h.copy();fixed=(np.abs(h-21.11)<.15)&(points[:,0]>-800)&(points[:,0]<1550)&(np.abs(points[:,2])<1300)
for i,e in enumerate(edges):
 if e[3]=='taxiway':fixed[e[0]]=fixed[e[1]]=True
counts=np.bincount(np.r_[a,b],minlength=len(h));counts=np.maximum(counts,1)
for iteration in range(12000):
 difference=h[b]-h[a];violation=np.sign(difference)*np.maximum(np.abs(difference)-limits,0)
 if np.max(np.abs(violation))<.0005:break
 correction=np.zeros(len(h));np.add.at(correction,a,violation);np.add.at(correction,b,-violation);h+=correction/counts*.9;h[fixed]=original[fixed]
print('Projection iterations',iteration,'residual',float(np.max(np.abs(violation))),'max height adjustment',float(np.max(np.abs(h-original))))
assert np.max(np.abs(violation))<.02
points[:,1]=h
chunks={};terrain=np.zeros((1025,1025),dtype=np.float32)
for p in backup.glob('*.pmt'):
 blob=p.read_bytes();x,z=struct.unpack_from('<HH',blob,4);d=json.loads(blob[4368:]);chunks[x,z]=d;terrain[z*32:z*32+33,x*32:x*32+33]=np.frombuffer(blob[12:4368],dtype='<f4').reshape(33,33)
old_terrain=terrain.copy()
for d in chunks.values():d['roads']=[r for r in d['roads'] if r[7]=='runway']
for ei,e in enumerate(edges):
 p,q=points[e[0]],points[e[1]];width=float(e[2]);family=e[3];tile=(int((p[0]+q[0]+16000)/1000),int((p[2]+q[2]+16000)/1000));tile=tuple(min(31,max(0,v)) for v in tile)
 mid=(p+q)*.5;ix=int(np.clip((mid[0]+8000)/15.625,0,1024));iz=int(np.clip((mid[2]+8000)/15.625,0,1024));terrain_y=float(old_terrain[iz,ix])
 chunks[tile]['roads'].append([*map(float,p),*map(float,q),width,family,float(ei*24),float(p[1]),float(p[1]),float(q[1]),float(q[1]),terrain_y])
 if family=='bridge':continue
 radius=width*.5+31.25
 x0=max(0,int((min(p[0],q[0])-radius+8000)/15.625));x1=min(1024,math.ceil((max(p[0],q[0])+radius+8000)/15.625))
 z0=max(0,int((min(p[2],q[2])-radius+8000)/15.625));z1=min(1024,math.ceil((max(p[2],q[2])+radius+8000)/15.625))
 xx,zz=np.meshgrid(np.arange(x0,x1+1)*15.625-8000,np.arange(z0,z1+1)*15.625-8000);dx,dz=q[0]-p[0],q[2]-p[2];t=np.clip(((xx-p[0])*dx+(zz-p[2])*dz)/max(.01,dx*dx+dz*dz),0,1);distance=np.hypot(xx-p[0]-t*dx,zz-p[2]-t*dz)
 bed=p[1]+t*(q[1]-p[1])-.17
 weight=np.clip((radius-distance)/15.625,0,1)
 view=terrain[z0:z1+1,x0:x1+1];view[:]=np.minimum(view,view*(1-weight)+bed*weight)
# Preserve byte-identical boundary samples by writing all tiles from one common lattice.
def height(x,z):
 fx,fz=(x+8000)/15.625,(z+8000)/15.625;ix,iz=int(np.clip(fx,0,1023)),int(np.clip(fz,0,1023));u,v=fx-ix,fz-iz
 if u+v<=1:return float(terrain[iz,ix]+(terrain[iz,ix+1]-terrain[iz,ix])*u+(terrain[iz+1,ix]-terrain[iz,ix])*v)
 return float(terrain[iz+1,ix+1]+(terrain[iz+1,ix]-terrain[iz+1,ix+1])*(1-u)+(terrain[iz,ix+1]-terrain[iz+1,ix+1])*(1-v))
for (x,z),d in chunks.items():
 for row in d['buildings']:row[2]=height(row[1],row[3])
 for row in d['trees']:row[1]=height(row[0],row[2])
 payload=json.dumps(d,separators=(',',':')).encode();blob=struct.pack('<4sHHI',b'PMT1',x,z,len(payload))+terrain[z*32:z*32+33,x*32:x*32+33].astype('<f4').tobytes()+payload;(root/'chunks'/f'{x:02}_{z:02}.pmt').write_bytes(blob)
print('Graded',len(edges),'road segments and rewrote',len(chunks),'terrain tiles')
