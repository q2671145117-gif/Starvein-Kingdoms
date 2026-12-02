"""Project entry point for audited, local sprite-gen operations on supplied assets."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile


COMMANDS = ("unpack-atlas", "compose-atlas", "inspect-motion", "inspect-holds",
            "handed-check", "export-aseprite")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=COMMANDS)
    parser.add_argument("arguments", nargs=argparse.REMAINDER)
    options = parser.parse_args()
    skill = Path(__file__).resolve().parents[1] / "skills" / "sprite-gen"
    python = skill / ".venv" / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    if not python.is_file():
        parser.exit(1, "Missing sprite-gen virtual environment. See .agents/sprite-gen/README.md\n")

    # Start with no inherited account, provider preferences, or network credentials.
    # The audited PNG/manifest commands do not require external executables.
    with tempfile.TemporaryDirectory(prefix="starvein-sprite-gen-") as account:
        env = {name: account for name in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA",
                                          "XDG_CONFIG_HOME", "XDG_DATA_HOME", "TMPDIR", "TEMP", "TMP")}
        env["PATH"] = str(python.parent)
        if os.name == "nt":
            env["SystemRoot"] = os.environ["SystemRoot"]
        command = [str(python), "-I", "-B", "-m", "sprite_gen.cli",
                   options.operation, *options.arguments]
        return subprocess.run(command, env=env, check=False).returncode


if __name__ == "__main__":
    sys.exit(main())
