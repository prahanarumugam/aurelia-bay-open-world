import bpy,math
from pathlib import Path
from mathutils import noise
root=Path.cwd();bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=1)
obj=bpy.context.object;obj.name='Weathered granite outcrop'
for v in obj.data.vertices:
 v.co*=1+noise.noise_vector(v.co*2.7).x*.23
 v.co.x*=1.4;v.co.y*=1.1;v.co.z*=.8
for f in obj.data.polygons:f.use_smooth=True
mat=bpy.data.materials.new('Granite mineral grain');mat.use_nodes=True;n=mat.node_tree.nodes;p=n.get('Principled BSDF');p.inputs['Roughness'].default_value=.91
tex=n.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(root/'world/meridian/assets/rock.png'));coord=n.new('ShaderNodeTexCoord');mat.node_tree.links.new(coord.outputs['Generated'],tex.inputs['Vector']);mat.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color']);obj.data.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=str(root/'world/meridian/assets/rock.glb'),export_format='GLB',use_selection=True)
