"""Build the public plugin icon vote page from round 1 + round 2 sources."""
import json, os, shutil, html
from PIL import Image

SRC = os.environ.get("ICON_SRC", os.path.expanduser("~/Documents/dev/plugin-icons-src"))
HERE = os.environ.get("ICON_VOTE_DATA", os.path.expanduser("~/Documents/dev/plugin-icons-src/vote"))
os.makedirs(HERE, exist_ok=True)
MANIFEST = os.path.join(HERE, "round1-manifest.json")
OUT = os.path.join(HERE, "opts")

# round-2 folder -> display name (round-1 names come from the picker manifest)
R2 = {"bank-views": "Bank Views", "build-guard": "Build Guard", "combat-vitals": "Combat & Skilling Vitals",
      "discord-runner": "Discord Runner", "gim-utilities": "GIM Utilities", "group-shopping": "Group Shopping",
      "player-compare": "Player Compare", "quest-route": "Quest Route", "return-sets": "Return Sets",
      "skill-boosts": "Skill Boosts"}

def slug(name):
    return "".join(c if c.isalnum() else "-" for c in name.lower()).strip("-").replace("--", "-")

r1files = {f.split("-")[1]: f for f in os.listdir(SRC) if f.startswith("exec-") and f.endswith(".png")}
plugins = {}
# Round-1 options the Board ranked in the picker; plugins not listed keep all of round 1.
KEEP = {"Bank Views": [1], "Combat & Skilling Vitals": [1], "Return Sets": [1], "Discord Runner": [2],
        "Group Shopping": [8], "Quest Route": [1, 2], "Skill Boosts": [1, 2]}
for name, opts in json.load(open(MANIFEST)).items():
    for o in opts:
        f = r1files.get(o["id"])
        if f and (name not in KEEP or o["n"] in KEEP[name]):
            plugins.setdefault(name, []).append({"src": os.path.join(SRC, f), "round": 1, "inUse": o["inUse"]})
r2 = os.path.join(SRC, "round2")
for folder in sorted(os.listdir(r2)) if os.path.isdir(r2) else []:
    d = os.path.join(r2, folder)
    if not os.path.isdir(d):
        continue
    name = R2.get(folder, folder.replace("-", " ").title())
    for f in sorted((x for x in os.listdir(d) if x.endswith(".png")), key=lambda x: int(x.split(".")[0])):
        plugins.setdefault(name, []).append({"src": os.path.join(d, f), "round": 2, "inUse": False})

shutil.rmtree(OUT, ignore_errors=True)
os.makedirs(OUT)
counts, sections = {}, []
for name in sorted(plugins):
    tiles = []
    for i, o in enumerate(plugins[name], 1):
        rel = f"opts/{slug(name)}-{i}.png"
        shutil.copyfile(o["src"], os.path.join(HERE, rel))
        small = rel.replace(".png", "-s.png")
        Image.open(o["src"]).convert("RGBA").resize((16, 16), Image.LANCZOS).save(os.path.join(HERE, small))
        tag = '<span class="tag">current</span>' if o["inUse"] else ""
        tiles.append(f'<figure><img class="big" src="{rel}" alt="{html.escape(name)} icon {i}">'
                     f'<div class="side" title="RuneLite sidebar size"><img class="s1" src="{small}" alt=""><img class="s2" src="{small}" alt=""></div>'
                     f'<figcaption>Icon {i}{tag}</figcaption></figure>')
    counts[name] = len(plugins[name])
    sections.append(f'<section><h2>{html.escape(name)} <small>{len(tiles)} options</small></h2><div class="grid">{"".join(tiles)}</div></section>')

page = f"""<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Plugin icon vote</title><style>
:root{{color-scheme:light dark;--bg:#f6f5f2;--fg:#1d1d1b;--mut:#6b6a66;--card:#fff;--line:#e3e1dc;--acc:#b5651d}}
@media (prefers-color-scheme:dark){{:root{{--bg:#141413;--fg:#ecebe6;--mut:#9a9893;--card:#1f1f1d;--line:#2e2e2b;--acc:#e3a35c}}}}
body{{margin:0;background:var(--bg);color:var(--fg);font:16px/1.5 system-ui,sans-serif}}
main{{max-width:1100px;margin:0 auto;padding:32px 20px 64px}}
h1{{font-size:28px;margin:0 0 8px}} .how{{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px 20px;margin:16px 0 32px}}
.how ol{{margin:8px 0 0;padding-left:20px}} section{{margin:0 0 40px}} h2{{font-size:20px;margin:0 0 12px}} h2 small{{color:var(--mut);font-weight:400;font-size:14px}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:14px}}
figure{{margin:0;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px;text-align:center}}
img.big{{width:128px;height:128px;image-rendering:pixelated;display:block;margin:0 auto 8px}}
.side{{display:flex;gap:12px;align-items:center;justify-content:center;background:#282828;border-radius:6px;padding:6px;margin:0 0 8px}}
.side img{{image-rendering:pixelated}} .s1{{width:16px;height:16px}} .s2{{width:32px;height:32px}}
figcaption{{font-weight:600}} .tag{{display:inline-block;margin-left:6px;font-size:11px;font-weight:600;color:var(--acc);border:1px solid var(--acc);border-radius:99px;padding:0 6px}}
</style></head><body><main><h1>Plugin icon vote</h1>
<div class="how"><strong>How to vote</strong><ol><li>Look through each plugin's options below. Each one has a number.</li>
<li>In Discord, vote in that plugin's poll for the icon number you like best.</li><li>The dark strip under each icon shows it at RuneLite sidebar size (16px) and at 2x.</li><li>"current" marks the icon in use today. Polls close in 7 days.</li></ol></div>
{"".join(sections)}</main></body></html>"""
open(os.path.join(HERE, "index.html"), "w").write(page)
json.dump(counts, open(os.path.join(HERE, "counts.json"), "w"), indent=1)
print(json.dumps(counts), sum(counts.values()), "icons")
