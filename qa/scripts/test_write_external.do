*! test_write_external.do
*! Regression test (v2.1.0): the file yaml write produces is read by an
*! OUTSIDE parser (PyYAML, through Stata's Python), and gives the values that
*! were written.
*!
*! Why an outside parser: yaml read is lenient exactly where the old writer
*! was loose (it splits a line at its first colon and does not read
*! comments), so the package's own round trip passed on files no other parser
*! accepts. This test cannot be satisfied by two errors that cancel.
*!
*! Needs Stata 16+ with Python and PyYAML. The runner skips it, visibly, when
*! they are missing; it never counts as passed without having run.
*!
*! Known limits, asserted so they stay visible: a string that is a date
*! (2026-12-04) or on/off is written plain, because yaml read returns those
*! as strings whether or not they were quoted, and quoting them would change
*! files that had them plain. An outside parser retypes them.
clear all
set more off

local root = c(pwd)
adopath ++ "`root'/src/y"
adopath ++ "`root'/src/_"
quietly do "`root'/qa/scripts/_write_quoting_cases.do"

tempfile f1
_wq_load
yaml write using "`f1'", replace
local wq_file "`f1'"
local wq_bad = -1

python:
import yaml
from sfi import Data, Macro

KNOWN_RETYPED = {"s_date", "s_on"}   # plain by design; see the header

path = Macro.getLocal("wq_file")
with open(path, encoding="utf-8") as fh:
    doc = yaml.safe_load(fh)

def col(name):
    """One variable as a flat list, whatever shape sfi returns."""
    return [r[0] if isinstance(r, list) else r for r in Data.get(name)]

keys, vals, types = col("key"), col("value"), col("type")
bad = 0
items = []
for key, val, typ in zip(keys, vals, types):
    if typ == "parent":
        continue
    if typ == "list_item":
        items.append(val)
        continue
    if key not in doc:
        print(f"WRITE-EXTERNAL FAIL: key {key!r} missing in the parsed file")
        bad += 1
        continue
    got = doc[key]
    if typ == "string":
        if key in KNOWN_RETYPED:
            if isinstance(got, str):
                print(f"WRITE-EXTERNAL NOTE: {key} now parses as a string; drop it from KNOWN_RETYPED")
                bad += 1
            continue
        ok = isinstance(got, str) and got == val
    elif typ == "numeric":
        ok = isinstance(got, (int, float)) and not isinstance(got, bool) and float(got) == float(val)
    elif typ == "boolean":
        ok = isinstance(got, bool) and got == (val == "1")
    else:
        ok = False
    if not ok:
        print(f"WRITE-EXTERNAL FAIL: {key}: wrote {val!r} as {typ}, an outside parser reads {got!r}")
        bad += 1

# list items carry no scalar type in this package: compare as text
got_items = doc.get("items")
if not isinstance(got_items, list) or [("" if x is None else str(x)) for x in got_items] != items:
    print(f"WRITE-EXTERNAL FAIL: list items: wrote {items!r}, an outside parser reads {got_items!r}")
    bad += 1

Macro.setLocal("wq_bad", str(bad))
end

if (`wq_bad' == 0) {
    di as result "WRITE EXTERNAL PASS"
}
else {
    di as error "WRITE-EXTERNAL FAIL: `wq_bad' case(s)"
    error 198
}
