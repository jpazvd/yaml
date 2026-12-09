*! run_tests.do
*! YAML QA runner
*! Date: 19Feb2026

clear all
discard
set more off
set linesize 80
cap log close _all

*===============================================================================
* PARSE COMMAND LINE ARGUMENTS
*===============================================================================

local args `0'
local target_test ""
local verbose 0

foreach arg of local args {
	if upper("`arg'") == "VERBOSE" {
		local verbose 1
	}
	else if upper("`arg'") == "LIST" {
		di as text _n "Available tests:"
		di as text ""
		di as text "  Environment Checks:"
		di as text "  ENV-01   yaml command is available"
		di as text "  ENV-02   yaml help file is available"
		di as text "  ENV-03   yaml version header format"
		di as text "  ENV-04   yaml under test is THIS repo at the expected version"
		di as text ""
		di as text "  Core Examples (smoke tests):"
		di as text "  EX-01    examples/test_yaml.do"
		di as text "  EX-02    examples/test_yaml_improvements.do"
		di as text "  EX-03    examples/yaml_basic_examples.do"
		di as text ""
		di as text "  Regression Tests:"
		di as text "  REG-01   nested lists and parent hierarchy (BUG-1/BUG-2)"
		di as text "  REG-02   frame return value propagation (BUG-3)"
		di as text "  REG-03   subcommand abbreviations (desc, frame, check)"
		di as text "  REG-04   round-trip read/write produces valid YAML (BUG-4)"
		di as text "  REG-05   yaml validate type check matches correct row (BUG-5)"
		di as text "  REG-06   fastread handles brackets/braces in values (BUG-6)"
		di as text "  REG-07   early-exit does not double-close file handle (BUG-7)"
		di as text "  REG-08   yaml list header with parent filter (BUG-8)"
		di as text "  REG-09   sibling parent_stack contamination (BUG-9)"
		di as text "  REG-10   flush-dash sequences of mappings (BUG-10)"
		di as text "  REG-11   consumer catalog corpus parses (BUG-10)"
		di as text "  REG-12   consumer catalog round-trip fidelity"
		di as text "  REG-13   yaml list stata option compound quotes (BUG-11)"
		di as text "  REG-14   yaml write scalars() emits scalars (BUG-12)"
		di as text "  REG-15   generated harmonization do-file runs (BUG-13)"
		di as text "  REG-16   quote characters in values parse (BUG-14)"
		di as text "  REG-17   BUG-15 counterfactual (v2.0.0 fails, current passes)"
		di as text "  REG-18   RR suite, 16 checks (RR-01..RR-16)"
		di as text "  REG-19   yaml write quotes unsafe values; value and type round-trip"
		di as text "  REG-20   yaml write output read by an outside parser (PyYAML)"
		di as text "  REG-21   canonical parser reads backticks and quote pairs (#42)"
		di as text "  REG-22   fastread returns the canonical rows (parity on every YAML file) (#51)"
		di as text "  REG-23   a quoted value over several lines is read whole, all readers (#61)"
		di as text "  REG-24   a quoted value reads the same wrapped and unwrapped, all readers (#64)"
		di as text ""
		di as text "  Feature Tests (v1.6.0):"
		di as text "  FEAT-01  embedded double quotes via Mata st_sstore"
		di as text "  FEAT-02  block scalar support in canonical parser"
		di as text "  FEAT-03  continuation lines for multi-line scalars"
		di as text "  FEAT-04  strL option prevents value truncation"
		di as text "  FEAT-05  Mata bulk-load produces correct output (Phase 2)"
		di as text "  FEAT-06  collapse option produces wide-format output (Phase 2)"
		di as text "  FEAT-07  Performance comparison across parser modes (Phase 2)"
		di as text "  FEAT-08  Frame-based query operations (wbopendata-style)"
		di as text ""
		di as text "  Feature Tests (v1.8.0):"
		di as text "  FEAT-09  colfields() and maxlevel() collapse filter options"
		di as text ""
		di as text "  Integration Tests:"
		di as text "  INT-01   unicefdata yaml → cache → lookup pipeline"
		di as text "  INT-02   wbopendata reads its indicators with this yaml"
		di as text "  INT-03   Packages that use yaml accept this version"
		di as text ""
		di as text "  Consumer-Contract Tests:"
		di as text "  CON-01   wbopendata's yaml call (indicators preset)"
		di as text "  CON-02   unicefData's yaml call (bulk collapse colfields)"
		di as text "  CON-03   wbopendata's calling program returns its dataset"
		di as text "  CON-04   unicefData's calling program returns its dataset"
		exit
	}
	else {
		local target_test "`arg'"
	}
}

*===============================================================================
* SETUP
*===============================================================================

local root = c(pwd)
local exdir "`root'/examples"
local qadir "`root'/qa"
local logfile "`qadir'/logs/run_tests.log"
local histfile "`qadir'/test_history.txt"

adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"

* Ensure fixtures are extracted from fixtures.zip
qui do "`qadir'/_unpack_fixtures.do"

cap log close _testlog
cap log using "`logfile'", replace text name(_testlog)
if _rc != 0 {
	local timestamp = subinstr(c(current_time),":","-",.)
	local logfile "`qadir'/logs/run_tests_`timestamp'.log"
	log using "`logfile'", replace text name(_testlog)
}

* Capture start time
local start_time = c(current_time)

* Extract yaml.ado version
local ado_version "unknown"
cap findfile yaml.ado
if _rc == 0 {
	local fn = r(fn)
	local fnsafe = subinstr("`fn'","\\","/",.)
	tempname fh
	cap file open `fh' using "`fnsafe'", read
	if _rc == 0 {
		file read `fh' line
		while r(eof)==0 & "`ado_version'"=="unknown" {
			if regexm(`"`line'"', "^[*]! v ([0-9]+[.][0-9]+[.][0-9]+)") {
				local ado_version = regexs(1)
			}
			file read `fh' line
		}
		file close `fh'
	}
}

* Get git branch name
local git_branch "(unknown)"
cap {
	tempfile gitbranch
	shell git -C "`root'" branch --show-current > "`gitbranch'" 2>&1
	tempname gbfh
	file open `gbfh' using "`gitbranch'", read text
	file read `gbfh' git_branch
	file close `gbfh'
	local git_branch = strtrim("`git_branch'")
	if "`git_branch'" == "" local git_branch "(unknown)"
}

if `verbose' == 1 {
	set trace on
	set tracedepth 4
}

global test_count = 0
global pass_count = 0
global fail_count = 0
global skip_count = 0
global failed_tests = ""

*===============================================================================
* HELPER PROGRAMS
*===============================================================================

qui do "`qadir'/_define_helpers.do"

*===============================================================================
* DISPLAY HEADER
*===============================================================================

di as text "{hline 70}"
di as text "YAML QA RUNNER"
di as text "{hline 70}"
di as text "Date: " c(current_date) " " c(current_time)
di as text "Root: " c(pwd)
di as text "Stata: " c(stata_version)
if "`target_test'" != "" {
	di as text "Target Test: " "`target_test'"
}
if `verbose' == 1 {
	di as text "Verbose Mode: ENABLED"
}
di as text "{hline 70}"

*===============================================================================
* TESTS
*===============================================================================

* ENV-01: yaml command is available
if "`target_test'" == "" | "`target_test'" == "ENV-01" {
	test_start, id("ENV-01") desc("yaml command is available")
	capture which yaml
	if _rc == 0 {
		test_pass, id("ENV-01")
	}
	else {
		test_fail, id("ENV-01") msg("yaml not found in adopath (rc=`=_rc')")
	}
}

* ENV-02: help file is available
if "`target_test'" == "" | "`target_test'" == "ENV-02" {
	test_start, id("ENV-02") desc("yaml help file is available")
	capture help yaml
	if _rc == 0 {
		test_pass, id("ENV-02")
	}
	else {
		test_fail, id("ENV-02") msg("help yaml failed (rc=`=_rc')")
	}
}

* ENV-03: version header format
if "`target_test'" == "" | "`target_test'" == "ENV-03" {
	test_start, id("ENV-03") desc("yaml version header format")
	cap findfile yaml.ado
	if _rc != 0 {
		test_fail, id("ENV-03") msg("yaml.ado not found (rc=`=_rc')")
	}
	else {
		local fn = r(fn)
		local fnsafe = subinstr("`fn'","\\","/",.)
		tempname fh
		cap file open `fh' using "`fnsafe'", read
		if _rc != 0 {
			test_fail, id("ENV-03") msg("unable to read yaml.ado (rc=`=_rc')")
		}
		else {
			local vmatch 0
			file read `fh' line
			while r(eof)==0 & `vmatch'==0 {
				if regexm(`"`line'"', "^[*]! v [0-9]+[.][0-9]+[.][0-9]+") {
					local vmatch 1
				}
				file read `fh' line
			}
			file close `fh'
			if `vmatch' == 1 {
				test_pass, id("ENV-03")
			}
			else {
				test_fail, id("ENV-03") msg("version header not found")
			}
		}
	}
}

* ENV-04: the yaml being tested is THIS working tree's, at the version the
* working tree declares. -which yaml- succeeding is not enough: an installed
* copy earlier on the adopath shadows src/y silently, and the suite then
* certifies code that is not the code under review. Expected version is READ
* from src/y/yaml.ado rather than hardcoded, so the check needs no edit at
* release time and cannot drift from the package it guards.
if "`target_test'" == "" | "`target_test'" == "ENV-04" {
	test_start, id("ENV-04") desc("yaml under test is this repo at the expected version")

	* what the working tree declares
	local want ""
	tempname wfh
	capture file open `wfh' using "`root'/src/y/yaml.ado", read text
	if (_rc == 0) {
		local n 0
		file read `wfh' wline
		while (r(eof) == 0 & "`want'" == "" & `n' < 12) {
			if regexm(`"`wline'"', "^[*]! v +([0-9]+[.][0-9]+[.][0-9]+)") {
				local want = regexs(1)
			}
			local n = `n' + 1
			file read `wfh' wline
		}
		file close `wfh'
	}

	* what the adopath actually resolves
	local got ""
	local gotpath ""
	capture findfile yaml.ado
	if (_rc == 0) {
		local gotpath = subinstr("`r(fn)'", "\\", "/", .)
		tempname gfh
		capture file open `gfh' using "`gotpath'", read text
		if (_rc == 0) {
			local n 0
			file read `gfh' gline
			while (r(eof) == 0 & "`got'" == "" & `n' < 12) {
				if regexm(`"`gline'"', "^[*]! v +([0-9]+[.][0-9]+[.][0-9]+)") {
					local got = regexs(1)
				}
				local n = `n' + 1
				file read `gfh' gline
			}
			file close `gfh'
		}
	}

	local rootsafe = subinstr("`root'", "\\", "/", .)
	local inrepo = (strpos(lower("`gotpath'"), lower("`rootsafe'/src/y")) == 1)

	if ("`want'" == "") {
		test_fail, id("ENV-04") msg("cannot read expected version from src/y/yaml.ado")
	}
	else if ("`got'" == "") {
		test_fail, id("ENV-04") msg("cannot read version of the resolved yaml.ado")
	}
	else if (!`inrepo') {
		test_fail, id("ENV-04") msg("SHADOWED: testing `gotpath' (v`got'), not this repo's src/y (v`want')")
	}
	else if ("`got'" != "`want'") {
		test_fail, id("ENV-04") msg("version mismatch: resolved v`got', working tree declares v`want'")
	}
	else {
		di as text "  yaml v`got' resolved from this repo"
		test_pass, id("ENV-04")
	}
}

* EX-01: examples/test_yaml.do
if "`target_test'" == "" | "`target_test'" == "EX-01" {
	test_start, id("EX-01") desc("examples/test_yaml.do")
	quietly cd "`exdir'"
	capture quietly do "test_yaml.do"
	local erc = _rc
	quietly cd "`root'"
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("EX-01")
	}
	else {
		test_fail, id("EX-01") msg("test_yaml.do failed (rc=`erc')")
	}
}

* EX-02: examples/test_yaml_improvements.do
if "`target_test'" == "" | "`target_test'" == "EX-02" {
	test_start, id("EX-02") desc("examples/test_yaml_improvements.do")
	quietly cd "`exdir'"
	capture quietly do "test_yaml_improvements.do"
	local erc = _rc
	quietly cd "`root'"
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("EX-02")
	}
	else {
		test_fail, id("EX-02") msg("test_yaml_improvements.do failed (rc=`erc')")
	}
}

* EX-03: examples/yaml_basic_examples.do
if "`target_test'" == "" | "`target_test'" == "EX-03" {
	test_start, id("EX-03") desc("examples/yaml_basic_examples.do")
	quietly cd "`exdir'"
	capture quietly do "yaml_basic_examples.do"
	local erc = _rc
	quietly cd "`root'"
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("EX-03")
	}
	else {
		test_fail, id("EX-03") msg("yaml_basic_examples.do failed (rc=`erc')")
	}
}

* REG-01: nested lists and parent hierarchy (BUG-1/BUG-2)
if "`target_test'" == "" | "`target_test'" == "REG-01" {
	test_start, id("REG-01") desc("nested lists and parent hierarchy (BUG-1/BUG-2)")
	capture quietly do "`qadir'/scripts/test_bug1_bug2.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-01")
	}
	else {
		test_fail, id("REG-01") msg("test_bug1_bug2.do failed (rc=`erc')")
	}
}

* REG-02: frame return value propagation (BUG-3)
if "`target_test'" == "" | "`target_test'" == "REG-02" {
	test_start, id("REG-02") desc("frame return value propagation (BUG-3)")
	if `c(stata_version)' >= 16 {
		capture quietly do "`qadir'/scripts/test_bug3_frame_returns.do"
		local erc = _rc
		qui do "`qadir'/_define_helpers.do"
		if `erc' == 0 {
			test_pass, id("REG-02")
		}
		else {
			test_fail, id("REG-02") msg("test_bug3_frame_returns.do failed (rc=`erc')")
		}
	}
	else {
		test_skip, id("REG-02") msg("requires Stata 16+ (frames)")
	}
}

* REG-03: subcommand abbreviations (desc, frame, check)
if "`target_test'" == "" | "`target_test'" == "REG-03" {
	test_start, id("REG-03") desc("subcommand abbreviations (desc, frame, check)")
	capture quietly do "`qadir'/scripts/test_abbreviations.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-03")
	}
	else {
		test_fail, id("REG-03") msg("test_abbreviations.do failed (rc=`erc')")
	}
}

* REG-04: round-trip read/write produces valid YAML (BUG-4)
if "`target_test'" == "" | "`target_test'" == "REG-04" {
	test_start, id("REG-04") desc("round-trip read/write produces valid YAML (BUG-4)")
	capture quietly do "`qadir'/scripts/test_roundtrip.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-04")
	}
	else {
		test_fail, id("REG-04") msg("test_roundtrip.do failed (rc=`erc')")
	}
}

* REG-05: yaml validate type check matches correct row (BUG-5)
if "`target_test'" == "" | "`target_test'" == "REG-05" {
	test_start, id("REG-05") desc("yaml validate type check matches correct row (BUG-5)")
	capture quietly do "`qadir'/scripts/test_validate_types.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-05")
	}
	else {
		test_fail, id("REG-05") msg("test_validate_types.do failed (rc=`erc')")
	}
}

* REG-06: fastread handles brackets/braces in values (BUG-6)
if "`target_test'" == "" | "`target_test'" == "REG-06" {
	test_start, id("REG-06") desc("fastread handles brackets/braces in values (BUG-6)")
	capture quietly do "`qadir'/scripts/test_brackets_in_values.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-06")
	}
	else {
		test_fail, id("REG-06") msg("test_brackets_in_values.do failed (rc=`erc')")
	}
}

* REG-07: early-exit does not double-close file handle (BUG-7)
if "`target_test'" == "" | "`target_test'" == "REG-07" {
	test_start, id("REG-07") desc("early-exit does not double-close file handle (BUG-7)")
	capture quietly do "`qadir'/scripts/test_early_exit.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-07")
	}
	else {
		test_fail, id("REG-07") msg("test_early_exit.do failed (rc=`erc')")
	}
}

* REG-08: yaml list header displays correctly with parent filter (BUG-8)
if "`target_test'" == "" | "`target_test'" == "REG-08" {
	test_start, id("REG-08") desc("yaml list header with parent filter (BUG-8)")
	capture quietly do "`qadir'/scripts/test_list_header.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-08")
	}
	else {
		test_fail, id("REG-08") msg("test_list_header.do failed (rc=`erc')")
	}
}

* REG-09: sibling parent_stack contamination (BUG-9)
if "`target_test'" == "" | "`target_test'" == "REG-09" {
	test_start, id("REG-09") desc("sibling parent_stack contamination (BUG-9)")
	capture quietly do "`qadir'/scripts/test_sibling_parent_stack.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-09")
	}
	else {
		test_fail, id("REG-09") msg("test_sibling_parent_stack.do failed (rc=`erc')")
	}
}

* REG-10: flush-dash sequences of mappings parse as siblings (BUG-10)
if "`target_test'" == "" | "`target_test'" == "REG-10" {
	test_start, id("REG-10") desc("flush-dash sequences of mappings (BUG-10)")
	capture quietly do "`qadir'/scripts/test_flush_seqmap.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-10")
	}
	else {
		test_fail, id("REG-10") msg("test_flush_seqmap.do failed (rc=`erc')")
	}
}

* REG-11: vendored real consumer catalogs all parse (BUG-10 corpus guard)
if "`target_test'" == "" | "`target_test'" == "REG-11" {
	test_start, id("REG-11") desc("consumer catalog corpus parses (BUG-10)")
	capture quietly do "`qadir'/scripts/test_catalog_corpus.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-11")
	}
	else {
		test_fail, id("REG-11") msg("test_catalog_corpus.do failed (rc=`erc')")
	}
}

* REG-12: consumer catalogs round-trip through yaml write (data-preserving)
if "`target_test'" == "" | "`target_test'" == "REG-12" {
	test_start, id("REG-12") desc("consumer catalog round-trip fidelity")
	capture quietly do "`qadir'/scripts/test_catalog_roundtrip.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-12")
	}
	else {
		test_fail, id("REG-12") msg("test_catalog_roundtrip.do failed (rc=`erc')")
	}
}

* REG-13: yaml list, stata returns usable compound-quoted keys (BUG-11)
if "`target_test'" == "" | "`target_test'" == "REG-13" {
	test_start, id("REG-13") desc("yaml list stata option compound quotes (BUG-11)")
	capture quietly do "`qadir'/scripts/test_list_stata_quotes.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-13")
	}
	else {
		test_fail, id("REG-13") msg("test_list_stata_quotes.do failed (rc=`erc')")
	}
}

* REG-14: yaml write, scalars() actually emits the named scalars (BUG-12)
if "`target_test'" == "" | "`target_test'" == "REG-14" {
	test_start, id("REG-14") desc("yaml write scalars() emits scalars (BUG-12)")
	capture quietly do "`qadir'/scripts/test_write_scalars.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-14")
	}
	else {
		test_fail, id("REG-14") msg("test_write_scalars.do failed (rc=`erc')")
	}
}

* REG-15: the do-file yaml_harmonize generates must run, including on an
* extract that does not carry every source variable (BUG-13)
if "`target_test'" == "" | "`target_test'" == "REG-15" {
	test_start, id("REG-15") desc("generated harmonization do-file runs (BUG-13)")
	capture quietly do "`qadir'/scripts/test_harmonize.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-15")
	}
	else {
		test_fail, id("REG-15") msg("test_harmonize.do failed (rc=`erc')")
	}
}

* REG-16: values containing quotes / unmatched parentheses parse (BUG-14)
if "`target_test'" == "" | "`target_test'" == "REG-16" {
	test_start, id("REG-16") desc("quote characters in values parse (BUG-14)")
	capture quietly do "`qadir'/scripts/test_quotes_in_values.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-16")
	}
	else {
		test_fail, id("REG-16") msg("test_quotes_in_values.do failed (rc=`erc')")
	}
}

* REG-17: BUG-15 counterfactual -- materializes v2.0.0 yaml_write from git,
* proves the quote-bearing scalars() write fails there (198 abort, truncated
* file, 602 lockout), then proves the current build passes verbatim
if "`target_test'" == "" | "`target_test'" == "REG-17" {
	test_start, id("REG-17") desc("BUG-15 counterfactual (v2.0.0 fails, current passes)")
	capture quietly do "`qadir'/scripts/test_bug15_counterfactual.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-17")
	}
	else {
		test_fail, id("REG-17") msg("test_bug15_counterfactual.do failed (rc=`erc')")
	}
}

* REG-18: the RR regression suite (16 checks, RR-01..RR-16), covering
* behaviors pinned down while validating v2.0.0. It is self-contained
* and fail-fast: a bare -assert- aborts it at the first failure, so rc alone
* is the verdict and the last "RR-nn ... OK" line in the log says how far it
* got. Running it from here is what makes it part of every suite run rather
* than a step someone has to remember.
if "`target_test'" == "" | "`target_test'" == "REG-18" {
	test_start, id("REG-18") desc("RR suite, 16 checks (RR-01..RR-16)")
	capture quietly do "`qadir'/scripts/test_rr_regressions.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	* The suite writes fixtures into the current directory and erases them on
	* completion; an abort leaves them behind, so clear them either way.
	foreach f in rr_fix1.yaml rr_fix2.yaml rr_fix3.yaml rr_fix4.yaml ///
	             rr_fix1_out.yaml rr_fix2_out.yaml rr_fix3_out.yaml {
		cap erase "`f'"
	}
	if `erc' == 0 {
		test_pass, id("REG-18")
	}
	else {
		test_fail, id("REG-18") msg("test_rr_regressions.do failed (rc=`erc')")
	}
}

* REG-19: yaml write quotes what plain YAML would misread, and yaml read
* returns the value and the type written (v2.1.0). On 2.0.1 it fails at the
* first check: a value with ": " or a leading "[" was written as it is, and a
* quoted '1.0' came back as a number.
if "`target_test'" == "" | "`target_test'" == "REG-19" {
	test_start, id("REG-19") desc("yaml write quotes unsafe values; value and type round-trip")
	capture quietly do "`qadir'/scripts/test_write_quoting.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-19")
	}
	else {
		test_fail, id("REG-19") msg("test_write_quoting.do failed (rc=`erc')")
	}
}

* REG-20: the file yaml write produces is read by an OUTSIDE parser. yaml read
* is lenient where the old writer was loose, so the package's own round trip
* passed on files nothing else could read. Needs Stata 16+ with Python and
* PyYAML: without them the test is SKIPPED and says so. It is never counted
* as passed without having run.
if "`target_test'" == "" | "`target_test'" == "REG-20" {
	test_start, id("REG-20") desc("yaml write output read by an outside parser (PyYAML)")
	local _havepy = 0
	if (c(stata_version) >= 16) {
		capture python: import yaml
		local _havepy = (_rc == 0)
	}
	if `_havepy' {
		capture quietly do "`qadir'/scripts/test_write_external.do"
		local erc = _rc
		qui do "`qadir'/_define_helpers.do"
		if `erc' == 0 {
			test_pass, id("REG-20")
		}
		else {
			test_fail, id("REG-20") msg("test_write_external.do failed (rc=`erc')")
		}
	}
	else {
		test_skip, id("REG-20") msg("needs Stata 16+ with Python and PyYAML; yaml write output was NOT checked by an outside parser")
	}
}

* REG-21: the canonical parser reads a line with a backtick (comments
* included) or a double quote followed by a single quote (issue #42). Up to
* 2.0.1 one such line failed the whole read with r(132).
if "`target_test'" == "" | "`target_test'" == "REG-21" {
	test_start, id("REG-21") desc("canonical parser reads backticks and quote pairs (#42)")
	capture quietly do "`qadir'/scripts/test_issue42_lines.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-21")
	}
	else {
		test_fail, id("REG-21") msg("test_issue42_lines.do failed (rc=`erc')")
	}
}

* REG-22: fastread is the canonical parser in Mata (v3.0.0): both parsers
* are compared row by row on fixtures and on every YAML file in the repo; a
* backtick or a "' pair no longer fails fastread with r(132) (#51). Against
* 2.1.0 it fails at the first comparison.
if "`target_test'" == "" | "`target_test'" == "REG-22" {
	test_start, id("REG-22") desc("fastread returns the canonical rows (parity on every YAML file) (#51)")
	capture quietly do "`qadir'/scripts/test_fastread_v22.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-22")
	}
	else {
		test_fail, id("REG-22") msg("test_fastread_v22.do failed (rc=`erc')")
	}
}

* REG-23: a quoted value that runs over several lines is read whole by the
* canonical parser, fastread and bulk, as PyYAML reads it: a continuation
* line holding ": " or ending in ":" is text, not a key; the outer quotes are
* stripped and '' decoded; blank lines are line breaks; a quoted list item
* is joined too (issue #61). Against 3.0.0 it fails in all three readers.
* A quote that never closes, or is cut off by a line no deeper than its key,
* is kept as written, as 3.0.0 reads it (RR-5 pins the same for one value).
if "`target_test'" == "" | "`target_test'" == "REG-23" {
	test_start, id("REG-23") desc("a quoted value over several lines is read whole, all readers (#61)")
	capture quietly do "`qadir'/scripts/test_issue61_multiline.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-23")
	}
	else {
		test_fail, id("REG-23") msg("test_issue61_multiline.do failed (rc=`erc')")
	}
}

* REG-24: a quoted value reads the same wrapped over several lines as on one
* line, in the canonical parser, fastread and bulk (issue #64). The fixture
* qa/fixtures/wrapped_quoted.yaml is written by PyYAML: the same 180 values
* at width 80, at width 40 and unwrapped, with the wrap point sliding across
* each sentence, so a line ends in '' or in a backslash and opens with "- ",
* "#" or an escaped space. Hand-written values with typed expectations add
* wrapped list items, a CRLF file, a list of mappings and one-line values
* that end in an escaped quote. The test takes the 3.0.1 readers from git
* and requires them to fail: the canonical parser cut a value whose first
* line ends in an escaped quote, and all three readers kept the backslashes
* of an escaped line break in double quotes.
if "`target_test'" == "" | "`target_test'" == "REG-24" {
	test_start, id("REG-24") desc("a quoted value reads the same wrapped and unwrapped, all readers (#64)")
	capture quietly do "`qadir'/scripts/test_issue64_wrapped.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("REG-24")
	}
	else {
		test_fail, id("REG-24") msg("test_issue64_wrapped.do failed (rc=`erc')")
	}
}

*===============================================================================
* FEATURE TESTS (v1.6.0)
*===============================================================================

* FEAT-01: embedded double quotes via Mata st_sstore
if "`target_test'" == "" | "`target_test'" == "FEAT-01" {
	test_start, id("FEAT-01") desc("embedded double quotes via Mata st_sstore")
	capture quietly do "`qadir'/scripts/test_embedded_quotes.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-01")
	}
	else {
		test_fail, id("FEAT-01") msg("test_embedded_quotes.do failed (rc=`erc')")
	}
}

* FEAT-02: block scalar support in canonical parser
if "`target_test'" == "" | "`target_test'" == "FEAT-02" {
	test_start, id("FEAT-02") desc("block scalar support in canonical parser")
	capture quietly do "`qadir'/scripts/test_block_scalars.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-02")
	}
	else {
		test_fail, id("FEAT-02") msg("test_block_scalars.do failed (rc=`erc')")
	}
}

* FEAT-03: continuation lines for multi-line scalars
if "`target_test'" == "" | "`target_test'" == "FEAT-03" {
	test_start, id("FEAT-03") desc("continuation lines for multi-line scalars")
	capture quietly do "`qadir'/scripts/test_continuation_lines.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-03")
	}
	else {
		test_fail, id("FEAT-03") msg("test_continuation_lines.do failed (rc=`erc')")
	}
}

* FEAT-04: strL option prevents value truncation
if "`target_test'" == "" | "`target_test'" == "FEAT-04" {
	test_start, id("FEAT-04") desc("strL option prevents value truncation")
	capture quietly do "`qadir'/scripts/test_strl_option.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-04")
	}
	else {
		test_fail, id("FEAT-04") msg("test_strl_option.do failed (rc=`erc')")
	}
}

* FEAT-05: Mata bulk-load produces correct output (Phase 2 — skips if not implemented)
if "`target_test'" == "" | "`target_test'" == "FEAT-05" {
	test_start, id("FEAT-05") desc("Mata bulk-load produces correct output")
	capture quietly do "`qadir'/scripts/test_mata_bulk.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-05")
	}
	else {
		test_fail, id("FEAT-05") msg("test_mata_bulk.do failed (rc=`erc')")
	}
}

* FEAT-06: collapse option produces wide-format output (Phase 2 — skips if not implemented)
if "`target_test'" == "" | "`target_test'" == "FEAT-06" {
	test_start, id("FEAT-06") desc("collapse option produces wide-format output")
	capture quietly do "`qadir'/scripts/test_collapse.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-06")
	}
	else {
		test_fail, id("FEAT-06") msg("test_collapse.do failed (rc=`erc')")
	}
}

* FEAT-07: Performance comparison across parser modes (Phase 2)
if "`target_test'" == "" | "`target_test'" == "FEAT-07" {
	test_start, id("FEAT-07") desc("Performance comparison across parser modes")
	capture quietly do "`qadir'/scripts/test_timing.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-07")
	}
	else {
		test_fail, id("FEAT-07") msg("test_timing.do failed (rc=`erc')")
	}
}

* FEAT-08: Frame-based query operations (wbopendata-style)
if "`target_test'" == "" | "`target_test'" == "FEAT-08" {
	test_start, id("FEAT-08") desc("Frame-based query operations")
	if `c(stata_version)' >= 16 {
		capture quietly do "`qadir'/scripts/test_frame_queries.do"
		local erc = _rc
		qui do "`qadir'/_define_helpers.do"
		if `erc' == 0 {
			test_pass, id("FEAT-08")
		}
		else {
			test_fail, id("FEAT-08") msg("test_frame_queries.do failed (rc=`erc')")
		}
	}
	else {
		test_skip, id("FEAT-08") msg("requires Stata 16+ (frames)")
	}
}

* FEAT-09: colfields() and maxlevel() collapse filter options (v1.8.0)
if "`target_test'" == "" | "`target_test'" == "FEAT-09" {
	test_start, id("FEAT-09") desc("colfields() and maxlevel() collapse options")
	capture quietly do "`qadir'/scripts/test_collapse_options.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("FEAT-09")
	}
	else {
		test_fail, id("FEAT-09") msg("test_collapse_options.do failed (rc=`erc')")
	}
}

* INT-01: unicefdata integration (yaml → cache → lookup)
if "`target_test'" == "" | "`target_test'" == "INT-01" {
	test_start, id("INT-01") desc("unicefdata yaml → cache integration")
	capture quietly do "`qadir'/scripts/test_unicefdata_integration.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("INT-01")
	}
	else {
		test_fail, id("INT-01") msg("test_unicefdata_integration.do failed (rc=`erc')")
	}
}

* INT-02: wbopendata reads its indicator metadata with this yaml (3.0.0)
if "`target_test'" == "" | "`target_test'" == "INT-02" {
	test_start, id("INT-02") desc("wbopendata reads its indicators with this yaml")
	capture quietly do "`qadir'/scripts/test_wbopendata_integration.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("INT-02")
	}
	else {
		test_fail, id("INT-02") msg("test_wbopendata_integration.do failed (rc=`erc')")
	}
}

* INT-03: packages that use yaml accept this version (3.0.0)
if "`target_test'" == "" | "`target_test'" == "INT-03" {
	test_start, id("INT-03") desc("Packages that use yaml accept this version")
	capture quietly do "`qadir'/scripts/test_cross_package_sync.do"
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("INT-03")
	}
	else {
		test_fail, id("INT-03") msg("test_cross_package_sync.do failed (rc=`erc')")
	}
}

*-------------------------------------------------------------------------------
* Consumer-contract tests (CON): the yaml calls of wbopendata and unicefData,
* run against src/ with small fixtures and copies of their calling programs.
* They need no other repository; INT-03 checks the copies are current.
*-------------------------------------------------------------------------------

* CON-01: wbopendata's call: yaml read, indicators replace blockscalars strl
if "`target_test'" == "" | "`target_test'" == "CON-01" {
	test_start, id("CON-01") desc("wbopendata's yaml call (indicators preset)")
	capture quietly do "`qadir'/scripts/test_consumer_contracts.do" CON-01
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("CON-01")
	}
	else {
		test_fail, id("CON-01") msg("test_consumer_contracts.do CON-01 failed (rc=`erc')")
	}
}

* CON-02: unicefData's call: yaml read, bulk collapse replace colfields(...)
if "`target_test'" == "" | "`target_test'" == "CON-02" {
	test_start, id("CON-02") desc("unicefData's yaml call (bulk collapse colfields)")
	capture quietly do "`qadir'/scripts/test_consumer_contracts.do" CON-02
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("CON-02")
	}
	else {
		test_fail, id("CON-02") msg("test_consumer_contracts.do CON-02 failed (rc=`erc')")
	}
}

* CON-03: wbopendata's __wbod_parse_yaml_ind_v2 (copy in qa/fixtures/consumers)
if "`target_test'" == "" | "`target_test'" == "CON-03" {
	test_start, id("CON-03") desc("wbopendata's calling program returns its dataset")
	capture quietly do "`qadir'/scripts/test_consumer_contracts.do" CON-03
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("CON-03")
	}
	else {
		test_fail, id("CON-03") msg("test_consumer_contracts.do CON-03 failed (rc=`erc')")
	}
}

* CON-04: unicefData's __unicef_parse_ind_yaml_v2 (copy in qa/fixtures/consumers)
if "`target_test'" == "" | "`target_test'" == "CON-04" {
	test_start, id("CON-04") desc("unicefData's calling program returns its dataset")
	capture quietly do "`qadir'/scripts/test_consumer_contracts.do" CON-04
	local erc = _rc
	qui do "`qadir'/_define_helpers.do"
	if `erc' == 0 {
		test_pass, id("CON-04")
	}
	else {
		test_fail, id("CON-04") msg("test_consumer_contracts.do CON-04 failed (rc=`erc')")
	}
}

*===============================================================================
* SUMMARY
*===============================================================================

di as text ""
di as text "{hline 70}"
di as text "{bf:{center 70:TEST SUMMARY}}"
di as text "{hline 70}"
di as text ""
di as text "  Total Tests:   " as result $test_count
di as result "  Passed:        " $pass_count
if $fail_count > 0 {
	di as err "  Failed:        " $fail_count
}
else {
	di as text "  Failed:        " as result $fail_count
}
di as text "  Skipped:       " $skip_count
di as text ""

if $fail_count == 0 {
	di as result "  ALL TESTS PASSED"
}
else {
	di as err "  SOME TESTS FAILED"
	di as text "  Failed: $failed_tests"
}
di as text "{hline 70}"

log close _testlog

*===============================================================================
* WRITE TO TEST HISTORY
*===============================================================================

* Capture end time and calculate duration
local end_time = c(current_time)
local start_h = real(substr("`start_time'", 1, 2))
local start_m = real(substr("`start_time'", 4, 2))
local start_s = real(substr("`start_time'", 7, 2))
local end_h = real(substr("`end_time'", 1, 2))
local end_m = real(substr("`end_time'", 4, 2))
local end_s = real(substr("`end_time'", 7, 2))
local start_secs = `start_h' * 3600 + `start_m' * 60 + `start_s'
local end_secs = `end_h' * 3600 + `end_m' * 60 + `end_s'
local duration_secs = `end_secs' - `start_secs'
if `duration_secs' < 0 local duration_secs = `duration_secs' + 86400
local duration_min = floor(`duration_secs' / 60)
local duration_sec = mod(`duration_secs', 60)
local duration_str = "`duration_min'm `duration_sec's"

* Write to history file (only if running all tests)
if "`target_test'" == "" {
	local sep "======================================================================"

	cap file open fh using "`histfile'", write append
	if _rc == 0 {
		file write fh _n "`sep'" _n
		file write fh "Test Run:  `c(current_date)'" _n
		file write fh "Started:   `start_time'" _n
		file write fh "Ended:     `end_time'" _n
		file write fh "Duration:  `duration_str'" _n
		file write fh "Branch:    `git_branch'" _n
		file write fh "Version:   `ado_version'" _n
		file write fh "Stata:     `c(stata_version)'" _n
		file write fh "Tests:     $test_count run, $pass_count passed, $fail_count failed" _n
		file write fh "Skipped:   $skip_count" _n
		if $fail_count == 0 {
			file write fh "Result:    ALL TESTS PASSED" _n
		}
		else {
			file write fh "Result:    FAILED" _n
			file write fh "Failed:    $failed_tests" _n
		}
		file write fh "Log:       run_tests.log" _n
		file write fh "`sep'" _n
		file close fh

		di as text "History appended to: `histfile'"
	}
}
else {
	di as text "(Single test mode - history not updated)"
}
