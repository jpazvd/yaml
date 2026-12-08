*! test_fastread_v22.do
*! Regression test REG-22 (v3.0.0): fastread returns what the canonical
*! parser returns.
*!
*! Since 3.0.0 fastread is a Mata port of the canonical parser: the same
*! variables (key value level parent type), the same keys and the same
*! rows, with r(n_keys) and r(max_level). This test reads each file with
*! both parsers (with no option, blockscalars, rawkeys, strl) and compares
*! every row. Files: fixtures written here (backticks and "' pairs, lists of
*! mappings at the top and inside a section, flow collections, multi-line
*! scalars, quoted keys, a line over 32,768 characters, lone CR line ends,
*! keys over 244 and 2,045 bytes, numbers such as 1e400, a BOM, a file of
*! comments, document markers, no final line end) and every YAML file in
*! examples/data and qa/fixtures. It also checks that a cache() hit returns
*! the rows and r() of the read that filled the cache, in both parsers.
*!
*! Up to 2.1.0 fastread had its own layout and stopped with r(132) on a
*! backtick (#51): against 2.1.0 this test fails at the first comparison.
*!
*! Fixtures are written from Mata with char() codes and rows are compared
*! in Mata: a backtick typed in this do-file would be expanded before the
*! test ran. Needs Stata 16 (frames).
clear all
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"

tempfile f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11
capture mata: mata drop _fr22_*()
mata:
void _fr22_write(string scalar path, string colvector L)
{
    real scalar fh, i

    if (fileexists(path)) unlink(path)
    fh = fopen(path, "w")
    for (i = 1; i <= rows(L); i++) fput(fh, L[i])
    fclose(fh)
}

// shapes taken from the unicefData and wbopendata files
void _fr22_fixture(string scalar path)
{
    string colvector L
    string scalar bt, dq, sq

    bt = char(96)
    dq = char(34)
    sq = char(39)
    L = J(0, 1, "")
    L = L \ ("# a comment with a backtick " + bt + "x" + bt + " and a " + dq + sq + " pair")
    L = L \ "id: CME"
    L = L \ ("name: " + sq + "Child Mortality" + sq)
    L = L \ ("version: " + sq + "1.0" + sq)
    L = L \ ("note: value with " + bt + "tick" + bt + " here")
    L = L \ ("quote_end: " + sq + "he said " + dq + "no" + dq + sq)
    L = L \ ("it: " + sq + "it" + sq + sq + "s" + sq)
    L = L \ ("empty_q: " + sq + sq)
    L = L \ "count: 42"
    L = L \ "ratio: -0.5e3"
    L = L \ "date: 2026-04-21"
    L = L \ "flag: yes"
    L = L \ "off: False"
    L = L \ "nothing: ~"
    L = L \ "dimensions:"
    L = L \ "- id: REF_AREA"
    L = L \ "  position: 1"
    L = L \ "  codelist: CL_COUNTRY"
    L = L \ "- id: SEX"
    L = L \ "  position: 2"
    L = L \ ("  values: [" + sq + "F" + sq + ", " + sq + "M" + sq + "]")
    L = L \ "- id: AGE"
    L = L \ "  codes:"
    L = L \ "  - Y0"
    L = L \ "  - Y1"
    L = L \ "time_dimension: TIME_PERIOD"
    L = L \ "vintages:"
    L = L \ ("- vintage_date: " + sq + "2026-04-21" + sq)
    L = L \ ""
    L = L \ "  dataflows: 70"
    L = L \ "  errors: []"
    L = L \ "indicators:"
    L = L \ "  CME_MRY0T4:"
    L = L \ "    name: Under-five mortality rate"
    L = L \ "    topic_ids:"
    L = L \ ("    - " + sq + "11" + sq)
    L = L \ ("    - " + sq + "12" + sq)
    L = L \ "    topic_names:"
    L = L \ "    - Poverty"
    L = L \ "    description: Long text"
    L = L \ "      that continues here"
    L = L \ ("    quoted: " + sq + "first part")
    L = L \ ("      second part" + sq)
    L = L \ "    empty:"
    L = L \ ("    unit: " + sq + sq)
    L = L \ "  IM_DTP3:"
    L = L \ ("    name: DTP3 " + bt + "x" + bt)
    L = L \ "    SP.POP.TOTL code: x-y"
    L = L \ ("    " + sq + "a: b" + sq + ": quoted key")
    L = L \ "retired:"
    L = L \ ("  COVID: {name: " + sq + "COVID-19, baseline" + sq + "}")
    L = L \ "variables:"
    L = L \ "  male:"
    L = L \ "    from: HL4"
    L = L \ "    values:"
    L = L \ "      - from: 1"
    L = L \ "        to: 1"
    L = L \ "        label: Male"
    L = L \ "      - from: 2"
    L = L \ "        label: Female"
    L = L \ "    label: Sex"
    L = L \ "tail:"
    L = L \ ("- plain " + bt + "item" + bt)
    L = L \ ("- " + dq + "dq item" + dq)
    _fr22_write(path, L)
}

// shapes that are outside the supported subset: both parsers must still
// agree on what they make of them
void _fr22_odd(string scalar p2, string scalar p3, string scalar p4, string scalar p5)
{
    _fr22_write(p2, ("a:" \ "- - x" \ "b: 1"))
    _fr22_write(p3, ("a:" \ "- id: 1" \ "  sub:" \ "    x: 1" \ "- id: 2"))
    _fr22_write(p4, ("a: [x," \ "  y]" \ "k:" \ "  d: |" \ "    l1" \ "" \ "    l2" \ "  e: >-" \ "    f1" \ "    f2" \ "  g: z"))
    _fr22_write(p5, ("top:" \ "  - x" \ "  - y" \ "  sub:" \ "    - 1" \ "after: 2" \ "  deeper: 3" \ "back: 4"))
}

// one line longer than 32,768 characters: 6,000 codes in a flow list,
// and a key whose value is a long plain scalar
void _fr22_long(string scalar path)
{
    string scalar s, w
    real scalar i

    s = "  codes: ["
    w = "  words: "
    for (i = 1; i <= 6000; i++) {
        s = s + (i > 1 ? ", " : "") + char(39) + "C" + strofreal(i, "%05.0f") + char(39)
        w = w + "w" + strofreal(i) + " "
    }
    s = s + "]"
    if (strlen(s) <= 32768) {
        errprintf("REG-22 FAIL: the long line is only %g characters\n", strlen(s))
        exit(error(9))
    }
    _fr22_write(path, ("x:" \ s \ strtrim(w) \ "  after: end"))
}

// shapes from the review of PR #54: line ends, long keys, numbers, a BOM,
// a file of comments, document markers, no final line end
void _fr22_edge(string scalar p7, string scalar p8, string scalar p9,
    string scalar p10, string scalar p11)
{
    real scalar fh
    string scalar cr, lf

    cr = char(13)
    lf = char(10)
    // a lone CR ends a line, as in Stata's file read; CRLF and LF mixed
    fh = fopen(p7, "w")
    fwrite(fh, "a: 1" + cr + "b: 2" + cr + "c: x" + cr + "y" + lf + "s:" + cr + lf +
        "  t: 3" + cr + "  u: 4" + lf + "  - i" + cr + "d: 5" + cr)
    fclose(fh)
    // keys longer than 244 bytes, and one longer than 2,045
    _fr22_write(p8, ((200 * "a") + ":" \ "  " + (50 * "b") + "_child: 1" \
        "  " + (50 * "b") + "_other: 2" \ (2100 * "k") + ": long" \ "z: 0"))
    // numbers confirm number takes or refuses, and a BOM on the first line
    _fr22_write(p9, (char((239, 187, 191)) + "bom: 1" \ "big: 1e400" \
        "small: -1e-400" \ "d: 1d3" \ "dot: ." \ "dota: .a" \ "plus: +1" \
        "tab: 5" + char(9) \ "hex: 0x1F" \ "half: -.5" \ "inf: inf"))
    // only comments
    _fr22_write(p10, ("# one" \ "# two: 2"))
    // document markers, and no line end after the last line
    fh = fopen(p11, "w")
    fwrite(fh, "---" + lf + "a: 1" + lf + "..." + lf + "---" + lf + "b:" + lf + "  c: 2")
    fclose(fh)
}

// the rows of two frames are identical (key value parent type level)
void _fr22_same(string scalar fa, string scalar fb, string scalar lab)
{
    string scalar cur
    string matrix A, B
    real colvector la, lb
    real scalar i

    cur = st_framecurrent()
    st_framecurrent(fa)
    A = st_sdata(., ("key", "value", "parent", "type"))
    la = st_data(., "level")
    st_framecurrent(fb)
    B = st_sdata(., ("key", "value", "parent", "type"))
    lb = st_data(., "level")
    st_framecurrent(cur)
    if (rows(A) != rows(B)) {
        errprintf("REG-22 FAIL: %s: canonical %g rows, fastread %g\n", lab, rows(A), rows(B))
        exit(error(9))
    }
    for (i = 1; i <= rows(A); i++) {
        if (A[i, .] != B[i, .] | la[i] != lb[i]) {
            errprintf("REG-22 FAIL: %s row %g\n", lab, i)
            errprintf("  canonical: %s | %s | %s | %s | %g\n", A[i, 1], A[i, 2], A[i, 3], A[i, 4], la[i])
            errprintf("  fastread:  %s | %s | %s | %s | %g\n", B[i, 1], B[i, 2], B[i, 3], B[i, 4], lb[i])
            exit(error(9))
        }
    }
}

// a row that must be there (key, value, type) in the current frame
void _fr22_has(string scalar k, string scalar v, string scalar ty)
{
    real scalar i, hit
    string matrix S

    S = st_sdata(., ("key", "value", "type"))
    hit = 0
    for (i = 1; i <= rows(S); i++) {
        if (S[i, 1] == k & S[i, 2] == v & S[i, 3] == ty) hit++
    }
    if (hit != 1) {
        errprintf("REG-22 FAIL: row (%s | %s | %s) found %g times\n", k, v, ty, hit)
        exit(error(9))
    }
}

// every key is its parent, an underscore and the leaf name (the upgrade
// note in the help file and README relies on this)
void _fr22_prefix(string scalar fr, string scalar lab)
{
    string scalar cur
    string matrix S
    real scalar i

    cur = st_framecurrent()
    st_framecurrent(fr)
    S = st_sdata(., ("key", "parent"))
    st_framecurrent(cur)
    for (i = 1; i <= rows(S); i++) {
        if (S[i, 2] != "" & substr(S[i, 1], 1, strlen(S[i, 2]) + 1) != S[i, 2] + "_") {
            errprintf("REG-22 FAIL: %s row %g: key %s does not start with %s_\n", lab, i, S[i, 1], S[i, 2])
            exit(error(9))
        }
    }
}
end

* read a file with both parsers and compare: same rows, n_keys, max_level
capture program drop _fr22_pair
program define _fr22_pair
    args f opts
    capture yaml read using `"`f'"', frame(fr22c) `opts'
    if (_rc) {
        di as error `"REG-22: the canonical parser failed (rc=`=_rc') on `f' `opts'"'
        exit 9
    }
    local n1 = r(n_keys)
    local m1 = r(max_level)
    yaml read using `"`f'"', frame(fr22f) fastread `opts'
    if (r(n_keys) != `n1' | r(max_level) != `m1') {
        di as error `"REG-22 FAIL: `f' `opts': n_keys `n1'/`=r(n_keys)', max_level `m1'/`=r(max_level)'"'
        exit 9
    }
    mata: _fr22_same("yaml_fr22c", "yaml_fr22f", st_local("f") + " " + st_local("opts"))
    mata: _fr22_prefix("yaml_fr22f", st_local("f") + " " + st_local("opts"))
end

mata: _fr22_fixture(st_local("f1"))
mata: _fr22_odd(st_local("f2"), st_local("f3"), st_local("f4"), st_local("f5"))
mata: _fr22_long(st_local("f6"))
mata: _fr22_edge(st_local("f7"), st_local("f8"), st_local("f9"), st_local("f10"), st_local("f11"))

* every fixture, with each option that changes the parse
local n_files = 0
foreach f in "`f1'" "`f2'" "`f3'" "`f4'" "`f5'" "`f6'" "`f7'" "`f8'" "`f9'" "`f10'" "`f11'" {
    foreach o in "" "blockscalars" "rawkeys" "strl" {
        _fr22_pair "`f'" "`o'"
    }
    local ++n_files
}

* every YAML file in the repo's examples and QA fixtures
foreach d in "`root'/examples/data" "`root'/qa/fixtures" {
    local ys : dir "`d'" files "*.yaml"
    foreach y of local ys {
        foreach o in "" "blockscalars" "rawkeys" {
            _fr22_pair "`d'/`y'" "`o'"
        }
        local ++n_files
    }
}
di as text "REG-22: `n_files' files compared"

* spot checks on the main fixture: the canonical layout, and #51
yaml read using "`f1'", frame(fr22f) fastread
frame yaml_fr22f {
    mata: _fr22_has("note", "value with " + char(96) + "tick" + char(96) + " here", "string")
    mata: _fr22_has("quote_end", "he said " + char(34) + "no" + char(34), "string")
    mata: _fr22_has("dimensions_1", "", "list_map")
    mata: _fr22_has("indicators_CME_MRY0T4_topic_ids_1", "11", "list_item")
    mata: _fr22_has("count", "42", "numeric")
    mata: _fr22_has("flag", "1", "boolean")
}

* spot checks on the review shapes: a lone CR ends a line; long keys are
* kept whole; 1e400 is a number to confirm number
yaml read using "`f7'", frame(fr22f) fastread
frame yaml_fr22f {
    mata: _fr22_has("c", "x", "string")
    mata: _fr22_has("s_u", "4", "numeric")
    mata: _fr22_has("d", "5", "numeric")
}
yaml read using "`f8'", frame(fr22f) fastread
frame yaml_fr22f {
    mata: _fr22_has((200 * "a") + "_" + (50 * "b") + "_child", "1", "numeric")
    mata: _fr22_has(2100 * "k", "long", "string")
}
yaml read using "`f9'", frame(fr22f) fastread
frame yaml_fr22f {
    mata: _fr22_has("big", "1e400", "numeric")
    mata: _fr22_has("dot", ".", "string")
}

* cache(): a hit returns the rows and r() of the read that filled the
* cache, into a frame or the dataset, in both parsers; other options miss
foreach m in "" "fastread" {
    capture frame drop yaml_fr22k
    yaml read using "`f1'", frame(fr22c) `m' cache(fr22k)
    assert r(cache_hit) == 0
    local nk = r(n_keys)
    local ml = r(max_level)
    yaml read using "`f1'", frame(fr22f) `m' cache(fr22k)
    assert r(cache_hit) == 1
    assert r(n_keys) == `nk' & r(max_level) == `ml'
    mata: _fr22_same("yaml_fr22c", "yaml_fr22f", "cache hit `m'")
    clear
    yaml read using "`f1'", `m' cache(fr22k)
    assert r(cache_hit) == 1 & _N > 0
    capture yaml read using "`f1'", `m' cache(fr22k)
    assert _rc == 4
    yaml read using "`f1'", replace `m' cache(fr22k) fields(name)
    assert r(cache_hit) == 0
    yaml read using "`f1'", frame(fr22f) `m' cache(fr22k) fields(name)
    assert r(cache_hit) == 1
    yaml read using "`f1'", frame(fr22c) `m' fields(name)
    mata: _fr22_same("yaml_fr22c", "yaml_fr22f", "cache hit fields() `m'")
}
capture frame drop yaml_fr22k

* fields(): the canonical filter; listkeys(): list items only under these
yaml read using "`f1'", frame(fr22c) fields(name)
yaml read using "`f1'", frame(fr22f) fastread fields(name)
mata: _fr22_same("yaml_fr22c", "yaml_fr22f", "fields(name)")
yaml read using "`f1'", replace fastread listkeys(topic_ids)
qui count if type == "list_item"
assert r(N) == 2
qui count if type == "list_item" & parent != "indicators_CME_MRY0T4_topic_ids"
assert r(N) == 0
qui count if type != "list_item"
local nonlist = r(N)
yaml read using "`f1'", replace
qui count if type != "list_item"
assert r(N) == `nonlist'

capture frame drop yaml_fr22c
capture frame drop yaml_fr22f
di as result "REG-22 PASS: fastread returns the canonical rows (`n_files' files)"
