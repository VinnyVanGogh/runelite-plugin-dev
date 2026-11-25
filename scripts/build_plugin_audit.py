#!/usr/bin/env python3
"""Render docs/plugin-audit.md and docs/plugin-audit.html from one data table.

Run from the repo root:  python3 -I scripts/build_plugin_audit.py
Edit ROWS below, rerun, commit both outputs. The two files never drift because
neither is edited by hand.

Status words:
  REPLACED     one of ours does the job today; safe to uninstall (verify in game)
  PENDING      the Board wants it replaced; a task is in flight, not shipped yet
  OVERLAP      one of ours does part of it; keep the original
  NOT COVERED  nothing of ours does this
"""
import html
import sys
from pathlib import Path

CV = "Combat & Skilling Vitals"

# (plugin, kind, status, our plugin, features covered, gaps / task)
ROWS = [
    # ---- Plugin Hub, installed (Board's GroupShip profile, names only) ----
    ("monster-hp-percentage", "Hub", "REPLACED", CV,
     "Monster HP as %, hitpoints or both; separate rules for bosses vs normal NPCs.",
     "None found."),
    ("remaining-casts", "Hub", "REPLACED", CV,
     "Splashing overlay with timer and everything Remaining Casts does (RUNELITE-348, done).",
     "Standalone 'casts left' overlay, separate from splashing, is RUNELITE-436 (in progress). Confirm in game before uninstalling."),
    ("fishing-notifier", "Hub", "REPLACED", CV,
     "Stopped-fishing and spot-moved alerts, catchable-fish icons, fishing badge with session counts (idle alerts).",
     "Unverified: Hub page not re-read for any niche option. Confirm in game."),
    ("rogues-den", "Hub", "PENDING", CV,
     "Nothing shipped yet.", "RUNELITE-464 (in progress): thieving parity."),
    ("varlamore-house-thieving", "Hub", "PENDING", CV,
     "Nothing shipped yet.", "RUNELITE-464 (in progress). MIT licence: credit if code is reused."),
    ("star-calling-assist", "Hub", "PENDING", CV,
     "Nothing shipped yet.",
     "RUNELITE-461 (todo): stars card, next-stars list, click-to-hop. Opt-in Star Miners feed per RUNELITE-360 (config warning, user key, no client.hopToWorld)."),
    ("gotr-leech", "Hub", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo): runecrafting suite."),
    ("guardians-of-the-rift-optimizer", "Hub", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("herblorerecipes", "Hub", "OVERLAP", CV,
     "Herblore skilling badge (RUNELITE-168, done).", "Recipe lookup list not covered. Suggested task S6."),
    ("party-panel", "Hub", "OVERLAP", "GIM Utilities",
     "Member cards, banks, stats and drops over RuneLite Party.",
     "Not a replacement: Party Panel is the generic party UI. Keep it."),
    ("bank-value-tracker", "Hub", "OVERLAP", "Bank Views",
     "Bank grouped by stack-value tiers and alch tiers.", "No value history or over-time tracking. Suggested task S3."),
    ("bank-xp-value", "Hub", "OVERLAP", "Quest Route / GIM Utilities",
     "Banked XP work is planned (task-51ab0f29).", "Not shipped. Suggested task S4 if task-51ab0f29 is not enough."),
    ("bank-tag-layouts", "Hub", "OVERLAP", "Bank Views, Return Sets",
     "Export a setup as a Bank Tag with a layout, written through the Bank Tags API.",
     "No layout editor. Keep the Hub plugin for hand-made layouts."),
    ("bank-tag-generation", "Hub", "OVERLAP", "Bank Views, Return Sets",
     "Generate a bank tag from a combat setup or return set.", "Other generation sources not covered. Unverified against the Hub page."),
    ("tictac7x-charges", "Hub", "OVERLAP", "Return Sets",
     "Return Sets reads charges for a minimum-charge pre-flight check only (planned).",
     "Not a replacement: 100+ charged items. Suggested task S5 for jewellery break alerts."),
    ("birdhouse-status", "Hub", "NOT COVERED", "-", "-", "Farm run timers sit in RUNELITE-363 (blocked)."),
    ("green-thumb", "Hub", "NOT COVERED", "-", "-", "Farming. Same home as birdhouse timers: RUNELITE-363 (blocked)."),
    ("prayer-markers", "Hub", "NOT COVERED", "-", "-", "RUNELITE-363 (blocked). Check R22 before building."),
    ("customizable-xp-drops", "Hub", "NOT COVERED", "-", "-", "Stacked level-ups sit in RUNELITE-337 (todo). Not a full XP-drop customiser."),
    ("quest-helper", "Hub", "NOT COVERED", "Quest Route (complements)",
     "Quest Route plans routes and shop runs and hands paths to Shortest Path.",
     "Quest Helper does step-by-step in-game guidance. Keep it."),
    ("shortest-path", "Hub", "NOT COVERED", "Quest Route (uses it)",
     "Quest Route sends trips to it over PluginMessage.", "Keep it. Ours depends on it."),
    ("fight-cave-waves", "Hub", "NOT COVERED", "-", "-", "Boss mechanics: RUNELITE-360 marks active helpers forbidden (R22)."),
    ("spawnpredictor", "Hub", "NOT COVERED", "-", "-", "R22: do not build."),
    ("dt2-mistake-tracker", "Hub", "NOT COVERED", "-", "-", "R22: boss mechanics, do not build."),
    ("tob-utilities", "Hub", "NOT COVERED", "-", "-", "R22: raid mechanics, do not build."),
    ("tobqol", "Hub", "NOT COVERED", "-", "-", "R22: raid mechanics, do not build."),
    ("vardorvis-projectiles", "Hub", "NOT COVERED", "-", "-", "R22: boss mechanics, do not build."),
    ("totem-fletching", "Hub", "NOT COVERED", "-", "-", "Auburnvale session overlay. Candidate for the skilling badge. Suggested task S7."),
    ("kitten-tracker", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("117hd", "Hub", "NOT COVERED", "-", "-", "GPU renderer, out of scope."),
    ("better-npc-highlight", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("clue-steps", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("corner-tile-indicators", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("fuzzy-bank-search", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("menu-swapper-extended", "Hub", "NOT COVERED", "-", "-", "Menu swaps are R24-sensitive. Not planned."),
    ("slash-swapper", "Hub", "NOT COVERED", "-", "-", "Not planned. Build Guard has an attack-style warning only."),
    ("shift-remapping", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("no-player-use", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("normal-ancient-teleports", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("quick-prayer-preview", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("resizable-chat", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("rl-weather", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("rainbow-rave", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("ultimate-nmz", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("world-location", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("zom-combat-level-muting", "Hub", "NOT COVERED", "-", "-", "Not planned."),
    ("aqp-finder", "Hub", "NOT COVERED", "-", "-", "Unverified: Hub page not read. Not planned."),
    ("catvrat", "Hub", "NOT COVERED", "-", "-", "Unverified: Hub page not read. Not planned."),
    ("eventsapi", "Hub", "NOT COVERED", "-", "-", "Unverified: Hub page not read. Not planned."),
    # ---- RuneLite built-ins the Board is replacing ----
    ("Mining", "Built-in", "PENDING", CV,
     "Mining is in the unified skilling badge today (session counts, XP/h).",
     "Rock/ore highlights and respawn timers: RUNELITE-461 (todo)."),
    ("Blast Mine", "Built-in", "PENDING", CV, "Nothing shipped yet.",
     "Not named in RUNELITE-461's title. Suggested task S1. (Blast Furnace pump checks, RUNELITE-178, are a different feature.)"),
    ("Motherlode Mine", "Built-in", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-461 (todo): Motherlode readouts."),
    ("Woodcutting", "Built-in", "PENDING", CV,
     "Woodcutting in the unified badge; bird nest alerts and Forestry reward summaries.",
     "Full Forestry and woodcutting parity: RUNELITE-451 (in progress)."),
    ("Runecraft", "Built-in", "PENDING", CV,
     "Runecraft in the unified badge; degraded essence pouch capacities.", "RUNELITE-467 (todo): runecrafting suite."),
    ("Kourend Library", "Built-in", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("Pyramid Plunder", "Built-in", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-464 (in progress)."),
    ("Rogues' Den", "Built-in", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-464 (in progress)."),
    ("Timers & Buffs", "Built-in", "PENDING", CV,
     "Own-buff expiry alerts are in the RUNELITE-363 backlog.", "RUNELITE-464 (in progress): thieving buffs."),
    # ---- Board named these Hub plugins, not in the pasted installed list ----
    ("easy-empty", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("zom-dense-essence", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("rc-lap-tracker", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("gotr-autopilot", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.",
     "RUNELITE-467 (todo). Check the name: an autopilot may automate input, which is never built (CLAUDE.md)."),
    ("pneck-reminder", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("rc-pouch-usage", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("immersive-skilling", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("gotr-progress-bar", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
    ("zmi-helper", "Hub (named by Board)", "PENDING", CV, "Nothing shipped yet.", "RUNELITE-467 (todo)."),
]

# Built-ins CV already covers per its README (RUNELITE-346). Not confirmed as enabled.
BUILTIN_ALSO = [
    ("Opponent Information", "Corner target-health panel and PvP stat comparison."),
    ("NPC Aggression Timer", "10-minute countdown and optional safe-zone lines."),
    ("Status Bars", "Side pillars for target health, XP and inventory fill."),
    ("Boosts Information", "Boost drain timer and source label in the skilling badge."),
    ("Idle Notifier", "Activity-aware stopped-gathering and Make-X alerts."),
]

# (id, title, plugin, why, existing task or none)
SUGGESTED = [
    ("S1", "Blast Mine readouts in the skilling badge", CV,
     "Board wants the built-in Blast Mine gone; no task names it.", "none; fold into RUNELITE-461 or file separately"),
    ("S2", "Finish PENDING rows, then re-run this audit", "all",
     "Each PENDING row flips to REPLACED when RUNELITE-451, 461, 464, 467 land.", "RUNELITE-451, 461, 464, 467"),
    ("S3", "Bank value history", "Bank Views", "bank-value-tracker tracks value over time; Bank Views is a snapshot.", "none"),
    ("S4", "Banked XP in the bank", "Quest Route / GIM Utilities", "bank-xp-value has no replacement yet.", "task-51ab0f29"),
    ("S5", "Jewellery break alerts and charge pre-flight", CV + " / Return Sets",
     "Partial answer to tictac7x-charges; RUNELITE-360 Tier 1 #3 and Tier 2 #9.", "none"),
    ("S6", "Herblore recipe lookup", CV, "Covers herblorerecipes.", "none"),
    ("S7", "Totem Fletching session overlay", CV, "RUNELITE-360 #25.", "none"),
    ("S8", "Re-read the Hub pages marked Unverified", "audit", "aqp-finder, catvrat, eventsapi and niche options of fishing-notifier.", "none"),
]

NOTES = [
    "Source of the installed list: the Board pasted the names from `runelite-plugins.sh list GroupShip` (names only). This run read no RuneLite profile, settings or credentials.",
    "Which built-ins are enabled was not readable without secrets. The Board named the built-ins to replace; the rest are listed in the 'also covered' table.",
    "Coverage claims come from our READMEs and RUNELITE-346 / RUNELITE-360 / task titles. No Hub page was re-fetched this run, so 'Unverified' rows are marked.",
    "Nothing was verified in game. Confirm each REPLACED plugin in game before uninstalling it.",
    "The scan RUNELITE-360 lives on branch `staypoint/task-69784206` (docs/research/plugin-idea-scan-2026-11.md), not yet on main.",
]


def uninstall_today():
    return [r for r in ROWS if r[2] == "REPLACED"]


def counts():
    out = {}
    for r in ROWS:
        out[r[2]] = out.get(r[2], 0) + 1
    return out


def md_cell(s):
    return s.replace("|", "\\|")


def pending_rows():
    return [r for r in ROWS if r[2] == "PENDING"]


def md_head():
    c = counts()
    totals = ", ".join(f"{k} {v}" for k, v in c.items())
    return ["# Plugin audit: installed plugins vs ours", "",
            "Generated by `scripts/build_plugin_audit.py` (edit the data there, not here). "
            "Audit date 2026-11-19, task task-a310af5e.", "",
            f"**Totals:** {totals} (of {len(ROWS)}).", ""]


def md_lists():
    o = ["## Uninstall today", "", "These are covered by one of ours now. Confirm in game first.", ""]
    o += [f"- **{r[0]}** -> {r[3]}. {r[5]}" for r in uninstall_today()]
    o += ["", "## Replace-and-uninstall candidates (the Board has said these go)", "",
          "Not uninstallable yet: the task that covers each is still open.", ""]
    o += [f"- **{r[0]}** ({r[1]}) -> {r[3]}: {r[5]}" for r in pending_rows()]
    return o


def md_tables():
    o = ["", "## Audit table", "",
         "| Installed plugin | Kind | Status | Our plugin | Features covered | Gaps / task |",
         "|---|---|---|---|---|---|"]
    o += ["| " + " | ".join(md_cell(x) for x in r) + " |" for r in ROWS]
    o += ["", "## Also covered if you have these built-ins on", "",
          f"{CV} covers these per its README. Not confirmed as enabled on the profile.", "",
          "| Built-in | What we cover |", "|---|---|"]
    o += [f"| {a} | {b} |" for a, b in BUILTIN_ALSO]
    o += ["", "## Gaps as suggested tasks", "",
          "| # | Suggested task | Plugin | Why | Existing task |", "|---|---|---|---|---|"]
    o += ["| " + " | ".join(md_cell(x) for x in s) + " |" for s in SUGGESTED]
    return o


def render_md():
    o = md_head() + md_lists() + md_tables()
    o += ["", "## Method and limits", ""] + [f"- {n}" for n in NOTES] + [""]
    return "\n".join(o)


CSS = """
body{font:15px/1.5 system-ui,sans-serif;margin:0;background:#f6f7f9;color:#1a1d21}
main{max-width:1200px;margin:0 auto;padding:24px}
h1{margin:0 0 4px}h2{margin-top:32px}
.sub{color:#5a6270}
.chips{display:flex;gap:8px;flex-wrap:wrap;margin:16px 0}
.chip{padding:4px 12px;border-radius:999px;border:1px solid #c9ced6;background:#fff;cursor:pointer;font:inherit}
.chip[aria-pressed=true]{background:#1a1d21;color:#fff}
input{padding:6px 10px;border:1px solid #c9ced6;border-radius:6px;min-width:240px;font:inherit}
table{border-collapse:collapse;width:100%;background:#fff;margin-top:8px}
th,td{border:1px solid #e2e5ea;padding:6px 10px;text-align:left;vertical-align:top}
th{background:#eceff3}
.s{font-weight:600;padding:2px 8px;border-radius:4px;white-space:nowrap}
.REPLACED{background:#d4f4dd;color:#0b5a1f}
.PENDING{background:#fdeccd;color:#7a4b00}
.OVERLAP{background:#d9e8fb;color:#0d3f7a}
.NOTCOVERED{background:#e7e9ee;color:#3b4350}
.card{background:#fff;border:1px solid #e2e5ea;border-radius:8px;padding:12px 16px}
@media (prefers-color-scheme:dark){body{background:#14161a;color:#e8eaed}.card,table{background:#1c1f24}
th{background:#262a31}th,td,.card{border-color:#343a43}.chip,input{background:#1c1f24;color:#e8eaed;border-color:#343a43}
.chip[aria-pressed=true]{background:#e8eaed;color:#14161a}.sub{color:#9aa3b0}}
"""

JS = """
const rows=[...document.querySelectorAll('#audit tbody tr')];let f='ALL';
const q=document.getElementById('q');
function apply(){const t=q.value.toLowerCase();rows.forEach(r=>{
 r.hidden=!((f==='ALL'||r.dataset.s===f)&&r.textContent.toLowerCase().includes(t));});}
document.querySelectorAll('.chip').forEach(b=>b.onclick=()=>{
 document.querySelectorAll('.chip').forEach(x=>x.setAttribute('aria-pressed','false'));
 b.setAttribute('aria-pressed','true');f=b.dataset.f;apply();});
q.oninput=apply;
"""


def e(s):
    return html.escape(s)


def badge(st):
    return f'<span class="s {st.replace(" ", "")}">{e(st)}</span>'


def html_row(r):
    return (f'<tr data-s="{e(r[2])}"><td><b>{e(r[0])}</b></td><td>{e(r[1])}</td><td>{badge(r[2])}</td>'
            f"<td>{e(r[3])}</td><td>{e(r[4])}</td><td>{e(r[5])}</td></tr>")


def html_head_lists():
    h = ['<!doctype html><html lang="en"><head><meta charset="utf-8">',
         '<meta name="viewport" content="width=device-width,initial-scale=1">',
         "<title>Plugin audit: installed vs ours</title>", f"<style>{CSS}</style></head><body><main>",
         "<h1>Plugin audit: installed plugins vs ours</h1>",
         '<p class="sub">Audit date 2026-11-19. Names only; no profile settings or credentials were read.</p>',
         '<div class="card"><h2 style="margin-top:0">Uninstall today</h2><p class="sub">Covered by one of ours now. Confirm in game first.</p><ul>']
    h += [f"<li><b>{e(r[0])}</b> &rarr; {e(r[3])}. {e(r[5])}</li>" for r in uninstall_today()]
    h += ["</ul></div>", "<h2>Replace-and-uninstall candidates</h2>",
          '<p class="sub">The Board has said these go. Not uninstallable until the covering task lands.</p><ul>']
    h += [f"<li><b>{e(r[0])}</b> ({e(r[1])}) &rarr; {e(r[3])}: {e(r[5])}</li>" for r in pending_rows()]
    return h


def html_audit_table():
    h = ["</ul>", "<h2>Audit table</h2>", '<div class="chips">',
         f'<button class="chip" data-f="ALL" aria-pressed="true">All ({len(ROWS)})</button>']
    h += [f'<button class="chip" data-f="{e(k)}" aria-pressed="false">{e(k)} ({v})</button>'
          for k, v in counts().items()]
    h += ['<input id="q" placeholder="Filter by name, plugin or task" aria-label="Filter"></div>',
          '<table id="audit"><thead><tr><th>Installed plugin</th><th>Kind</th><th>Status</th><th>Our plugin</th>'
          "<th>Features covered</th><th>Gaps / task</th></tr></thead><tbody>"]
    h += [html_row(r) for r in ROWS]
    return h


def render_html():
    h = html_head_lists() + html_audit_table()
    h += ["</tbody></table>", "<h2>Also covered if you have these built-ins on</h2>",
          f'<p class="sub">{e(CV)} covers these per its README. Not confirmed as enabled.</p><table><tbody>']
    h += [f"<tr><td><b>{e(a)}</b></td><td>{e(b)}</td></tr>" for a, b in BUILTIN_ALSO]
    h += ["</tbody></table>", "<h2>Gaps as suggested tasks</h2><table><thead><tr><th>#</th><th>Suggested task</th>"
          "<th>Plugin</th><th>Why</th><th>Existing task</th></tr></thead><tbody>"]
    h += ["<tr>" + "".join(f"<td>{e(x)}</td>" for x in s) + "</tr>" for s in SUGGESTED]
    h += ["</tbody></table>", "<h2>Method and limits</h2><ul>"]
    h += [f"<li>{e(n).replace('`', '')}</li>" for n in NOTES]
    h += [f"</ul></main><script>{JS}</script></body></html>"]
    return "\n".join(h)


def main():
    root = Path(__file__).resolve().parent.parent
    (root / "docs").mkdir(exist_ok=True)
    (root / "docs" / "plugin-audit.md").write_text(render_md(), encoding="utf-8")
    (root / "docs" / "plugin-audit.html").write_text(render_html(), encoding="utf-8")
    print("wrote docs/plugin-audit.md and docs/plugin-audit.html", file=sys.stderr)


if __name__ == "__main__":
    main()
