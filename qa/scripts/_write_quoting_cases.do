*! _write_quoting_cases.do
*! The hard cases for yaml write: values and keys that plain YAML would
*! misread. Shared by test_write_quoting.do (round trip through yaml read)
*! and test_write_external.do (the same file read by an outside parser).
*!
*! Defines:
*!   _wq_cases()   Mata: one row per case
*!                 key | value | type | key after yaml read | round trip
*!                 round trip: 1 yes; 0 no (written double-quoted with an
*!                 escaped line break, which yaml read does not decode);
*!                 b a backtick case -
*!                 the canonical parser fails on any backtick in a file
*!                 (open issue #42), so these are read with bulk only
*!   _wq_load      builds the key/value/level/parent/type dataset from them;
*!                 _wq_load, nobacktick leaves the b cases out
*!
*! Special characters are built with char() so that nothing here depends on
*! how a do-file line is macro-expanded: 34 " 39 ' 36 $ 92 \ 96 backtick.

capture mata: mata drop _wq_cases()
capture mata: mata drop _wq_build()
mata:
string matrix _wq_cases()
{
    string scalar sq, dq, bt, bs, dl, nl
    string matrix c

    sq = char(39)
    dq = char(34)
    bt = char(96)
    bs = char(92)
    dl = char(36)
    nl = char(10)
    c = J(0, 5, "")
    c = c \ ("s_plain",    "plain text",                         "string",  "s_plain",    "1")
    c = c \ ("s_colon",    "Foundational skills: numeracy",      "string",  "s_colon",    "1")
    c = c \ ("s_bracket",  "[DRAFT] Hazard exposure",            "string",  "s_bracket",  "1")
    c = c \ ("s_hash",     "a # b",                              "string",  "s_hash",     "1")
    c = c \ ("s_endcolon", "ends:",                              "string",  "s_endcolon", "1")
    c = c \ ("s_dash",     "- item",                             "string",  "s_dash",     "1")
    c = c \ ("s_qmark",    "? what",                             "string",  "s_qmark",    "1")
    c = c \ ("s_brace",    "{x}",                                "string",  "s_brace",    "1")
    c = c \ ("s_amp",      "&anchor",                            "string",  "s_amp",      "1")
    c = c \ ("s_star",     "*alias",                             "string",  "s_star",     "1")
    c = c \ ("s_bang",     "!tag",                               "string",  "s_bang",     "1")
    c = c \ ("s_pipe",     "|",                                  "string",  "s_pipe",     "1")
    c = c \ ("s_fold",     ">-",                                 "string",  "s_fold",     "1")
    c = c \ ("s_pct",      "%x",                                 "string",  "s_pct",      "1")
    c = c \ ("s_at",       "@x",                                 "string",  "s_at",       "1")
    c = c \ ("s_comma",    ",x",                                 "string",  "s_comma",    "1")
    c = c \ ("s_tick",     bt + "x",                             "string",  "s_tick",     "b")
    c = c \ ("s_macro",    dl + "HOME and " + bt + "x" + sq,     "string",  "s_macro",    "b")
    c = c \ ("s_sq",       sq + "quoted" + sq,                   "string",  "s_sq",       "1")
    c = c \ ("s_dq",       dq + "quoted" + dq,                   "string",  "s_dq",       "b")
    c = c \ ("s_apos",     "it" + sq + "s",                      "string",  "s_apos",     "1")
    c = c \ ("s_two",      "a" + sq + sq + "b",                  "string",  "s_two",      "1")
    c = c \ ("s_lead",     " lead",                              "string",  "s_lead",     "1")
    c = c \ ("s_trail",    "trail ",                             "string",  "s_trail",    "1")
    c = c \ ("s_empty",    "",                                   "string",  "s_empty",    "1")
    c = c \ ("s_num",      "1.0",                                "string",  "s_num",      "1")
    c = c \ ("s_zero",     "007",                                "string",  "s_zero",     "1")
    c = c \ ("s_int",      "42",                                 "string",  "s_int",      "1")
    c = c \ ("s_neg",      "-5",                                 "string",  "s_neg",      "1")
    c = c \ ("s_exp",      "1e5",                                "string",  "s_exp",      "1")
    c = c \ ("s_yes",      "yes",                                "string",  "s_yes",      "1")
    c = c \ ("s_true",     "true",                               "string",  "s_true",     "1")
    c = c \ ("s_no",       "NO",                                 "string",  "s_no",       "1")
    c = c \ ("s_null",     "null",                               "string",  "s_null",     "1")
    c = c \ ("s_tilde",    "~",                                  "string",  "s_tilde",    "1")
    c = c \ ("s_path",     "C:" + bs + "Users" + bs + "data",    "string",  "s_path",     "1")
    c = c \ ("s_url",      "http://x.org/a?b=1#frag",            "string",  "s_url",      "1")
    c = c \ ("s_utf",      "C" + char(195) + char(180) + "te d" + sq + "Ivoire", "string", "s_utf", "1")
    c = c \ ("s_date",     "2026-12-04",                         "string",  "s_date",     "1")
    c = c \ ("s_on",       "on",                                 "string",  "s_on",       "1")
    c = c \ ("s_block",    "line one" + nl + "line two",         "string",  "s_block",    "1")
    c = c \ ("s_nltail",   "ends with a line break" + nl,        "string",  "s_nltail",   "0")
    c = c \ ("n_real",     "3.5",                                "numeric", "n_real",     "1")
    c = c \ ("n_neg",      "-2",                                 "numeric", "n_neg",      "1")
    c = c \ ("b_true",     "1",                                  "boolean", "b_true",     "1")
    c = c \ ("b_false",    "0",                                  "boolean", "b_false",    "1")
    c = c \ ("odd: key",   "v",                                  "string",  sq + "odd:_key" + sq, "1")
    c = c \ ("items",      "",                                   "parent",  "items",      "1")
    c = c \ ("items_1",    "x: y",                               "list_item", "items_1",  "1")
    c = c \ ("items_2",    "[a]",                                "list_item", "items_2",  "1")
    c = c \ ("items_3",    "",                                   "list_item", "items_3",  "1")
    c = c \ ("items_4",    "plain",                              "list_item", "items_4",  "1")
    c = c \ ("items_5",    "5",                                  "list_item", "items_5",  "1")
    c = c \ ("items_6",    "it" + sq + "s",                      "list_item", "items_6",  "1")
    return(c)
}

// build the dataset yaml write expects from the cases
void _wq_build(real scalar backticks)
{
    string matrix c
    real scalar n, i

    c = _wq_cases()
    if (!backticks) c = select(c, c[., 5] :!= "b")
    n = rows(c)
    stata("clear")
    st_addobs(n)
    (void) st_addvar("str244", "key")
    (void) st_addvar("str244", "value")
    (void) st_addvar("int",    "level")
    (void) st_addvar("str244", "parent")
    (void) st_addvar("str32",  "type")
    for (i = 1; i <= n; i++) {
        st_sstore(i, "key",   c[i, 1])
        st_sstore(i, "value", c[i, 2])
        st_sstore(i, "type",  c[i, 3])
        if (c[i, 3] == "list_item") {
            st_store(i, "level", 2)
            st_sstore(i, "parent", "items")
        }
        else {
            st_store(i, "level", 1)
        }
    }
}
end

capture program drop _wq_load
program define _wq_load
    syntax [, NOBACKtick]
    mata: _wq_build("`nobacktick'" == "")
end
