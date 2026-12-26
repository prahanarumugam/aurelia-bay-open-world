"""Generates crisp coastal road-sign, banner, and checkered barrel textures."""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = r"c:\Users\Prahan\Documents\MyOffice\gta\assets\textures\props"
os.makedirs(OUT, exist_ok=True)

def load_font(size):
    for p in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\arial.ttf", r"C:\Windows\Fonts\calibrib.ttf"):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

# 1. SPEED LIMIT 30 sign (weathered warm off-white)
img = Image.new("RGB", (256, 320), (226, 222, 208))
d = ImageDraw.Draw(img)
d.rectangle([10, 10, 246, 310], outline=(30, 32, 36), width=10)
d.text((128, 56), "SPEED", fill=(28, 30, 34), font=load_font(44), anchor="mm")
d.text((128, 106), "LIMIT", fill=(28, 30, 34), font=load_font(44), anchor="mm")
d.text((128, 214), "30", fill=(26, 28, 32), font=load_font(128), anchor="mm")
img.save(os.path.join(OUT, "sign_speed_30.png"))

# 2. Blue Parking (P) sign
img = Image.new("RGB", (256, 256), (26, 78, 146))
d = ImageDraw.Draw(img)
d.rectangle([10, 10, 246, 246], outline=(238, 238, 232), width=10)
d.text((128, 134), "P", fill=(244, 244, 238), font=load_font(176), anchor="mm")
img.save(os.path.join(OUT, "sign_parking.png"))

# 3. Coastal vertical heraldic banner (cream, crimson, warm gold emblem)
img = Image.new("RGB", (256, 512), (234, 228, 212))
d = ImageDraw.Draw(img)
d.rectangle([0, 0, 256, 92], fill=(168, 38, 42))
d.rectangle([0, 420, 256, 512], fill=(168, 38, 42))
d.rectangle([104, 0, 152, 512], fill=(168, 38, 42))
d.rectangle([0, 218, 256, 294], fill=(168, 38, 42))
d.ellipse([78, 206, 178, 306], fill=(224, 172, 48), outline=(112, 26, 28), width=6)
img.save(os.path.join(OUT, "banner_coastal.png"))

# 4. Red & white checkered hazard barrel wrap
img = Image.new("RGB", (256, 256), (232, 228, 220))
d = ImageDraw.Draw(img)
tile = 64
for y in range(0, 256, tile):
    for x in range(0, 256, tile):
        if ((x // tile) + (y // tile)) % 2 == 0:
            d.rectangle([x, y, x + tile, y + tile], fill=(196, 36, 34))
img.save(os.path.join(OUT, "barrel_checkers.png"))

# 5. Coastal Cafe / Billboard sign
img = Image.new("RGB", (512, 256), (24, 62, 102))
d = ImageDraw.Draw(img)
d.rectangle([12, 12, 500, 244], outline=(238, 198, 92), width=8)
d.text((256, 96), "AURELIA BAY", fill=(246, 244, 236), font=load_font(62), anchor="mm")
d.text((256, 172), "COASTAL BOULEVARD", fill=(238, 198, 92), font=load_font(34), anchor="mm")
img.save(os.path.join(OUT, "billboard_coastal.png"))

# 6. Beach Restaurant Awning stripes (warm terracotta & cream)
img = Image.new("RGB", (256, 256), (236, 228, 212))
d = ImageDraw.Draw(img)
for x in range(0, 256, 64):
    d.rectangle([x, 0, x + 32, 256], fill=(182, 58, 42))
img.save(os.path.join(OUT, "awning_stripes.png"))

print("PROP_TEXTURES_DONE:", sorted(os.listdir(OUT)))
