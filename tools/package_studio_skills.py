#!/usr/bin/env python3
"""Package the six selected studio skills and their portable supporting files."""

import argparse
from pathlib import Path
import re
import zipfile

SKILLS = (
    "godot-gdscript", "godot-input", "game-feel",
    "pixel-art-fundamentals", "sprite-animation", "godot-testing",
)
SUPPORT = (
    "docs/ART_DIRECTION.md", "docs/STUDIO_SKILLS.md",
    "tools/package_studio_skills.py", "tests/test_studio_skills.py",
)


def package(root, output):
    root = Path(root).resolve()
    output = Path(output).resolve()
    files = set()
    for name in SKILLS:
        folder = root / ".github/skills" / name
        skill = folder / "SKILL.md"
        text = skill.read_text(encoding="utf-8")
        frontmatter = re.match(r"\A---\n(.*?)\n---\n", text, re.DOTALL)
        if not frontmatter:
            raise ValueError(f"missing YAML frontmatter: {skill}")
        fields = frontmatter.group(1)
        declared = re.search(r"^name: ([a-z0-9-]+)$", fields, re.MULTILINE)
        description = re.search(r"^description: (.+)$", fields, re.MULTILINE)
        if not declared or declared.group(1) != name or not description:
            raise ValueError(f"invalid skill name or description: {skill}")
        if len(description.group(1)) > 1024:
            raise ValueError(f"skill description exceeds 1024 characters: {skill}")
        for file in folder.rglob("*"):
            if "__pycache__" in file.parts or file.suffix == ".pyc" or file.name == ".DS_Store":
                continue
            if file.is_symlink():
                raise ValueError(f"skill pack cannot contain symlinks: {file}")
            if file.is_file():
                files.add(file)
    files.update(root / name for name in SUPPORT)
    for file in files:
        if not file.is_file() or file.is_symlink() or not file.resolve().is_relative_to(root):
            raise ValueError(f"missing or unsafe skill-pack file: {file}")
        if file.suffix == ".md":
            for target in re.findall(r"\[[^\]]+\]\(([^)]+)\)", file.read_text(encoding="utf-8")):
                if "://" in target or target.startswith("#"):
                    continue
                linked = (file.parent / target.split("#", 1)[0]).resolve()
                if linked not in files:
                    raise ValueError(f"local reference is not packaged: {file}: {target}")
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for file in sorted(files):
            entry = zipfile.ZipInfo(file.relative_to(root).as_posix(), (1980, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            entry.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(entry, file.read_bytes(), compresslevel=9)
    return output


def main():
    root = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=root / "shift-happens-starter-skills.zip")
    args = parser.parse_args()
    try:
        output = package(root, args.output)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print(f"Packaged {len(SKILLS)} skills: {output} ({output.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
