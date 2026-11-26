#!/usr/bin/env python3
"""Gate a Plugin Hub submission on a current README and fresh screenshots.

A README that describes last version's panel, or a screenshot of an overlay
that has since been redrawn, is the cheapest thing for a reviewer to catch and
the most embarrassing once the PR is public. This fails until three things hold:

  1. Every local image the README / SETUP.md references exists, and none is
     older than the last commit touching UI code (a class whose name contains
     Panel or Overlay under src/main/java).
  2. Every config key the README names exists as a keyName in a @ConfigGroup
     interface. A README names a key as `<group>.<key>` in backticks, or in the
     first column of a table headed Key / keyName / Config key.
  3. Every panel tab (addTab("Name", ...) or new MaterialTab("Name", ...)) has
     a screenshot: an image under docs/images whose file name contains the
     tab's slug (tab "Loot Log" -> loot-log.png, panel-loot_log.png, ...).

Usage:
  python3 tools/hub_ready.py <repo>     # default: the plugin this file is in
  python3 tools/hub_ready.py <repo> --quiet

Exit 0 when ready, 1 with a numbered fix list otherwise. Image age comes from
git (last commit touching the file); an uncommitted file uses its mtime.
"""
import argparse
import os
import re
import subprocess
import sys

SRC = "src/main/java"
DOCS = ("README.md", "SETUP.md")
IMAGE_EXT = (".png", ".jpg", ".jpeg", ".gif", ".webp")
UI_NAME = re.compile(r"(Panel|Overlay)", re.I)

MD_IMAGE = re.compile(r"!\[[^\]]*\]\(\s*<?([^)\s>]+)")
HTML_IMAGE = re.compile(r"<img\b[^>]*?\bsrc=[\"']([^\"']+)[\"']", re.I)
KEY_NAME = re.compile(r"keyName\s*=\s*\"([^\"]+)\"")
GROUP_CONST = re.compile(r"String\s+GROUP\s*=\s*\"([^\"]+)\"")
GROUP_ANNOT = re.compile(r"@ConfigGroup\(\s*\"([^\"]+)\"")
TAB = re.compile(r"(?:\.addTab\(|new\s+MaterialTab\()\s*\"([^\"]+)\"")
BACKTICK = re.compile(r"`([^`\n]+)`")
KEY_HEADERS = {"key", "keyname", "config key", "config"}


def slug(text):
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def java_files(repo):
    root = os.path.join(repo, SRC)
    for d, _, names in os.walk(root):
        for n in names:
            if n.endswith(".java"):
                yield os.path.join(d, n)


def git_time(repo, rel):
    """Seconds since epoch of the file's last change: git when clean, else mtime."""
    path = os.path.join(repo, rel)
    try:
        dirty = subprocess.run(["git", "status", "--porcelain", "--", rel], cwd=repo,
                               capture_output=True, text=True, check=True).stdout.strip()
        if not dirty:
            out = subprocess.run(["git", "log", "-1", "--format=%ct", "--", rel], cwd=repo,
                                 capture_output=True, text=True, check=True).stdout.strip()
            if out:
                return int(out)
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    return int(os.path.getmtime(path))


def doc_images(repo):
    """{doc: [relative image paths]} for local images only."""
    found = {}
    for doc in DOCS:
        p = os.path.join(repo, doc)
        if not os.path.isfile(p):
            continue
        text = read(p)
        refs = MD_IMAGE.findall(text) + HTML_IMAGE.findall(text)
        local = [r.split("#")[0].split("?")[0] for r in refs if not re.match(r"[a-z]+:|//", r)]
        found[doc] = [os.path.normpath(r) for r in local if r]
    return found


def latest_ui_change(repo):
    """(time, relative path) of the newest panel/overlay class change, or (0, None)."""
    ui = [os.path.relpath(f, repo) for f in java_files(repo) if UI_NAME.search(os.path.basename(f))]
    return max(((git_time(repo, rel), rel) for rel in ui), default=(0, None))


def check_images(repo, images):
    """Missing images, and images older than the newest UI code change."""
    problems = []
    ui_time, ui_file = latest_ui_change(repo)
    for doc, refs in images.items():
        for ref in refs:
            if not os.path.isfile(os.path.join(repo, ref)):
                problems.append("%s references %s but the file does not exist: add it or remove the reference" % (doc, ref))
            elif ui_file and git_time(repo, ref) < ui_time:
                problems.append("%s is older than the last UI change (%s): retake the screenshot for this version"
                                % (ref, ui_file))
    return problems


def config_keys(repo):
    keys, groups = set(), set()
    for f in java_files(repo):
        text = read(f)
        if "@ConfigGroup" not in text:
            continue
        keys.update(KEY_NAME.findall(text))
        groups.update(GROUP_CONST.findall(text) + GROUP_ANNOT.findall(text))
    return keys, groups


def table_key_cells(text):
    """Backticked/plain first-column cells of any table whose header names a key column."""
    cells, col = [], None
    for line in text.splitlines():
        if not line.lstrip().startswith("|"):
            col = None
            continue
        parts = [c.strip() for c in line.strip().strip("|").split("|")]
        if col is None:
            col = key_column(parts)
        elif col < len(parts) and not set("".join(parts)) <= set("-: "):
            cells.append(parts[col].strip("` "))
    return [c for c in cells if c]


def key_column(header):
    """Index of the key column in a table header row, or None."""
    for i, c in enumerate(header):
        if c.strip("` ").lower() in KEY_HEADERS:
            return i
    return None


def named_keys(text, groups):
    named = set()
    for tok in BACKTICK.findall(text):
        head, _, tail = tok.partition(".")
        if tail and head in groups:
            named.add(tail)
    for cell in table_key_cells(text):
        head, _, tail = cell.partition(".")
        named.add(tail if tail and head in groups else cell)
    return named


def check_config(repo):
    keys, groups = config_keys(repo)
    problems = []
    for doc in DOCS:
        p = os.path.join(repo, doc)
        if not os.path.isfile(p):
            continue
        for k in sorted(named_keys(read(p), groups)):
            if k not in keys:
                problems.append("%s names config key '%s' which is not a keyName in any @ConfigGroup interface: "
                                "fix the doc or the key" % (doc, k))
    return problems


def panel_tabs(repo):
    tabs = []
    for f in java_files(repo):
        for name in TAB.findall(read(f)):
            if name not in tabs:
                tabs.append(name)
    return tabs


def check_tabs(repo):
    tabs = panel_tabs(repo)
    imgs = []
    idir = os.path.join(repo, "docs", "images")
    if os.path.isdir(idir):
        imgs = [slug(n) for n in os.listdir(idir) if n.lower().endswith(IMAGE_EXT)]
    return ["panel tab '%s' has no screenshot: save one as docs/images/%s.png"
            % (t, re.sub(r"[^a-z0-9]+", "-", t.lower()).strip("-"))
            for t in tabs if not any(slug(t) in i for i in imgs)]


def run(repo):
    images = doc_images(repo)
    return check_images(repo, images) + check_config(repo) + check_tabs(repo)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("repo", nargs="?", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    ap.add_argument("--quiet", action="store_true")
    args = ap.parse_args(argv)
    if not os.path.isdir(args.repo):
        print("hub_ready: not a directory: %s" % args.repo, file=sys.stderr)
        return 2
    problems = run(args.repo)
    if not problems:
        if not args.quiet:
            print("hub_ready: README, SETUP and screenshots are current")
        return 0
    print("hub_ready: NOT READY for Hub submission. Fix list:")
    for i, p in enumerate(problems, 1):
        print("  %d. %s" % (i, p))
    return 1


if __name__ == "__main__":
    sys.exit(main())
