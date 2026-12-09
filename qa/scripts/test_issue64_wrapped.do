*! test_issue64_wrapped.do
*! Regression test (v3.0.2, issue #64): a quoted value reads the same wrapped
*! over several lines as on one line, in all three readers.
*!
*! 3.0.1 read a quoted value over several lines whole (#61), but two shapes
*! that YAML writers produce were still misread:
*!   1. the default parser stripped a "matching" pair of outer quotes before
*!      testing whether the quote was still open, so a first line that ends
*!      in an escaped quote ('' or \") passed for a closed value and the
*!      value was cut there (fastread and bulk were right, so the readers
*!      disagreed);
*!   2. in double quotes a backslash that ends a line escapes the line break.
*!      PyYAML wraps a double-quoted value this way. All three readers kept
*!      the backslashes and added a space.
*!
*! Part 0 (counterfactual, as REG-17): the three readers of 3.0.1 are taken
*! from git (tag v3.0.1) and must FAIL the hand-written values of Part 2, so
*! the test cannot quietly turn into one that the old code passes. Skipped,
*! with a note, when git or the tag is not available.
*!
*! Part 1 reads qa/fixtures/wrapped_quoted.yaml, written by PyYAML
*! (scripts/make_wrapped_quoted_fixture.py): the same 180 values three times,
*! under w written at width 80, under w40 at width 40, and under f unwrapped.
*! Each sentence is written 30 times behind a filler prefix of 0 to 29
*! characters, so the wrap point slides across it. Every value under w and
*! w40 must equal its twin under f and must be the sentence of offset 00
*! behind its prefix; the six sentences of offset 00 under f are checked
*! against the text typed below. No Python is needed.
*!
*! Part 2 reads hand-written values against typed expectations, as an LF
*! file and as a CRLF file: shapes at the line end, a blank line after an
*! escaped line break, wrapped list items, and one-line values that end in an
*! escaped quote (they must not swallow the next key). Part 3 does the same
*! for a list of mappings, which the bulk reader does not read.
*!
*! The hand-written files and the expected values are built in Mata from
*! char() codes, so no quote or backslash in them is seen by Stata's parser.
clear all
set more off

local root = c(pwd)
local fixture "`root'/qa/fixtures/wrapped_quoted.yaml"
confirm file "`fixture'"
local tmp "`root'/qa/tmp"
capture mkdir "`tmp'"
capture mkdir "`tmp'/v301"

tempfile f fcr f2
capture mata: mata drop _i64_*()
mata:
// text with ~ for a single quote, ^ for a double quote, | for a backslash
// and @ for a line break
string scalar _i64_t(string scalar s)
{
    string scalar r

    r = subinstr(s, "~", char(39))
    r = subinstr(r, "^", char(34))
    r = subinstr(r, "|", char(92))
    return(subinstr(r, "@", char(10)))
}

// Part 1: set name, the value of offset 00 as it must be read. Escapes
// inside double quotes are kept as written (the documented limit), so the
// last two are the text between the quotes in the file.
string matrix _i64_expect()
{
    string matrix e

    e = J(6, 2, "")
    e[1, .] = ("sq", _i64_t("Share of children~s households using ~improved~ sources (~basic~ or ~safely managed~) by the survey~s own ~definition~: see note"))
    e[2, .] = ("st", "Value is one of: - none # hash - some key: value domains: - all # end note: done and a few more words to pass the width")
    e[3, .] = ("nl", _i64_t("First paragraph with a colon: here and more words to pass the width@Second paragraph: also long enough to be wrapped at eighty columns"))
    e[4, .] = ("dq", "Percentage of the population using an improved facility that is not shared with other households (improved facilities include: flush or pour flush to piped systems)")
    e[5, .] = ("dqq", _i64_t("Children in |^Area 3: protection|^ and |^Area 4: learning|^ who meet the |^minimum|^ level: both, as filed under data||in|| and work||out|| on the server"))
    e[6, .] = ("ue", _i64_t("Proportion d~|xE9l|xE8ves |u2014 niveau minimum: lecture et calcul, fin du primaire (d|xE9finition: voir la note)"))
    return(e)
}

// Part 1: every wrapped value against its unwrapped twin -> local bad
void _i64_twins(string scalar label)
{
    string colvector key, value, type
    string matrix e
    string scalar k, sec, body, tw, b0
    real scalar i, n, bad, nw, nw40, nf, off, shown, p
    transmorphic A

    key   = st_sdata(., "key")
    value = st_sdata(., "value")
    type  = st_sdata(., "type")
    n = rows(key)
    A = asarray_create()
    for (i = 1; i <= n; i++) asarray(A, key[i], value[i])

    bad = 0
    shown = 0
    nw = 0
    nw40 = 0
    nf = 0
    for (i = 1; i <= n; i++) {
        k = key[i]
        if (type[i] == "parent") continue
        p = strpos(k, "_")
        sec = substr(k, 1, p - 1)
        body = substr(k, p + 1, .)
        if (sec == "f") {
            nf++
            continue
        }
        if (sec != "w" & sec != "w40") {
            // a continuation line read as a key (the symptom of #61 and #64)
            bad++
            if (shown++ < 5) printf("{err}ISSUE64 FAIL (%s): a row that is not in the file, key %s\n", label, k)
            continue
        }
        if (sec == "w") nw++
        else nw40++
        if (type[i] != "string") {
            bad++
            if (shown++ < 5) printf("{err}ISSUE64 FAIL (%s): %s type %s, expected string\n", label, k, type[i])
        }
        tw = "f_" + body
        if (!asarray_contains(A, tw)) {
            bad++
            if (shown++ < 5) printf("{err}ISSUE64 FAIL (%s): %s has no twin %s\n", label, k, tw)
        }
        else if (asarray(A, tw) != value[i]) {
            bad++
            if (shown++ < 5) {
                printf("{err}ISSUE64 FAIL (%s): %s differs from its unwrapped twin\n", label, k)
                printf("{err}    wrapped   [%s]\n", value[i])
                printf("{err}    unwrapped [%s]\n", asarray(A, tw))
            }
        }
        // the same sentence, behind a prefix of off characters
        off = strtoreal(substr(k, strlen(k) - 1, 2))
        b0 = substr(k, 1, strlen(k) - 2) + "00"
        if (off > 0 & off < . & asarray_contains(A, b0)) {
            if (value[i] != off * "x" + " " + asarray(A, b0)) {
                bad++
                if (shown++ < 5) printf("{err}ISSUE64 FAIL (%s): %s is not the value of %s behind its prefix\n", label, k, b0)
            }
        }
    }
    // the unwrapped sentences themselves, against the text typed above
    e = _i64_expect()
    for (i = 1; i <= rows(e); i++) {
        k = "f_" + e[i, 1] + "_00"
        if (!asarray_contains(A, k)) {
            bad++
            printf("{err}ISSUE64 FAIL (%s): key %s not found\n", label, k)
        }
        else if (asarray(A, k) != e[i, 2]) {
            bad++
            printf("{err}ISSUE64 FAIL (%s): %s read [%s], expected [%s]\n", label, k, asarray(A, k), e[i, 2])
        }
    }
    if (nw != 180 | nw40 != 180 | nf != 180) {
        bad++
        printf("{err}ISSUE64 FAIL (%s): %g values under w, %g under w40 and %g under f, expected 180 each\n", label, nw, nw40, nf)
    }
    if (n != 543) {
        bad++
        printf("{err}ISSUE64 FAIL (%s): %g rows, expected 543\n", label, n)
    }
    st_local("bad", strofreal(bad))
}

// Part 2: key, expected value, expected type (row by row: a long matrix
// literal gives "too many tokens"). Backslash sequences other than an
// escaped line break are kept as written, wrapped or not.
string matrix _i64_cases()
{
    string matrix c

    c = J(13, 3, "string")
    c[1, 1..2]  = ("k1", _i64_t("see the ~note~ for details: here"))
    c[2, 1..2]  = ("k2", _i64_t("he said |^no|^ and left: early"))
    c[3, 1..2]  = ("k3", "first part and second: part")
    c[4, 1..2]  = ("k4", "first part and more")
    c[5, 1..2]  = ("k5", _i64_t("path C:|| next: line"))
    c[6, 1..2]  = ("k6", "plain")
    c[7, 1..2]  = ("k7", _i64_t("first@second"))
    c[8, .]     = ("k8", "", "parent")
    c[9, .]     = ("k8_1", "item one wrapped: here", "list_item")
    c[10, .]    = ("k8_2", "item two with: colon", "list_item")
    c[11, 1..2] = ("k9", _i64_t("C:|dir|"))
    c[12, 1..2] = ("k10", _i64_t("it~"))
    c[13, 1..2] = ("k11", "end")
    return(c)
}

// the file of Part 2; crlf = 1 writes CRLF line ends
void _i64_write(string scalar fn, real scalar crlf)
{
    real scalar fh, i
    string colvector L
    string scalar eol

    L = J(22, 1, "")
    // the first line ends in a doubled quote
    L[1]  = _i64_t("k1: ~see the ~~note~~")
    L[2]  = _i64_t("  for details: here~")
    // the first line ends in an escaped double quote
    L[3]  = _i64_t("k2: ^he said |^no|^")
    L[4]  = _i64_t("  and left: early^")
    // an escaped line break, then an escaped space
    L[5]  = _i64_t("k3: ^first part and|")
    L[6]  = _i64_t("  | second: part^")
    // an escaped line break inside a word
    L[7]  = _i64_t("k4: ^first par|")
    L[8]  = _i64_t("  t and more^")
    // two backslashes end the line: a backslash, and a plain line break
    L[9]  = _i64_t("k5: ^path C:||")
    L[10] = _i64_t("  next: line^")
    L[11] = "k6: plain"
    // a blank line after an escaped line break: one line break
    L[12] = _i64_t("k7: ^first|")
    L[13] = ""
    L[14] = _i64_t("  second^")
    // wrapped list items, double and single quoted
    L[15] = "k8:"
    L[16] = _i64_t("  - ^item one|")
    L[17] = _i64_t("    | wrapped: here^")
    L[18] = _i64_t("  - ~item two")
    L[19] = _i64_t("    with: colon~")
    // one-line values that end in an escaped quote: not valid YAML, kept
    // as written, and the next key must still be read as a key
    L[20] = _i64_t("k9: ^C:|dir|^")
    L[21] = _i64_t("k10: ~it~~")
    L[22] = "k11: end"

    eol = (crlf ? char(13) + char(10) : char(10))
    fh = fopen(fn, "w")
    for (i = 1; i <= rows(L); i++) fwrite(fh, L[i] + eol)
    fclose(fh)
}

// Part 3: a list of mappings (default reader and fastread)
string matrix _i64_cases2()
{
    string matrix c

    c = J(14, 3, "string")
    c[1, .]     = ("items", "", "parent")
    c[2, .]     = ("items_1", "", "list_map")
    c[3, 1..2]  = ("items_1_name", _i64_t("C:|x|"))
    c[4, 1..2]  = ("items_1_other", "y")
    c[5, .]     = ("items_2", "", "list_map")
    c[6, 1..2]  = ("items_2_name", "wrapped value: here")
    c[7, 1..2]  = ("items_2_other", "z")
    c[8, .]     = ("pairs", "", "parent")
    c[9, .]     = ("pairs_1", "", "list_map")
    c[10, 1..2] = ("pairs_1_name", "two col layout")
    c[11, 1..2] = ("pairs_1_other", "w")
    c[12, .]    = ("pairs_2", "", "list_map")
    c[13, 1..2] = ("pairs_2_name", _i64_t("C:|y|"))
    c[14, 1..2] = ("pairs_2_other", "v")
    return(c)
}

void _i64_write2(string scalar fn)
{
    real scalar fh, i
    string colvector L

    L = J(12, 1, "")
    // the key sits four columns in; the next key of the item is as deep as
    // it, so a value that ends in an escaped quote must not run on into it
    L[1]  = "items:"
    L[2]  = _i64_t("-   name: ^C:|x|^")
    L[3]  = _i64_t("    other: ^y^")
    L[4]  = _i64_t("-   name: ~wrapped")
    L[5]  = _i64_t("        value: here~")
    L[6]  = "    other: z"
    // the usual two-column layout
    L[7]  = "pairs:"
    L[8]  = _i64_t("- name: ^two col|")
    L[9]  = _i64_t("    | layout^")
    L[10] = "  other: w"
    L[11] = _i64_t("- name: ^C:|y|^")
    L[12] = "  other: v"

    fh = fopen(fn, "w")
    for (i = 1; i <= rows(L); i++) fwrite(fh, L[i] + char(10))
    fclose(fh)
}

// the rows in memory against cases c -> local bad; quiet = 1 prints nothing
void _i64_check(string scalar label, string matrix c, real scalar quiet)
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
            if (!quiet) printf("{err}ISSUE64 FAIL (%s): key %s not found\n", label, c[i, 1])
            bad++
            continue
        }
        if (value[hit] != c[i, 2]) {
            if (!quiet) printf("{err}ISSUE64 FAIL (%s): %s read [%s], expected [%s]\n", label, c[i, 1], value[hit], c[i, 2])
            bad++
        }
        if (type[hit] != c[i, 3]) {
            if (!quiet) printf("{err}ISSUE64 FAIL (%s): %s type %s, expected %s\n", label, c[i, 1], type[hit], c[i, 3])
            bad++
        }
    }
    if (rows(key) != rows(c)) {
        if (!quiet) printf("{err}ISSUE64 FAIL (%s): %g rows, expected %g (a continuation line became a key, or a key was lost)\n", label, rows(key), rows(c))
        bad++
    }
    st_local("bad", strofreal(bad))
}
end

mata: _i64_write("`f'", 0)
mata: _i64_write("`fcr'", 1)
mata: _i64_write2("`f2'")
local pass = 1

* ============================================================================
* Part 0: the readers of 3.0.1 must FAIL the hand-written values
* ============================================================================
local have301 = 1
foreach src in "src/y/yaml_read.ado" "src/_/_yaml_fastread.ado" "src/_/_yaml_mataread.ado" {
    local base = substr("`src'", strrpos("`src'", "/") + 1, .)
    capture erase "`tmp'/v301/`base'"
    * -capture-: see test_bug15_counterfactual.do (a missing git or tag must
    * lead to the skip below, not to an abort)
    capture quietly shell git -C "`root'" show v3.0.1:`src' > "`tmp'/v301/`base'"
    capture confirm file "`tmp'/v301/`base'"
    if (_rc != 0) local have301 = 0
    else {
        tempname fh
        file open `fh' using "`tmp'/v301/`base'", read
        file read `fh' firstline
        file close `fh'
        if (strpos(`"`firstline'"', "*") != 1) local have301 = 0
    }
}

if (`have301') {
    adopath ++ "`root'/src/_"
    adopath ++ "`root'/src/y"
    adopath ++ "`tmp'/v301"
    * v301 is now searched first: the three readers resolve to 3.0.1,
    * everything else to the current tree
    foreach mode in "" "fastread" "bulk" {
        local lab = cond("`mode'" == "", "canonical", "`mode'")
        local bad = 1
        capture yaml read using "`f'", replace `mode'
        if (_rc == 0) mata: _i64_check("`lab'", _i64_cases(), 1)
        if (`bad' == 0) {
            di as error "ISSUE64 FAIL: the 3.0.1 `lab' reader passes Part 2; the test no longer tells the two builds apart"
            local pass = 0
        }
        else di as text "  3.0.1 `lab': fails the hand-written values, as it should"
    }
    adopath - "`tmp'/v301"
    * the programs of 3.0.1 out of memory; the current files define their
    * Mata functions again when they load
    discard
}
else {
    di as text "  ISSUE64 note: 3.0.1 not available from git (no git, or no tag v3.0.1); counterfactual part skipped"
}
foreach base in yaml_read.ado _yaml_fastread.ado _yaml_mataread.ado {
    capture erase "`tmp'/v301/`base'"
}

* ============================================================================
* Parts 1 to 3: the current tree
* ============================================================================
adopath ++ "`root'/src/_"
adopath ++ "`root'/src/y"

foreach mode in "" "fastread" "bulk" {
    local lab = cond("`mode'" == "", "canonical", "`mode'")

    * Part 1: the PyYAML fixture, wrapped against unwrapped
    capture noisily yaml read using "`fixture'", replace `mode'
    if (_rc) {
        di as error "ISSUE64 FAIL: `lab' read of the fixture failed (rc=`=_rc')"
        local pass = 0
    }
    else {
        mata: _i64_twins("`lab'")
        if (`bad' > 0) local pass = 0
        else di as text "  `lab': 360 wrapped values equal their unwrapped twins; 6 sentences as typed"
    }

    * Part 2: hand-written shapes, LF and CRLF
    foreach which in f fcr {
        local eol = cond("`which'" == "f", "LF", "CRLF")
        capture noisily yaml read using "``which''", replace `mode'
        if (_rc) {
            di as error "ISSUE64 FAIL: `lab' read of the hand-written file (`eol') failed (rc=`=_rc')"
            local pass = 0
        }
        else {
            mata: _i64_check("`lab' `eol'", _i64_cases(), 0)
            if (`bad' > 0) local pass = 0
            else di as text "  `lab': 13 hand-written rows as expected (`eol')"
        }
    }

    * Part 3: a list of mappings (not read by bulk)
    if ("`mode'" != "bulk") {
        capture noisily yaml read using "`f2'", replace `mode'
        if (_rc) {
            di as error "ISSUE64 FAIL: `lab' read of the list of mappings failed (rc=`=_rc')"
            local pass = 0
        }
        else {
            mata: _i64_check("`lab' list", _i64_cases2(), 0)
            if (`bad' > 0) local pass = 0
            else di as text "  `lab': 14 rows of the list of mappings as expected"
        }
    }
}

if (`pass') {
    di as result "ISSUE64 PASS"
}
else {
    error 198
}
