# yaml: Stata module for YAML file processing

[![Stata Version](https://img.shields.io/badge/Stata-14%2B-blue)](https://www.stata.com/)
[![YAML 1.2](https://img.shields.io/badge/YAML-1.2-orange)](https://yaml.org/spec/1.2.2/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Version](https://img.shields.io/badge/version-3.0.2-brightgreen)](https://github.com/jpazvd/yaml/releases/tag/v3.0.2)

## Description

`yaml` is a Stata command for reading, writing, and manipulating YAML configuration files. It provides a unified interface with nine subcommands that enable Stata users to integrate YAML-based workflows into their data pipelines.

The command implements a **restricted block-style subset** of [YAML 1.2](https://yaml.org/spec/1.2.2/) (3rd Edition, 2021), the current authoritative YAML standard. This subset covers the most commonly used features for configuration files and metadata management. It is implemented in pure Stata with no external dependencies.

**Latest:** [v3.0.2](https://github.com/jpazvd/yaml/releases/tag/v3.0.2) — a quoted value reads the same wrapped over several lines as on one line, in all three readers (default, `fastread`, `bulk`): the default parser no longer cuts a value whose first line ends in an escaped quote, and in double quotes a backslash that ends a line joins the two lines, as PyYAML wraps such values (#64). v3.0.1 made all three readers read a quoted value over several lines whole, where a continuation line with a colon used to start a new key (#61). v3.0.0 rewrote `fastread` as the default parser in Mata, with the same variables, keys and rows, many times faster; code written for its old layout (`key field value list line`) must change. See [Fast-Read Output Schema](#fast-read-output-schema) and the [CHANGELOG](CHANGELOG.md).

**Current feature set:** [v2.0.0](https://github.com/jpazvd/yaml/releases/tag/v2.0.0) added sequences of mappings (`list_map`), a unified quoting rule across all three parsers, boolean and null fidelity in `yaml write`, multi-level colon paths in `yaml get`, and `r(found)` from `yaml list`. See the [CHANGELOG](CHANGELOG.md) for earlier releases.

### Key Features

- **Read YAML files** into Stata's data structure or frames
- **Write YAML files** from Stata datasets or scalars
- **Query values** using hierarchical key paths
- **Validate configurations** with required keys and type checking
- **Multiple frame support** (Stata 16+) for managing multiple configurations
- **Fast-scan mode** for large metadata catalogs (opt-in)
- **Field-selective extraction** with `fields()`
- **List block extraction** with `listkeys()` (fast-read)
- **Frame caching** with `cache()` (Stata 16+)
- **Mata bulk parser** for high-performance parsing (v1.7.0)
- **Collapse option** for wide-format indicator output (v1.7.0)
- **Collapse filters** with `colfields()` and `maxlevel()` (v1.8.0)
- **Indicators preset** for wbopendata/unicefdata metadata (v1.9.0)
- **strL support** for values exceeding 2045 characters

## Installation

### From GitHub

```stata
net install yaml, from("https://raw.githubusercontent.com/jpazvd/yaml/main/src/") replace
```

That is the whole install: 25 files, no dependencies. They go to whichever
directory `net set ado` currently points at — `PLUS` unless you have changed it.
`replace` lets the same line upgrade an existing copy, so it is safe to re-run.

To see what you are about to install first:

```stata
net from "https://raw.githubusercontent.com/jpazvd/yaml/main/src/"
net describe yaml
```

**Pin a version for reproducible work.** Swapping `main` for a release tag
installs exactly that release and nothing later, which is what a replication
package or a shared pipeline wants:

```stata
net install yaml, from("https://raw.githubusercontent.com/jpazvd/yaml/v3.0.2/src/") replace
```

Confirm what you ended up with:

```stata
which yaml
```

The header line it prints carries the version and build date. To remove the
package: `ado uninstall yaml`.

### With the `github` command

If you use [`github`](https://github.com/haghish/github) (Haghish's Stata package
manager), install with the `path()` option:

```stata
ssc install github
github install jpazvd/yaml, path(src)
```

`path(src)` is required. `github` builds its install URL as
`raw.githubusercontent.com/<repo>/master/<path>`, and this package keeps its
`stata.toc` and `yaml.pkg` under `src/`, not at the repository root. Without the
option the command looks for `stata.toc` at the root and stops with
`file ... not found` (r(601)). The `master` in that URL is not a problem —
GitHub serves the default branch under that name.

`path()` is a real option but is undocumented in `github`'s own help, so it will
not appear in `help github`.

### From SSC (when available)

```stata
ssc install yaml
```

### Manual Installation

Copy the full package — all `.ado` and `.sthlp` files from `src/y/` and `src/_/` (see `src/yaml.pkg` for the list) — to your personal ado directory:

```stata
adopath
* Copy files to the PERSONAL directory shown
```

### Requirements and dependencies

Stata 14.0 for core functionality. Stata 16.0 or later is required for anything
that uses frames: the `yaml frames` subcommand, and the `frame()`, `cache()` and
`index()` options of `yaml read`. Mata is used by the bulk parser and is part of
Stata, not a separate install.

The nine subcommands are `read`, `write`, `describe`, `list`, `get`, `validate`,
`dir`, `frames` and `clear`. There is no `yaml cache` or `yaml index` — those are
option names.

**There are no required external packages.** Nothing in `src/` installs or calls
another user-written command, which is why `github install` reports
`yaml package has no dependency` and why no `dependency.do` ships with the
package.

One package is *optional* and guarded:

| Package | When | Behaviour if absent |
| --- | --- | --- |
| `dta2ddi` | only when a do-file generated by `yaml_harmonize` is run with `ddiexport` | the generated file guards the call with `capture which dta2ddi` and prints a skip message; nothing fails |

Two packages are sometimes mistaken for dependencies. `wbopendata` and
`unicefdata` are named in the help file as examples of packages whose YAML
catalogs `yaml` can read, and the supplementary example `yaml_catalog_integration.do`
needs them installed. The package itself does not: it neither calls nor requires
them.

## Quick Start

```stata
* Read a YAML configuration file
yaml read using config.yaml, replace

* View the structure
yaml describe

* Get a specific value
yaml get database:host
return list

* Validate required keys
yaml validate, required(name version database)

* Write modified configuration
yaml write using output.yaml, replace

* Speed-first metadata read (fastread)
yaml read using indicators.yaml, fastread fields(name description source_id topic_ids) ///
    listkeys(topic_ids topic_names) cache(ind_cache)

* Parse wbopendata/unicefdata indicator metadata (v1.9.0)
yaml read using indicators.yaml, indicators replace
list key code name in 1/5
```

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              yaml.ado                                       │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│   ┌─────────┐    ┌─────────┐    ┌──────────┐                                │
│   │  read   │    │  write  │    │ describe │                                │
│   └────┬────┘    └────┬────┘    └────┬─────┘                                │
│        │              │              │                                      │
│   ┌────┴────┐    ┌────┴────┐    ┌────┴─────┐                                │
│   │  list   │    │   get   │    │ validate │                                │
│   └────┬────┘    └────┬────┘    └────┬─────┘                                │
│        │              │              │                                      │
│   ┌────┴────┐    ┌────┴────┐    ┌────┴─────┐                                │
│   │   dir   │    │  frames │    │  clear   │                                │
│   └─────────┘    └─────────┘    └──────────┘                                │
│                                                                             │
├─────────────────────────────────────────────────────────────────────────────┤
│                         Internal Storage                                    │
│  ┌────────────────────────────────────────────────────────────────────┐     │
│  │  Dataset/Frame Structure:                                          │     │
│  │  ┌──────────┬────────────┬───────┬────────────┬──────────┐         │     │
│  │  │   key    │   value    │ level │   parent   │   type   │         │     │
│  │  ├──────────┼────────────┼───────┼────────────┼──────────┤         │     │
│  │  │ str244   │ str2000    │ int   │ str244     │ str32    │         │     │
│  │  └──────────┴────────────┴───────┴────────────┴──────────┘         │     │
│  └────────────────────────────────────────────────────────────────────┘     │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Subcommands

| Subcommand | Description |
|------------|-------------|
| `yaml read` | Parse YAML file into Stata dataset or frame |
| `yaml write` | Export Stata data to YAML format |
| `yaml describe` | Display structure summary of loaded YAML |
| `yaml list` | List keys, values, or children |
| `yaml get` | Retrieve specific key values |
| `yaml validate` | Check required keys and value types |
| `yaml dir` | List all YAML data in memory (dataset and frames) |
| `yaml frames` | List only YAML frames in memory (Stata 16+) |
| `yaml clear` | Clear YAML data from memory or frames |

## What's New

See [src/y/yaml_whatsnew.sthlp](src/y/yaml_whatsnew.sthlp) for version history and release notes.

## Syntax

### yaml read

```stata
yaml read using filename.yaml [, options]
```

**Options:**
- `replace` - Replace existing data
- `frame(name)` - Load into named frame (Stata 16+)
- `locals` - Store values as return locals
- `scalars` - Store numeric values as scalars
- `prefix(string)` - Prefix for local/scalar names (default: `yaml_`)
- `verbose` - Display parsing details
- `fastread` - The default parser in Mata: same output, many times faster (v3.0.0)
- `fields(string)` - Restrict extraction to specific keys
- `listkeys(string)` - Keep list items only under these lists (fastread only)
- `blockscalars` - Capture block scalars (all parse modes)
- `targets(string)` - Early-exit targets for canonical parse (exact keys)
- `earlyexit` - Stop parsing once all targets are found (canonical)
- `stream` - Accepted for compatibility; since v2.1.0 it changes nothing (lines are always tokenized in Mata)
- `index(string)` - Materialize an index frame for repeated queries (Stata 16+)
- `cache(string)` - Cache parsed results in a frame (Stata 16+)
- `bulk` - Use Mata bulk-load parser for high-performance parsing (v1.7.0)
- `collapse` - Produce wide-format output with `_yaml_collapse` (v1.7.0)
- `colfields(string)` - Filter collapsed output to specific field names (semicolon-separated)
- `maxlevel(#)` - Limit collapsed columns by nesting depth
- `rawkeys` - Keep keys as written, without folding spaces, hyphens and dots to underscores (v2.1.0)
- `indicators` - Preset for wbopendata/unicefdata indicator metadata (implies bulk collapse)
- `strl` - Use strL storage for values exceeding 2045 characters

### yaml write

```stata
yaml write using filename.yaml [, options]
```

**Options:**
- `replace` - Overwrite existing file
- `frame(name)` - Write from named frame
- `scalars(list)` - Write specified scalars
- `indent(#)` - Indentation spaces (default: 2)
- `header(string)` - Custom header comment
- `verbose` - Display write progress

### yaml get

```stata
yaml get keyname [, options]
yaml get parent:child [, options]
```

**Options:**
- `frame(name)` - Read from named frame
- `attributes(list)` - Specific attributes to retrieve
- `quiet` - Suppress output

**Returns:**
- `r(found)` - 1 if key found
- `r(n_attrs)` - Number of attributes
- `r(key)` - Key name
- `r(parent)` - Parent name (if colon syntax used)
- `r(attr_name)` - Value for each attribute

### yaml list

```stata
yaml list [keyname] [, options]
```

**Options:**
- `keys` - Show key names
- `values` - Show values
- `children` - List child keys only
- `level(#)` - Filter by nesting level
- `frame(name)` - Read from named frame

### yaml validate

```stata
yaml validate [, options]
```

**Options:**
- `required(keylist)` - Check that keys exist
- `types(key:type ...)` - Validate key types
- `frame(name)` - Validate named frame
- `quiet` - Suppress output, only set return values

**Returns:**
- `r(valid)` - 1 if validation passed
- `r(n_errors)` - Number of errors
- `r(n_warnings)` - Number of warnings
- `r(missing_keys)` - List of missing required keys
- `r(type_errors)` - List of type validation failures

### yaml describe

```stata
yaml describe [, level(#) frame(name)]
```

### yaml dir

```stata
yaml dir [, detail]
```

Lists all YAML data currently in memory:
- **Current dataset** - if it contains YAML structure (key, value, level, parent, type variables)
- **YAML frames** - all frames with `yaml_` prefix (Stata 16+)

**Options:**
- `detail` - Show number of entries and source file for each

**Detection:**
- YAML data is identified by the `_dta[yaml_source]` characteristic set by `yaml read`
- Datasets with YAML structure but unknown source are also reported

### yaml frames

```stata
yaml frames [, detail]
```

Lists only YAML frames in memory. Requires Stata 16+.

**Options:**
- `detail` - Show number of entries and source file for each frame

**Use case:** When you only need to see frames, not the current dataset.

### yaml clear

```stata
yaml clear [framename] [, all]
```

## Data Model

### Storage Structure

YAML data is stored in a flat dataset with hierarchical references:

| Column | Type | Description |
|--------|------|-------------|
| `key` | str244 | Full hierarchical key name (e.g., `indicators_CME_MRY0T4_label`) |
| `value` | str2000 | The value associated with the key |
| `level` | int | Nesting depth (1 = root level) |
| `parent` | str244 | Parent key for hierarchical lookups |
| `type` | str32 | Value type: `string`, `numeric`, `boolean`, `parent`, `list_item`, `list_map`, `null` |

### Fast-Read Output Schema

Since v3.0.0 `fastread` returns the same variables, keys and rows as the default parser (the table above), many times faster. Up to v2.1.0 it had a layout of its own (`key field value list line`). `fields()` filters as in the default parser; `listkeys()` keeps list items only under the named lists.

**Upgrading from 2.x.** Every key is `parent` plus `_` plus the leaf name, so the old `field` variable is:

```stata
yaml read using "config.yaml", fastread replace
gen field = cond(parent == "", key, substr(key, strlen(parent) + 2, .))
```

The old `key` (the nearest section) is now `parent`, flattened from the top (`indicators_CME_MRY0T4` where 2.x had `CME_MRY0T4`).

### Key Naming Convention

Keys are flattened using underscores to represent hierarchy:

```yaml
# YAML input:
indicators:
  CME_MRY0T4:
    label: Under-five mortality rate
    unit: Deaths per 1000 live births
```

```
# Stored as:
key                              value                         parent                  type
─────────────────────────────────────────────────────────────────────────────────────────────
indicators                       (empty)                       (empty)                 parent
indicators_CME_MRY0T4            (empty)                       indicators              parent
indicators_CME_MRY0T4_label      Under-five mortality rate     indicators_CME_MRY0T4   string
indicators_CME_MRY0T4_unit       Deaths per 1000 live births   indicators_CME_MRY0T4   string
```

### List Item Storage

YAML lists are stored as indexed separate rows:

```yaml
# YAML input:
countries:
  - BRA
  - ARG
  - CHL
```

```
# Stored as:
key             value   parent      type
────────────────────────────────────────────
countries       (empty) (empty)     parent
countries_1     BRA     countries   list_item
countries_2     ARG     countries   list_item
countries_3     CHL     countries   list_item
```

## YAML 1.2 subset

This command implements a **restricted block-style subset** of YAML 1.2 suitable for configuration files. (The YAML 1.2 "JSON Schema" of [Chapter 10.2](https://yaml.org/spec/1.2.2/#json-schema) is a tag schema, not a syntax subset, and is not what the command targets.)

### ✅ Supported (block-style subset)

| Feature | YAML 1.2 Reference | Example |
|---------|-------------------|---------|
| Mappings | [Chapter 8.2.1](https://yaml.org/spec/1.2.2/#821-block-mappings) | `key: value` |
| Nested mappings | [Chapter 8.2](https://yaml.org/spec/1.2.2/#82-block-collection-styles) | Indentation-based hierarchy |
| Block sequences | [Chapter 8.2.2](https://yaml.org/spec/1.2.2/#822-block-sequences) | `- item1`, `- item2` |
| Comments | [Chapter 6.5](https://yaml.org/spec/1.2.2/#65-comment-indicator) | `# This is a comment` |
| Strings | [Chapter 10.2.1.1](https://yaml.org/spec/1.2.2/#null-1) | `name: "quoted"` or `name: unquoted` |
| Integers | [Chapter 10.2.1.2](https://yaml.org/spec/1.2.2/#integer) | `count: 100` |
| Floats | [Chapter 10.2.1.3](https://yaml.org/spec/1.2.2/#floating-point) | `rate: 3.14` |
| Booleans | [Chapter 10.2.1.4](https://yaml.org/spec/1.2.2/#boolean) | `debug: true`, `verbose: false` |
| Null | [Chapter 10.2.1.1](https://yaml.org/spec/1.2.2/#null-1) | `empty:` or `empty: null` |

### ❌ Not Supported (Advanced YAML 1.2)

These features are part of the full YAML 1.2 specification but are intentionally excluded to maintain simplicity and robustness:

| Feature | YAML 1.2 Reference | Reason |
|---------|-------------------|--------|
| Anchors & Aliases | [Chapter 7.1](https://yaml.org/spec/1.2.2/#71-alias-nodes) | `&anchor`, `*alias` - Complex reference handling |
| Block scalars | [Chapter 8.1](https://yaml.org/spec/1.2.2/#81-block-scalar-styles) | `\|`, `>` - Not parsed by default; opt-in via the `blockscalars` option (v1.6.0+) |
| Flow collections | [Chapter 7.4](https://yaml.org/spec/1.2.2/#74-flow-collection-styles) | `{a: 1}`, `[1, 2]` - JSON-like inline syntax |
| Tags | [Chapter 6.9](https://yaml.org/spec/1.2.2/#69-tag) | `!!map`, `!!seq` - Type annotations |
| Multiple documents | [Chapter 9.2](https://yaml.org/spec/1.2.2/#92-streams) | `---` document separators |

## Version Requirements

| Feature | Minimum Version |
|---------|-----------------|
| Basic functionality | Stata 14.0 |
| Frame support | Stata 16.0 |

## Examples

### Reading and Querying

```stata
* Load configuration
yaml read using pipeline_config.yaml, replace

* Get nested value using colon syntax
yaml get database:connection_string
local conn = r(connection_string)

* List all keys at root level
yaml list, keys level(0)
```

### Validation

```stata
* Check required configuration keys
yaml validate, required(name version api_key)

* Validate with type checking
yaml validate, types(port:numeric debug:boolean)

if (r(valid) == 0) {
    di as error "Invalid configuration"
    exit 198
}
```

### Working with Frames (Stata 16+)

```stata
* Load multiple configurations
yaml read using dev.yaml, frame(dev)
yaml read using prod.yaml, frame(prod)

* Query from specific frame
yaml get host, frame(prod)

* List all YAML data in memory
yaml dir, detail

* Clear specific frame
yaml clear, frame(dev)
```

### Round-trip: Read and Write

```stata
* Read configuration
yaml read using original.yaml, replace

* Modify values
replace value = "new_value" if key == "settings_timeout"

* Write back
yaml write using modified.yaml, replace
```

### Working with Lists

```stata
* Read YAML with lists
yaml read using countries.yaml, replace

* List items in a list
yaml list countries, keys children

* Access individual list items
yaml get countries
* Returns: r(1)="BRA" r(2)="ARG" r(3)="CHL"
```

## Performance Optimization for Large Catalogs

For metadata catalogs with 700+ entries, **vectorized frame-based queries** dramatically outperform iterative `yaml get` calls:

| Approach | Time | Relative |
|----------|------|----------|
| Naive: 733 iterative `yaml get` calls | 15+ seconds | 50× |
| **Optimized: Direct frame dataset query** | **0.3 seconds** | **1×** |

**Key Pattern:**
```stata
yaml read using indicators_catalog.yaml, frame(meta)
frame yaml_meta {
    gen is_nutrition = (value == "NUTRITION") & ///
        regexm(key, "^indicators_[A-Za-z0-9_]+_dataflow$")
    levelsof indicator_code if is_nutrition == 1, local(nutrition_codes)
}
```

Vectorized operations (gen, regexm, levelsof) process all rows at once rather than looping through function calls. Frame isolation provides data protection and instant cleanup. See production examples in `src/y/README.md`.

## Use Cases

- **Pipeline Configuration**: Database connections, API endpoints, timeouts
- **Metadata Management**: Indicator definitions, variable labels, units (optimized for 700+ catalogs)
- **Cross-language Workflows**: Share configurations with R, Python, GitHub Actions
- **Reproducible Research**: Version-controlled configuration files
- **Multi-environment Support**: Dev/staging/prod configurations in separate frames
- **LLM Workflows**: YAML-based tool interfaces and pipeline orchestration

## Design Principles

1. **YAML 1.2 subset**: Implements a restricted block-style subset of the [YAML 1.2 Specification](https://yaml.org/spec/1.2.2/) that covers the configuration files most commonly encountered in analytical workflows.

2. **Block-style focus**: Flow-style (JSON-like) collections, anchors, aliases, and tags are not parsed: they are stored as inspectable literal text. The `bulk` parser refuses lists of mappings with an explicit error.

3. **Stata-Native**: Pure Stata implementation using `file read/write` - no external dependencies (Python, LibYAML, etc.).

4. **Hierarchical Storage**: Flat storage with parent references enables both simple key-value access and hierarchical queries, following the YAML representation model (Chapter 3.2.1).

5. **Frame Support**: Optional frame storage keeps YAML data separate from working datasets (Stata 16+).

6. **Validation First**: Built-in validation ensures configuration correctness before pipeline execution.

## Repository Structure

```
yaml/
├── README.md              # This file
├── .gitignore
├── src/y/
│   ├── yaml.ado           # Main command dispatcher (v3.0.2)
│   ├── yaml.sthlp         # Stata help file
│   └── README.md          # Command documentation with production examples
├── src/_/
│   ├── _yaml_mataread.ado # Mata bulk-load parser (v3.0.2)
│   ├── _yaml_fastread.ado # Mata fast-read parser (v3.0.2)
│   └── _yaml_collapse.ado # Wide-format collapse helper (v1.7.0)
├── qa/
│   ├── run_tests.do       # QA runner (47 tests)
│   ├── README.md          # QA framework documentation
│   ├── scripts/           # Test scripts (38 files)
│   └── fixtures/          # Test fixtures
├── examples/              # Examples and test files
│   ├── README.md
│   ├── yaml_basic_examples.do        # Basic usage examples
│   ├── data/              # Sample YAML files
│   └── logs/              # Output logs from examples
└── paper/                 # Documentation and article source
```

## Suggested Citation

**For the Stata command:**

Azevedo, João Pedro. 2025. "yaml: Stata module for YAML file processing." 
Statistical Software Components, Boston College Department of Economics.

## Author

**João Pedro Azevedo**  
[jpazevedo@unicef.org](mailto:jpazevedo@unicef.org)  
UNICEF  

## References

- **YAML 1.2 Specification**: Ben-Kiki, O., Evans, C., & döt Net, I. (2021). *YAML Ain't Markup Language (YAML™) Version 1.2* (Revision 1.2.2). https://yaml.org/spec/1.2.2/
- **YAML Official Site**: https://yaml.org/

## License

MIT License
