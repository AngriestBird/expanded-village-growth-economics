#!/usr/bin/env python3
"""Check translation files against the master english.txt.

Fail on orphaned keys or mismatched tax display parameters. Missing keys
are reported, since OpenTTD falls back to the master language for those.
"""

import glob
import os
import re
import sys

KEY_RE = re.compile(r'#?\s*(STR_\w+)\s*:')
TAX_PREFIXES = ('STR_SB_WELCOME_TAX', 'STR_SB_TAX_', 'STR_STATISTICS_TAX_')


def parse_strings(path, include_commented=False):
    strings = {}
    try:
        with open(path, encoding='utf-8') as f:
            for line in f:
                s = line.strip()
                m = KEY_RE.match(s)
                if not m or (s.startswith('#') and not include_commented):
                    continue
                key = m.group(1)
                if key.startswith(TAX_PREFIXES) and key in strings:
                    sys.exit(f"{path}: duplicate {key}")
                strings[key] = s[m.end():]
    except (OSError, UnicodeError) as exc:
        sys.exit(f"Cannot read {path}: {exc}")
    return strings


def tax_parameters(text):
    return [token for token in re.findall(r'\{([^{}]+)\}', text)
            if token not in ('SILVER', 'BLACK', 'ORANGE')]


def main():
    lang_dir = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', 'lang'))
    master = os.path.join(lang_dir, 'english.txt')
    known = parse_strings(master, include_commented=True)
    active_master = parse_strings(master)

    failed = False
    for path in sorted(glob.glob(os.path.join(lang_dir, '*.txt'))):
        name = os.path.basename(path)
        if name == 'english.txt':
            continue
        strings = parse_strings(path)
        orphans = sorted(strings.keys() - known.keys())
        missing = sorted(active_master.keys() - strings.keys())
        for key in sorted(strings.keys() & active_master.keys()):
            if key.startswith(TAX_PREFIXES):
                expected = tax_parameters(active_master[key])
                actual = tax_parameters(strings[key])
                if actual != expected:
                    failed = True
                    print(f"ERROR {name}: {key}: expected {expected}, got {actual}")
        if orphans:
            failed = True
            print(f"ERROR {name}: {len(orphans)} unknown key(s) not in english.txt:")
            for k in orphans:
                print(f"    {k}")
        if missing:
            print(f"info  {name}: {len(missing)} key(s) missing (fall back to English)")

    if failed:
        print("Language check failed: fix the errors above.")
        sys.exit(1)
    print("Language check passed.")


if __name__ == '__main__':
    main()
