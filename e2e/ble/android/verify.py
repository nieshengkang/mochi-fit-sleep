"""Compile and run the isolated synthetic Android probe on a local JDK."""

import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent


def main() -> None:
    sources = sorted(ROOT.glob("src/*.java")) + sorted(ROOT.glob("test/*.java"))
    with TemporaryDirectory(dir=ROOT) as output:
        subprocess.run(
            ["javac", "-encoding", "UTF-8", "-Xlint:all", "-Werror", "-d", output, *sources],
            check=True,
        )
        subprocess.run(["java", "-cp", output, "mochi.probe.android.ProbeTest"], check=True)


if __name__ == "__main__":
    main()
