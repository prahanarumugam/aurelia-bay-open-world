import bpy,math
from pathlib import Path
from mathutils import Vector
ROOT=Path.cwd();OUT=ROOT/'world/meridian/assets'
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def material(name,color,metal=0,rough=.7,texture=None):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;n=m.node_tree.nodes;bs=n.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
 if texture:
  image=n.new('ShaderNodeTexImage');image.image=bpy.data.images.load(str(OUT/texture));m.node_tree.links.new(image.outputs['Color'],bs.inputs['Base Color'])
 return m
concrete=material('Precast concrete',(.5,.51,.48),texture='commercial_concrete_albedo.png');steel=material('Brushed aluminum',(.36,.39,.4),.8,.32);dark=material('Dark steel',(.055,.065,.07),.7,.4);glass=material('Reflective blue glazing',(.025,.09,.13),.5,.18);yellow=material('Safety ochre',(.68,.39,.035),.4,.5);rubber=material('Dock rubber',(.025,.026,.026));white=material('Off white enamel',(.73,.72,.66),.2,.5);red=material('Oxide cargo paint',(.28,.075,.035),.4,.6);blue=material('Marine blue paint',(.035,.13,.22),.45,.55)
def mesh(name,verts,faces,mat):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.materials.append(mat);me.update();uv=me.uv_layers.new()
 for poly in me.polygons:
  normal=poly.normal;drop=max(range(3),key=lambda k:abs(normal[k]));axes=[k for k in range(3) if k!=drop]
  for loop in poly.loop_indices:
   v=me.vertices[me.loops[loop].vertex_index].co;uv.data[loop].uv=(v[axes[0]]*.15,v[axes[1]]*.15)
 ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);return ob
def box(name,pos,size,mat):
 v=[(pos[0]+x*size[0]/2,pos[1]+y*size[1]/2,pos[2]+z*size[2]/2) for x,y,z in [(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),(1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)]]
 return mesh(name,v,[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)],mat)
def beam(name,a,b,width,mat):
 a,b=Vector(a),Vector(b);obj=box(name,(a+b)*.5,(width,width,(b-a).length),mat);pivot=(a+b)*.5
 for v in obj.data.vertices:v.co-=pivot
 obj.location=pivot;obj.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return obj
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def export(name):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=True);print('EXPORTED',name)
# Airport passenger terminal and elevated boarding corridors.
box('Terminal podium',(0,0,2),(70,140,4),concrete)
box('Terminal hall',(0,0,9),(66,136,10),glass)
for x in [-33.4,33.4]:
 for y in range(-66,67,4):box('Facade mullion',(x,y,9),(.24,.24,10.3),steel)
 for z in [4,9,14]:box('Continuous facade transom',(x,0,z),(.3,138,.25),steel)
for y in [-68,68]:
 for x in range(-32,33,4):box('Entry mullion',(x,y,9),(.2,.25,10),steel)
box('Cantilevered roof',(0,0,15),(76,145,1.3),white)
box('Landside entrance canopy',(-42,0,5),(20,110,.6),steel)
for y in [-48,-24,0,24,48]:
 box('Canopy pier',(-48,y,2.5),(.5,.5,5),concrete)
 box('Boarding bridge',(45,y,6),(24,4.5,3.3),glass)
 box('Bridge roof',(45,y,7.8),(25,4.9,.25),steel)
 for x in [37,43,49,55]:box('Bridge frame',(x,y,6),(.15,4.7,3.5),steel)
for x in [-20,0,20]:
 for y in [-40,0,40]:
  box('Air handling plant',(x,y,16.5),(5,8,2),steel)
  for j in range(7):box('HVAC louvers',(x-2.3+j*.7,y-4.05,16.5),(.08,.1,1.7),dark)
export('airport_terminal');reset()
box('Tower foundation',(0,0,2),(16,16,4),concrete);box('Service shaft',(0,0,21),(7,7,38),concrete)
for z in range(6,39,4):box('Shaft observation slit',(-3.55,0,z),(.1,2,1.3),glass)
box('Control room platform',(0,0,41),(20,20,1.3),steel);box('Control glazing',(0,0,44),(17,17,5),glass)
for x in [-8.6,8.6]:
 for y in [-8.6,0,8.6]:box('Cab mullion',(x,y,44),(.25,.25,5),steel)
box('Cab sunshade',(0,0,47),(23,23,.7),white);box('Radar mast',(0,0,50),(.25,.25,5),steel);box('Radar array',(0,0,52),(5,.6,1),white)
export('airport_tower');reset()
box('Hangar slab',(0,0,.25),(90,60,.5),concrete)
for x in [-44,44]:box('Hangar sidewall',(x,0,7),(1.5,60,14),white)
box('Hangar rearwall',(0,29,7),(90,1.5,14),white)
for x in range(-42,43,6):box('Folding door',(x,-29.8,6),(5.8,.5,12),steel);box('Door glazing',(x,-30.1,9),(5,.1,1.6),glass)
for y in range(-30,31,5):
 for i in range(18):
  t0,t1=i*math.pi/18,(i+1)*math.pi/18
  a=(44*math.cos(t0),y,13+7*math.sin(t0));b=(44*math.cos(t1),y,13+7*math.sin(t1));beam('Arched roof rib',a,b,.25,steel)
for i in range(36):
 t0,t1=i*math.pi/36,(i+1)*math.pi/36
 mesh('Metal roof panel',[(44*math.cos(t),y,13+7*math.sin(t)) for t,y in [(t0,-30),(t1,-30),(t1,30),(t0,30)]],[(0,1,2,3)],white)
export('airport_hangar');reset()
box('Cargo container shell',(0,0,1.3),(12.2,2.44,2.6),blue)
for side in [-1,1]:
 for i in range(41):box('Corrugated side rib',(-6+i*.3,side*1.24,1.3),(.075,.09,2.55),blue)
for y in [-.6,.6]:
 box('Cargo doors',(6.13,y,1.3),(.12,1.18,2.5),blue)
 box('Door locking rod',(6.22,y,1.3),(.07,.06,2.2),steel)
 for z in [.4,2.2]:box('Door hinge',(6.24,y,z),(.08,.45,.07),steel)
for x in [-6,6]:
 for y in [-1.15,1.15]:box('Corner casting',(x,y,.13),(.2,.2,.26),steel);box('Corner casting',(x,y,2.47),(.2,.2,.26),steel)
export('cargo_container')
for obj in bpy.context.scene.objects:
 if obj.type=='MESH':
  for slot in obj.material_slots:
   if slot.material==blue:slot.material=red
export('cargo_container_red');reset()
for x in [-10,10]:
 for y in [-14,14]:
  box('Crane leg',(x,y,18),(.7,.7,36),yellow)
  for z in range(2,35,6):beam('Tower diagonal',(x,y,z),(x,-y,z+6),.28,yellow)
beam('Portal crossbeam',(-10,0,36),(10,0,36),1.2,yellow)
for x in [-10,10]:
 beam('Lattice boom lower',(x,-22,36),(x,40,36),.65,yellow)
 beam('Lattice boom upper',(x,-22,40),(x,40,40),.5,yellow)
 for y in range(-22,36,6):beam('Boom diagonal',(x,y,36),(x,y+6,40),.22,yellow)
beam('Crane mast',(0,-8,36),(0,-8,55),1,yellow)
for y in [-22,40]:beam('Stay cable',(0,-8,55),(0,y,40),.12,dark)
for x in [-2,2]:beam('Hoist cable',(x,26,36),(x,26,8),.08,dark)
box('Cargo spreader',(0,26,8),(12,2.5,.6),yellow);box('Operator cab',(10,-3,34),(3,4,3),glass)
export('harbor_crane');reset()
box('Quay deck',(0,0,1.6),(180,90,3.2),concrete)
for x in range(-85,86,10):
 for y in [-44,44]:box('Rubber fender',(x,y,1), (2,.8,2),rubber)
for x in range(-80,81,16):
 box('Mooring bollard',(x,-42,3.6),(.45,.45,.8),dark)
 for y in [-35,35]:box('Pier pile',(x,y,-4),(2,2,11),concrete)
export('harbor_quay')
reset()
# Original twin-engine regional jet, static airport dressing.
rings=[(-15,.08),(-14,.5),(-12,1.25),(-9,1.65),(6,1.65),(10,1.25),(13,.55),(14,.12)]
verts=[]
for y,radius in rings:
 for i in range(24):
  angle=i*math.tau/24;verts.append((math.cos(angle)*radius,y,3.5+math.sin(angle)*radius))
faces=[]
for j in range(len(rings)-1):
 for i in range(24):faces.append((j*24+i,j*24+(i+1)%24,(j+1)*24+(i+1)%24,(j+1)*24+i))
plane=mesh('Streamlined fuselage',verts,faces,white)
for poly in plane.data.polygons:poly.use_smooth=True
for sign in [-1,1]:
 mesh('Swept wing',[(sign*1.3,-2,3),(sign*15,4,3.5),(sign*15,5.8,3.5),(sign*1.3,4.5,3)],[(0,1,2,3)],white)
 mesh('Wing underside',[(sign*1.3,-2,2.8),(sign*15,4,3.3),(sign*15,5.8,3.3),(sign*1.3,4.5,2.8)],[(3,2,1,0)],steel)
 mesh('Horizontal tail',[(sign*1,10,4),(sign*5.5,13,4.4),(sign*5.5,14.2,4.4),(sign*1,13.8,4)],[(0,1,2,3)],blue)
 for y in range(-8,9,2):box('Passenger oval window',(sign*1.64,y,4),(.045,.65,.45),glass)
 for y in [-1,1]:
  # Four-sided intake surrounds frame a dark recessed fan.
  box('Engine nacelle',(sign*5,y+1,2.3),(1.6,4,1.5),white)
  box('Recessed engine intake',(sign*5,y-1.05,2.3),(1.25,.08,1.2),dark)
  break
 beam('Main undercarriage',(sign*1.2,2,2.5),(sign*1.2,2,.5),.14,steel)
 box('Main tire',(sign*1.2,2,.45),(.35,.85,.85),rubber)
mesh('Vertical tail',[(0,7,4.7),(0,11.4,9),(0,14,9),(0,14,4.2)],[(0,1,2,3)],blue)
box('Cockpit glazing',(0,-12,4.1),(2,.15,.7),glass)
beam('Nose gear',(0,-9,2.5),(0,-9,.45),.12,steel);box('Nose tire',(0,-9,.4),(.3,.7,.7),rubber)
export('airport_jet')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'blender_source/airport_harbor_kit.blend'))
