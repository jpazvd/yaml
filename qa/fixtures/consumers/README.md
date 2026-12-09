# Consumer wrapper snapshots

Copies of the programs through which two packages read their indicator
metadata with `yaml`. The consumer-contract tests CON-03 and CON-04
(`qa/scripts/test_consumer_contracts.do`) run them against this repository's
`src/` and check the datasets they return. A change to `yaml` that would
break either package fails here, before the package updates its copy of
`yaml`.

| File | Package | Path in the package | Version | Taken from |
|---|---|---|---|---|
| `__wbod_parse_yaml_ind_v2.ado` | wbopendata | `src/_/__wbod_parse_yaml_ind_v2.ado` | 1.2.1 (06Aug2026) | branch `dev` at 050f0a5, 08Dec2026 |
| `__unicef_parse_ind_yaml_v2.ado` | unicefData | `stata/src/_/__unicef_parse_ind_yaml_v2.ado` | 1.0.2 (21Feb2026) | branch `develop` at 4f41c740, 08Dec2026 |

## Rules

- **Do not edit these files.** Each is a copy of the package's file, line
  for line. A test that needs different behaviour belongs in
  `test_consumer_contracts.do`.
- **Refresh by copying** the package's file over the snapshot, then update
  the table above. INT-03 (`qa/scripts/test_cross_package_sync.do`) fails
  when a snapshot no longer matches the file in a checkout of the package
  next to this one. Line endings and trailing blanks are ignored.
- The tests set the packages' once-per-session globals
  (`$WBOD_yaml_checked`, `$UNICEF_yaml_checked`), so the packages' own
  version checks, which can install `yaml` from SSC, never run.
- The wbopendata wrapper falls back to the package's own parser when the
  `yaml` read fails. CON-03 replaces that parser with a stub that stops
  with an error, so a failing read cannot pass the test.
