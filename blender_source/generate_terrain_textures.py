import os
import numpy as np
from PIL import Image

OUT_DIR = r"c:\Users\Prahan\Documents\MyOffice\gta\assets\textures"
SIZE = 512

def tileable_noise(size, scale, seed=0):
    rng = np.random.default_rng(seed)
    grid = rng.random((scale, scale), dtype=np.float32)
    y = np.linspace(0, scale, size, endpoint=False)
    x = np.linspace(0, scale, size, endpoint=False)
    yi = np.floor(y).astype(np.int32)
    xi = np.floor(x).astype(np.int32)
    yf = (y - yi)[:, None]; yf = yf * yf * (3 - 2 * yf)
    xf = (x - xi)[None, :]; xf = xf * xf * (3 - 2 * xf)
    y0, y1 = yi % scale, (yi + 1) % scale
    x0, x1 = xi % scale, (xi + 1) % scale
    c00 = grid[np.ix_(y0, x0)]; c10 = grid[np.ix_(y0, x1)]
    c01 = grid[np.ix_(y1, x0)]; c11 = grid[np.ix_(y1, x1)]
    return (c00 * (1 - xf) + c10 * xf) * (1 - yf) + (c01 * (1 - xf) + c11 * xf) * yf

def fbm(size, octaves=(4, 8, 16, 32, 64), seed=1):
    acc = np.zeros((size, size), dtype=np.float32)
    w = 0.5
    tot = 0.0
    for i, s in enumerate(octaves):
        acc += tileable_noise(size, s, seed + i * 29) * w
        tot += w; w *= 0.5
    acc /= tot
    return (acc - acc.min()) / (acc.max() - acc.min() + 1e-6)

def save_rgb(name, arr):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(OUT_DIR, name))

def save_normal(name, h, strength=3.0):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    dz = np.ones_like(h)
    ln = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
    rgb = np.stack([(-dx / ln) * 0.5 + 0.5, (dy / ln) * 0.5 + 0.5, (dz / ln) * 0.5 + 0.5], axis=-1)
    save_rgb(name, rgb)

# 1. Warm coastal sand with wind ripples
y_idx, x_idx = np.mgrid[0:SIZE, 0:SIZE]
n_s = fbm(SIZE, (8, 16, 32, 64), seed=11)
ripples = 0.5 + 0.5 * np.sin((y_idx / SIZE) * (2.0 * np.pi) * 10.0 + n_s * 3.2)
sh = np.clip(ripples * 0.45 + n_s * 0.55, 0, 1)
sand_rgb = np.stack([0.76 + sh * 0.14, 0.67 + sh * 0.12, 0.47 + sh * 0.10], axis=-1)
save_rgb("sand_albedo.png", sand_rgb)
save_normal("sand_normal.png", sh, 2.8)

# 2. Granite / mountain cliff rock
n_r1 = fbm(SIZE, (4, 8, 16, 32, 64), seed=22)
n_r2 = 1.0 - np.abs(2.0 * fbm(SIZE, (8, 16, 32), seed=25) - 1.0)
rh = np.clip(n_r1 * 0.55 + n_r2 * 0.45, 0, 1)
rb = 0.28 + rh * 0.26
rock_rgb = np.stack([rb * 1.02, rb * 0.99, rb * 0.94], axis=-1)
save_rgb("rock_albedo.png", rock_rgb)
save_normal("rock_normal.png", rh, 4.8)

# 3. Arid Mojave desert sandstone/dirt
n_d = fbm(SIZE, (4, 8, 16, 32, 64), seed=33)
strata = 0.5 + 0.5 * np.sin((y_idx / SIZE) * (2.0 * np.pi) * 6.0 + n_d * 2.5)
dh = np.clip(n_d * 0.72 + strata * 0.28, 0, 1)
des_rgb = np.stack([0.62 + dh * 0.20, 0.45 + dh * 0.16, 0.26 + dh * 0.11], axis=-1)
save_rgb("desert_albedo.png", des_rgb)
save_normal("desert_normal.png", dh, 3.6)

print("NEW_TERRAIN_TEXTURES_OK")
