from PIL import Image, ImageDraw, ImageFont
import os

# iOS AppIcon：1024x1024 全幅方形，圆角由系统裁剪，不画外框。
W = H = 1024
BG   = (13, 27, 46)
WHITE= (232, 241, 251)
GOLD = (255, 209, 71)

BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
REG  = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"

def load(path, size, idx=2):
    try:
        return ImageFont.truetype(path, size, index=idx)
    except Exception:
        return ImageFont.truetype(path, size, index=0)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

# 闪电（经典 bolt 多边形，居中放大）
cx = W // 2
bolt = [
    (cx + 150, 150),
    (cx - 130, 430),
    (cx - 24,  430),
    (cx - 120, 730),
    (cx + 160, 410),
    (cx + 42,  410),
]
d.polygon(bolt, fill=GOLD)

def center_text(y, text, font, fill):
    bb = d.textbbox((0, 0), text, font=font)
    w = bb[2] - bb[0]
    x = (W - w) // 2
    d.text((x, y), text, font=font, fill=fill)

center_text(790, "下载器", load(BOLD, 110), WHITE)

out = os.path.join(os.path.dirname(__file__), "..", "Resources", "Assets.xcassets",
                   "AppIcon.appiconset", "AppIcon-1024.png")
img.save(out)
print("icon saved", img.size, "->", os.path.abspath(out))
