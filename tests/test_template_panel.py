#!/usr/bin/env python3
"""Tests for the template panel module and sidebarPosition wiring.

Run: python3 -m unittest tests/test_template_panel.py
"""
import os
import re
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
NEW_PLUGIN = os.path.join(ROOT, "scripts", "new-plugin.sh")
sys.path.insert(0, os.path.join(ROOT, "template", "core", "tools"))
import hub_ready  # noqa: E402


def read_text(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


class TemplatePanelModuleTest(unittest.TestCase):
    def scaffold(self, tmp, modules):
        target = os.path.join(tmp, "sample-panel-plugin")
        cmd = [
            "bash",
            NEW_PLUGIN,
            "Sample Panel",
            "--dir",
            target,
            "--author",
            "Template Test",
            "--runelite",
            "1.13.6",
            "--no-git",
        ]
        if modules:
            cmd.extend(["--with", modules])
        res = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(res.returncode, 0, msg=res.stdout + res.stderr)
        return target

    def test_panel_module_scaffolds_cleanly_with_other_modules(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = self.scaffold(tmp, "overlay,stats,pure-logic,storage,report-bug,panel")
            pkg_main = os.path.join(repo, "src", "main", "java", "com", "templatetest", "samplepanel")
            pkg_test = os.path.join(repo, "src", "test", "java", "com", "templatetest", "samplepanel")

            for path in (
                os.path.join(pkg_main, "SamplePanelPanel.java"),
                os.path.join(pkg_main, "SamplePanelSidebarButton.java"),
                os.path.join(pkg_test, "SamplePanelSidebarButtonTest.java"),
            ):
                self.assertTrue(os.path.isfile(path), msg="missing " + path)

            plugin_src = read_text(os.path.join(pkg_main, "SamplePanelPlugin.java"))
            config_src = read_text(os.path.join(pkg_main, "SamplePanelConfig.java"))
            readme = read_text(os.path.join(repo, "README.md"))

            # No leftover injection markers.
            for text in (plugin_src, config_src, readme):
                self.assertNotIn("__INJECT_", text)

            # Duplicate imports from combining report-bug + panel are deduplicated.
            imports = [
                line.strip()
                for line in plugin_src.splitlines()
                if line.strip().startswith("import ") and line.strip().endswith(";")
            ]
            self.assertEqual(len(imports), len(set(imports)), msg="duplicate imports: %s" % imports)
            self.assertIn("import net.runelite.client.events.ConfigChanged;", imports)
            self.assertIn("onSidebarConfigChanged(ConfigChanged event)", plugin_src)
            self.assertIn("sidebarButton.add(config.sidebarPosition());", plugin_src)
            self.assertIn("sidebarButton.remove();", plugin_src)

            # Config key exists in @ConfigGroup and has expected metadata.
            self.assertIn("@ConfigGroup", config_src)
            self.assertIn('keyName = "sidebarPosition"', config_src)
            self.assertIn('name = "Sidebar position"', config_src)
            self.assertIn("import net.runelite.client.config.Range;", config_src)
            self.assertIn("SamplePanelSidebarButton.DEFAULT_PRIORITY", config_src)

            # README documents the key and hub_ready verifies it cleanly.
            self.assertIn("`sample-panel.sidebarPosition`", readme)
            keys, groups = hub_ready.config_keys(repo)
            self.assertIn("sidebarPosition", keys)
            self.assertIn("sidebarPosition", hub_ready.named_keys(readme, groups))
            self.assertEqual(hub_ready.check_config(repo), [])

            # Token budget passes and stays well under 190k.
            tok = subprocess.run(
                [sys.executable, os.path.join(repo, "tools", "tokens.py"), "--check"],
                cwd=repo,
                capture_output=True,
                text=True,
            )
            self.assertEqual(tok.returncode, 0, msg=tok.stdout + tok.stderr)

            # All added panel module sources and tests are pure ASCII and reflection-free.
            for path in (
                os.path.join(pkg_main, "SamplePanelPanel.java"),
                os.path.join(pkg_main, "SamplePanelSidebarButton.java"),
                os.path.join(pkg_test, "SamplePanelSidebarButtonTest.java"),
            ):
                data = read_text(path)
                self.assertTrue(data.isascii(), msg="non-ASCII in " + path)
                self.assertIsNone(re.search(r"java\.lang\.reflect|getDeclared|Class\.forName", data))

    def test_scaffold_without_panel_omits_sidebar_position_and_passes_hub_ready(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = self.scaffold(tmp, "overlay")
            readme = read_text(os.path.join(repo, "README.md"))
            self.assertNotIn("sidebarPosition", readme)
            self.assertNotIn("__INJECT_", readme)
            self.assertEqual(hub_ready.check_config(repo), [])


if __name__ == "__main__":
    unittest.main()
