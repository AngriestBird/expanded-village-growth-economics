#!/usr/bin/env python3
"""Syntax-check every .nut file and run the Squirrel unit tests in tests/.

Needs a standalone Squirrel interpreter. Pass --sq, set SQ or use an interpreter
from PATH. tools/install_squirrel.sh builds the pinned CI version. Note
that `sq` exits 0 even when a script raises, so test success is decided by the
sentinel the test script prints on its way out. Compilation failures do exit
non-zero.
"""

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from check_lang import TAX_PREFIXES, parse_strings, tax_parameters

SENTINEL = "ALL TESTS PASSED"

# Distributions disagree on what to call the interpreter.
SQ_NAMES = ("sq", "sq3", "squirrel3", "squirrel")


def find_interpreter():
    explicit = os.environ.get("SQ")
    if explicit:
        return explicit
    for name in SQ_NAMES:
        found = shutil.which(name)
        if found:
            return found
    return None


def compile_check(sq, repo):
    """Compile each script without running it, to catch syntax errors early."""
    sources = (
        sorted(repo.glob("*.nut"))
        + sorted((repo / "src").rglob("*.nut"))
        + sorted((repo / "tests").rglob("*.nut"))
    )
    failed = []
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "out.cnut"
        for source in sources:
            result = subprocess.run(
                [sq, "-c", "-o", str(out), str(source.relative_to(repo))],
                cwd=repo,
                capture_output=True,
                text=True,
            )
            if result.returncode != 0:
                failed.append(source.relative_to(repo))
                sys.stdout.write(result.stdout)
                sys.stderr.write(result.stderr)

    print(f"Compiled {len(sources)} script(s), {len(failed)} failed.")
    return not failed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sq", type=Path, help="path to the standalone Squirrel interpreter")
    parser.add_argument("--brief", action="store_true", help="omit individual passing checks")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parent.parent
    sq = args.sq.resolve() if args.sq else find_interpreter()
    if not sq:
        print(
            "No Squirrel interpreter found (looked for: "
            + ", ".join(SQ_NAMES)
            + "). Build it with tools/install_squirrel.sh or set SQ=/path/to/sq."
        )
        return 1

    if not shutil.which(str(sq)):
        parser.error(f"Squirrel interpreter is not executable: {sq}")

    if not compile_check(sq, repo):
        return 1

    # Pass string IDs and tax argument counts without writing a generated script.
    strings = parse_strings(repo / "lang" / "english.txt")
    ids = [f"{key}:{len(tax_parameters(text))}" if key.startswith(TAX_PREFIXES) else key
           for key, text in strings.items()]
    result = subprocess.run(
        [sq, "tests/run_tests.nut", *ids], cwd=repo, capture_output=True, text=True
    )
    for line in result.stdout.splitlines(keepends=True):
        if not args.brief or not line.startswith("  ok   "):
            sys.stdout.write(line)
    sys.stderr.write(result.stderr)

    if result.returncode != 0 or SENTINEL not in result.stdout:
        print("Tests failed.")
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
