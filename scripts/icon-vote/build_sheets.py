"""One contact sheet PNG per plugin from opts/ (run build.py first)."""
import json, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.environ.get("ICON_VOTE_DATA", os.path.expanduser("~/Documents/dev/plugin-icons-src/vote"))
os.makedirs(HERE, exist_ok=True)
counts = json.load(open(os.path.join(HERE, "counts.json")))
os.makedirs(os.path.join(HERE, "sheets"), exist_ok=True)

def slug(name):
    return "".join(c if c.isalnum() else "-" for c in name.lower()).strip("-").replace("--", "-")

try:
    font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 22)
    title = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 30)
except OSError:
    font = title = ImageFont.load_default()

TW, TH, COLS, PAD = 200, 250, 4, 16
for name, n in counts.items():
    rows = (n + COLS - 1) // COLS
    W, H = PAD + COLS * (TW + PAD), 70 + rows * (TH + PAD) + PAD
    img = Image.new("RGBA", (W, H), (30, 30, 30, 255))
    d = ImageDraw.Draw(img)
    d.text((PAD, 20), f"{name}: vote for an icon number", fill=(236, 235, 230), font=title)
    for i in range(1, n + 1):
        r, c = divmod(i - 1, COLS)
        x, y = PAD + c * (TW + PAD), 70 + r * (TH + PAD)
        d.rounded_rectangle((x, y, x + TW, y + TH), 12, fill=(45, 45, 43))
        big = Image.open(os.path.join(HERE, f"opts/{slug(name)}-{i}.png")).convert("RGBA").resize((128, 128), Image.NEAREST)
        img.alpha_composite(big, (x + (TW - 128) // 2, y + 12))
        d.rounded_rectangle((x + 30, y + 148, x + TW - 30, y + 196), 6, fill=(40, 40, 40))
        small = Image.open(os.path.join(HERE, f"opts/{slug(name)}-{i}-s.png")).convert("RGBA")
        img.alpha_composite(small, (x + 60, y + 164))
        img.alpha_composite(small.resize((32, 32), Image.NEAREST), (x + 110, y + 156))
        label = f"Icon {i}"
        w = d.textlength(label, font=font)
        d.text((x + (TW - w) / 2, y + 208), label, fill=(236, 235, 230), font=font)
    img.convert("RGB").save(os.path.join(HERE, f"sheets/{slug(name)}.png"))
print("sheets:", len(counts))
