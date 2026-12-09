*! test_consumer_contracts.do
*! CON-01 to CON-04: the yaml calls of the packages that use yaml still work
*! Date: 08Dec2026 (ported to 3.0.0 from port/consumer-contracts, 26Jul2026)
*!
*! wbopendata and unicefData read their indicator metadata with yaml. These
*! tests run the calls they make against this checkout's src/ and check the
*! result, so a change that would break them fails here first. They need no
*! other repository: the fixtures are small files in qa/fixtures, and the
*! packages' calling programs are copies in qa/fixtures/consumers.
*!
*!   CON-01  wbopendata's call:  yaml read, indicators replace blockscalars strl
*!   CON-02  unicefData's call:  yaml read, bulk collapse replace colfields(...)
*!   CON-03  wbopendata's program __wbod_parse_yaml_ind_v2 returns its
*!           11-variable dataset
*!   CON-04  unicefData's program __unicef_parse_ind_yaml_v2 returns its
*!           11-variable dataset
*!
*! CON-01/02 check the yaml call alone; CON-03/04 also check what the
*! packages do with its result (renames, list joins, defaults).
*! INT-03 checks that the copies still match the packages' files.
*!
*! Run from the repo root:
*!   do qa/scripts/test_consumer_contracts.do           // all four
*!   do qa/scripts/test_consumer_contracts.do CON-03    // one
*! qa/run_tests.do runs them one at a time.

args target
clear
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"
local fx "`root'/qa/fixtures"

capture which yaml
if _rc {
    di as error "yaml not found (expected in `root'/src/y)"
    exit 111
}

* CON-03: wbopendata's program falls back to the package's own parser when
* the yaml read fails. Define that parser as an error, so a failed read
* cannot pass the test. Dropped at the end of this file.
capture program drop __wbod_parse_yaml_ind
program define __wbod_parse_yaml_ind
    di as error "CON-03: the yaml read failed and the program fell back to its own parser"
    exit 9
end

*-------------------------------------------------------------------------------
* CON-01  wbopendata's call: the indicators preset (bulk, collapse and the
*         default indicator colfields)
*-------------------------------------------------------------------------------
if ("`target'" == "" | "`target'" == "CON-01") {
    yaml read using "`fx'/contract_wbopendata.yaml", indicators replace blockscalars strl

    assert _N == 2
    foreach v in ind_code code name source_id source_name description unit ///
                 topic_ids topic_names limited_data {
        confirm variable `v'
    }
    count if ind_code == "1.0.HCount.1.90usd" & code == "1.0.HCount.1.90usd"
    assert r(N) == 1
    count if ind_code == "SI.POV.DDAY" & source_name == "World Development Indicators"
    assert r(N) == 1
    * a list (topic_ids) is kept in the row
    count if ind_code == "1.0.HCount.1.90usd" & strpos(topic_ids, "11")
    assert r(N) == 1
    di as result "CON-01  wbopendata's yaml call                   OK"
}

*-------------------------------------------------------------------------------
* CON-02  unicefData's call: bulk collapse with its own colfields
*-------------------------------------------------------------------------------
if ("`target'" == "" | "`target'" == "CON-02") {
    yaml read using "`fx'/contract_unicefdata.yaml", bulk collapse replace ///
        colfields(code;name;description;urn;parent;tier;tier_reason;dataflows;disaggregations;disaggregations_with_totals)

    assert _N == 2
    foreach v in ind_code code name description urn parent {
        confirm variable `v'
    }
    count if ind_code == "CME" & code == "CME" & name == "Child mortality"
    assert r(N) == 1
    count if ind_code == "CME_ARR_U5MR" & parent == "CME"
    assert r(N) == 1
    * a value with colons and parentheses (urn) is read whole
    count if ind_code == "CME" & strpos(urn, "CL_UNICEF_INDICATOR(1.0).CME")
    assert r(N) == 1
    di as result "CON-02  unicefData's yaml call                   OK"
}

*-------------------------------------------------------------------------------
* CON-03  wbopendata's program, from the copy in qa/fixtures/consumers
*-------------------------------------------------------------------------------
if ("`target'" == "" | "`target'" == "CON-03") {
    * use the copy, not a version another test loaded or the adopath finds
    capture program drop __wbod_parse_yaml_ind_v2
    run "`fx'/consumers/__wbod_parse_yaml_ind_v2.ado"
    * skip the package's version check (it can install yaml from SSC)
    global WBOD_yaml_checked "1"

    __wbod_parse_yaml_ind_v2 "`fx'/contract_wbopendata_wrapper.yaml"

    * the program's dataset: a column yaml renamed or dropped stops its
    * rename before this point
    assert _N == 3
    foreach v in ind_code field_name field_desc field_source field_source_name ///
                 field_topic field_note field_source_id field_topic_ids ///
                 field_unit field_limited_data {
        confirm variable `v'
    }
    count if ind_code == "SP.POP.TOTL" & field_name == "Population, total"
    assert r(N) == 1
    * lists joined with ";"
    count if ind_code == "SP.POP.TOTL" & field_topic_ids == "8;19" & field_topic == "Health;Climate Change"
    assert r(N) == 1
    * an empty list [] becomes ""
    count if ind_code == "EG.ELC.ACCS.ZS" & field_topic_ids == "" & field_topic == ""
    assert r(N) == 1
    * source_org becomes field_source; folded block scalars are read
    count if ind_code == "SP.POP.TOTL" & strpos(field_source, "United Nations Population Division")
    assert r(N) == 1
    count if ind_code == "SP.POP.TOTL" & strpos(field_desc, "Total population is based on the de facto")
    assert r(N) == 1
    di as result "CON-03  wbopendata's program                     OK"
}

*-------------------------------------------------------------------------------
* CON-04  unicefData's program, from the copy in qa/fixtures/consumers
*-------------------------------------------------------------------------------
if ("`target'" == "" | "`target'" == "CON-04") {
    capture program drop __unicef_parse_ind_yaml_v2
    run "`fx'/consumers/__unicef_parse_ind_yaml_v2.ado"
    global UNICEF_yaml_checked "1"

    __unicef_parse_ind_yaml_v2 "`fx'/contract_unicefdata.yaml"

    assert _N == 2
    foreach v in ind_code field_name field_desc field_urn field_parent ///
                 field_dataflows field_tier field_tier_reason ///
                 field_disagg field_disagg_totals _parser_version {
        confirm variable `v'
    }
    count if ind_code == "CME" & field_name == "Child mortality" & field_parent == ""
    assert r(N) == 1
    count if ind_code == "CME_ARR_U5MR" & field_parent == "CME"
    assert r(N) == 1
    count if ind_code == "CME" & strpos(field_urn, "CL_UNICEF_INDICATOR(1.0).CME")
    assert r(N) == 1
    * fields missing from the file get the program's default ""
    count if field_tier == "" & field_dataflows == "" & field_disagg == ""
    assert r(N) == 2
    * the program stamps its version
    count if _parser_version == "1.0.2"
    assert r(N) == 2
    di as result "CON-04  unicefData's program                     OK"
}

clear
capture program drop __wbod_parse_yaml_ind
if ("`target'" == "") {
    di as result _n "CON-01 to CON-04 passed"
}
