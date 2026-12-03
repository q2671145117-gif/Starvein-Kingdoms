#!/usr/bin/env python3
"""Package one committed Godot project snapshot without its development library."""

import argparse
from collections import Counter, deque
from fnmatch import fnmatchcase
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tarfile
import tempfile
import zipfile


REPO = Path(__file__).resolve().parents[1]
ZIP_ROOT = "Starvein-Kingdoms"
ZIP_MARKER = b"Starvein Kingdoms slim Godot source v1"
PROJECT_FILES = ("project.godot", "default_bus_layout.tres", "export_presets.cfg")
RUNTIME_ROOTS = ("assets", "resources", "scenes", "scripts")
DEV_PREVIEWS = ("scenes/dev/", "scripts/dev/")
SOURCE_SUFFIXES = {".gd", ".gdshader", ".gdshaderinc", ".godot", ".tres", ".tscn"}
RESOURCE_PATH = re.compile(r'''["']\*?res://([^"'\r\n]+)["']''')
UID_LOAD = re.compile(r'''(?:preload|load|exists)\s*\(\s*["']uid://[^"']+["']''')
PORTRAITS = "assets/ui/recruit_portraits"


def git_args(*args):
    return ["git", "-C", str(REPO), *args]


def commit_for(ref):
    return subprocess.check_output(
        git_args("rev-parse", "--verify", "--end-of-options", f"{ref}^{{commit}}"),
        text=True,
    ).strip()


def read_file(archive, member):
    if not member.isfile():
        raise ValueError(f"Expected a regular tracked file: {member.name}")
    with archive.extractfile(member) as source:
        return source.read()


def is_runtime(path):
    return path.partition("/")[0] in RUNTIME_ROOTS


def dependencies(archive, members, included):
    """Follow every literal path from the kept runtime source, including UI styles."""
    pending = deque(sorted(included))

    def include(path, owner):
        if path not in members:
            raise ValueError(f"Missing dependency {path!r} from {owner}")
        if path in included:
            return
        if not path.startswith("starvein-ui/"):
            raise ValueError(f"Dependency outside the runtime allowlist: {path!r} from {owner}")
        included.add(path)
        pending.append(path)
        for suffix in (".import", ".uid"):
            sidecar = path + suffix
            if sidecar in members:
                included.add(sidecar)

    while pending:
        owner = pending.popleft()
        if PurePosixPath(owner).suffix not in SOURCE_SUFFIXES:
            continue
        content = read_file(archive, members[owner]).decode("utf-8")
        if UID_LOAD.search(content):
            raise ValueError(f"UID-only load needs a checked resource path in {owner}")
        for path in sorted(set(RESOURCE_PATH.findall(content))):
            if "%s" in path or path.endswith("/"):
                if not is_runtime(path):
                    raise ValueError(f"Dynamic dependency must use a runtime root: {path!r} from {owner}")
                pattern = path.replace("%s", "*") + ("*" if path.endswith("/") else "")
                if not any(fnmatchcase(candidate, pattern) for candidate in included):
                    raise ValueError(f"No runtime files match {path!r} from {owner}")
            else:
                include(path, owner)
    return included


def check_generated_paths(archive, members, included):
    """Check the roster-derived visual profiles and portrait-catalog file paths."""
    roster = {
        PurePosixPath(path).stem for path in included
        if PurePosixPath(path).parent.as_posix() == "resources/units" and path.endswith(".tres")
    }
    portraits = set()
    for era in ("knight", "magic", "legendary"):
        catalog = f"{PORTRAITS}/{era}.json"
        if catalog not in included:
            raise ValueError(f"Missing portrait catalog {catalog}")
        entries = json.loads(read_file(archive, members[catalog]))
        for unit, entry in entries.items():
            image = f"{PORTRAITS}/{entry['file']}"
            if image not in included:
                raise ValueError(f"Missing portrait {image!r} for {unit} in {catalog}")
            if unit in portraits:
                raise ValueError(f"Duplicate portrait registration for {unit} in {catalog}")
            portraits.add(unit)
    for unit in sorted(roster):
        profile = f"resources/visuals/units/{unit}.tres"
        if profile not in included or unit not in portraits:
            raise ValueError(f"Missing visual profile or portrait for roster unit {unit}")
    return len(roster)


def output_path(path):
    if path.is_symlink():
        raise ValueError(f"Output cannot be a symbolic link: {path}")
    output = path.resolve()
    if output.is_relative_to(REPO):
        tracked = subprocess.check_output(git_args(
            "--literal-pathspecs", "ls-files", "-z", "--", output.relative_to(REPO).as_posix(),
        ))
        if tracked:
            raise ValueError(f"Output cannot replace a tracked path: {output}")
    if output.exists():
        with zipfile.ZipFile(output) as previous:
            if previous.comment != ZIP_MARKER:
                raise ValueError(f"Output already exists and is not a slim source ZIP: {output}")
    return output


def write_zip(archive, members, included, output):
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=output.parent, prefix=".slim-", suffix=".tmp", delete=False) as stage:
        stage_path = Path(stage.name)
    try:
        with zipfile.ZipFile(stage_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as package:
            package.comment = ZIP_MARKER
            for path in sorted(included):
                entry = zipfile.ZipInfo(f"{ZIP_ROOT}/{path}")
                entry.create_system = 3
                entry.external_attr = 0o100644 << 16
                package.writestr(entry, read_file(archive, members[path]),
                                 compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
        stage_path.replace(output)
    finally:
        stage_path.unlink(missing_ok=True)


def package_commit(commit, output):
    selected_trees = (*PROJECT_FILES, *RUNTIME_ROOTS, "starvein-ui")
    with tempfile.TemporaryFile() as source:
        subprocess.run(git_args("archive", "--format=tar", commit, "--", *selected_trees),
                       stdout=source, check=True)
        source.seek(0)
        with tarfile.open(fileobj=source, mode="r:") as archive:
            members = {member.name: member for member in archive if not member.isdir()}
            ignored = tuple(path.removesuffix(".gdignore") for path in members
                            if is_runtime(path) and path.endswith("/.gdignore"))
            excluded = ignored + DEV_PREVIEWS
            included = {path for path in members if path in PROJECT_FILES or (
                is_runtime(path) and not path.startswith(excluded) and not path.endswith("/.gitkeep"))}
            dependencies(archive, members, included)
            roster_count = check_generated_paths(archive, members, included)
            write_zip(archive, members, included, output)
            counts = Counter(path.partition("/")[0] for path in included)
            return {
                "commit": commit,
                "zip": str(output),
                "root": ZIP_ROOT,
                "files": len(included),
                "raw_bytes": sum(members[path].size for path in included),
                "zip_bytes": output.stat().st_size,
                "roster_profiles_and_portraits": roster_count,
                "files_by_top_level_path": dict(sorted(counts.items())),
                "ignored_asset_directories": sorted(ignored),
                "excluded_developer_previews": list(DEV_PREVIEWS),
                "ui_file_paths": sorted(path for path in included if path.startswith("starvein-ui/")),
            }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", default="HEAD", help="Git commit, tag, or branch to package (default HEAD)")
    parser.add_argument("--output", required=True, type=Path,
                        help="Output ZIP path (may replace a previous slim source ZIP)")
    args = parser.parse_args()
    if args.output.suffix.lower() != ".zip":
        parser.error("--output must end with .zip")
    try:
        summary = package_commit(commit_for(args.ref), output_path(args.output))
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError, tarfile.TarError,
            zipfile.BadZipFile) as error:
        print(f"Packaging failed: {error}", file=sys.stderr)
        return 1
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
