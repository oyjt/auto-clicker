"""Extract one version from CHANGELOG.md; fail before releasing undocumented builds."""
from pathlib import Path
import re
import sys


def release_notes(changelog, version):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError("Expected a version in X.Y.Z format (no v prefix).")
    sections = re.split(r"(?=^## \[)", changelog, flags=re.MULTILINE)
    matches = [section.strip() for section in sections
               if section.startswith(f"## [{version}]")]
    if len(matches) != 1:
        raise ValueError(f"CHANGELOG.md must contain exactly one ## [{version}] section.")
    notes = matches[0]
    if not any(line.strip() and not line.startswith("#") for line in notes.splitlines()[1:]):
        raise ValueError(f"CHANGELOG.md has no release notes for {version}.")
    number = tuple(map(int, version.split(".")))
    if number >= (1, 5, 0):
        sections = re.split(r"^### (.+)$", notes, flags=re.MULTILINE)
        if sections[1::2] != ["改进", "Changes"]:
            raise ValueError(f"{version} needs ### 改进 followed by ### Changes.")
        zh, en = [re.findall(r"^- (.*)$", body, re.MULTILINE) for body in sections[2::2]]
        if not zh or len(zh) != len(en):
            raise ValueError(f"{version} needs matching Chinese and English bullet lists.")
        categories = {"新增": "Added", "优化": "Improved", "修复": "Fixed"}
        for chinese, english in zip(zh, en):
            if number >= (1, 10, 2):
                kind, _, chinese = chinese.partition("：")
                label, _, english = english.partition(": ")
                if categories.get(kind) != label:
                    raise ValueError(f"Check the bilingual categories for {version}.")
            if (not re.search(r"[\u4e00-\u9fff]", chinese) or not re.search(r"[A-Za-z]", english)
                    or re.search(r"[\u4e00-\u9fff]", english)):
                raise ValueError(f"Check the language of each release note for {version}.")
    return notes + "\n"


if __name__ == "__main__":
    try:
        if len(sys.argv) != 2:
            raise ValueError("Usage: python3 scripts/release-notes.py X.Y.Z")
        changelog = Path(__file__).resolve().parent.parent / "CHANGELOG.md"
        print(release_notes(changelog.read_text(encoding="utf-8"), sys.argv[1]), end="")
    except (OSError, ValueError) as error:
        sys.exit(str(error))
