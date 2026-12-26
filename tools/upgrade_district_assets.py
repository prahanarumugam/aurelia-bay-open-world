import bpy,math
from pathlib import Path
from mathutils import Vector
root=Path.cwd();dest=root/'world/meridian/assets';backup=root/'blender_source/district_originals';backup.mkdir(parents=True,exist_ok=True)
import shutil
for name in ['house','residential','warehouse','commercial']:
 src=backup/(name+'.glb')
 if not src.exists():shutil.copy2(dest/(name+'.glb'),src)
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(src))
 def mat(n,col,metal=0,rough=.6):
  m=bpy.data.materials.new(n);m.diffuse_color=(*col,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*col,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough;return m
 stone=mat('Precast stone',(.31,.30,.27));frame=mat('Anodized window frames',(.07,.08,.09),.7,.3);glass=mat('Smoked glazing',(.025,.065,.085),.45,.17);steel=mat('Galvanized rooftop equipment',(.32,.35,.36),.75,.4);wood=mat('Timber doors',(.16,.075,.028))
 def box(n,pos,size,m):
  verts=[(pos[0]+x*size[0]/2,pos[1]+y*size[1]/2,pos[2]+z*size[2]/2) for x,y,z in [(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),(1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)]]
  mesh=bpy.data.meshes.new(n);mesh.from_pydata(verts,[],[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)]);mesh.materials.append(m);o=bpy.data.objects.new(n,mesh);bpy.context.collection.objects.link(o)

 sizes={'house':(25,10,22),'residential':(35,29,32),'warehouse':(42,11,34),'commercial':(35,24,33)}
 w,h,d=sizes[name]
 for side in [-1,1]:
  y=side*(d/2+.08)
  for level in range(1,max(2,int(h/3.5))):
   z=level*3.5
   for x in range(-int(w/2)+3,int(w/2)-2,4):
    box('Deep window surround',(x,y,z),(2.25,.22,2.25),stone)
    box('Recessed glazing',(x,y+side*.14,z),(1.95,.08,1.95),glass)
    box('Window mullion',(x,y+side*.2,z),(.075,.06,2),frame)
    box('Projecting sill',(x,y+side*.2,z-1.04),(2.4,.48,.12),stone)
    if name=='residential' and level%2==0:
     box('Balcony slab',(x,y+side*.7,z-1.1),(2.8,1.5,.16),stone)
     box('Balcony handrail',(x,y+side*1.4,z-.15),(2.8,.06,.065),steel)
     for dx in [-1.3,0,1.3]:box('Balcony baluster',(x+dx,y+side*1.4,z-.65),(.055,.055,1),steel)
  box('Entrance door',(0,y+side*.16,1.2),(1.5,.12,2.4),wood)
  box('Entry canopy',(0,y+side*.65,2.65),(3,1.4,.15),steel)
 for x in [-w*.25,w*.25]:
  box('Rooftop HVAC',(x,0,h+.6),(2.2,2.8,1.2),steel)
  for i in range(5):box('Condenser grille',(x-.8+i*.4,-1.43,h+.6),(.07,.04,.9),frame)
 bpy.ops.object.select_all(action='SELECT')
 bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')),export_format='GLB',use_selection=True)
 print('UPGRADED',name)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender_source/outer_district_detail.blend'))
