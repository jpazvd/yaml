*! test_issue61_multiline.do
*! Regression test (v3.0.1, issue #61): a quoted value that runs over several
*! lines is read whole, by all three readers.
*!
*! YAML writers wrap a long quoted value (PyYAML at 80 characters). Up to
*! 3.0.0 a continuation line holding ": " (or ending in ":") was read as a new
*! key, so the value was cut there; a joined value kept its outer quotes and
*! its '' undecoded; a quoted list item was not joined at all. The expected
*! values below are PyYAML's reading of the same file (yaml.safe_load): every
*! line up to the closing quote is text, a line break is a space, and each
*! blank line is a line break. Run against 3.0.0 this test fails.
*!
*! A second file holds quotes that never close, or are cut off by a line no
*! deeper than their key (malformed YAML: PyYAML refuses it). Those values
*! are kept as written and the next lines read as before; 3.0.0 reads that
*! file the same way, so this part guards against the fix swallowing lines.
*!
*! The file is built in Mata from char() codes, so no quote in it is seen by
*! Stata's parser.
clear all
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"

tempfile f
capture mata: mata drop _i61_*()
mata:
// key, expected value, expected type (row by row: a long matrix literal
// gives "too many tokens")
string matrix _i61_cases()
{
    string matrix c
    string scalar nl, sq

    nl = char(10)
    sq = char(39)
    c = J(13, 3, "")
    c[1, .]  = ("m_c1",   "first line has include: flush end", "string")
    c[2, .]  = ("m_c2",   "first domains: end", "string")
    c[3, .]  = ("m_c3",   "first - not a list # not a comment end", "string")
    c[4, .]  = ("m_c4",   "para one" + nl + "para two", "string")
    c[5, .]  = ("m_c5",   "p1" + nl + nl + "p2", "string")
    c[6, .]  = ("m_c6",   " text", "string")
    c[7, .]  = ("m_c7",   "it" + sq + "s " + sq + "quoted" + sq + " end", "string")
    c[8, .]  = ("m_c8",   "first: x second", "string")
    c[9, .]  = ("m_c9",   "x y", "string")
    c[10, .] = ("m_c10",  "z", "string")
    c[11, .] = ("m_l_1",  "long item with: colon", "list_item")
    c[12, .] = ("m_l_2",  "short", "list_item")
    c[13, .] = ("m_last", "plain", "string")
    return(c)
}

void _i61_write(string scalar fn)
{
    real scalar fh
    string scalar sq, dq

    sq = char(39)
    dq = char(34)
    fh = fopen(fn, "w")
    fput(fh, "m:")
    fput(fh, "  c1: " + sq + "first line")
    fput(fh, "    has include: flush")
    fput(fh, "    end" + sq)
    fput(fh, "  c2: " + sq + "first")
    fput(fh, "    domains:")
    fput(fh, "    end" + sq)
    fput(fh, "  c3: " + sq + "first")
    fput(fh, "    - not a list")
    fput(fh, "    # not a comment")
    fput(fh, "    end" + sq)
    fput(fh, "  c4: " + sq + "para one")
    fput(fh, "")
    fput(fh, "    para two" + sq)
    fput(fh, "  c5: " + sq + "p1")
    fput(fh, "")
    fput(fh, "")
    fput(fh, "    p2" + sq)
    fput(fh, "  c6: " + sq)
    fput(fh, "    text" + sq)
    fput(fh, "  c7: " + sq + "it" + sq + sq + "s")
    fput(fh, "    " + sq + sq + "quoted" + sq + sq + " end" + sq)
    fput(fh, "  c8: " + dq + "first: x")
    fput(fh, "    second" + dq)
    fput(fh, "  c9: " + sq + "x")
    fput(fh, "    y" + sq)
    fput(fh, "  c10: z")
    fput(fh, "  l:")
    fput(fh, "    - " + sq + "long item")
    fput(fh, "      with: colon" + sq)
    fput(fh, "    - short")
    fput(fh, "  last: plain")
    fclose(fh)
}

// A quote that never closes (malformed YAML: PyYAML refuses the file) is
// not joined: the value is kept as written and the next lines are read as
// before, as 3.0.0 reads them. So is a quote cut off by a line no deeper
// than its key, where YAML ends the value.
string matrix _i61_open_cases()
{
    string matrix c
    string scalar sq, dq

    sq = char(39)
    dq = char(34)
    c = J(8, 3, "")
    c[1, .] = ("u_a",   sq + "never closes", "string")
    c[2, .] = ("u_b",   "next", "string")
    c[3, .] = ("u_c",   dq + "also open", "string")
    c[4, .] = ("u_d",   sq + "open deeper text", "string")
    c[5, .] = ("u_e",   "after", "string")
    c[6, .] = ("u_l_1", sq + "open item", "list_item")
    c[7, .] = ("u_l_2", "next item", "list_item")
    c[8, .] = ("u_z",   "end" + sq, "string")
    return(c)
}

void _i61_write_open(string scalar fn)
{
    real scalar fh
    string scalar sq, dq

    sq = char(39)
    dq = char(34)
    fh = fopen(fn, "w")
    fput(fh, "u:")
    fput(fh, "  a: " + sq + "never closes")
    fput(fh, "  b: next")
    fput(fh, "  c: " + dq + "also open")
    fput(fh, "  d: " + sq + "open")
    fput(fh, "    deeper text")
    fput(fh, "  e: after")
    fput(fh, "  l:")
    fput(fh, "    - " + sq + "open item")
    fput(fh, "    - next item")
    fput(fh, "  z: end" + sq)
    fclose(fh)
}

// mismatches between the data in memory and the cases c -> local bad; a key
// made from a continuation line (the 3.0.0 symptom) also counts
void _i61_check(string scalar label, string matrix c)
{
    string colvector key, value, type
    real scalar i, j, hit, bad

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
            printf("{err}ISSUE61 FAIL (%s): key %s not found\n", label, c[i, 1])
            bad++
            continue
        }
        if (value[hit] != c[i, 2]) {
            printf("{err}ISSUE61 FAIL (%s): %s read [%s], expected [%s]\n", label, c[i, 1], value[hit], c[i, 2])
            bad++
        }
        if (type[hit] != c[i, 3]) {
            printf("{err}ISSUE61 FAIL (%s): %s type %s, expected %s\n", label, c[i, 1], type[hit], c[i, 3])
            bad++
        }
    }
    for (j = 1; j <= rows(key); j++) {
        if (strpos(key[j], "include") | strpos(key[j], "domains") |
            strpos(key[j], "with") | strpos(key[j], "not_a") | strpos(key[j], "second")) {
            printf("{err}ISSUE61 FAIL (%s): a continuation line became key %s\n", label, key[j])
            bad++
        }
    }
    st_local("bad", strofreal(bad))
}
end

tempfile g
mata: _i61_write("`f'")
mata: _i61_write_open("`g'")
local pass = 1

foreach mode in "" "fastread" "bulk" {
    local lab = cond("`mode'" == "", "canonical", "`mode'")
    capture noisily yaml read using "`f'", replace `mode'
    if (_rc) {
        di as error "ISSUE61 FAIL: `lab' read failed (rc=`=_rc')"
        local pass = 0
        continue
    }
    mata: _i61_check("`lab'", _i61_cases())
    if (`bad' > 0) local pass = 0
    else di as text "  `lab': all 13 values as PyYAML reads them"

    capture noisily yaml read using "`g'", replace `mode'
    if (_rc) {
        di as error "ISSUE61 FAIL: `lab' read of the unclosed-quote file failed (rc=`=_rc')"
        local pass = 0
        continue
    }
    mata: _i61_check("`lab' unclosed", _i61_open_cases())
    if (`bad' > 0) local pass = 0
    else di as text "  `lab': all 8 unclosed-quote values kept as written"
}

if (`pass') {
    di as result "ISSUE61 PASS"
}
else {
    error 198
}
