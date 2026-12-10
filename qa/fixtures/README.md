# QA Fixtures

YAML test fixtures for the QA test suite. Every fixture is tracked in git as
plain text, so it can be reviewed in a diff and checked by the public sync's
guard. There is no archive to unpack: run the suite straight from a fresh
clone.

```stata
cd <repo-root>
do qa/run_tests.do
```

One fixture is generated: `wrapped_quoted.yaml`, the fixture of REG-24. It is
written by `scripts/make_wrapped_quoted_fixture.py`; do not edit it by hand.

## Adding or changing a fixture

Edit or add the `.yaml` file here and commit it. Do not pack fixtures into an
archive. The sync to the public repo rejects binary files, because its
checks for private names and local paths can only read text.

The large `_wbopendata_indicators.yaml` fixture is not tracked (it is
gitignored and downloaded separately); the tests that use it skip when it is
absent.
