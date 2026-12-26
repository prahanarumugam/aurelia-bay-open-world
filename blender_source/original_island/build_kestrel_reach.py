"""Kestrel Reach: original island. Blender Z-up, metres, +Y north."""
import bpy, bmesh, numpy as np, math, random
ROOT = r"C:\Users\Prahan\Documents\MyOffice\gta"
rng = np.random.default_rng(7); random.seed(7)
assert not bpy.data.is_dirty or "kestrel" in bpy.data.filepath, "open file has unsaved work"
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.curves):
    for d in list(coll):
        if d.users == 0: coll.remove(d)

N, HALF = 401, 2400.0
STEP = 2*HALF/(N-1)
ax = np.linspace(-HALF, HALF, N)
X, Y = np.meshgrid(ax, ax)

def vnoise(x, y, scale, seed):
    r = np.random.default_rng(seed).random((256, 256))
    fx, fy = x/scale, y/scale
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx-ix, fy-iy
    tx, ty = tx*tx*(3-2*tx), ty*ty*(3-2*ty)
    a, b = r[iy % 256, ix % 256], r[iy % 256, (ix+1) % 256]
    c, d = r[(iy+1) % 256, ix % 256], r[(iy+1) % 256, (ix+1) % 256]
    return (a*(1-tx)+b*tx)*(1-ty) + (c*(1-tx)+d*tx)*ty
def fbm(x, y, scale, seed, octaves=4):
    out, amp, tot = 0, 1.0, 0.0
    for k in range(octaves):
        out = out + amp*(vnoise(x, y, scale/2**k, seed+k)*2-1); tot += amp; amp *= 0.5
    return out/tot
def smooth(a, b, v):
    t = np.clip((v-a)/(b-a), 0, 1); return t*t*(3-2*t)

# Original coastline (counter-clockwise, metres)
COAST = [(-1500,-1500),(-900,-1850),(-350,-1700),(150,-1950),(900,-1800),(1250,-1350),
 (1900,-1100),(1700,-500),(2050,150),(1850,900),(1350,1250),(1400,1800),(700,2100),
 (50,1800),(-550,2150),(-1300,1900),(-1550,1250),(-2050,800),(-1750,150),(-2100,-500),(-1700,-900)]
def signed_dist(px, py):
    d = np.full(px.shape, 1e12); inside = np.zeros(px.shape, bool)
    for (x1,y1),(x2,y2) in zip(COAST, COAST[1:]+COAST[:1]):
        ex, ey = x2-x1, y2-y1
        t = np.clip(((px-x1)*ex+(py-y1)*ey)/(ex*ex+ey*ey), 0, 1)
        d = np.minimum(d, (px-x1-t*ex)**2 + (py-y1-t*ey)**2)
        cross = (y1 > py) != (y2 > py)
        inside ^= cross & (px < x1 + ex*(py-y1)/(ey if ey else 1e-9))
    return np.where(inside, 1, -1)*np.sqrt(d)
wx, wy = X + 130*fbm(X,Y,520,11), Y + 130*fbm(X,Y,520,23)
SD = signed_dist(wx, wy)

def bump(cx, cy, rx, ry): return np.exp(-(((X-cx)/rx)**2 + ((Y-cy)/ry)**2))
ridged = 1-np.abs(fbm(X,Y,430,31,5))
H = 5 + 14*smooth(0,500,SD) + 9*fbm(X,Y,380,41)*smooth(60,400,SD)
H += bump(-700,1100,560,480)*330*(0.45+0.75*ridged**2)          # Mount Kestrel
H += bump(500,1500,480,300)*110*ridged**2                       # north ridge
H += bump(-1100,-100,420,620)*95*(0.6+0.6*ridged)               # west hills
H += bump(150,-150,700,230)*70*(0.6+0.6*ridged)                 # city-backing hills
# Saltglass desert: flat mesa country, north-east
des = bump(1050,450,620,560); dm = smooth(0.25,0.7,des)
mesa = 26 + 3*fbm(X,Y,160,51) + 38*smooth(0.28,0.36,fbm(X,Y,330,57))
H = H*(1-dm) + mesa*dm
# Mirror Lake basin
LX, LY, LAKE_Z = 750.0, 520.0, 20.0
lr = np.hypot((X-LX)/390, (Y-LY)/230) + 0.22*fbm(X,Y,210,61)
rim = smooth(1.7,1.0,lr); H = H*(1-rim) + np.maximum(H, LAKE_Z+3)*0 + (LAKE_Z+3)*rim
bowl = smooth(1.05,0.55,lr); H = H*(1-bowl) + (LAKE_Z-12)*bowl
# Port Solace: flat city shelf on the south coast
CX, CY = -250.0, -1150.0
city = smooth(1.35,0.9, np.maximum(np.abs(X-CX)/850, np.abs(Y-CY)/430))
H = H*(1-city) + 7.0*city
# beaches and sea floor
H = np.where(SD > 0, np.minimum(H, 0.4 + SD*0.11 + np.maximum(SD-90,0)*1.5), np.maximum(-35, SD*0.14) - 0.6)

PADS = {"airfield": (1450.0, -900.0, 290, 90, 6.0), "docks": (-1150.0, -1500.0, 230, 130, 4.5),
        "village": (170.0, 420.0, 110, 120, None), "farm": (-520.0, 260.0, 150, 110, None)}
PAD_Z = {}
for key, (px, py, rx, ry, lvl) in PADS.items():
    if lvl is None:
        lvl = float(H[int((py+HALF)/STEP), int((px+HALF)/STEP)])
    PAD_Z[key] = lvl
    m = smooth(1.5, 1.0, np.maximum(np.abs(X-px)/rx, np.abs(Y-py)/ry))
    H = H*(1-m) + lvl*m

def sample(h, x, y):
    fx, fy = (x+HALF)/STEP, (y+HALF)/STEP
    i, j = int(min(max(fx,0),N-2)), int(min(max(fy,0),N-2)); tx, ty = fx-i, fy-j
    return (h[j,i]*(1-tx)+h[j,i+1]*tx)*(1-ty) + (h[j+1,i]*(1-tx)+h[j+1,i+1]*tx)*ty

def spline(pts, closed, spacing=8.0):
    P = [np.array(p, float) for p in pts]
    P = ([P[-1]]+P+P[:2]) if closed else ([P[0]]+P+[P[-1]])
    out = []
    for i in range(1, len(P)-2):
        p0,p1,p2,p3 = P[i-1:i+3]; n = max(2, int(np.linalg.norm(p2-p1)/spacing))
        for t in np.arange(n)/n:
            out.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
    if not closed: out.append(P[-2])
    return np.array(out)

ROADS = [  # name, control points, closed, width
 ("highway", [(-850,-1150),(-1400,-950),(-1600,-350),(-1450,500),(-1200,720),(-300,650),(250,1050),
              (900,1080),(1450,650),(1500,0),(1200,-600),(850,-1150),(300,-1150),(-250,-1150)], True, 14.0),
 ("summit", [(-300,650),(-430,850),(-250,1100),(-500,1380),(-850,1450),(-1050,1200),(-880,950),
             (-640,960),(-560,1130),(-700,1100)], False, 8.0),
 ("lake", [(250,1050),(300,700),(330,480),(420,220),(750,160),(1150,230),(1450,400)], False, 8.0),
]
paths = []
for name, pts, closed, w in ROADS:
    P = spline(pts, closed)
    z = np.array([sample(H,x,y) for x,y in P])
    z = np.maximum(z, 4.0)
    for _ in range(300):
        m = z.copy()
        m[1:-1] = (z[:-2]+z[1:-1]+z[2:])/3
        if closed: m[0] = (z[-1]+z[0]+z[1])/3; m[-1] = (z[-2]+z[-1]+z[0])/3
        z = m
    if not closed:
        hp, hz = paths[0][1], paths[0][2]
        h0 = hz[int(np.argmin(np.hypot(*(hp-P[0]).T)))]
        fade = np.clip(1 - np.arange(len(z))/25.0, 0, 1)
        z = z*(1-fade) + h0*fade
    paths.append((name, P, z, closed, w))
# grade terrain to the roads
best = np.full(X.shape, 1e9); target = np.zeros(X.shape)
for name, P, z, closed, w in paths:
    for (x,y), zz in zip(P, z):
        R = w/2 + 55
        i0,i1 = max(int((x-R+HALF)/STEP),0), min(int((x+R+HALF)/STEP)+2,N)
        j0,j1 = max(int((y-R+HALF)/STEP),0), min(int((y+R+HALF)/STEP)+2,N)
        d = np.hypot(X[j0:j1,i0:i1]-x, Y[j0:j1,i0:i1]-y) - w/2
        near = d < best[j0:j1,i0:i1]
        best[j0:j1,i0:i1] = np.where(near, d, best[j0:j1,i0:i1])
        target[j0:j1,i0:i1] = np.where(near, zz, target[j0:j1,i0:i1])
g = smooth(50, STEP*1.2, best)
H = H*(1-g) + (target-0.45)*g

# ---------- meshes ----------
mat = bpy.data.materials.new("vertex_paint"); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]
attr = nt.nodes.new("ShaderNodeVertexColor"); attr.layer_name = "Col"
nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value = 0.92

def make(name, verts, faces, cols, shade_smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces); me.update()
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.c_[np.array(cols, np.float32), np.ones(len(cols), np.float32)].ravel())
    me.materials.append(mat)
    if shade_smooth: me.polygons.foreach_set("use_smooth", [True]*len(me.polygons))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def lin(r,g_,b): return np.array([(c/255)**2.2 for c in (r,g_,b)])

gy, gx = np.gradient(H, STEP); slope = np.hypot(gx, gy)
C = np.empty((N,N,3))
def paint(mask, col):
    m = np.clip(mask,0,1)[...,None]; C[:] = C*(1-m) + lin(*col)*m
C[:] = lin(92,112,52)
paint(smooth(-0.2,0.35,fbm(X,Y,260,71)), (64,92,40))       # forest floor
paint(smooth(45,110,H), (116,112,70))
paint(smooth(0.3,0.65,des), (190,146,92))                   # desert
paint(smooth(0.3,0.65,des)*smooth(0.2,0.6,slope), (150,84,52))
paint(smooth(0.55,0.95,slope), (108,100,92))                # rock
paint(smooth(190,250,H), (128,122,116))
paint(smooth(270,310,H)*smooth(1.4,0.7,slope), (235,238,242))
paint(smooth(4.5,2.0,H), (214,192,142))                     # sand
paint(smooth(0.0,-6,H), (96,104,88))
paint(smooth(45,15, np.maximum(np.abs(X-CX)-650, np.abs(Y-CY+(0))-330))*smooth(2.0,4,H), (128,126,120))
C *= (1 + 0.16*fbm(X,Y,60,81,3))[...,None]
idx = np.arange(N*N).reshape(N,N)
F = np.stack([idx[:-1,:-1], idx[:-1,1:], idx[1:,1:], idx[1:,:-1]], -1).reshape(-1,4)
# terrain in 8x8 chunks so off-screen ground is culled; normals come from the heightfield to hide seams
NRM = np.stack([-gx, -gy, np.ones_like(H)], -1); NRM /= np.linalg.norm(NRM, axis=-1, keepdims=True)
S_ = (N-1)//8
TERRAIN = []
for cj in range(8):
    for ci in range(8):
        sl = (slice(cj*S_, cj*S_+S_+1), slice(ci*S_, ci*S_+S_+1))
        sub_idx = np.arange((S_+1)**2).reshape(S_+1, S_+1)
        faces = np.stack([sub_idx[:-1,:-1], sub_idx[:-1,1:], sub_idx[1:,1:], sub_idx[1:,:-1]], -1).reshape(-1,4)
        name = "Terrain_%d_%d-col" % (ci, cj)
        o = make(name, np.stack([X[sl],Y[sl],H[sl]],-1).reshape(-1,3).tolist(), faces.tolist(), C[sl].reshape(-1,3), True)
        o.data.normals_split_custom_set_from_vertices(NRM[sl].reshape(-1,3).tolist())
        TERRAIN.append(name)

def ribbon(P, z, closed, w, col, lift, verts, faces, cols):
    base = len(verts); n = len(P)
    for k in range(n):
        a = P[(k-1)%n] if (closed or k>0) else P[k]
        b = P[(k+1)%n] if (closed or k<n-1) else P[k]
        t = b-a; t = t/(np.linalg.norm(t) or 1); s = np.array([-t[1], t[0]])
        for side in (-1,0,1):
            p = P[k] + s*side*w/2
            verts.append((p[0], p[1], max(z[k], sample(H,p[0],p[1])+0.12)+lift)); cols.append(lin(*col))
    for k in range(n if closed else n-1):
        i, j = base+3*k, base+3*((k+1)%n)
        faces.append((i, j, j+1, i+1)); faces.append((i+1, j+1, j+2, i+2))
V,Fa,Cl = [],[],[]
for k,(name,P,z,closed,w) in enumerate(paths):
    ribbon(P,z,closed,w,(52,52,56), 0.02*k, V,Fa,Cl)
    for a in range(0, len(P)-1, 3):   # dashed centre line
        ribbon(P[a:a+2], z[a:a+2], False, 0.35, (225,190,60), 0.09, V,Fa,Cl)
STREETS_X = [CX-650+130*i for i in range(11)]
STREETS_Y = [CY-320+130*i for i in range(6)]
for x in STREETS_X:
    ys = np.linspace(STREETS_Y[0], STREETS_Y[-1], 60)
    ribbon(np.c_[np.full(60,x), ys], [max(sample(H,x,y),7.0) for y in ys], False, 10, (60,60,64), 0.06, V,Fa,Cl)
for y in STREETS_Y:
    xs = np.linspace(STREETS_X[0], STREETS_X[-1], 130)
    ribbon(np.c_[xs, np.full(130,y)], [max(sample(H,x,y),7.0) for x in xs], False, 10, (60,60,64), 0.08, V,Fa,Cl)
make("Roads-col", V, Fa, Cl)

def box(V,F,C_, cx,cy,z0,sx,sy,sz,col):
    b = len(V)
    for dz in (0,sz):
        V.extend([(cx-sx/2,cy-sy/2,z0+dz),(cx+sx/2,cy-sy/2,z0+dz),(cx+sx/2,cy+sy/2,z0+dz),(cx-sx/2,cy+sy/2,z0+dz)])
    F.extend([tuple(b+i for i in f) for f in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]])
    C_.extend([col]*8)
road_pts = np.concatenate([P for _,P,_,_,_ in paths])
V,Fa,Cl = [],[],[]
PALETTE = [(196,182,160),(150,162,176),(170,112,90),(214,206,190),(112,128,142),(188,150,112)]
for i in range(len(STREETS_X)-1):
    for j in range(len(STREETS_Y)-1):
        for u in (0.3,0.7):
            for v in (0.3,0.7):
                x = STREETS_X[i]+130*u; y = STREETS_Y[j]+130*v
                if np.min(np.hypot(*(road_pts-[x,y]).T)) < 34 or sample(H,x,y) < 5: continue
                downtown = math.exp(-(((x-CX)/260)**2 + ((y-CY)/200)**2))
                h = random.uniform(8,20) + downtown*random.uniform(30,120)
                sx, sy = random.uniform(30,42), random.uniform(30,42)
                z0 = sample(H,x,y) - 0.5
                box(V,Fa,Cl, x,y,z0, sx,sy,h, lin(*random.choice(PALETTE)))
                for fz in np.arange(3.0, h-2, 4.0):   # window bands
                    box(V,Fa,Cl, x,y,z0+fz, sx+0.3,sy+0.3,1.7, lin(52,70,92))
                box(V,Fa,Cl, x,y,z0+h, sx*0.4,sy*0.4,3.0, lin(90,90,94))
make("City-col", V, Fa, Cl)

TREE_CHUNKS = {}
def cone(x,y,z,r,h,col,n=6):
    b = len(V)
    for k in range(n):
        a = 2*math.pi*k/n
        V.append((x+r*math.cos(a), y+r*math.sin(a), z)); Cl.append(col)
    V.append((x,y,z+h)); Cl.append(col*1.35)
    Fa.extend([(b+k, b+(k+1)%n, b+n) for k in range(n)])
placed = 0
while placed < 4200:
    x, y = rng.uniform(-2200,2200), rng.uniform(-2100,2200)
    i, j = int((x+HALF)/STEP), int((y+HALF)/STEP)
    h = sample(H,x,y)
    if h < 4 or h > 190 or slope[j,i] > 0.7 or city[j,i] > 0.05 or best[j,i] < 8 or des[j,i] > 0.3: continue
    if np.hypot((x-LX)/420,(y-LY)/260) < 1.1: continue
    if any(abs(x-p[0]) < p[2]*1.2 and abs(y-p[1]) < p[3]*1.2 for p in PADS.values()): continue
    s = rng.uniform(0.7,1.5); z = h-0.4
    V,Fa,Cl = TREE_CHUNKS.setdefault((int((x+HALF)//600), int((y+HALF)//600)), ([],[],[]))
    box(V,Fa,Cl, x,y,z, 0.7*s,0.7*s,2.5*s, lin(84,62,44))
    col = lin(38,int(rng.integers(68,104)),38)
    cone(x,y,z+2.0*s, 3.0*s, 5.0*s, col); cone(x,y,z+4.5*s, 2.2*s, 4.5*s, col)
    placed += 1
TREES = []
for (ci,cj),(V,Fa,Cl) in TREE_CHUNKS.items():
    make("Trees_%d_%d" % (ci,cj), V, Fa, Cl); TREES.append("Trees_%d_%d" % (ci,cj))

# ---------- outer districts ----------
V,Fa,Cl = [],[],[]
def pad(key): p = PADS[key]; return p[0], p[1], PAD_Z[key]
def flat(x0,y0,x1,y1,z,col):
    b = len(V); V.extend([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)]); Fa.append((b,b+1,b+2,b+3)); Cl.extend([lin(*col)]*4)
def house(x,y,z,w,d,h,wall,roof):
    box(V,Fa,Cl, x,y,z-0.4, w,d,h+0.4, lin(*wall))
    b = len(V)
    V.extend([(x-w/2-.4,y-d/2-.4,z+h),(x+w/2+.4,y-d/2-.4,z+h),(x+w/2+.4,y+d/2+.4,z+h),(x-w/2-.4,y+d/2+.4,z+h),(x-w/2,y,z+h+2.6),(x+w/2,y,z+h+2.6)])
    Fa.extend([(b,b+1,b+5,b+4),(b+2,b+3,b+4,b+5),(b+1,b+2,b+5),(b+3,b,b+4)]); Cl.extend([lin(*roof)]*6)
    box(V,Fa,Cl, x,y-d/2,z, 1.3,0.25,2.2, lin(70,45,30))
    for dx in (-w/4, w/4): box(V,Fa,Cl, x+dx,y-d/2,z+1.3, 1.4,0.2,1.1, lin(60,90,120))
# airfield: runway, markings, hangars, control tower
ax_, ay_, az_ = pad("airfield")
flat(ax_-270, ay_-22, ax_+270, ay_+22, az_+0.08, (58,58,62))
for k in range(-12, 13): flat(ax_+k*21-6, ay_-0.6, ax_+k*21+6, ay_+0.6, az_+0.14, (230,230,225))
for k in range(3): house(ax_-150+k*70, ay_+62, az_, 44, 30, 9, (170,176,182), (120,128,140))
box(V,Fa,Cl, ax_+120, ay_+62, az_, 8,8,24, lin(208,204,196)); box(V,Fa,Cl, ax_+120, ay_+62, az_+24, 14,14,5, lin(60,96,130))
# docks: paving, containers, cranes, warehouses, pier
dx_, dy_, dz_ = pad("docks")
flat(dx_-220, dy_-120, dx_+220, dy_+120, dz_+0.05, (120,118,112))
BOX = [(178,62,48),(46,104,150),(214,150,44),(66,128,84),(190,190,186)]
for i in range(9):
    for j in range(3):
        if (i+j) % 4 == 3: continue
        for lvl_ in range(random.randint(1,3)):
            box(V,Fa,Cl, dx_-190+i*22, dy_-60+j*17, dz_+lvl_*2.7, 12.5,5.0,2.6, lin(*random.choice(BOX)))
for k in range(3):
    cx_ = dx_+40+k*65; cy_ = dy_-90
    for ox in (-8,8):
        for oy in (-6,6): box(V,Fa,Cl, cx_+ox, cy_+oy, dz_, 1.6,1.6,30, lin(232,170,30))
    box(V,Fa,Cl, cx_, cy_-12, dz_+30, 4,52,3, lin(232,170,30))
for k in range(3): house(dx_-120+k*90, dy_+80, dz_, 55, 28, 8, (150,120,100), (96,70,62))
box(V,Fa,Cl, dx_-60, dy_-240, -6, 18, 260, 7.2, lin(116,92,66))
# village by Mirror Lake and the farm
vx_, vy_, vz_ = pad("village")
WALLS = [(226,214,190),(196,150,120),(168,188,196),(232,226,214)]
for i in range(4):
    for j in range(4):
        house(vx_-72+i*46, vy_-78+j*50, vz_, 12, 10, 4.2, random.choice(WALLS), random.choice([(150,72,52),(88,78,76)]))
fx_, fy_, fz_ = pad("farm")
for i in range(6):
    flat(fx_-130+i*30, fy_-90, fx_-108+i*30, fy_+20, fz_+0.06, (186,160,62) if i%2 else (118,92,54))
house(fx_-40, fy_+60, fz_, 22, 14, 6, (168,66,50), (80,72,70)); house(fx_+30, fy_+62, fz_, 12, 10, 4, (232,226,214), (150,72,52))
for wx_, wy_ in [(-640,560),(-470,540),(-310,500)]:
    wz_ = sample(H,wx_,wy_)
    box(V,Fa,Cl, wx_,wy_,wz_-1, 2.4,2.4,42, lin(232,234,236))
    box(V,Fa,Cl, wx_,wy_-2.0,wz_+40, 1.2,1.0,36, lin(240,240,240)); box(V,Fa,Cl, wx_,wy_-2.0,wz_+40.0+0.0, 34,1.0,1.2, lin(240,240,240))
make("Districts-col", V, Fa, Cl)

import json
def gd(x, y, z): return [round(float(x),2), round(float(z),2), round(float(-y),2)]
data = {"roads": {n: {"closed": c, "width": w, "points": [gd(x,y,zz) for (x,y),zz in zip(P,z)]} for n,P,z,c,w in paths},
        "coast": [[x, -y] for x,y in COAST],
        "streets_x": [round(v,1) for v in STREETS_X], "streets_z": [round(-v,1) for v in STREETS_Y],
        "lake": {"x": LX, "z": -LY, "rx": 470, "rz": 290, "y": LAKE_Z},
        "places": {k: gd(v[0], v[1], sample(H,v[0],v[1])) for k,v in PADS.items()}}
data["places"]["summit"] = gd(-700, 1100, sample(H,-700,1100))
data["places"]["city"] = gd(CX, CY, sample(H,CX,CY))
with open(ROOT+r"\assets\original_island\kestrel_data.json", "w") as fh: json.dump(data, fh)

# water (separate file, no collision)
a = np.linspace(0, 2*math.pi, 65)[:-1]
lake = [(LX+470*math.cos(t), LY+290*math.sin(t), LAKE_Z) for t in a]
make("LakeWater", lake, [tuple(range(64))], [lin(40,120,140)]*64)

bpy.ops.wm.save_as_mainfile(filepath=ROOT+r"\blender_source\original_island\kestrel_reach.blend")
def export(path, names):
    bpy.ops.object.select_all(action="DESELECT")
    for n in names: bpy.data.objects[n].select_set(True)
    bpy.ops.export_scene.gltf(filepath=ROOT+path, export_format="GLB", use_selection=True, export_apply=True)
export(r"\assets\original_island\kestrel_land.glb", TERRAIN + TREES + ["Roads-col","City-col","Districts-col"])
export(r"\assets\original_island\kestrel_lake.glb", ["LakeWater"])

for area in bpy.context.screen.areas:
    if area.type == "VIEW_3D":
        sp = area.spaces.active; sp.clip_end = 30000
        sp.shading.type = "SOLID"; sp.shading.color_type = "VERTEX"; sp.shading.light = "STUDIO"
        r3 = sp.region_3d; r3.view_location = (0,0,0); r3.view_distance = 6800
        r3.view_perspective = "PERSP"
        from mathutils import Euler
        r3.view_rotation = Euler((math.radians(48),0,math.radians(-8))).to_quaternion()
spawn = None
P, z = paths[0][1], paths[0][2]
k = int(np.argmin(np.hypot(*(P-[-250,-1150]).T)))
print("spawn_godot", float(P[k][0]), float(z[k]+1.5), float(-P[k][1]))
print("peak", float(H.max()), "lakefloor", float(sample(H,LX,LY)), "verts", sum(len(o.data.vertices) for o in bpy.data.objects))
