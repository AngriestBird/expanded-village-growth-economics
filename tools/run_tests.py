#!/usr/bin/env python3
"""Syntax-check every .nut file and run the Squirrel unit tests in tests/.

Needs a standalone Squirrel interpreter. Pass --sq, set SQ or use an interpreter
from PATH. tools/install_squirrel.sh builds the pinned CI version. Note
that `sq` exits 0 even when a script raises, so test success is decided by the
sentinel the test script prints on its way out. Compilation failures do exit
non-zero.

The tests also print rendered Story Book pages. They are compared with
tests/golden/ and formatted through the English templates. Pass --update-golden
to rewrite the fixtures after an intended change.
"""

import argparse
import difflib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from check_lang import TAX_PREFIXES, parse_strings, tax_parameters

SENTINEL = "ALL TESTS PASSED"

# Distributions disagree on what to call the interpreter.
SQ_NAMES = ("sq", "sq3", "squirrel3", "squirrel")

GOLDEN_MARKER = "@golden "

# String codes that take no parameter, besides {} and {P ...}.
COLOR_CODES = {"BLACK", "SILVER", "GOLD", "ORANGE", "LTBLUE", "GREEN", "RED", "BROWN", "PURPLE",
               "YELLOW"}
PARAMETER_TYPES = {"NUM": int, "CARGO_LIST": int, "CURRENCY_LONG": int, "TOWN": int,
                   "COMPANY": int, "DATE_SHORT": int, "RAW_STRING": str}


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
                check=False,
            )
            if result.returncode != 0:
                failed.append(source.relative_to(repo))
                sys.stdout.write(result.stdout)
                sys.stderr.write(result.stderr)

    print(f"Compiled {len(sources)} script(s), {len(failed)} failed.")
    return not failed


def split_golden(stdout):
    """Separate the golden records per page from the output meant for people."""
    pages = {}
    output = []
    for line in stdout.splitlines(keepends=True):
        if line.startswith(GOLDEN_MARKER):
            page, _, record = line[len(GOLDEN_MARKER):].rstrip("\n").partition(" ")
            records = pages.setdefault(page, [])
            if record:
                records.append(record)
        else:
            output.append(line)
    return pages, output


def flatten_parameters(text):
    """List parameters as OpenTTD does: a nested text is followed by its own."""
    for value in text[1:]:
        yield value
        if isinstance(value, list):
            yield from flatten_parameters(value)


def take_parameters(strings, name, params, index):
    """Feed one template from params and return the index of the first unused one."""
    for code in re.findall(r"\{([^{}]*)\}", strings[name]):
        if not code or code in COLOR_CODES or code.startswith("P "):
            continue
        nested = re.fullmatch(r"STRING(\d*)", code)
        if not nested and code not in PARAMETER_TYPES:
            raise ValueError(f"{name}: unknown string code {{{code}}}")
        if index == len(params):
            raise ValueError(f"{name}: no parameter left for {{{code}}}")
        value = params[index]
        index += 1
        if not nested:
            if not isinstance(value, PARAMETER_TYPES[code]):
                expected = PARAMETER_TYPES[code].__name__
                raise ValueError(f"{name}: {{{code}}} expects {expected}, got {value!r}")
            continue
        if not isinstance(value, list):
            raise ValueError(f"{name}: {{{code}}} expects a GSText, got {value!r}")
        end = take_parameters(strings, value[0], params, index)
        wanted = int(nested[1] or 0)
        if end - index != wanted:
            raise ValueError(f"{name}: {{{code}}} needs {value[0]} to take {wanted} "
                             f"parameter(s), it takes {end - index}")
        index = end
    return index


def check_template(strings, text):
    params = list(flatten_parameters(text))
    used = take_parameters(strings, text[0], params, 0)
    if used != len(params):
        raise ValueError(f"{text[0]}: takes {used} parameter(s), got {len(params)}")


def check_golden(pages, strings, golden_dir, update):
    """Check rendered pages against the templates, then compare or rewrite fixtures."""
    if not pages:
        print("FAIL golden: the tests printed no page records")
        return False

    failed = False
    for page, records in pages.items():
        if not records:
            failed = True
            print(f"FAIL golden {page}: the page has no elements")
        for number, record in enumerate(records, 1):
            try:
                check_template(strings, json.loads(record.partition(" ")[2]))
            except ValueError as error:
                failed = True
                print(f"FAIL template {page} element {number}: {error}")

    fixtures = {path.stem: path for path in golden_dir.glob("*.txt")}
    if update:
        if failed:
            print("Golden fixtures not updated: fix the failures above first.")
            return False
        golden_dir.mkdir(exist_ok=True)
        for page, records in pages.items():
            text = "".join(f"{record}\n" for record in records)
            (golden_dir / f"{page}.txt").write_text(text, encoding="utf-8")
        for page in sorted(fixtures.keys() - pages.keys()):
            fixtures[page].unlink()
            print(f"Removed unused golden fixture {page}.txt")
        print(f"Wrote {len(pages)} golden fixture(s).")
        return True

    changed = False
    for page in sorted(pages.keys() | fixtures.keys()):
        if page not in fixtures:
            changed = True
            print(f"FAIL golden {page}: missing fixture")
        elif page not in pages:
            changed = True
            print(f"FAIL golden {page}: unused fixture, no test renders this page")
        else:
            expected = fixtures[page].read_text(encoding="utf-8").splitlines()
            if expected != pages[page]:
                changed = True
                print(f"FAIL golden {page}: page differs from its fixture")
                diff = difflib.unified_diff(expected, pages[page], f"tests/golden/{page}.txt",
                                            "rendered", lineterm="")
                print("\n".join(diff))

    if failed or changed:
        # A template failure blocks --update-golden, so only suggest it otherwise
        if not failed:
            print("After an intended change, run: python3 tools/run_tests.py --update-golden")
        return False
    print(f"Checked {len(pages)} golden page(s).")
    return True


def language_keys(strings):
    """List the keys for the GSText stub, which checks tax parameters against the templates."""
    return [f"{key}:{','.join(tax_parameters(text))}" if key.startswith(TAX_PREFIXES) else key
            for key, text in strings.items()]


def play_release(sq, repo, source):
    """Play a game that loads source like OpenTTD does. Returns its save, or None if it fails."""
    keys = language_keys(parse_strings(source / "lang" / "english.txt"))
    result = subprocess.run(
        [sq, str(repo / "tests" / "record_save.nut"), str(repo / "tests"), *keys],
        cwd=source, capture_output=True, text=True, check=False
    )
    if result.stderr or not result.stdout.startswith("return {"):
        print(f"FAIL {source} does not play on its own:\n{result.stdout}{result.stderr}")
        return None
    return result.stdout


def record_save(sq, repo, source):
    """Keep the save of a release as a fixture."""
    save = play_release(sq, repo, source)
    if save is None:
        return 1
    version = (source / "src" / "version.nut").read_text(encoding="utf-8")
    name = ".".join(re.findall(r"SELF_(?:MAJOR|MINOR|PATCH)VERSION\s+<-\s+(\d+)", version))
    path = repo / "tests" / "saves" / f"{name}.nut"
    path.parent.mkdir(exist_ok=True)
    path.write_text(save, encoding="utf-8")
    print(f"Wrote {path.relative_to(repo)}")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sq", type=Path, help="path to the standalone Squirrel interpreter")
    parser.add_argument("--brief", action="store_true", help="omit individual passing checks")
    parser.add_argument("--update-golden", action="store_true",
                        help="rewrite tests/golden/ from the rendered pages")
    parser.add_argument("--record-save", type=Path, metavar="SOURCE",
                        help="write tests/saves/<version>.nut with the release checked out in SOURCE")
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

    if args.record_save:
        return record_save(sq, repo, args.record_save.resolve())

    # The unit tests load every file themselves, which would hide a missing require in src/main.nut
    if play_release(sq, repo, repo) is None:
        return 1

    strings = parse_strings(repo / "lang" / "english.txt")
    result = subprocess.run(
        [sq, "tests/run_tests.nut", *language_keys(strings)],
        cwd=repo, capture_output=True, text=True, check=False
    )
    pages, output = split_golden(result.stdout)
    for line in output:
        # The sentinel is printed last, after the golden checks have passed too
        if line.rstrip("\n") == SENTINEL:
            continue
        if not args.brief or not line.startswith("  ok   "):
            sys.stdout.write(line)
    sys.stderr.write(result.stderr)

    if result.returncode != 0 or SENTINEL not in result.stdout:
        print("Tests failed. Golden pages were not checked.")
        return 1

    if not check_golden(pages, strings, repo / "tests" / "golden", args.update_golden):
        print("Tests failed.")
        return 1

    print(SENTINEL)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
