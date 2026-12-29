import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("release_notes", Path(__file__).with_name("release-notes.py"))
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ReleaseNotesTests(unittest.TestCase):
    def test_extracts_only_the_requested_version(self):
        changelog = "# Changelog\n\n## [Unreleased]\n\n- Future\n\n## [1.2.3] - 2026-11-07\n\n### Fixed\n\n- A fix\n\n## [1.2.2]\n\n- Older\n"
        self.assertEqual(module.release_notes(changelog, "1.2.3"),
                         "## [1.2.3] - 2026-11-07\n\n### Fixed\n\n- A fix\n")

    def test_bilingual_release_notes(self):
        header = "## [1.5.0] - 2026-12-27\n"
        zh = "### 改进\n\n- 修复窗口布局。\n"
        en = "### Changes\n\n- Fixed window layout.\n"
        notes = header + zh + en
        self.assertEqual(module.release_notes(notes, "1.5.0"), notes)
        for body in [zh, en, en + zh, zh + "### Changes\n", zh + en + "- Extra\n",
                     zh + en.replace("Fixed window layout.", "修复 macOS 布局。"),
                     zh.replace("修复窗口布局。", "Fixed layout.") + en]:
            with self.subTest(body=body), self.assertRaises(ValueError):
                module.release_notes(header + body, "1.5.0")

    def test_update_categories(self):
        notes = "## [1.10.2]\n### 改进\n- 修复：窗口布局。\n### Changes\n- Fixed: Window layout.\n"
        self.assertEqual(module.release_notes(notes, "1.10.2"), notes)
        for bad in [notes.replace("Fixed", "Added"), notes.replace("修复：", ""),
                    notes.replace("窗口布局。", "Layout"), notes.replace("Window layout.", "")]:
            with self.assertRaises(ValueError):
                module.release_notes(bad, "1.10.2")

    def test_rejects_invalid_missing_empty_and_duplicate_versions(self):
        for changelog, version in [
            ("## [1.2.3]\n- Change", "v1.2.3"),
            ("## [1.2.3]\n- Change", "../1.2.3"),
            ("## [Unreleased]\n- Change", "1.2.3"),
            ("## [1.2.3]\n\n### Added\n", "1.2.3"),
            ("## [1.2.3]\n- One\n## [1.2.3]\n- Two", "1.2.3"),
        ]:
            with self.subTest(changelog=changelog, version=version):
                with self.assertRaises(ValueError):
                    module.release_notes(changelog, version)


if __name__ == "__main__":
    unittest.main()
