# QA Fixtures

YAML test fixtures for the QA test suite.

## Auto-extraction

Most YAML files are **not tracked in git** to keep the repository small.
They are stored in `fixtures.zip` and automatically extracted when you
run the QA suite for the first time. One fixture is tracked as it is and is
not in the zip: `wrapped_quoted.yaml`, the fixture of REG-24. It is written
by `scripts/make_wrapped_quoted_fixture.py`; do not edit it by hand, and
leave it out of `fixtures.zip`.

```stata
cd <repo-root>
do qa/run_tests.do
```

## Manual extraction

If automatic extraction fails, extract manually:

**Windows (PowerShell):**
```powershell
Expand-Archive -Path qa/fixtures/fixtures.zip -DestinationPath qa/fixtures -Force
```

**Unix/macOS:**
```bash
unzip -o qa/fixtures/fixtures.zip -d qa/fixtures
```

## Updating fixtures

After modifying or adding YAML fixtures, update the zip:

```powershell
cd qa/fixtures
Compress-Archive -Path (Get-ChildItem *.yaml -Exclude wrapped_quoted.yaml) -DestinationPath fixtures.zip -Force
```

Then commit `fixtures.zip` (the YAML files in it are gitignored).
