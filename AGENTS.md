# Agent notes for this repo

- This is an OpenTTD GameScript project written in Squirrel (`.nut`).

## Repo map

- `main.nut`: loader that boots the script from `src/main.nut`
- `info.nut`: script registration metadata (`desc`, supported versions, deps); must stay at the repo root or OpenTTD won't load the script
- `src/cargo.nut`: cargo handling and category mapping
- `src/industry.nut`: industry discovery and utility
- `src/town.nut`: town growth core logic
- `src/company.nut`: company-related logic
- `src/ledger.nut`: a company's tax ledger and its save layout
- `src/subsidies.nut`: subsidy generation
- `src/taxes.nut`: infrastructure tax feature
- `src/story.nut`: StoryBook pages and intro text
- `src/strings.nut`: town box and town sign text builders (settings labels live in `info.nut` and `lang/`)
- `src/version.nut`: version and save compatibility numbers
- `lang/`: translation files
- `tools/check_lang.py`: translation validator
- `tools/install_squirrel.sh`: builds the pinned standalone test interpreter
- `tools/run_tests.py`: compile check for every script plus the unit tests
- `tests/run_tests.nut`: unit and save/load integration tests for `src/`
- `tests/stubs.nut`: shared GS API stubs, with `SetSettings` and `ResetStubs`
- `tests/economies.nut`: cargo categories of every predefined and generated economy
- `tests/industries.nut`: industry requirements, prospecting and the subsidy search
- `tests/town_requirements.nut`: cargo randomization, transport limiter and ratings
- `tests/golden_pages.nut`: renders Story Book pages, town windows and signs from fixed data
- `tests/golden/`: expected texts, one file per rendered page or group of texts
- `tests/startup.nut`: whole games through `MainClass::Start`, new, failed, on a server and from saves
- `tests/world.nut`: the small simulated map those games run on
- `tests/saves/`: saves made by older releases, with the month those releases played next
- `tests/record_save.nut`: makes the files in `tests/saves/`
- `make_tar.py`: packaging script for release tarballs

## Common workflow

- For language changes, edit `lang/english.txt` first and keep other languages aligned by key.
- Do not hand-edit generated or ignored artifacts (`*.tar`).
- The manual lives in `readme.txt` only. The Pages workflow generates `docs/src/pages/readme.md` from it at deploy; do not create or hand-edit that file.
- Keep changes minimal and scoped to the requested behavior.

## Website and docs iteration

- The docs site now uses Astro + Bun in `docs/`.
- Website docs are in `docs/` and published via `.github/workflows/pages.yml`.
- The manual for the website is generated from `readme.txt` into `docs/src/pages/readme.md` during deployment.
- Visual updates should be made through Astro docs files in `docs/src/layouts`, `docs/src/styles`, and `docs/astro.config.mjs`, while content updates live in `docs/src/pages/`.
- Use a standard, readable palette for UI updates before introducing custom color systems.
- Keep website/UX work on a dedicated branch so it does not mix with gameplay logic changes.

## Validation

Run before finishing:

```bash
python3 tools/run_tests.py
python3 tools/check_lang.py
python3 make_tar.py
```

CI runs all three steps on push/PR.

`run_tests.py` needs a standalone Squirrel interpreter. Build the pinned CI
version with `bash tools/install_squirrel.sh /tmp/squirrel` and set
`SQ=/tmp/squirrel/sq`. It compiles every `.nut` file before running the tests,
which catches syntax slips such as using a reserved word like `base` for a
local. Keep standalone tests behind GS API stubs so they remain safe outside
OpenTTD.

`run_tests.py` also compares the rendered Story Book pages with `tests/golden/`
and checks their parameters against `lang/english.txt`. After an intended page
change, run `python3 tools/run_tests.py --update-golden` and review the diff.

`tests/startup.nut` loads each save in `tests/saves/` and expects the same next
month that the older release played. To add a release or after changing
`tests/world.nut`, run `python3 tools/run_tests.py --record-save DIR`, where
`DIR` holds that release's sources, then list the version in `tests/startup.nut`.
Never record a save with changed sources to make a test pass.

`install_squirrel.sh` clones the pinned commit from GitHub, so it does not
need access to `codeload.github.com`. Build sources remain under the install
directory for inspection.

## Issue labels

Every issue carries one `priority:` label and one `severity:` label. New issues
start with `status: needs triage` until both are set.

- `priority: P0`: drop everything and fix now
- `priority: P1`: fix before the next release
- `priority: P2`: schedule soon
- `priority: P3`: polish, investigate or decide later
- `severity: critical`: crashes, corrupts saves or blocks play in most games
- `severity: major`: breaks a feature, loses data or skews gameplay in real games
- `severity: minor`: wrong or misleading output with small impact or a workaround
- `severity: trivial`: cosmetic, wording or housekeeping

The forms in `.github/ISSUE_TEMPLATE/` add the type label and `status: needs
triage`. The "How bad is it?" answers in the bug form follow the severity labels
in order. To add a label or change its color or description, edit
`.github/workflows/labels.yml`. It updates GitHub once merged. Rename labels on
GitHub first, or the workflow creates a second one.

## Version/release notes

- Bump `src/version.nut` before release work; keep `readme.txt`/`changelog.txt` and packaged version references consistent with it.
