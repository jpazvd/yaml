# Changelog

All notable changes to the yaml Stata package will be documented in this file.

## [3.0.2] - 2026-12-09

A quoted value now reads the same wrapped over several lines as on one
line, in all three readers. Two shapes that YAML writers produce were still
misread in 3.0.1.

### Fixed

- **First line ending in an escaped quote (#64).** The default parser
  stripped a "matching" pair of outer quotes before it tested whether the
  quote was still open. A first line that ends in `''` or `\"` opens and
  ends with the same quote character, so it passed for a closed value: the
  value was cut there and the next line was read as a key. PyYAML writes
  this shape whenever the wrap falls after a quoted word or a trailing
  apostrophe. `fastread` and `bulk` tested first and were right, so the
  readers disagreed; the default parser now tests first too.
- **Escaped line break in double quotes (#64).** In a double-quoted value a
  backslash that ends a line escapes the line break: the two lines join
  with nothing between them, and an escaped space that opens the next line
  is that space. PyYAML wraps every double-quoted value this way, and it
  writes double quotes for any non-ASCII text unless `allow_unicode=True`.
  All three readers kept the backslashes and added a space, so the same
  value read differently wrapped and unwrapped. Every other backslash
  sequence is kept as written, as before. Two backslashes at the line end
  are an escaped backslash: both are kept and the line break is a space.
- **A value ending in an escaped quote, in a list of mappings.** A quoted
  value of the inline key of a list item (`-   name: "..."`) now runs on
  only over lines deeper than that key, whatever the space after the dash.
  A one-line double-quoted value that ends in a backslash, such as a
  directory name, is not valid YAML (its last quote is escaped) but is read
  as written; with four columns between dash and key it could be joined to
  the next key of the same item. This applies to the default parser and to
  `fastread`; `bulk` does not read lists of mappings.

### Known limits

- A one-line double-quoted value that ends in a backslash is still joined
  to a following line when that line is deeper than its key and holds a
  double quote. PyYAML rejects such a file.
- Blanks after a backslash at the end of a line are ignored: the backslash
  is read as an escaped line break. PyYAML reads an escaped space there.
  No YAML writer produces this; it takes a hand-edited file.

### Tests

- REG-24 (`qa/scripts/test_issue64_wrapped.do`): a fixture written by
  PyYAML (`qa/fixtures/wrapped_quoted.yaml`, rebuilt by
  `scripts/make_wrapped_quoted_fixture.py`) holds the same 180 values three
  times: written at width 80, at width 40 and unwrapped. Six sentences are
  each written 30 times behind a filler prefix of 0 to 29 characters, so the
  wrap point slides across them. Every wrapped value must equal its
  unwrapped twin in all three readers, and the six unwrapped sentences must
  equal the text typed in the test. Hand-written values with typed
  expectations add a blank line after an escaped line break, wrapped list
  items, one-line values that end in an escaped quote, a CRLF copy of the
  file, and a list of mappings. The test needs no Python. It takes the
  3.0.1 readers from git and requires them to fail (skipped when git or the
  tag is not available).

## [3.0.1] - 2026-12-09

A quoted value that runs over several lines is read whole by all three
readers. YAML writers wrap long values this way (PyYAML at 80 characters),
so files written by Python tools were read wrongly.

### Fixed

- **Quoted values over several lines (#61).** A quoted value or list item
  that does not close on its line now runs on to the closing quote, as YAML
  reads it: every line up to the quote is text, even one with `: `, a
  trailing `:`, `- ` or `#`; a line break is read as a space and each blank
  line as a line break; the outer quotes are stripped and `''` decoded. Up
  to 3.0.0 a continuation line with a colon was read as a new key, so the
  value was cut there and a stray key added; a value joined over plain
  lines kept its quotes and its `''`; a quoted list item was not joined.
  The default parser, `fastread` and `bulk` are fixed alike, so REG-22's
  row-by-row parity holds.
- A quote that never closes, or is cut off by a line no deeper than its
  key, is not valid YAML. Such a value is kept as written, opening quote
  included, and the next lines are read as before (RR-5).

### Tests

- REG-23 (`qa/scripts/test_issue61_multiline.do`): 13 values checked
  against PyYAML's reading of the same file, in all three readers, plus 8
  values from a file with unclosed quotes, which must read as 3.0.0 reads
  them. The first part fails on 3.0.0 in all three readers.

## [3.0.0] - 2026-12-08

The `fastread` parser is rewritten as the canonical parser in Mata. It
returns the same variables, keys and rows as the default parser and is many
times faster. Major version: fastread's output layout changes, so code
written for its old variables must change (see Changed). The default
parser, `yaml write` and the other subcommands are unchanged.

To get the old `field` (the leaf name) from the new layout:

```stata
gen field = cond(parent == "", key, substr(key, strlen(parent) + 2, .))
```

### Changed

- **`fastread` returns the default parser's output.** Up to 2.1.0 it had a
  layout of its own (`key field value list line`, with `key` the nearest
  section and `field` the leaf name). It now returns `key value level parent
  type`, with the same flattened keys (`indicators_CME_MRY0T4_name`),
  `list_item` and `list_map` rows, types and values as the default parser,
  and `r(n_keys)` and `r(max_level)`. QA REG-22 compares the two parsers row
  by row on every YAML file in the repo. Code that used fastread's old
  variables must change.
- **`fields()` with `fastread`** filters as in the default parser (keys that
  end in `_field`). **`listkeys()`** keeps list items only under the named
  lists, given as the list's key or its last part.
- `fastread` accepts `rawkeys`.
- **`r(n_keys)` with `fastread`** counts the keys parsed before `fields()`
  and `listkeys()` filter them, as in the default parser. Up to 2.1.0 it
  was the number of rows kept.
- **`cache()`** serves a read only when the options that change the rows
  (`fields()`, `listkeys()`, `blockscalars`, `strl`, `collapse`,
  `colfields()`, `maxlevel()`) match the read that filled it. A read with
  `locals`, `scalars` or `targets()`, and a `bulk` read, always parse.

### Fixed

- **`fastread` reads lines with a backtick or a `"'` pair** (#51). It handled
  each line as a Stata macro, so such a line stopped the read with r(132).
  Lines are now Mata strings and never expanded.
- **`fastread` reads lists of mappings**, which it refused with r(198), as
  `list_map` rows.
- **Lines longer than 32,768 characters** are read whole by `fastread`
  (Mata's `fget()` returns such a line in pieces).
- **A `cache()` hit returned no rows**, in every parser: the read loaded the
  cache, then emptied the frame or dataset to set up storage. A hit into
  the dataset stopped with r(198). It now returns the cached rows, with the
  `r(n_keys)` and `r(max_level)` of the read that filled the cache, and
  refuses (r(4)) to overwrite data in memory without `replace`.

## [2.1.0] - 2026-12-04

`yaml write` now quotes what plain YAML would misread, and the canonical
parser reads files with backticks and quote characters. Minor version: one
new option (`rawkeys`). Two fixes change what is read or written for inputs
that were mishandled before; they are listed under Changed. The limits that
remain are listed under Known limits.

### Fixed

- **The canonical parser reads lines with a backtick or a `"'` pair** (#42).
  It used to trim, test and split each line with Stata expressions, which
  expanded the line: one backtick anywhere in the file, comments included, or
  one double quote followed by a single quote failed the whole read with
  r(132). Lines are now handled in Mata and never expanded. This matters more
  from this release: `yaml write` single-quotes a value that ends in a double
  quote (`'Definition: "learning poverty"'`), which 2.0.1's canonical parser
  could not read.

- **`yaml write` quotes what plain YAML would misread** (#43). Every value and
  key used to be written as it is, so a value such as
  `Foundational skills: numeracy` or `[DRAFT] Hazard exposure` produced a
  file no other YAML parser accepts. `yaml read` is lenient in the same
  places (it splits a line at its first colon and does not read comments), so
  the package's own round trip did not show it. A value or key is now
  single-quoted, with any `'` doubled, when it contains `: ` or ` #`, starts
  with an indicator character, has leading or trailing blanks, or is empty. A
  value with line breaks is written as a `|-` block, or double-quoted with
  escaped line breaks when a block cannot hold it exactly.
- **Quoted strings keep their type on a round trip** (#45). A `'1.0'`,
  `'007'` or `'yes'` is read as a string; it is now written back quoted.
  Before, it was written unquoted and came back as a number or a boolean.
- **A quoted empty string is an empty string** (#44). `key: ''` was read as a
  parent and written back as `key:` (null). It is now a `string` row with an
  empty value, written back as `''`.
- **`''` inside single quotes is one quote**, in all three parsers:
  `'it''s'` is read as `it's` (it was `it''s`).
- A quoted `|`, `>-` or `[x]` is text, not a block indicator or a flow
  collection.
- The rows are written from Mata, so a value is never expanded as a Stata
  macro: backticks, `$` and quote characters in a value are data.
- `yaml write` checks the dataset before it opens the file, so a refused
  write no longer leaves a header-only file behind.

### Added

- **`yaml read, rawkeys`** (#46): keys are kept as written, with no folding of
  spaces, hyphens and dots to underscores, so codes used as keys
  (`PV_CHLD_DPRV-S-L1-HS`, `SP.POP.TOTL`) can be written back unchanged. Not
  allowed with `locals`, `scalars` or `cache()`.
- A line that opens with a single-quoted key (`'a: b': value`) is split at
  the colon after the closing quote, so a key may contain a colon. The key
  keeps its quotes, as quoted keys always have.
- QA (#47): REG-19 round-trips the hard cases (54 rows) through the canonical and bulk
  parsers, comparing value and type. REG-20 reads the written file with an
  outside parser (PyYAML through Stata's Python) and is skipped, visibly,
  where that is not available. REG-21 reads a file with backticks and `"'`
  pairs in comments, values, a block scalar, a continuation line and list
  items with the canonical parser (also with `stream` and `locals`). REG-12
  now compares `type` too. All three new tests fail on v2.0.1.

### Changed

- **Output bytes change only for values that were invalid or ambiguous
  before.** Of the 29 YAML files in this repository, 21 are rewritten
  byte-for-byte as by v2.0.1; the other 8 differ only where a quoted value
  (`'1.0'`, `''`, `'[]'`, text with `: `) used to lose its quotes.
- **Reading changes** for a file that has `''` inside single quotes, or a
  quoted empty value: see Fixed.
- A string row whose value is the bare block indicator `>-` or `|` (what a
  block scalar leaves behind when read without `blockscalars`) is written
  quoted, as the text it is.

### Known limits

- A string that is a date (`2026-12-04`) or `on`/`off` is written plain:
  `yaml read` returns these as strings whether or not they were quoted, and
  quoting them would change files that had them plain. Other parsers read
  them as a date or a boolean. List items carry no scalar type, so a quoted
  number in a list (`- '007'`) is written back unquoted. Both need the
  `quoted` column proposed for the next schema version.
- A value written double-quoted (line breaks that do not fit a block) is read
  back with its backslash sequences literal: `yaml read` does not decode
  them, so that a Windows path in double quotes is read as written.
- A list item with line breaks is written as a `- |-` block, which no
  parser of this package reads back: the list branches do not handle block
  scalars, so the item comes back as `|-`, its lines are lost, and the next
  item restarts at 1 (a repeated key). Values of
  keys are not affected.
- Some forms are still written plain that other YAML parsers type: YAML 1.2
  `Null`/`NULL`, `.inf`, `.nan`, `0x1F`; YAML 1.1 `1_000`, `1:30`; `=` and
  `<<`; and keys such as `yes:` or `1:`. Control characters and tabs inside a
  value are written as they are. `yaml read` returns all of these as written.
- Keys are still expanded by the canonical parser: a key that contains a
  backtick, a double quote or a `$` is not supported, and may be altered
  silently rather than refused.
- The `fastread` parser still expands lines: a backtick or a `"'` pair
  stops it with r(132). The default parser and `bulk` read them.
- `stream` changes nothing any more: the canonical parser always tokenizes
  lines in Mata. The option is kept so existing calls still run.

## [2.0.1] - 2026-08-06

### Fixed

- `yaml write, scalars()`: a string scalar whose value contains a double
  quote no longer aborts the write with r(198) (which also left a truncated
  file on disk). The scalar line now uses compound quotes, matching the
  main write path. Regression covered in `qa/scripts/test_write_scalars.do`
  (BUG-15).

## [2.0.0] - 2026-07-26

Major version. Driven by re-running the documented examples end-to-end
against the split package, which surfaced the behaviors and regressions
below.

### Added

- **Sequences of mappings** (`- key: value` items): the canonical parser now
  stores each item as a structural row `<list>_N` (type `list_map`) with its
  keys as children; `yaml write` re-emits dash form (first pair folded onto
  the dash line); items may contain nested mappings. `bulk` and `fastread`
  reject such items with an explicit error instead of storing a corrupted
  representation.
- Multi-level colon paths in `yaml get` and `yaml list` (`a:b:c` = `a_b_c`;
  parent/key split at the last colon).
- `yaml list` returns `r(found)`; fast-read `yaml read` returns `r(n_keys)`.
- QA: `qa/scripts/test_rr_regressions.do` (16 tests) covering all of the
  above plus the regressions below.

### Changed

- One quoting rule in all parsers: surrounding quotes are stripped only when
  the first and last characters are the same quote character; quoted values
  are always typed string; escape sequences are kept literal.
- `yaml write` literal fidelity: boolean rows are emitted as `true`/`false`
  (not `1`/`0`) and null rows as an empty value (`key:`).

### Fixed

- `yaml list, children` again returns bare child names (parent prefix
  stripped), as in v1.3.x and as documented; the modular refactor had
  silently switched to full flattened keys.
- Malformed option declaration `NoHeader` -> `NOHeader`: `noheader` was
  rejected and option parsing corrupted.
- `_yaml_list_impl` now strips the quotes the wrapper adds around the parent
  argument; the parent filter previously matched everything.
- `noheader` suppresses all printed output, not just the header line.
- Scalar-leaf `yaml get` (a key holding a value, no children) returns
  `r(value)` under the normal parent-variable path and the index path;
  previously only the legacy no-parent fallback did.
- A whole-node `yaml get` on a block sequence of scalars (children indexed
  `<key>_1`, `<key>_2`, ...) now returns the item values space-joined in
  `r(value)` and their count in `r(n_attrs)`, instead of failing with
  `r(198)` ("invalid name") when it tried to return numeric index names as
  `r()` macros. Individual items remain addressable by index (`<key>:1`).

## [1.9.2] - 2026-02-22

### Fixed

- Fix list-item quote stripping
- Fix sibling parent_stack contamination

## [1.9.0] - 2026-02-20

### Added

- INDICATORS preset for wbopendata/unicefdata parsing

## [1.8.0] - 2026-02-20

### Added

- `collapse` command with `colfields()` and `maxlevel()` options for selective columns

## [1.7.0] - 2026-02-19

### Added

- Mata bulk-load (BULK) mode
- Collapsed wide-format output (COLLAPSE)

## [1.5.0] - 2026-02-18

### Added

- Canonical early-exit targets
- Streaming tokenization
- Index frames

## [1.3.1] - 2025-12-17

### Fixed

- Return value propagation from frame context in `yaml_get` and `yaml_list`

## [1.3.0] - 2025-12-04

### Added

- Initial public release with `yaml_read`, `yaml_write`, `yaml_describe`, `yaml_list`, `yaml_get`, `yaml_validate`, `yaml_dir`
