import os
import numpy as np
from PIL import Image

OUT_DIR = r"c:\Users\Prahan\Documents\MyOffice\gta\assets\textures"
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 512

def tileable_noise(size, scale, seed=0):
    rng = np.random.default_rng(seed)
    grid = rng.random((scale, scale), dtype=np.float32)
    y = np.linspace(0, scale, size, endpoint=False)
    x = np.linspace(0, scale, size, endpoint=False)
    yi = np.floor(y).astype(np.int32)
    xi = np.floor(x).astype(np.int32)
    yf = (y - yi)[:, None]
    xf = (x - xi)[None, :]
    # Smoothstep
    yf = yf * yf * (3 - 2 * yf)
    xf = xf * xf * (3 - 2 * xf)
    y0 = yi % scale
    y1 = (yi + 1) % scale
    x0 = xi % scale
    x1 = (xi + 1) % scale
    c00 = grid[np.ix_(y0, x0)]
    c10 = grid[np.ix_(y0, x1)]
    c01 = grid[np.ix_(y1, x0)]
    c11 = grid[np.ix_(y1, x1)]
    nx0 = c00 * (1 - xf) + c10 * xf
    nx1 = c01 * (1 - xf) + c11 * xf
    return nx0 * (1 - yf) + nx1 * yf

def fbm(size, octaves=(4, 8, 16, 32, 64), weights=(0.35, 0.25, 0.2, 0.12, 0.08), seed=42):
    acc = np.zeros((size, size), dtype=np.float32)
    for i, (s, w) in enumerate(zip(octaves, weights)):
        acc += tileable_noise(size, s, seed + i * 17) * w
    acc = (acc - acc.min()) / (acc.max() - acc.min() + 1e-6)
    return acc

def height_to_normal(h, strength=2.5):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    dz = np.ones_like(h)
    length = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    nx = (-dx / length) * 0.5 + 0.5
    ny = (dy / length) * 0.5 + 0.5
    nz = (dz / length) * 0.5 + 0.5
    rgb = np.stack([nx, ny, nz], axis=-1)
    return (np.clip(rgb, 0, 1) * 255).astype(np.uint8)

def save_rgb(name, arr):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(OUT_DIR, name))

def save_gray(name, arr):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, name))

def save_normal(name, h, strength=2.5):
    Image.fromarray(height_to_normal(h, strength), mode="RGB").save(os.path.join(OUT_DIR, name))

# 1. Asphalt
n1 = fbm(SIZE, (8, 16, 32, 64, 128), (0.2, 0.2, 0.2, 0.2, 0.2), seed=1)
rng = np.random.default_rng(10)
grain = rng.normal(0.0, 0.04, (SIZE, SIZE)).astype(np.float32)
asphalt_h = np.clip(n1 * 0.6 + grain + 0.2, 0, 1)
base = 0.13 + asphalt_h * 0.11
asphalt_rgb = np.stack([base * 0.98, base * 0.99, base * 1.03], axis=-1)
save_rgb("asphalt_albedo.png", asphalt_rgb)
save_gray("asphalt_rough.png", 0.72 + (1.0 - n1) * 0.2)
save_normal("asphalt_normal.png", asphalt_h, 3.0)

# 2. Sidewalk concrete tiles
n_sw = fbm(SIZE, (4, 8, 16, 32, 64), seed=2)
y_idx, x_idx = np.mgrid[0:SIZE, 0:SIZE]
seam = ((y_idx % 128) < 3) | ((x_idx % 128) < 3)
tile_id = ((y_idx // 128) * 7 + (x_idx // 128) * 13) % 5
tile_var = (tile_id - 2) * 0.015
sw_base = 0.56 + n_sw * 0.14 + tile_var
sw_base = np.where(seam, sw_base * 0.55, sw_base)
sw_rgb = np.stack([sw_base * 1.01, sw_base * 1.0, sw_base * 0.96], axis=-1)
sw_h = np.where(seam, n_sw * 0.2, 0.5 + n_sw * 0.5)
save_rgb("sidewalk_albedo.png", sw_rgb)
save_gray("sidewalk_rough.png", np.where(seam, 0.95, 0.76 + (1.0 - n_sw) * 0.16))
save_normal("sidewalk_normal.png", sw_h, 4.0)

# 3. Grass / Park turf
n_g1 = fbm(SIZE, (4, 8, 16, 32, 64), seed=3)
n_g2 = fbm(SIZE, (16, 32, 64, 128), (0.25, 0.25, 0.25, 0.25), seed=33)
gr_r = 0.18 + n_g1 * 0.10 + n_g2 * 0.05
gr_g = 0.34 + n_g1 * 0.16 + n_g2 * 0.08
gr_b = 0.12 + n_g1 * 0.05
save_rgb("grass_albedo.png", np.stack([gr_r, gr_g, gr_b], axis=-1))
save_gray("grass_rough.png", 0.85 + n_g2 * 0.12)
save_normal("grass_normal.png", n_g2, 3.5)

# 4. Concrete (architectural)
n_c = fbm(SIZE, (4, 8, 16, 32, 64), seed=4)
c_base = 0.62 + n_c * 0.14
c_seam = ((y_idx % 256) < 2) | ((x_idx % 128) < 2)
c_base = np.where(c_seam, c_base * 0.72, c_base)
save_rgb("concrete_albedo.png", np.stack([c_base * 1.0, c_base * 0.98, c_base * 0.94], axis=-1))
save_gray("concrete_rough.png", 0.70 + (1.0 - n_c) * 0.22)
save_normal("concrete_normal.png", np.where(c_seam, 0.2, 0.5 + n_c * 0.4), 3.0)

# 5. Brick facade
n_b = fbm(SIZE, (8, 16, 32, 64), (0.25, 0.25, 0.25, 0.25), seed=5)
brick_h = 32
brick_w = 64
row = y_idx // brick_h
offset = (row % 2) * (brick_w // 2)
bx = (x_idx + offset) % brick_w
by = y_idx % brick_h
mortar = (by < 3) | (bx < 3)
b_id = (row * 17 + ((x_idx + offset) // brick_w) * 31) % 7
b_tint = (b_id - 3) * 0.025
br_r = np.where(mortar, 0.68, 0.52 + b_tint + n_b * 0.10)
br_g = np.where(mortar, 0.66, 0.26 + b_tint * 0.6 + n_b * 0.06)
br_b = np.where(mortar, 0.62, 0.20 + b_tint * 0.5 + n_b * 0.05)
save_rgb("brick_albedo.png", np.stack([br_r, br_g, br_b], axis=-1))
save_gray("brick_rough.png", np.where(mortar, 0.94, 0.78 + n_b * 0.14))
save_normal("brick_normal.png", np.where(mortar, 0.15, 0.65 + n_b * 0.35), 4.5)

# 6. Glass curtain wall facade (skyscraper)
n_gl = fbm(SIZE, (4, 8, 16), (0.5, 0.3, 0.2), seed=6)
cell_w, cell_h = 64, 64
gx = x_idx % cell_w
gy = y_idx % cell_h
mullion = (gx < 4) | (gy < 6)
panel_id = ((y_idx // cell_h) * 11 + (x_idx // cell_w) * 23) % 9
panel_var = (panel_id - 4) * 0.015
# Subtle interior gradient inside each window
grad = (1.0 - (gy / cell_h)) * 0.12
gl_r = np.where(mullion, 0.14, 0.12 + panel_var + n_gl * 0.06 + grad * 0.5)
gl_g = np.where(mullion, 0.16, 0.22 + panel_var + n_gl * 0.08 + grad * 0.7)
gl_b = np.where(mullion, 0.19, 0.32 + panel_var + n_gl * 0.10 + grad)
save_rgb("glass_facade_albedo.png", np.stack([gl_r, gl_g, gl_b], axis=-1))
save_gray("glass_facade_rough.png", np.where(mullion, 0.52, 0.09 + n_gl * 0.05))
save_normal("glass_facade_normal.png", np.where(mullion, 0.85, 0.45), 3.0)

# 7. Emissive skyscraper window mask (subtle warm/cool office lights)
rng_w = np.random.default_rng(77)
lit = np.zeros((SIZE // cell_h, SIZE // cell_w), dtype=np.float32)
lit_mask_vals = rng_w.random(lit.shape)
lit = np.where(lit_mask_vals > 0.62, 1.0, 0.0).astype(np.float32)
lit_full = np.repeat(np.repeat(lit, cell_h, axis=0), cell_w, axis=1)
lit_full = np.where(mullion, 0.0, lit_full)
warm_r = lit_full * 1.0
warm_g = lit_full * 0.86
warm_b = lit_full * 0.62
save_rgb("glass_facade_emissive.png", np.stack([warm_r, warm_g, warm_b], axis=-1))

print("TEXTURES_GENERATED:", sorted(os.listdir(OUT_DIR)))
