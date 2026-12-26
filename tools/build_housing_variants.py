import bpy,math
from pathlib import Path
root=Path.cwd();assets=root/'world/meridian/assets'
for index in range(1,4):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(assets/'house.glb'))
 for obj in list(bpy.context.scene.objects):
  if obj.type=='MESH' and (any('Terracotta' in m.name for m in obj.data.materials if m) or obj.name.startswith(('Rooftop HVAC','Condenser grille'))):bpy.data.objects.remove(obj,do_unlink=True)
 def material(name,col,metal=0):
  m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*col,1);p.inputs['Roughness'].default_value=.7;p.inputs['Metallic'].default_value=metal;return m
 roof=material('Slate and standing seam roof',[(.15,.17,.18),(.23,.12,.075),(.19,.22,.20)][index-1],.25)
 brick=material('Chimney brick',(.25,.12,.07));trim=material('Painted porch timber',(.63,.61,.52));solar=material('Photovoltaic glass',(.018,.035,.065),.65)
 def mesh(name,verts,faces,mat):
  m=bpy.data.meshes.new(name);m.from_pydata(verts,[],faces);m.materials.append(mat);o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);return o
 def box(name,p,s,mat):
  verts=[(p[0]+x*s[0]/2,p[1]+y*s[1]/2,p[2]+z*s[2]/2) for x,y,z in [(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),(1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)]]
  return mesh(name,verts,[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)],mat)
 # Different roof silhouettes, with normalized footprint retained.
 if index!=3:
  mesh('Gabled roof',[(-12.9,-11.4,10.05),(12.9,-11.4,10.05),(-12.9,11.4,10.05),(12.9,11.4,10.05),(-12.9,0,13.2),(12.9,0,13.2)],[(0,1,5,4),(4,5,3,2),(0,4,2),(1,3,5)],roof)
  box('Brick chimney',(8,2,11.7),(1.1,1.5,3),brick)
 else:
  box('Flat parapet roof',(0,0,10.2),(25.5,22.5,.3),roof)
  for x in [-7,-3,1,5]:box('Solar panel',(x,2,10.5),(3.1,5,.12),solar)
 box('Deep timber porch',(0,13,2.9),(9,4,.2),roof)
 for x in [-4,4]:box('Porch posts',(x,14.6,1.45),(.22,.22,2.9),trim)
 for mat in bpy.data.materials:
  if mat.use_nodes and ('Stucco' in mat.name or 'Concrete' in mat.name):
   bs=mat.node_tree.nodes.get('Principled BSDF')
   if bs:bs.inputs['Base Color'].default_value=(*[(.51,.42,.30),(.53,.57,.54),(.30,.34,.39)][index-1],1)
 bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=str(assets/f'house_{index}.glb'),export_format='GLB',use_selection=True)
 print('VARIANT',index)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'blender_source/housing_variants.blend'))
