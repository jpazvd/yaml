*! test_write_quoting.do
*! Regression test (v2.1.0): yaml write quotes what plain YAML would misread,
*! and yaml read returns the value and the type that were written.
*!
*! Before 2.1.0 the writer wrote every value and key as it is. A value such as
*! "Foundational skills: numeracy" or "[DRAFT] Hazard exposure" produced a
*! file no YAML parser accepts; a string '1.0' or 'yes' came back as a number
*! or a boolean; an empty string came back as a parent; 'it''s' came back
*! with both quotes. Run against 2.0.1 this test fails on the first check.
*!
*! Checks, on the canonical and on the bulk parser:
*!   (a) every case reads back with the value written and the type written;
*!   (b) the form is stable: a second and a third write are byte-identical;
*!   (c) rawkeys returns keys as written (PV_CHLD_DPRV-S-L1-HS, SP.POP.TOTL).
clear all
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"
quietly do "`root'/qa/scripts/_write_quoting_cases.do"

* Compare the dataset in memory with the cases; store the mismatch count.
capture mata: mata drop _wq_check()
mata:
void _wq_check(string scalar label, real scalar backticks)
{
    string matrix c
    string colvector key, value, type
    real scalar i, j, bad, hit

    c = _wq_cases()
    key   = st_sdata(., "key")
    value = st_sdata(., "value")
    type  = st_sdata(., "type")
    bad = 0
    for (i = 1; i <= rows(c); i++) {
        if (c[i, 5] == "0" | (c[i, 5] == "b" & !backticks)) continue
        hit = 0
        for (j = 1; j <= rows(key); j++) {
            if (key[j] == c[i, 4]) {
                hit = j
                break
            }
        }
        if (!hit) {
            printf("{err}WRITE-QUOTING FAIL (%s): key %s not found after the read\n", label, c[i, 4])
            bad++
            continue
        }
        if (value[hit] != c[i, 2]) {
            printf("{err}WRITE-QUOTING FAIL (%s): %s value changed\n", label, c[i, 1])
            printf("{err}    wrote [%s]\n", c[i, 2])
            printf("{err}    read  [%s]\n", value[hit])
            bad++
        }
        if (type[hit] != c[i, 3]) {
            printf("{err}WRITE-QUOTING FAIL (%s): %s type %s, wrote %s\n", label, c[i, 1], type[hit], c[i, 3])
            bad++
        }
    }
    st_local("bad", strofreal(bad))
}
end

local pass = 1
tempfile f1 f2 f3 f4

* ---- (a) canonical parser: value and type --------------------------------
* Every case, the backtick and '"...' cases included: since issue #42 was
* fixed (2.1.0) the canonical parser reads a line without expanding it.
_wq_load
yaml write using "`f1'", replace
yaml read using "`f1'", replace blockscalars
mata: _wq_check("canonical", 1)
if (`bad' > 0) local pass = 0

* ---- (b) the written form is stable ---------------------------------------
* The first read can still change a row (a quoted key keeps its quotes), so
* stability is asserted from the second write on.
yaml write using "`f2'", replace
yaml read using "`f2'", replace blockscalars
yaml write using "`f3'", replace
mata: st_local("same", strofreal(cat("`f2'") == cat("`f3'")))
if (`same' != 1) {
    di as error "WRITE-QUOTING FAIL: the second and third writes differ"
    local pass = 0
}
mata: _wq_check("canonical, second cycle", 1)
if (`bad' > 0) local pass = 0

* ---- (a) bulk parser: every case ------------------------------------------
tempfile f5
_wq_load
yaml write using "`f5'", replace
yaml read using "`f5'", replace bulk blockscalars
mata: _wq_check("bulk", 1)
if (`bad' > 0) local pass = 0

* ---- (c) rawkeys keeps codes as written ------------------------------------
clear
set obs 3
gen str60 key = ""
gen str60 value = ""
gen int level = 1
gen str60 parent = ""
gen str20 type = "string"
replace key = "PV_CHLD_DPRV-S-L1-HS" in 1
replace value = "poverty" in 1
replace key = "SP.POP.TOTL" in 2
replace value = "population" in 2
replace key = "two words" in 3
replace value = "spaced" in 3
yaml write using "`f4'", replace
foreach mode in "" "bulk" {
    yaml read using "`f4'", replace rawkeys `mode'
    foreach k in "PV_CHLD_DPRV-S-L1-HS" "SP.POP.TOTL" "two words" {
        qui count if key == "`k'"
        if (r(N) != 1) {
            di as error "WRITE-QUOTING FAIL: rawkeys `mode' did not keep the key `k'"
            local pass = 0
        }
    }
}
* without rawkeys the canonical parser still folds, as it always has
yaml read using "`f4'", replace
qui count if key == "PV_CHLD_DPRV_S_L1_HS"
if (r(N) != 1) {
    di as error "WRITE-QUOTING FAIL: the default key folding changed"
    local pass = 0
}
* rawkeys keys are not macro names
capture yaml read using "`f4'", replace rawkeys locals
if (_rc != 198) {
    di as error "WRITE-QUOTING FAIL: rawkeys with locals should be refused (rc=`=_rc')"
    local pass = 0
}

if (`pass') {
    di as result "WRITE QUOTING PASS"
}
else {
    error 198
}
