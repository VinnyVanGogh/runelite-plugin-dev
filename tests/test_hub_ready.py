#!/usr/bin/env python3
"""Tests for template/core/tools/hub_ready.py. Run: python3 -m unittest tests/test_hub_ready.py"""
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "template", "core", "tools"))
import hub_ready  # noqa: E402

CONFIG = '''@ConfigGroup("demo")
public interface DemoConfig extends Config {
	String GROUP = "demo";
	@ConfigItem(keyName = "enabled", name = "Enabled", description = "x")
	default boolean enabled() { return true; }
	@ConfigItem(keyName = "showTotal", name = "Show", description = "x")
	default boolean showTotal() { return true; }
}
'''
PANEL = 'class DemoPanel { void b() { tabs.addTab("Loot Log", x); new MaterialTab("Stats", g, p); } }\n'


class Repo:
    def __init__(self, tmp):
        self.root = tmp
        self.clock = 1_700_000_000
        self.git("init", "-q")

    def git(self, *a, when=None):
        env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t",
                   GIT_COMMITTER_EMAIL="t@t")
        if when:
            env["GIT_COMMITTER_DATE"] = env["GIT_AUTHOR_DATE"] = "%d +0000" % when
        subprocess.run(["git", *a], cwd=self.root, env=env, check=True, capture_output=True)

    def write(self, rel, text="x"):
        p = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(text)

    def commit(self, *files):
        self.clock += 1000
        for f in files:
            self.git("add", f)
        self.git("commit", "-q", "-m", "c", when=self.clock)


class HubReadyTest(unittest.TestCase):
    def setUp(self):
        self._t = tempfile.TemporaryDirectory()
        self.addCleanup(self._t.cleanup)
        self.r = Repo(self._t.name)
        self.cfg = "src/main/java/p/DemoConfig.java"
        self.panel = "src/main/java/p/DemoPanel.java"
        self.r.write(self.cfg, CONFIG)
        self.r.write(self.panel, PANEL)
        self.r.commit(self.cfg, self.panel)

    def good(self):
        self.r.write("docs/images/loot-log.png")
        self.r.write("docs/images/stats.png")
        self.r.write("README.md", "![a](docs/images/loot-log.png)\n![b](docs/images/stats.png)\n"
                     "| Key | What |\n| --- | --- |\n| `enabled` | on |\n| `demo.showTotal` | x |\n")
        self.r.commit("docs/images/loot-log.png", "docs/images/stats.png", "README.md")

    def test_ready_when_everything_current(self):
        self.good()
        self.assertEqual(hub_ready.run(self.r.root), [])
        self.assertEqual(hub_ready.main([self.r.root, "--quiet"]), 0)

    def test_image_older_than_ui_change_fails(self):
        self.good()
        self.r.write(self.panel, PANEL + "// redraw\n")
        self.r.commit(self.panel)
        problems = hub_ready.run(self.r.root)
        self.assertEqual(sum("older than the last UI change" in p for p in problems), 2)
        self.assertEqual(hub_ready.main([self.r.root, "--quiet"]), 1)

    def test_image_in_same_commit_as_ui_change_passes(self):
        self.r.write(self.panel, PANEL + "// redraw\n")
        self.r.write("docs/images/loot-log.png")
        self.r.write("docs/images/stats.png")
        self.r.write("README.md", "![a](docs/images/loot-log.png)\n")
        self.r.commit(self.panel, "docs/images/loot-log.png", "docs/images/stats.png", "README.md")
        self.assertEqual(hub_ready.run(self.r.root), [])

    def test_retaken_image_passes_again(self):
        self.good()
        self.r.write(self.panel, PANEL + "// redraw\n")
        self.r.commit(self.panel)
        self.r.write("docs/images/loot-log.png", "new")
        self.r.write("docs/images/stats.png", "new")
        self.r.commit("docs/images/loot-log.png", "docs/images/stats.png")
        self.assertEqual(hub_ready.run(self.r.root), [])

    def test_non_ui_change_does_not_stale_images(self):
        self.good()
        self.r.write("src/main/java/p/Math.java", "class Math {}")
        self.r.commit("src/main/java/p/Math.java")
        self.assertEqual(hub_ready.run(self.r.root), [])

    def test_missing_referenced_image_fails(self):
        self.good()
        self.r.write("README.md", "![gone](docs/images/hero.png)\n![remote](https://x.io/a.png)\n")
        self.r.commit("README.md")
        problems = hub_ready.run(self.r.root)
        self.assertTrue(any("hero.png" in p and "does not exist" in p for p in problems))
        self.assertFalse(any("x.io" in p for p in problems))

    def test_unknown_config_key_fails(self):
        self.good()
        self.r.write("README.md", "| Key | x |\n| --- | --- |\n| `showTotl` | typo |\n| `demo.gone` | y |\n"
                     "![a](docs/images/loot-log.png)\n")
        self.r.commit("README.md")
        problems = hub_ready.run(self.r.root)
        self.assertTrue(any("'showTotl'" in p for p in problems))
        self.assertTrue(any("'gone'" in p for p in problems))

    def test_prose_backticks_without_group_are_not_keys(self):
        self.good()
        self.r.write("README.md", "Run `./gradlew run` and open `Settings`.\n![a](docs/images/loot-log.png)\n")
        self.r.commit("README.md")
        self.assertEqual(hub_ready.run(self.r.root), [])

    def test_tab_without_screenshot_fails(self):
        self.good()
        os.remove(os.path.join(self.r.root, "docs/images/stats.png"))
        self.r.git("rm", "-q", "--cached", "docs/images/stats.png")
        self.r.write("README.md", "![a](docs/images/loot-log.png)\n")
        self.r.commit("README.md")
        problems = hub_ready.run(self.r.root)
        self.assertEqual(len(problems), 1)
        self.assertIn("tab 'Stats'", problems[0])

    def test_uncommitted_ui_change_counts_as_now(self):
        self.good()
        self.r.write(self.panel, PANEL + "// wip\n")
        self.assertTrue(any("older than the last UI change" in p for p in hub_ready.run(self.r.root)))

    def test_not_a_directory(self):
        self.assertEqual(hub_ready.main(["/nonexistent/path/xyz"]), 2)


if __name__ == "__main__":
    unittest.main()
