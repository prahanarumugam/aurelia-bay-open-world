"""Kestrel Reach v2: original island, textured. Blender Z-up, metres, +Y north.
Exports the land, lake, street props and a JSON file the Godot game reads."""
import bpy, numpy as np, math, random, json
from mathutils import Vector
ROOT = r"C:\Users\Prahan\Documents\MyOffice\gta"
OUT = ROOT + r"\assets\original_island"
rng = np.random.default_rng(12); random.seed(12)
assert not bpy.data.is_dirty or "kestrel" in bpy.data.filepath, "open file has unsaved work"
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
    for d in list(coll):
        if d.users == 0: coll.remove(d)

# ================= textures (generated here, nothing downloaded) =================
def noise(n, cells, seed):
    r = np.random.default_rng(seed).random((cells, cells))
    f = np.arange(n) * cells / n; i = f.astype(int); t = f - i; t = t*t*(3-2*t)
    a = r[np.ix_(i, i)]; b = r[np.ix_(i, (i+1) % cells)]; c = r[np.ix_((i+1) % cells, i)]; d = r[np.ix_((i+1) % cells, (i+1) % cells)]
    return (a*(1-t)+b*t)*(1-t[:,None]) + (c*(1-t)+d*t)*t[:,None]
def grain(n, seed, amount):
    v = noise(n, 8, seed)*0.5 + noise(n, 32, seed+1)*0.3 + noise(n, n//2, seed+2)*0.2
    return 1 + (v-0.5)*2*amount
def rgb(n, c): return np.ones((n, n, 3)) * (np.array(c)/255.0)
def image(name, arr, data=False):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    if data: img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.dstack([np.clip(arr,0,1), np.ones((h,w))]).astype(np.float32).ravel())
    img.pack(); return img
def normal_from(height, strength):
    gx = (np.roll(height,-1,1) - np.roll(height,1,1))*strength
    gy = (np.roll(height,-1,0) - np.roll(height,1,0))*strength
    n = np.dstack([-gx, -gy, np.ones_like(height)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n*0.5 + 0.5
def material(name, colour_img, rough=0.9, metal=0.0, orm=None, normal=None, vcol=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    tex = None
    if colour_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = colour_img
    if vcol:
        att = nt.nodes.new("ShaderNodeVertexColor"); att.layer_name = "Col"
        if tex:
            mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(tex.outputs["Color"], mix.inputs["A"]); nt.links.new(att.outputs["Color"], mix.inputs["B"])
            nt.links.new(mix.outputs["Result"], b.inputs["Base Color"])
        else:
            nt.links.new(att.outputs["Color"], b.inputs["Base Color"])
    elif tex:
        nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    if orm is not None:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = orm
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(t.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], b.inputs["Roughness"]); nt.links.new(sep.outputs["Blue"], b.inputs["Metallic"])
    if normal is not None:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = normal
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.8
        nt.links.new(t.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m

N_ = 256
MAT = {}
def surface(name, base, amount, rough, seed, bump=0.0, joints=0, vcol=False):
    v = grain(N_, seed, amount)
    col = rgb(N_, base) * v[...,None]
    height = v.copy()
    if joints:
        step = N_//joints
        for k in range(0, N_, step):
            col[k:k+2,:] *= 0.72; col[:,k:k+2] *= 0.72; height[k:k+2,:] -= 0.4; height[:,k:k+2] -= 0.4
    MAT[name] = material(name, image(name, col), rough, normal=image(name+"_n", normal_from(height, bump), True) if bump else None, vcol=vcol)
surface("terrain", (235,235,235), 0.16, 0.95, 3, bump=1.5, vcol=True)
surface("asphalt", (62,63,68), 0.16, 0.82, 5, bump=2.0)
surface("sidewalk", (146,142,134), 0.09, 0.9, 7, bump=1.5, joints=4)
surface("roof", (120,116,110), 0.14, 0.92, 9)
surface("tile", (168,82,56), 0.12, 0.7, 11, bump=2.0, joints=8)
surface("white", (232,232,226), 0.06, 0.7, 13)
surface("yellow", (232,180,36), 0.08, 0.7, 15)
surface("concrete", (188,184,176), 0.10, 0.88, 17)
surface("wood", (122,92,64), 0.22, 0.85, 19)
MAT["paint"] = material("paint", None, 0.55, vcol=True)

def facade(name, wall, glass, frame, win, rough_wall=0.85, balcony=False, seed=1):
    """One bay wide, one storey tall. win = (left, right, bottom, top) in 0..1."""
    col = rgb(N_, wall) * grain(N_, seed, 0.08)[...,None]
    orm = np.zeros((N_,N_,3)); orm[...,0] = 1; orm[...,1] = rough_wall
    height = np.ones((N_,N_))*0.6
    l, r, b, t = [int(v*N_) for v in win]
    col[b-8:t+8, l-8:r+8] = np.array(frame)/255; height[b-8:t+8, l-8:r+8] = 0.8
    sky = np.linspace(0.75, 1.25, t-b)[:,None,None]
    col[b:t, l:r] = np.array(glass)/255 * sky * (1 + (noise(N_, 4, seed+5)[b:t, l:r, None]-0.5)*0.35)
    orm[b:t, l:r, 1] = 0.08; orm[b:t, l:r, 2] = 0.65; height[b:t, l:r] = 0.2
    for x in (l + (r-l)//2,): col[b:t, x-3:x+3] = np.array(frame)/255
    col[0:6] *= 0.7; col[-6:] *= 1.12
    if balcony:
        col[0:int(0.34*N_), l-20:r+20] = np.array(frame)/255 * 0.95
        for x in range(l-14, r+14, 16): col[12:int(0.30*N_), x:x+7] = np.array(glass)/255*0.8
        col[int(0.34*N_):int(0.37*N_), l-24:r+24] = 0.92
    MAT[name] = material(name, image(name, col), orm=image(name+"_orm", orm, True), normal=image(name+"_n", normal_from(height, 3.0), True))
facade("glass_blue", (120,140,160), (86,132,178), (60,72,86), (0.04,0.96,0.10,0.96), 0.4, seed=21)
facade("glass_teal", (150,160,158), (70,140,138), (210,214,212), (0.03,0.97,0.22,0.95), 0.5, seed=23)
facade("glass_bronze", (112,92,74), (150,118,84), (64,52,44), (0.08,0.92,0.08,0.94), 0.4, seed=25)
facade("stucco_white", (232,226,212), (66,96,124), (244,242,236), (0.22,0.78,0.34,0.84), balcony=True, seed=27)
facade("stucco_peach", (226,166,128), (58,88,116), (242,232,214), (0.26,0.74,0.30,0.80), seed=29)
facade("stucco_mint", (170,204,186), (60,90,118), (240,240,232), (0.24,0.76,0.30,0.82), balcony=True, seed=31)
facade("brick", (158,82,62), (54,80,104), (226,218,200), (0.28,0.72,0.28,0.82), seed=33)
facade("concrete_off", (184,180,170), (70,104,134), (92,96,102), (0.08,0.92,0.34,0.86), seed=35)
facade("house", (236,214,170), (70,100,130), (250,248,240), (0.30,0.70,0.30,0.72), seed=37)
# ground floor shopfronts: big glazing, door, coloured awning band
def shop(name, awning, seed):
    col = rgb(N_, (206,198,184)) * grain(N_, seed, 0.08)[...,None]; orm = np.zeros((N_,N_,3)); orm[...,1] = 0.85
    col[10:180, 14:242] = np.array((34,44,52))/255; orm[10:180,14:242,1] = 0.08; orm[10:180,14:242,2] = 0.6
    col[18:172, 22:150] = np.linspace(0.20,0.52,154)[:,None,None] * np.array((0.8,0.95,1.1))
    for x in (84, 150, 196): col[10:180, x:x+6] = 0.75
    col[182:222] = np.array(awning)/255
    for x in range(0, N_, 32): col[182:222, x:x+16] *= 1.25
    col[0:10] *= 0.5
    MAT[name] = material(name, image(name, col), orm=image(name+"_orm", orm, True))
shop("shop_red", (168,44,40), 41); shop("shop_teal", (30,120,118), 43); shop("shop_navy", (36,58,112), 45)

# ================= geometry batching =================
class Batch:
    def __init__(s): s.v, s.f, s.uv, s.c = [], [], [], []
    def quad(s, pts, uvs, col=(1,1,1)):
        b = len(s.v); s.v.extend(pts); s.f.append(tuple(range(b, b+len(pts)))); s.uv.extend(uvs); s.c.extend([col]*len(pts))
BATCH = {}
def batch(mat, x, y, solid=True, cell=500.0):
    key = (mat, int(math.floor(x/cell)), int(math.floor(y/cell)), solid)
    if key not in BATCH: BATCH[key] = Batch()
    return BATCH[key]
def lin(r,g,b): return ((r/255)**2.2, (g/255)**2.2, (b/255)**2.2)
def flat(mat, x0,y0,x1,y1, z, solid=True, scale=8.0, col=(1,1,1)):
    batch(mat,(x0+x1)/2,(y0+y1)/2,solid).quad([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],
        [(x0/scale,y0/scale),(x1/scale,y0/scale),(x1/scale,y1/scale),(x0/scale,y1/scale)], col)
def prism(mat, ring, z0, z1, bay=3.2, floor=3.4, solid=True, col=(1,1,1), cap=None):
    """Vertical walls round a counter-clockwise footprint, UVs counted in bays and storeys."""
    cx = sum(p[0] for p in ring)/len(ring); cy = sum(p[1] for p in ring)/len(ring)
    bt = batch(mat, cx, cy, solid)
    for (ax,ay),(bx,by) in zip(ring, ring[1:]+ring[:1]):
        w = math.hypot(bx-ax, by-ay); u = max(1, round(w/bay)); v = (z1-z0)/floor
        bt.quad([(ax,ay,z0),(bx,by,z0),(bx,by,z1),(ax,ay,z1)], [(0,0),(u,0),(u,v),(0,v)], col)
    if cap:
        batch(cap, cx, cy, solid).quad([(x,y,z1) for x,y in ring], [(x/6,y/6) for x,y in ring], col if cap == "paint" else (1,1,1))
def rect(cx,cy,w,d): return [(cx-w/2,cy-d/2),(cx+w/2,cy-d/2),(cx+w/2,cy+d/2),(cx-w/2,cy+d/2)]
def chamfer(cx,cy,w,d,c):
    x0,x1,y0,y1 = cx-w/2,cx+w/2,cy-d/2,cy+d/2
    return [(x0+c,y0),(x1-c,y0),(x1,y0+c),(x1,y1-c),(x1-c,y1),(x0+c,y1),(x0,y1-c),(x0,y0+c)]
def box(mat, cx,cy,z0,w,d,h, col=(1,1,1), solid=True, cap=True):
    prism(mat, rect(cx,cy,w,d), z0, z0+h, bay=4.0, floor=4.0, solid=solid, col=col, cap=(mat if cap else None))

# ================= island =================
N, HALF = 481, 3000.0
STEP = 2*HALF/(N-1)
ax = np.linspace(-HALF, HALF, N); X, Y = np.meshgrid(ax, ax)
def vnoise(x, y, scale, seed):
    r = np.random.default_rng(seed).random((256,256)); fx, fy = x/scale, y/scale
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int); tx, ty = fx-ix, fy-iy
    tx, ty = tx*tx*(3-2*tx), ty*ty*(3-2*ty)
    a,b = r[iy%256,ix%256], r[iy%256,(ix+1)%256]; c,d = r[(iy+1)%256,ix%256], r[(iy+1)%256,(ix+1)%256]
    return (a*(1-tx)+b*tx)*(1-ty) + (c*(1-tx)+d*tx)*ty
def fbm(x,y,scale,seed,octaves=4):
    out, amp, tot = 0, 1.0, 0.0
    for k in range(octaves): out = out + amp*(vnoise(x,y,scale/2**k,seed+k)*2-1); tot += amp; amp *= 0.5
    return out/tot
def smooth(a,b,v):
    t = np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)
COAST = [(-2100,-2050),(-1200,-2250),(-300,-2200),(600,-2280),(1500,-2150),(2100,-1900),(2550,-1250),(2300,-500),(2700,300),
 (2450,1200),(1750,1600),(1850,2300),(900,2700),(100,2350),(-700,2750),(-1700,2450),(-2000,1600),(-2650,1000),(-2250,200),(-2700,-600),(-2250,-1300),(-2450,-1800)]
def signed_dist(px,py):
    d = np.full(px.shape,1e12); inside = np.zeros(px.shape,bool)
    for (x1,y1),(x2,y2) in zip(COAST, COAST[1:]+COAST[:1]):
        ex,ey = x2-x1,y2-y1; t = np.clip(((px-x1)*ex+(py-y1)*ey)/(ex*ex+ey*ey),0,1)
        d = np.minimum(d,(px-x1-t*ex)**2+(py-y1-t*ey)**2)
        inside ^= ((y1>py)!=(y2>py)) & (px < x1+ex*(py-y1)/(ey if ey else 1e-9))
    return np.where(inside,1,-1)*np.sqrt(d)
calm = smooth(-1500,-900,Y)    # the south shore stays smooth for the beach
SD = signed_dist(X+150*fbm(X,Y,620,11)*calm, Y+150*fbm(X,Y,620,23)*calm + 25*fbm(X,Y,300,29))
def bump(cx,cy,rx,ry): return np.exp(-(((X-cx)/rx)**2+((Y-cy)/ry)**2))
ridged = 1-np.abs(fbm(X,Y,480,31,5))
H = 6 + 16*smooth(0,600,SD) + 11*fbm(X,Y,420,41)*smooth(300,900,SD)
H += bump(-900,1500,680,600)*460*(0.42+0.75*ridged**2)        # Mount Kestrel
H += bump(300,1900,620,380)*170*ridged**2
H += bump(-1800,100,480,800)*130*(0.55+0.65*ridged)            # west range
H += bump(-200,-150,950,330)*105*(0.6+0.6*ridged)              # Vista Hills
des = bump(1350,650,720,650); dm = smooth(0.25,0.7,des)
mesa = 28 + 3*fbm(X,Y,180,51) + 55*smooth(0.28,0.36,fbm(X,Y,380,57))
H = H*(1-dm)+mesa*dm
LX,LY,LAKE_Z = 1050.0, 750.0, 22.0
lr = np.hypot((X-LX)/470,(Y-LY)/290)+0.22*fbm(X,Y,240,61)
rim = smooth(1.7,1.0,lr); H = H*(1-rim)+(LAKE_Z+3)*rim
bowl = smooth(1.05,0.55,lr); H = H*(1-bowl)+(LAKE_Z-13)*bowl

GROUND = 7.0
BX, BY = 130.0, 118.0
XS = [-1430.0 + BX*i for i in range(19)]           # north-south avenues
YS = [-1900.0 + BY*j for j in range(10)]           # east-west streets
BLVD = 3                                           # YS[3] is the wide boulevard
flat_city = smooth(1.12,1.0, np.maximum(np.abs(X-(XS[0]+XS[-1])/2)/((XS[-1]-XS[0])/2+60), np.abs(Y-(YS[0]+YS[-1])/2)/((YS[-1]-YS[0])/2+55)))
H = H*(1-flat_city)+GROUND*flat_city
H = np.where(SD>0, np.minimum(H, 0.4+SD*0.075+np.maximum(SD-110,0)*1.5), np.maximum(-35,SD*0.14)-0.6)
PADS = {"airfield": (1850.0,-1250.0,330,110,7.0), "docks": (-1850.0,-1750.0,260,170,4.5),
        "village": (420.0,640.0,120,130,None), "farm": (-700.0,420.0,170,120,None)}
PAD_Z = {}
for key,(px,py,rx,ry,lvl) in PADS.items():
    if lvl is None: lvl = float(H[int((py+HALF)/STEP), int((px+HALF)/STEP)])
    PAD_Z[key] = lvl
    m = smooth(1.5,1.0,np.maximum(np.abs(X-px)/rx, np.abs(Y-py)/ry)); H = H*(1-m)+lvl*m
def sample(h,x,y):
    fx,fy = (x+HALF)/STEP,(y+HALF)/STEP
    i,j = int(min(max(fx,0),N-2)), int(min(max(fy,0),N-2)); tx,ty = fx-i, fy-j
    return float((h[j,i]*(1-tx)+h[j,i+1]*tx)*(1-ty)+(h[j+1,i]*(1-tx)+h[j+1,i+1]*tx)*ty)
def spline(pts, closed, spacing=8.0):
    P = [np.array(p,float) for p in pts]; P = ([P[-1]]+P+P[:2]) if closed else ([P[0]]+P+[P[-1]])
    out = []
    for i in range(1,len(P)-2):
        p0,p1,p2,p3 = P[i-1:i+3]; n = max(2,int(np.linalg.norm(p2-p1)/spacing))
        for t in np.arange(n)/n:
            out.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
    if not closed: out.append(P[-2])
    return np.array(out)
B = YS[BLVD]
ROADS = [
 ("highway", [(-900,B),(-500,B),(-100,B),(300,B),(700,B),(1100,B),(1450,-1400),(1850,-1000),(2000,-200),(1950,700),(1800,1250),
              (1200,1420),(400,1330),(-200,950),(-900,800),(-1500,820),(-2050,500),(-2100,-300),(-1900,-1100),(-1550,-1500),(-1300,B)], True, 18.0),
 ("summit", [(-200,950),(-420,1180),(-250,1480),(-550,1760),(-1000,1900),(-1300,1650),(-1100,1350),(-820,1350),(-720,1540),(-900,1500)], False, 9.0),
 ("lake", [(400,1330),(470,950),(520,620),(650,400),(1050,320),(1500,480),(1950,700)], False, 9.0),
]
paths = []
for name,pts,closed,w in ROADS:
    P = spline(pts,closed)
    if name == "highway":                      # dead straight through the city
        inside = (P[:,0] > -1300) & (P[:,0] < 1100) & (np.abs(P[:,1]-B) < 60); P[inside,1] = B
    z = np.maximum(np.array([sample(H,x,y) for x,y in P]), 4.0)
    for _ in range(300):
        m = z.copy(); m[1:-1] = (z[:-2]+z[1:-1]+z[2:])/3
        if closed: m[0] = (z[-1]+z[0]+z[1])/3; m[-1] = (z[-2]+z[-1]+z[0])/3
        z = m
    if not closed:
        hp,hz = paths[0][1], paths[0][2]; h0 = hz[int(np.argmin(np.hypot(*(hp-P[0]).T)))]
        fade = np.clip(1-np.arange(len(z))/25.0,0,1); z = z*(1-fade)+h0*fade
    if name == "highway":
        z = np.where((P[:,0] > -1350) & (P[:,0] < 1150) & (np.abs(P[:,1]-B) < 60), GROUND+0.06, z)
    paths.append((name,P,z,closed,w))
best = np.full(X.shape,1e9); target = np.zeros(X.shape)
for name,P,z,closed,w in paths:
    for (x,y),zz in zip(P,z):
        R = w/2+60
        i0,i1 = max(int((x-R+HALF)/STEP),0), min(int((x+R+HALF)/STEP)+2,N); j0,j1 = max(int((y-R+HALF)/STEP),0), min(int((y+R+HALF)/STEP)+2,N)
        d = np.hypot(X[j0:j1,i0:i1]-x, Y[j0:j1,i0:i1]-y)-w/2
        near = d < best[j0:j1,i0:i1]
        best[j0:j1,i0:i1] = np.where(near,d,best[j0:j1,i0:i1]); target[j0:j1,i0:i1] = np.where(near,zz,target[j0:j1,i0:i1])
g = smooth(55, STEP*1.2, best); H = H*(1-g)+(target-0.45)*g
H = np.where(flat_city > 0.99, GROUND-0.12, H)
beach = smooth(YS[0]-32, YS[0]-70, Y)*smooth(-1750,-1550, X)*smooth(1400,1200, X)
H = np.where(SD > 0, H*(1-beach) + np.minimum(H, 0.5+SD*0.026)*beach, H)

# terrain colours (multiplied by the grain texture)
gy,gx = np.gradient(H,STEP); slope = np.hypot(gx,gy)
C = np.empty((N,N,3))
def paint(mask,col):
    m = np.clip(mask,0,1)[...,None]; C[:] = C*(1-m)+np.array(lin(*col))*m
C[:] = lin(104,132,58)
paint(smooth(-0.2,0.35,fbm(X,Y,280,71)), (70,104,44))
paint(smooth(0.1,0.5,fbm(X,Y,120,73)), (140,140,76))
paint(smooth(55,130,H), (128,120,80))
paint(smooth(0.3,0.65,des), (214,168,112))
paint(smooth(0.3,0.65,des)*smooth(0.2,0.6,slope), (178,98,62))
paint(smooth(0.55,0.95,slope), (128,116,104))
paint(smooth(240,330,H), (138,132,126))
paint(smooth(370,420,H)*smooth(1.5,0.7,slope), (245,248,252))
paint(smooth(4.8,2.0,H), (232,210,160))
paint(beach*smooth(-1700,-1800, Y), (226,200,148))
paint(smooth(0.0,-7,H), (110,122,100))
C *= (1+0.20*fbm(X,Y,55,81,3))[...,None]

# ================= roads =================
road_pts = np.concatenate([P for _,P,_,_,_ in paths])
def ribbon(mat, P, z, closed, offset, width, lift, solid=False, dash=0):
    n = len(P)
    def edge(k):
        a = P[(k-1)%n] if (closed or k>0) else P[k]; b = P[(k+1)%n] if (closed or k<n-1) else P[k]
        t = b-a; t = t/(np.linalg.norm(t) or 1); s = np.array([-t[1],t[0]])
        out = []
        for side in (offset-width/2, offset+width/2):
            p = P[k]+s*side; out.append((float(p[0]),float(p[1]), max(float(z[k]), sample(H,p[0],p[1])+0.1)+lift))
        return out
    travelled = 0.0
    for k in range(n if closed else n-1):
        j = (k+1)%n; seg = float(np.linalg.norm(P[j]-P[k])); v0, v1 = travelled/8, (travelled+seg)/8; travelled += seg
        if dash and int(travelled/dash) % 2: continue
        a, b = edge(k), edge(j)
        batch(mat, float(P[k][0]), float(P[k][1]), solid).quad([a[0], b[0], b[1], a[1]][::-1], [(0,v0),(0,v1),(width/8,v1),(width/8,v0)][::-1])
for k,(name,P,z,closed,w) in enumerate(paths):
    ribbon("asphalt", P, z, closed, 0.0, w, 0.01*k, solid=True)
    for off in (-0.22, 0.22): ribbon("yellow", P, z, closed, off, 0.16, 0.035+0.01*k)
    for side in (-1,1):
        ribbon("white", P, z, closed, side*(w/2-0.5), 0.18, 0.035+0.01*k)
        if w > 12: ribbon("white", P, z, closed, side*w/4, 0.15, 0.036+0.01*k, dash=6.0)

# ================= city =================
W_ST, W_BLVD, SIDEWALK = 12.0, 18.0, 4.0
def half_y(j): return (W_BLVD if j == BLVD else W_ST)/2
# streets
for i,x in enumerate(XS):
    flat("asphalt", x-W_ST/2, YS[0]-6, x+W_ST/2, YS[-1]+6, GROUND+0.02)
for j,y in enumerate(YS):
    if j != BLVD: flat("asphalt", XS[0]-6, y-half_y(j), XS[-1]+6, y+half_y(j), GROUND+0.03)
for i in range(len(XS)-1):        # centre lines between junctions
    for j,y in enumerate(YS):
        if j == BLVD: continue
        for off in (-0.22,0.22): flat("yellow", XS[i]+W_ST/2+5, y+off-0.08, XS[i+1]-W_ST/2-5, y+off+0.08, GROUND+0.05, False)
for i,x in enumerate(XS):
    for j in range(len(YS)-1):
        for off in (-0.22,0.22): flat("yellow", x+off-0.08, YS[j]+half_y(j)+5, x+off+0.08, YS[j+1]-half_y(j+1)-5, GROUND+0.05, False)
# crosswalks and stop lines at every junction
for x in XS:
    for j,y in enumerate(YS):
        hy = half_y(j)
        for sy in (-1,1):
            for k in range(-3,4):
                flat("white", x+k*1.55-0.45, y+sy*(hy+0.6) - (0 if sy>0 else 3.2), x+k*1.55+0.45, y+sy*(hy+0.6) + (3.2 if sy>0 else 0), GROUND+0.06, False)
        for sx in (-1,1):
            n = int(hy*2//1.55)
            for k in range(n):
                yy = y-hy+0.8+k*1.55
                flat("white", x+sx*(W_ST/2+0.6) - (0 if sx>0 else 3.2), yy, x+sx*(W_ST/2+0.6) + (3.2 if sx>0 else 0), yy+0.9, GROUND+0.06, False)

props = {k: [] for k in ("palm_tall","palm_short","palm_bent","pine","shrub","streetlight","signal","bench","bin","hydrant")}
def gd(x,y,z): return [round(float(x),2), round(float(z),2), round(float(-y),2)]
def put(kind,x,y,z,yaw=0.0,s=1.0): props[kind].append(gd(x,y,z)+[round(yaw,2), round(s,2)])

STYLES_TOWER = ["glass_blue","glass_teal","glass_bronze","glass_blue","concrete_off"]
STYLES_MID = ["stucco_white","stucco_peach","stucco_mint","brick","concrete_off","stucco_white"]
def tower(cx,cy,w,d,h):
    st = random.choice(STYLES_TOWER); kind = random.randrange(3)
    z = GROUND
    box("concrete", cx,cy,z, w+2,d+2,0.4)
    prism(random.choice(["shop_navy","shop_teal"]), rect(cx,cy,w,d), z+0.4, z+5.4, bay=5.0, floor=5.0, cap="roof")
    if kind == 0:                                 # stepped setbacks
        a = z+5.4
        for frac,scale in ((0.55,0.92),(0.3,0.72),(0.15,0.5)):
            b = a+h*frac
            prism(st, rect(cx,cy,w*scale,d*scale), a, b, cap="roof")
            box("concrete", cx,cy,b, w*scale+0.8,d*scale+0.8,0.7); a = b
        top = a; tw = w*0.5
    else:                                         # chamfered or rounded slab
        c = min(w,d)*(0.18 if kind==1 else 0.3)
        prism(st, chamfer(cx,cy,w*0.9,d*0.9,c), z+5.4, z+5.4+h, cap="roof")
        for k in range(1, int(h//17)):
            prism("white", chamfer(cx,cy,w*0.92,d*0.92,c), z+5.4+k*17, z+5.4+k*17+0.45, solid=False)
        prism("concrete", chamfer(cx,cy,w*0.93,d*0.93,c), z+5.4+h, z+6.6+h)
        top = z+5.4+h; tw = w*0.6
    for _ in range(3):
        box("concrete", cx+random.uniform(-tw/3,tw/3), cy+random.uniform(-tw/3,tw/3), top, random.uniform(3,6), random.uniform(3,6), random.uniform(1.5,3.5))
    if h > 100: box("concrete", cx,cy,top, 0.8,0.8, 18, solid=False)
def midrise(cx,cy,w,d,floors):
    st = random.choice(STYLES_MID); z = GROUND; h = floors*3.3
    prism(random.choice(["shop_red","shop_teal","shop_navy"]), rect(cx,cy,w,d), z, z+4.2, bay=4.6, floor=4.2, cap="roof")
    box("concrete", cx,cy,z+4.2, w+1.2,d+1.2,0.35)
    prism(st, rect(cx,cy,w,d), z+4.55, z+4.55+h, floor=3.3, cap="roof")
    top = z+4.55+h
    for dx,dy,bw,bd in ((0,d/2,w+0.6,0.6),(0,-d/2,w+0.6,0.6),(w/2,0,0.6,d),(-w/2,0,0.6,d)):
        box("concrete", cx+dx,cy+dy,top, bw,bd,1.0)
    if "stucco" in st:                             # balcony slabs
        for f in range(1,floors):
            for dy in (-d/2-0.5, d/2+0.5): box("white", cx,cy+dy, z+4.55+f*3.3, w*0.8,1.0,0.14, solid=False)
    for _ in range(random.randint(2,5)):
        box("concrete", cx+random.uniform(-w/3,w/3), cy+random.uniform(-d/3,d/3), top, 2.2,1.6,1.1)
def villa(cx,cy,z, w,d):
    wall = random.choice(["house","stucco_white","stucco_peach","stucco_mint"])
    h = random.choice([3.4,6.8])
    box("concrete", cx,cy,z-1.0, w+0.6,d+0.6,1.1)
    prism(wall, rect(cx,cy,w,d), z+0.1, z+0.1+h, bay=3.4, floor=3.4)
    x0,x1,y0,y1,zt = cx-w/2-0.6, cx+w/2+0.6, cy-d/2-0.6, cy+d/2+0.6, z+0.1+h
    ridge = zt+2.4; a,b = (x0+d/2,cy,ridge), (x1-d/2,cy,ridge)
    bt = batch("tile",cx,cy)
    for quad in ([(x0,y0,zt),(x1,y0,zt),b,a], [(x1,y1,zt),(x0,y1,zt),a,b], [(x1,y0,zt),(x1,y1,zt),b], [(x0,y1,zt),(x0,y0,zt),a]):
        bt.quad(quad, [((p[0]+p[1])/4, p[2]/2) for p in quad])
    box("wood", cx, cy-d/2-0.05, z+0.1, 1.2,0.12,2.3, solid=False)

cxm = (XS[0]+XS[-1])/2 + 100
for i in range(len(XS)-1):
    for j in range(len(YS)-1):
        x0,x1 = XS[i]+W_ST/2, XS[i+1]-W_ST/2
        y0,y1 = YS[j]+half_y(j), YS[j+1]-half_y(j+1)
        mx,my = (x0+x1)/2,(y0+y1)/2
        flat("sidewalk", x0,y0,x1,y1, GROUND+0.14, scale=6.0)
        for (ax_,ay_,bx_,by_) in ((x0,y0,x1,y0),(x0,y1,x1,y1),(x0,y0,x0,y1),(x1,y0,x1,y1)):
            box("concrete", (ax_+bx_)/2,(ay_+by_)/2, GROUND, abs(bx_-ax_) or 0.35, abs(by_-ay_) or 0.35, 0.19, solid=False)
        # street furniture along the kerb
        for t in np.arange(x0+8, x1-4, 17.0):
            tall = j in (BLVD-1, BLVD) or j == 0
            for yy in (y0+1.3, y1-1.3):
                put(random.choice(["palm_tall","palm_tall","palm_bent"]) if tall else random.choice(["palm_short","shrub","palm_short"]), t,yy,GROUND+0.14, random.uniform(0,6.28), random.uniform(0.85,1.15))
        for t,yy,yaw in ((x0+16,y0+0.8,0.0),(x1-16,y1-0.8,math.pi),(mx,y0+0.8,0.0),(mx,y1-0.8,math.pi)):
            put("streetlight", t,yy,GROUND+0.14, yaw)
        put("signal", x0+0.9, y0+0.9, GROUND+0.14, 0.0); put("signal", x1-0.9, y1-0.9, GROUND+0.14, math.pi)
        put("bench", mx+random.uniform(-20,20), y0+2.8, GROUND+0.14, 0.0)
        put("bin", mx+random.uniform(-30,30), y1-2.4, GROUND+0.14); put("hydrant", x0+2.4, my, GROUND+0.14)
        iw, idp = (x1-x0)-2*SIDEWALK-2, (y1-y0)-2*SIDEWALK-2
        downtown = math.exp(-(((mx-cxm)/330)**2+((my-(B+200))/250)**2))
        if (i,j) in ((8,4),(13,1),(3,5)):           # parks
            flat("terrain", x0+4,y0+4,x1-4,y1-4, GROUND+0.17, scale=8.0, col=lin(86,132,52))
            flat("sidewalk", mx-2,y0+4,mx+2,y1-4, GROUND+0.19, False); flat("sidewalk", x0+4,my-2,x1-4,my+2, GROUND+0.195, False)
            for _ in range(26):
                put(random.choice(["palm_tall","palm_short","shrub","shrub","pine"]), random.uniform(x0+8,x1-8), random.uniform(y0+8,y1-8), GROUND+0.17, random.uniform(0,6.28), random.uniform(0.8,1.2))
        elif downtown > 0.45:
            if random.random() < 0.5:
                tower(mx,my, iw*0.62, idp*0.66, 55+downtown*random.uniform(40,150))
            else:
                for sx in (-1,1): tower(mx+sx*iw*0.26,my, iw*0.38, idp*0.62, 35+downtown*random.uniform(30,110))
        elif downtown > 0.12 or j in (1,2,3):
            for sx in (-1,0,1):
                for sy in (-1,1):
                    if random.random() < 0.88:
                        midrise(mx+sx*iw/3, my+sy*idp/4, iw/3-4, idp/2-4, random.randint(2,7 if downtown>0.12 else 4))
        else:                                       # residential
            for sx in (-1.5,-0.5,0.5,1.5):
                for sy in (-1,1):
                    villa(mx+sx*iw/4, my+sy*idp/4, GROUND+0.1, random.uniform(12,16), random.uniform(9,12))
                    put("shrub", mx+sx*iw/4+9, my+sy*idp/4, GROUND+0.14, 0, random.uniform(0.7,1.2))

# beach promenade, lifeguard huts and palms along the south shore
prom_y = YS[0]-22
flat("sidewalk", XS[0], prom_y-7, XS[-1], prom_y+7, GROUND+0.05, scale=6.0)
for x in np.arange(XS[0]+10, XS[-1], 14.0):
    put("palm_tall", x, prom_y+5, GROUND+0.05, random.uniform(0,6.28), random.uniform(0.9,1.25)); put("palm_bent", x+7, prom_y-10, sample(H,x+7,prom_y-10), random.uniform(0,6.28))
    if int(x) % 3 == 0: put("bench", x+3, prom_y-5.5, GROUND+0.05, math.pi)
for x in np.arange(XS[0]+150, XS[-1]-100, 330.0):
    yy = prom_y-70; zz = sample(H,x,yy)
    for dx in (-2,2):
        for dy in (-2,2): box("wood", x+dx,yy+dy,zz-1, 0.35,0.35,3.6, solid=False)
    box("wood", x,yy,zz+2.5, 6,6,0.25)
    prism("paint", rect(x,yy,4,4), zz+2.75, zz+5.0, col=lin(232,86,64), cap="paint")
# boardwalk pier
box("wood", 250, prom_y-260, -6, 16, 460, 12.2)
for y in np.arange(prom_y-460, prom_y-40, 30.0):
    put("streetlight", 243, y, 6.2, math.pi/2); put("bench", 256, y+12, 6.2, -math.pi/2)
    prism("paint", rect(256,y,3.5,3.5), 6.2, 9.0, col=lin(*random.choice([(232,200,70),(60,160,170),(220,90,80)])), cap="paint")

# hillside villas north of the city, along contour
placed = 0
while placed < 90:
    x, y = random.uniform(-1100,800), random.uniform(-600,250)
    i,j = int((x+HALF)/STEP), int((y+HALF)/STEP)
    if slope[j,i] > 0.35 or best[j,i] < 20: continue
    z = sample(H,x,y); villa(x,y,z, random.uniform(11,18), random.uniform(9,13)); placed += 1
    for _ in range(3):
        px,py = x+random.uniform(-16,16), y+random.choice([-12,12])
        put(random.choice(["palm_short","shrub","pine"]), px,py, sample(H,px,py), random.uniform(0,6.28), random.uniform(0.8,1.3))

# ================= outer districts =================
def pad(key): p = PADS[key]; return p[0], p[1], PAD_Z[key]
ax_,ay_,az_ = pad("airfield")
flat("asphalt", ax_-310,ay_-26, ax_+310,ay_+26, az_+0.08)
for k in range(-14,15): flat("white", ax_+k*21-6, ay_-0.6, ax_+k*21+6, ay_+0.6, az_+0.14, False)
for side in (-22,22): flat("white", ax_-305, ay_+side-0.3, ax_+305, ay_+side+0.3, az_+0.14, False)
for k in range(3):
    cx_ = ax_-170+k*75
    prism("concrete_off", rect(cx_,ay_+75,50,34), az_, az_+10, bay=6, floor=5, cap="roof")
prism("glass_teal", chamfer(ax_+130,ay_+72,9,9,2), az_, az_+26, cap="roof"); prism("glass_blue", chamfer(ax_+130,ay_+72,15,15,4), az_+26, az_+31, cap="roof")
dx_,dy_,dz_ = pad("docks")
flat("sidewalk", dx_-250,dy_-150, dx_+250,dy_+150, dz_+0.05, scale=10.0)
CONT = [(178,62,48),(46,104,150),(214,150,44),(66,128,84),(190,190,186)]
for i in range(11):
    for j in range(3):
        if (i+j)%4 == 3: continue
        col = lin(*random.choice(CONT))
        for lvl in range(random.randint(1,4)):
            box("paint", dx_-220+i*22, dy_-70+j*18, dz_+lvl*2.75, 12.5,5.0,2.6, col=col)
for k in range(3):
    cx_,cy_ = dx_+60+k*70, dy_-110
    for ox in (-9,9):
        for oy in (-7,7): box("yellow", cx_+ox, cy_+oy, dz_, 1.8,1.8,34)
    box("yellow", cx_, cy_-14, dz_+34, 4.5,60,3.5)
for k in range(3): prism("brick", rect(dx_-140+k*105, dy_+100, 70, 32), dz_, dz_+10, bay=5, floor=5, cap="roof")
box("wood", dx_-90, dy_-290, -6, 20, 300, 10.6)
vx_,vy_,vz_ = pad("village")
for i in range(4):
    for j in range(4): villa(vx_-78+i*50, vy_-84+j*54, vz_, 13, 10)
fx_,fy_,fz_ = pad("farm")
for i in range(7):
    flat("terrain", fx_-150+i*30, fy_-100, fx_-128+i*30, fy_+20, fz_+0.06, scale=4.0, col=lin(206,176,70) if i%2 else lin(128,96,56))
villa(fx_-40, fy_+65, fz_, 24, 15); villa(fx_+35, fy_+68, fz_, 13, 11)
for wx_,wy_ in ((-880,760),(-690,720),(-500,690)):
    wz_ = sample(H,wx_,wy_)
    box("white", wx_,wy_,wz_-1, 2.6,2.6,48); box("white", wx_,wy_-2,wz_+46, 1.2,1.0,44, solid=False); box("white", wx_,wy_-2,wz_+68, 42,1.0,1.2, solid=False)

# wild vegetation
placed = 0
while placed < 9000:
    x,y = rng.uniform(-2600,2600), rng.uniform(-2200,2600)
    i,j = int((x+HALF)/STEP), int((y+HALF)/STEP); h = sample(H,x,y)
    if beach[j,i] > 0.3 or h < 3.5 or h > 260 or slope[j,i] > 0.75 or flat_city[j,i] > 0.02 or best[j,i] < 7: continue
    if np.hypot((x-LX)/500,(y-LY)/320) < 1.1: continue
    if any(abs(x-p[0]) < p[2]*1.2 and abs(y-p[1]) < p[3]*1.2 for p in PADS.values()): continue
    dry = des[j,i] > 0.3
    kind = "shrub" if dry else ("palm_short" if h < 9 else ("pine" if h > 28 or rng.random() < 0.6 else "shrub"))
    put(kind, x,y,h-0.25, rng.uniform(0,6.28), rng.uniform(0.7,1.6)); placed += 1
for x,y in [(p[0],p[1]) for p in paths[0][1][::4] if not (-1350 < p[0] < 1150 and abs(p[1]-B) < 60)]:
    for side in (-13,13):
        put("palm_tall", x+side*0.7, y+side*0.7, sample(H,x+side*0.7,y+side*0.7), random.uniform(0,6.28))

# ================= meshes =================
def mesh_object(name, verts, faces, uvs, cols, mat, smooth_normals=None):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    uvl = me.uv_layers.new(name="UVMap"); uvl.data.foreach_set("uv", np.array(uvs, np.float32).ravel())
    if mat.name in ("paint","terrain"):
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        ca.data.foreach_set("color", np.c_[np.array(cols, np.float32), np.ones(len(cols), np.float32)].ravel())
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
LAND = []
S_ = (N-1)//8
NRM = np.stack([-gx,-gy,np.ones_like(H)],-1); NRM /= np.linalg.norm(NRM,axis=-1,keepdims=True)
for cj in range(8):
    for ci in range(8):
        sl = (slice(cj*S_, cj*S_+S_+1), slice(ci*S_, ci*S_+S_+1))
        ids = np.arange((S_+1)**2).reshape(S_+1,S_+1)
        faces = np.stack([ids[:-1,:-1], ids[:-1,1:], ids[1:,1:], ids[1:,:-1]],-1).reshape(-1,4)
        verts = np.stack([X[sl],Y[sl],H[sl]],-1).reshape(-1,3)
        loops = faces.ravel()
        name = "Terrain_%d_%d-col" % (ci,cj)
        o = mesh_object(name, verts.tolist(), faces.tolist(), verts[loops][:,:2]/8.0, C[sl].reshape(-1,3)[loops], MAT["terrain"])
        o.data.polygons.foreach_set("use_smooth", [True]*len(o.data.polygons))
        o.data.normals_split_custom_set_from_vertices(NRM[sl].reshape(-1,3).tolist()); LAND.append(name)
for n,((mat,cx_,cy_,solid),bt) in enumerate(BATCH.items()):
    name = "%s_%d%s" % (mat, n, "-col" if solid else "_deco")
    mesh_object(name, bt.v, bt.f, bt.uv, bt.c, MAT[mat]); LAND.append(name)

# ---------- prop models ----------
def pbr(name, colour, rough, emit=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(*colour),1); b.inputs["Roughness"].default_value = rough
    if emit: b.inputs["Emission Color"].default_value = (*lin(*emit),1); b.inputs["Emission Strength"].default_value = 1.5
    m.use_backface_culling = False; return m
M = {"trunk": pbr("p_trunk",(128,102,76),0.95), "leaf": pbr("p_leaf",(56,122,44),0.7), "leaf2": pbr("p_leaf2",(92,142,48),0.7),
     "needle": pbr("p_needle",(42,86,46),0.85), "metal": pbr("p_metal",(58,62,68),0.45), "lamp": pbr("p_lamp",(255,236,190),0.3,(255,226,160)),
     "sig": pbr("p_sig",(214,160,20),0.5), "red": pbr("p_red",(220,40,30),0.4,(160,20,10)), "green": pbr("p_green",(30,150,70),0.4,(10,120,50)),
     "bench": pbr("p_bench",(140,96,58),0.8), "bin": pbr("p_bin",(36,92,140),0.6), "hyd": pbr("p_hyd",(200,48,36),0.5)}
class Prop:
    def __init__(s): s.v, s.f, s.m, s.mats = [], [], [], []
    def face(s, pts, mat):
        if mat not in s.mats: s.mats.append(mat)
        b = len(s.v); s.v.extend(pts); s.f.append(tuple(range(b,b+len(pts)))); s.m.append(s.mats.index(mat))
    def tube(s, a, b, r0, r1, mat, n=7):
        a,b = Vector(a), Vector(b); d = (b-a).normalized(); u = d.orthogonal().normalized(); w = d.cross(u)
        ring = lambda c,r: [tuple(c+(u*math.cos(k*6.283/n)+w*math.sin(k*6.283/n))*r) for k in range(n)]
        p, q = ring(a,r0), ring(b,r1)
        for k in range(n): s.face([p[k],p[(k+1)%n],q[(k+1)%n],q[k]], mat)
        s.face(q, mat)
    def block(s, c, size, mat):
        x,y,z = c; w,d,h = [v/2 for v in size]
        P = [(x-w,y-d,z-h),(x+w,y-d,z-h),(x+w,y+d,z-h),(x-w,y+d,z-h),(x-w,y-d,z+h),(x+w,y-d,z+h),(x+w,y+d,z+h),(x-w,y+d,z+h)]
        for f in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]: s.face([P[k] for k in f], mat)
    def make(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); me.update()
        for m in s.mats: me.materials.append(M[m])
        me.polygons.foreach_set("material_index", s.m)
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def palm(name, height, lean, fronds, length):
    p = Prop(); prev = (0,0,0); segs = 7
    for k in range(1,segs+1):
        t = k/segs; cur = (lean*t*t, 0, height*t)
        p.tube(prev, cur, 0.30-0.12*(k-1)/segs, 0.28-0.12*t, "trunk"); prev = cur
    top = Vector(prev)
    for k in range(fronds):
        a = k*6.283/fronds + random.uniform(-0.2,0.2); rise = random.uniform(0.2,1.1)
        out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-out.y, out.x, 0))
        pts = []
        for s_ in range(10):
            t = s_/9.0
            pts.append(top + out*length*t + Vector((0,0, rise*length*0.55*t - length*0.75*t*t)))
        for s_ in range(9):
            wa = length*0.24*math.sin(math.pi*(s_/9.0*0.85+0.1))
            mat = "leaf" if k%2 else "leaf2"
            for sgn in (1,-1):   # serrated leaflets
                droop = Vector((0,0,-0.28*wa))
                p.face([tuple(pts[s_]), tuple(pts[s_]+side*sgn*wa+droop+out*0.45), tuple(pts[s_].lerp(pts[s_+1],0.6))], mat)
    for k in range(3): p.tube(tuple(top+Vector((math.cos(k*2.1)*0.25, math.sin(k*2.1)*0.25,-0.35))), tuple(top+Vector((math.cos(k*2.1)*0.25, math.sin(k*2.1)*0.25,-0.05))), 0.16,0.1,"trunk",6)
    p.make(name)
palm("palm_tall", 11.0, 0.6, 11, 4.2); palm("palm_short", 5.0, 0.3, 10, 3.0); palm("palm_bent", 8.0, 2.6, 10, 3.8)
p = Prop(); p.tube((0,0,0),(0,0,2.2),0.25,0.2,"trunk")
for k,(z,r) in enumerate(((1.6,2.6),(3.4,2.1),(5.0,1.5),(6.4,0.95))): p.tube((0,0,z),(0,0,z+2.4),r,0.03,"needle",9)
p.make("pine")
p = Prop()
for k in range(70):
    a,b,r = random.uniform(0,6.28), random.uniform(0,1.4), random.uniform(0.5,1.0)
    c = Vector((math.cos(a)*math.sin(b)*r, math.sin(a)*math.sin(b)*r, 0.25+math.cos(b)*r*0.8))
    u = Vector((random.random()-0.5, random.random()-0.5, random.random()-0.5)).normalized()*0.32; w = u.orthogonal().normalized()*0.2
    p.face([tuple(c-u), tuple(c+w), tuple(c+u), tuple(c-w)], "leaf" if k%3 else "leaf2")
p.make("shrub")
p = Prop(); p.tube((0,0,0),(0,0,6.6),0.12,0.08,"metal"); p.tube((0,0,6.6),(0,-1.8,7.0),0.07,0.05,"metal"); p.block((0,-1.9,6.92),(0.35,0.75,0.16),"metal"); p.block((0,-1.9,6.82),(0.26,0.55,0.05),"lamp"); p.make("streetlight")
p = Prop(); p.tube((0,0,0),(0,0,5.6),0.13,0.11,"metal"); p.tube((0,0,5.4),(0,5.2,5.4),0.08,0.06,"metal")
for y_ in (0.25, 4.8):
    p.block((0,y_,4.85),(0.38,0.38,1.05),"sig"); p.block((-0.2,y_,5.18),(0.05,0.22,0.22),"red"); p.block((-0.2,y_,4.52),(0.05,0.22,0.22),"green")
p.make("signal")
p = Prop(); p.block((0,0,0.45),(1.8,0.55,0.09),"bench"); p.block((0,0.28,0.85),(1.8,0.09,0.5),"bench")
for x_ in (-0.75,0.75): p.block((x_,0,0.22),(0.1,0.5,0.45),"metal")
p.make("bench")
p = Prop(); p.tube((0,0,0),(0,0,0.95),0.28,0.33,"bin",10); p.tube((0,0,0.95),(0,0,1.08),0.36,0.2,"metal",10); p.make("bin")
p = Prop(); p.tube((0,0,0),(0,0,0.6),0.17,0.15,"hyd",10); p.tube((0,0,0.6),(0,0,0.78),0.19,0.05,"hyd",10); p.block((0,0,0.42),(0.5,0.14,0.14),"hyd"); p.make("hydrant")

# ---------- data for the game ----------
ST_NAMES = ["Gull St","Orchid St","Lantern St","Solace Blvd","Cormorant St","Alder St","Juniper St","Quill St","Halyard St","Ridge Rd"]
AV_NAMES = ["1st Ave","Anchor Ave","Beacon Ave","Coral Ave","Driftwood Ave","Ember Ave","Foundry Ave","Garnet Ave","Heron Ave","Inlet Ave","Jetty Ave","Kite Ave","Lighthouse Ave","Marigold Ave","Nimbus Ave","Osprey Ave","Pelican Ave","Quarry Ave","Reef Ave"]
signs = []
for i,x in enumerate(XS):
    for j,y in enumerate(YS):
        if (i+j)%2 == 0: signs.append(gd(x+W_ST/2+1.2, y+half_y(j)+1.2, GROUND) + [ST_NAMES[j], AV_NAMES[i]])
data = {"roads": {n: {"closed": c, "width": w, "points": [gd(x,y,zz) for (x,y),zz in zip(P,z)]} for n,P,z,c,w in paths},
        "coast": [[x,-y] for x,y in COAST], "streets_x": XS, "streets_z": [-y for y in YS],
        "lake": {"x": LX, "z": -LY, "rx": 560, "rz": 345, "y": LAKE_Z},
        "places": {k: gd(v[0],v[1],PAD_Z[k]) for k,v in PADS.items()}, "props": props, "signs": signs}
data["places"]["summit"] = gd(-900,1500, sample(H,-900,1500))
data["places"]["city"] = gd(-250,B,GROUND)
data["places"]["spawn"] = gd(-250, B-half_y(BLVD)-2.0, GROUND+0.6)
data["places"]["safehouse"] = gd(-200, B-half_y(BLVD)-12.0, GROUND+0.14)
data["places"]["boat"] = gd(-1900, -2180, 0.0)
data["places"]["plane"] = gd(ax_-270, ay_, az_+0.6)
data["places"]["skydive"] = gd(XS[8]+BX/2, YS[4]+BY/2, GROUND+0.17)
with open(OUT+r"\kestrel_data.json","w") as fh: json.dump(data, fh)

a_ = np.linspace(0,2*math.pi,65)[:-1]
me = bpy.data.meshes.new("LakeWater"); me.from_pydata([(LX+560*math.cos(t), LY+345*math.sin(t), LAKE_Z) for t in a_], [], [tuple(range(64))])
lake = bpy.data.objects.new("LakeWater", me); bpy.context.scene.collection.objects.link(lake)

bpy.ops.wm.save_as_mainfile(filepath=ROOT+r"\blender_source\original_island\kestrel_reach_v2.blend")
def export(file, names):
    bpy.ops.object.select_all(action="DESELECT")
    for n in names: bpy.data.objects[n].select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT+"\\"+file, export_format="GLB", use_selection=True, export_apply=True,
                              export_image_format="AUTO")
export("kestrel_land.glb", LAND)
export("kestrel_lake.glb", ["LakeWater"])
export("kestrel_props.glb", list(props.keys()))
for n in props.keys(): bpy.data.objects[n].hide_set(True)
for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        sp = area.spaces.active; sp.clip_end = 40000; sp.shading.type = "MATERIAL"
        r3 = sp.region_3d; r3.view_location = (-250,-1400,0); r3.view_distance = 1500
        from mathutils import Euler
        r3.view_rotation = Euler((math.radians(60),0,math.radians(-20))).to_quaternion()
print("objects", len(LAND), "verts", sum(len(o.data.vertices) for o in bpy.data.objects), "props", sum(len(v) for v in props.values()))
