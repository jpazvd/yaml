# YAML QA Framework

This folder contains QA protocols and scripts for validating the `yaml` Stata module.

## Quick Reference

| Metric | Value |
|--------|-------|
| **Total Tests** | 47 |
| **Test Families** | ENV (4), EX (3), REG (24), FEAT (9), INT (3), CON (4) |
| **Runner** | `qa/run_tests.do` |
| **Log file** | `qa/logs/run_tests.log` (gitignored) |
| **History** | `qa/test_history.txt` |

## Running Tests

Run from the **repository root**, not from `qa/`. The runner takes `c(pwd)`
as the repo root and derives `qa/`, `src/y` and `src/_` from it, so a
different working directory points every one of those at a path that does
not exist. `adopath` then fails to pick up the working tree and `yaml`
resolves to whatever copy is already installed — the suite runs green
against code you did not change.

ENV-04 detects this: it fails when the `yaml.ado` that resolves is not this
repo's `src/y`, or not the version the working tree declares. ENV-01 alone
would not: it checks that a `yaml` command is available, and one is, the
installed one.

### Full suite
```stata
cd <repo-root>
do qa/run_tests.do
```

### Single test
```stata
do qa/run_tests.do EX-01
```

### List available tests
```stata
do qa/run_tests.do list
```

### Verbose mode
```stata
do qa/run_tests.do verbose
```

## Test Families

### 1. Environment (ENV) - 4 tests
Ensures the module is installed and discoverable.

| Test ID | Description |
|---------|-------------|
| ENV-01 | `yaml` command is available |
| ENV-02 | `yaml` help file is available |
| ENV-03 | Version header format matches pattern |
| ENV-04 | The `yaml` under test is this repo's `src/y`, at the declared version |

### 2. Example Smoke Tests (EX) - 3 tests
Runs example scripts to validate core workflows.

| Test ID | Description |
|---------|-------------|
| EX-01 | `examples/test_yaml.do` |
| EX-02 | `examples/test_yaml_improvements.do` |
| EX-03 | `examples/yaml_basic_examples.do` |

### 3. Regression Tests (REG) - 24 tests
Targeted regression tests for specific bug fixes. Every fixed bug gets a REG
test that fails before the fix and passes after, so a regression cannot pass
silently.

| Test ID | Description | Bug Ref |
|---------|-------------|---------|
| REG-01 | Nested lists and parent hierarchy | BUG-1/BUG-2 |
| REG-02 | Frame return value propagation (Stata 16+) | BUG-3 |
| REG-03 | Subcommand abbreviations (`desc`, `frame`, `check`) | - |
| REG-04 | Round-trip read/write produces valid YAML | BUG-4 |
| REG-05 | `yaml validate` type check matches correct row | BUG-5 |
| REG-06 | Fastread handles brackets/braces in values | BUG-6 |
| REG-07 | Early-exit does not double-close file handle | BUG-7 |
| REG-08 | `yaml list header` with parent filter | BUG-8 |
| REG-09 | Sibling parent_stack contamination | BUG-9 |
| REG-10 | Flush-dash sequences of mappings | BUG-10 |
| REG-11 | Consumer catalog corpus parses | BUG-10 |
| REG-12 | Consumer catalog round-trip fidelity | - |
| REG-13 | `yaml list` `stata` option compound quotes | BUG-11 |
| REG-14 | `yaml write, scalars()` emits scalars | BUG-12 |
| REG-15 | Generated harmonization do-file runs | BUG-13 |
| REG-16 | Quote characters in values parse | BUG-14 |
| REG-17 | Counterfactual: v2.0.0 fails, current passes | BUG-15 |
| REG-18 | RR suite: 16 checks (RR-01…RR-16) from v2.0.0 validation | v2.0.0 |
| REG-19 | `yaml write` quotes unsafe values and keys; value and type survive a round trip (canonical and bulk); `rawkeys` | v2.1.0 |
| REG-20 | `yaml write` output parsed by an outside parser (PyYAML via Stata's Python); skipped, visibly, without it | v2.1.0 |
| REG-21 | canonical parser reads lines with a backtick or a `"'` pair: comments, values, block scalar, continuation, list items; also `stream` and `locals` (#42) | v2.1.0 |
| REG-22 | fastread returns the canonical rows: both parsers compared row by row (no option, blockscalars, rawkeys) on fixtures with backticks and `"'` pairs, lists of mappings, odd shapes and a line over 32,768 characters, and on every YAML file in examples/data and qa/fixtures; fields() and listkeys() (#51) | v3.0.0 |
| REG-23 | a quoted value or list item over several lines is read whole, as PyYAML reads it, by all three readers (canonical, fastread, bulk): continuation lines with a colon, `- ` or `#`, blank lines, `''`; a quote that never closes, or is cut off by a shallower line, is kept as written; fails on 3.0.0 (#61) | v3.0.1 |
| REG-24 | a quoted value reads the same wrapped over several lines as on one line, in all three readers: a fixture written by PyYAML (`qa/fixtures/wrapped_quoted.yaml`, rebuilt by `scripts/make_wrapped_quoted_fixture.py`) holds the same 180 values written at width 80, at width 40 and unwrapped, with the wrap point sliding across each sentence; the unwrapped sentences are checked against typed text. Hand-written values with typed expectations (LF and CRLF) and a list of mappings cover a first line ending in an escaped quote, the escaped line break of double quotes, wrapped list items and one-line values that end in an escaped quote. Counterfactual as REG-17: the 3.0.1 readers are taken from git and must fail (#64) | v3.0.2 |

REG-17 is the pattern worth copying. It materialises the *previous* build from
git history, asserts the bug still reproduces against it, and only then asserts
the current tree is clean. A test that merely checks the fixed behaviour can
quietly degrade into one that would pass against the broken code too; this one
cannot.

### 4. Feature Tests (FEAT) - 9 tests
New feature validation for v1.6.0+ and Phase 2 (Mata parser).

| Test ID | Description | Version |
|---------|-------------|---------|
| FEAT-01 | Embedded double quotes via Mata `st_sstore` | v1.6.0 |
| FEAT-02 | Block scalar support in canonical parser | v1.6.0 |
| FEAT-03 | Continuation lines for multi-line scalars | v1.6.0 |
| FEAT-04 | `strL` option prevents value truncation | v1.6.0 |
| FEAT-05 | Mata bulk-load produces correct output | Phase 2 |
| FEAT-06 | `collapse` option produces wide-format output | Phase 2 |
| FEAT-07 | Performance comparison across parser modes | Phase 2 |
| FEAT-08 | Frame-based query operations (wbopendata-style) | Phase 2 |
| FEAT-09 | `colfields()` and `maxlevel()` collapse options | v1.8.0 |

#### FEAT-08 Sub-tests (15 sub-tests)
Validates frame caching and query patterns used by wbopendata/unicefData:

1. **Parse with bulk+collapse** - verify 8-indicator structure
2. **Frame cache operations** - put/get pattern
3. **Keyword search** - strpos-based matching
4. **Topic filter** - field-based filtering
5. **Cache hit timing** - performance vs re-parse
6. **Code pattern match** - regex on indicator codes
7. **Source filtering** - source_id field filter
8. **Multi-field search** - name AND description
9. **Exact code lookup** - direct code match
10. **List field parsing** - semicolon-delimited topic_ids
11. **Frame persistence** - survives `clear`
12. **Large file performance** - optional wbopendata fixture
13. **Regex wildcard `*`** - zero or more pattern
14. **Regex wildcard `+`** - one or more pattern
15. **Regex wildcard `.`** - single character pattern

### 5. Integration Tests (INT) - 3 tests
Cross-package integration with downstream consumers. These are skipped when the
sibling repos are absent from the machine.

Since 3.0.0 every test must pass. Up to 2.1.0, INT-02 and INT-03 were red by
design: they read yaml from a fixed local path (a shared checkout, on
whatever branch it was) and asked that consumers vendor yaml's version.
They now test this checkout, and ask whether the packages that use yaml work
with it:

- **INT-02** reads wbopendata's indicator file the way wbopendata does
  (`indicators blockscalars strl`). It runs wbopendata's own parser wrapper,
  but only after wbopendata's version helpers accept this yaml, because its
  check would otherwise install yaml from SSC. It also reads the file with
  `fastread`, which must agree on the indicator count and on SP.POP.TOTL.
- **INT-03** runs each consumer's own version helpers on this `yaml.ado`, and
  checks the version against every floor the consumer sets. It also checks
  that the package ships the internal helpers wbopendata requires, and that
  no consumer calls `fastread` (its output changed in 3.0.0), and that the
  copies of their calling programs the CON tests run still match the
  packages' files. Vendored copies and the installed yaml are reported, not
  tested.

Consumers are looked up next to this checkout (`../wbopendata`,
`../unicefdata`).

| Test ID | Description |
|---------|-------------|
| INT-01 | unicefdata yaml → cache integration |
| INT-02 | wbopendata reads its indicators with this yaml (and with fastread) |
| INT-03 | Packages that use yaml accept this version |

### 6. Consumer-Contract Tests (CON) - 4 tests
The calls wbopendata and unicefData make to read their indicator metadata,
run against this checkout's `src/`. Unlike INT, they need no other
repository: the fixtures are small files in `fixtures/` (`contract_*.yaml`)
and the packages' calling programs are copies in `fixtures/consumers/`, so
they also run in the published repository.

- **CON-01/02** make each package's `yaml read` call and check the columns
  and values it relies on.
- **CON-03/04** run each package's calling program, which renames columns,
  joins lists and fills defaults, and check the dataset it returns. The
  wbopendata program falls back to its own parser when the read fails;
  CON-03 makes that fallback an error.

When a package changes its calling program, INT-03 fails until the copy in
`fixtures/consumers/` is refreshed (see the README there).

| Test ID | Package | Checks |
|---------|---------|--------|
| CON-01 | wbopendata | `yaml read …, indicators replace blockscalars strl` |
| CON-02 | unicefData | `yaml read …, bulk collapse replace colfields(…)` |
| CON-03 | wbopendata | `__wbod_parse_yaml_ind_v2` returns its 11 `field_*` columns |
| CON-04 | unicefData | `__unicef_parse_ind_yaml_v2` returns its 11 columns |

```stata
do qa/scripts/test_consumer_contracts.do           // all four
do qa/scripts/test_consumer_contracts.do CON-03    // one
```

## Directory Structure

| Directory | Contents |
|-----------|----------|
| `docs/` | QA documentation, checklists, and protocols |
| `fixtures/` | Test fixtures and sample YAML files |
| `legacy/` | Legacy QA artifacts kept for reference |
| `logs/` | Execution logs (gitignored) |
| `scripts/` | Test scripts (38 do-files) |
| `tmp/` | Scratch space written during a run (gitignored) |

## Entry Points

| File | Purpose |
|------|---------|
| `run_tests.do` | Primary QA runner |
| `test_protocol.md` | Step-by-step QA protocol |
| `TESTING_GUIDE.md` | How to run QA locally |
| `test_history.txt` | Append-only record of every QA run (see note) |
| `_define_helpers.do` | Helper programs |
| `_unpack_fixtures.do` | Fixture extraction |

### About `test_history.txt`

Each run appends a stanza recording the date, start and end time, duration,
branch, package version, Stata version, and the pass / fail / skip counts with
the ids of anything that failed. It is append-only: entries are never edited or
removed, so a run that went badly stays in the record.

In this published copy, branch names are shown as `(feature branch)` unless the
run was made on `main`, `dev` or `develop`. The redaction is an allow-list
applied at publication time — everything not explicitly permitted is replaced,
so no future branch name can reach this file by being overlooked. Nothing else
in the stanza is altered, and no run is omitted.
