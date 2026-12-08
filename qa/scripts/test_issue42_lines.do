*! test_issue42_lines.do
*! Regression test (v2.1.0, issue #42): the canonical parser reads lines that
*! hold a backtick or a double quote followed by a single quote.
*!
*! Up to 2.0.1 the canonical parser trimmed and split each line with Stata
*! expressions such as strtrim(`"`line'"'). Expanding the line re-exposed its
*! characters to Stata's parser, so one backtick anywhere (comments included)
*! or one '"...' value failed the whole read with r(132), "too few quotes".
*! Since 2.1.0 yaml write single-quotes a value that ends in a double quote,
*! which makes such lines common. Run against 2.0.1 this test fails at the
*! first read.
*!
*! The file is built in Mata from char() codes: a backtick typed in this
*! do-file would be expanded before the test ran.
clear all
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"

tempfile f
capture mata: mata drop _i42_*()
mata:
string scalar _i42_bt()
{
    return(char(96))
}

string scalar _i42_dq()
{
    return(char(34))
}

string scalar _i42_sq()
{
    return(char(39))
}

// key, expected value, expected type (built row by row: a long matrix
// literal gives "too many tokens")
string matrix _i42_cases()
{
    string scalar bt, dq, sq
    string matrix c
    bt = _i42_bt()
    dq = _i42_dq()
    sq = _i42_sq()
    c = J(10, 3, "")
    c[1, .]  = ("a",   "plain", "string")
    c[2, .]  = ("b",   "value with a backtick " + bt + "here" + bt, "string")
    c[3, .]  = ("c",   "Definition: " + dq + "learning poverty" + dq, "string")
    c[4, .]  = ("d",   "he said " + dq + "no" + dq + " loudly", "string")
    c[5, .]  = ("e",   "line with " + bt + "tick" + bt + char(10) + "ends " + dq + "q" + dq + sq, "string")
    c[6, .]  = ("f",   "first part continued " + bt + "x" + bt, "string")
    c[7, .]  = ("g_1", "item with " + bt + "tick" + bt, "list_item")
    c[8, .]  = ("g_2", dq + "quoted" + dq, "list_item")
    c[9, .]  = ("h",   "42", "numeric")
    c[10, .] = ("z",   "last", "string")
    return(c)
}

void _i42_write(string scalar fn)
{
    real scalar fh
    string scalar bt, dq, sq
    bt = _i42_bt()
    dq = _i42_dq()
    sq = _i42_sq()
    fh = fopen(fn, "w")
    fput(fh, "# a comment with a backtick: " + bt + "count if x == -99.1" + bt)
    fput(fh, "a: plain")
    fput(fh, "b: value with a backtick " + bt + "here" + bt)
    fput(fh, "c: " + sq + "Definition: " + dq + "learning poverty" + dq + sq)
    fput(fh, "d: he said " + dq + "no" + dq + " loudly")
    fput(fh, "e: |")
    fput(fh, "  line with " + bt + "tick" + bt)
    fput(fh, "  ends " + dq + "q" + dq + sq)
    fput(fh, "f: first part")
    fput(fh, "  continued " + bt + "x" + bt)
    fput(fh, "g:")
    fput(fh, "  - item with " + bt + "tick" + bt)
    fput(fh, "  - " + sq + dq + "quoted" + dq + sq)
    fput(fh, "h: 42")
    fput(fh, "z: last")
    fclose(fh)
}

// mismatches between the data in memory and the cases -> local bad
void _i42_check(string scalar label)
{
    string matrix c
    string colvector key, value, type
    real scalar i, j, hit, bad

    c = _i42_cases()
    key   = st_sdata(., "key")
    value = st_sdata(., "value")
    type  = st_sdata(., "type")
    bad = 0
    for (i = 1; i <= rows(c); i++) {
        hit = 0
        for (j = 1; j <= rows(key); j++) {
            if (key[j] == c[i, 1]) hit = j
        }
        if (!hit) {
            printf("{err}ISSUE42 FAIL (%s): key %s not found\n", label, c[i, 1])
            bad++
            continue
        }
        if (value[hit] != c[i, 2]) {
            printf("{err}ISSUE42 FAIL (%s): %s read [%s], expected [%s]\n", label, c[i, 1], value[hit], c[i, 2])
            bad++
        }
        if (type[hit] != c[i, 3]) {
            printf("{err}ISSUE42 FAIL (%s): %s type %s, expected %s\n", label, c[i, 1], type[hit], c[i, 3])
            bad++
        }
    }
    st_local("bad", strofreal(bad))
}
end

mata: _i42_write("`f'")
local pass = 1

* canonical, the default path and stream
foreach mode in "" "stream" {
    capture noisily yaml read using "`f'", replace blockscalars `mode'
    if (_rc) {
        di as error "ISSUE42 FAIL: canonical read `mode' failed (rc=`=_rc')"
        local pass = 0
        continue
    }
    mata: _i42_check("canonical `mode'")
    if (`bad' > 0) local pass = 0
}

* locals: the value reaches r() unchanged
capture noisily yaml read using "`f'", replace locals
if (_rc) {
    di as error "ISSUE42 FAIL: read with locals failed (rc=`=_rc')"
    local pass = 0
}
else {
    mata: st_local("ok", strofreal(st_global("r(yaml_b)") == _i42_cases()[2, 2] & ///
        st_global("r(yaml_c)") == _i42_cases()[3, 2]))
    if (`ok' != 1) {
        di as error "ISSUE42 FAIL: locals did not return the values unchanged"
        local pass = 0
    }
}

if (`pass') {
    di as result "ISSUE42 PASS"
}
else {
    error 198
}
