"""Run the pinned Forge doctor with an empty account and project context."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--codex-images", action="store_true",
                        help="declare the current host's image generation and editing tools")
    parser.add_argument("--json", action="store_true", help="print the official JSON report")
    args = parser.parse_args()
    skills = Path(__file__).resolve().parents[1] / "skills"
    doctor = skills / "generate2dmedia/scripts/forge_doctor.py"
    with tempfile.TemporaryDirectory(prefix="starvein-forge-") as temporary:
        # Build an allowlist from scratch. Even read-only upstream diagnostics check
        # provider variables and the per-user config if those are visible.
        paths = [str(Path(sys.executable).parent)]
        for tool in ("ffmpeg", "ffprobe"):
            binary = shutil.which(tool)
            if binary:
                paths.append(str(Path(binary).resolve().parent))
        env = {
            "PATH": os.pathsep.join(dict.fromkeys(paths)),
            "HOME": temporary, "USERPROFILE": temporary,
            "APPDATA": temporary, "LOCALAPPDATA": temporary,
            "XDG_CONFIG_HOME": temporary, "XDG_STATE_HOME": temporary,
            "TMPDIR": temporary, "TEMP": temporary, "TMP": temporary,
        }
        if os.name == "nt":
            env["SystemRoot"] = os.environ["SystemRoot"]
        command = [sys.executable, "-B", "-s", "-E", str(doctor), "--no-exec",
                   "--skills-root", str(skills), "--project-dir", temporary,
                   "--host-tools", "image_gen,image_edit" if args.codex_images else "none"]
        if args.json:
            command.append("--json")
        return subprocess.run(command, env=env, cwd=temporary, check=False).returncode


if __name__ == "__main__":
    sys.exit(main())
