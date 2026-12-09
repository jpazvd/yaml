#!/usr/bin/env python3
"""Write qa/fixtures/wrapped_quoted.yaml, the fixture of QA test REG-24.

A YAML writer wraps a long quoted value over several lines. Where the wrap
falls decides what the reader meets at a line end and at a line start: an
escaped quote, a colon, "- ", "#", a backslash. This script lets PyYAML write
the same sentence many times behind a filler prefix of 0 to N-1 characters,
and at two widths, so the wrap point slides across the sentence. It does not
reach every word boundary: the script prints how many it reaches, and fails
if one of the shapes the test is for is missing.

The file has three top-level mappings with the same keys and the same data:

    w     written at width 80
    w40   written at width 40
    f     written unwrapped (a value with a line break in it still takes
          more than one line: YAML writes the break as a blank line)

REG-24 asserts that every value under w and under w40 reads the same as its
twin under f, in all three readers. The test needs no Python: only this
script does, and only to rebuild the fixture.

The sentences hold no drive letter or other path-like text: the fixture is
published with the package, and the publishing check refuses any file that
looks as if it held a local path.

    python scripts/make_wrapped_quoted_fixture.py

Needs PyYAML. The output depends on PyYAML's line-wrapping, so the script
checks that the shapes the test is for are present, and fails if a PyYAML
release wraps differently enough to lose one.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import yaml

OUT = Path(__file__).resolve().parent.parent / "qa" / "fixtures" / "wrapped_quoted.yaml"
N_OFFSETS = 30
BS = chr(92)


class DQ(str):
    """A string PyYAML is told to write in double quotes."""


class Dumper(yaml.SafeDumper):
    pass


Dumper.add_representer(
    DQ, lambda d, s: d.represent_scalar("tag:yaml.org,2002:str", str(s), style='"')
)

# set name -> (sentence, write in double quotes)
SETS = {
    # quoted words and apostrophes: '' pairs at the wrap point
    "sq": (
        "Share of children's households using 'improved' sources ('basic' or "
        "'safely managed') by the survey's own 'definition': see note",
        False,
    ),
    # tokens that look like YAML structure when they open or close a line
    "st": (
        "Value is one of: - none # hash - some key: value domains: - all "
        "# end note: done and a few more words to pass the width",
        False,
    ),
    # a line break in the value: a blank line in the file
    "nl": (
        "First paragraph with a colon: here and more words to pass the width\n"
        "Second paragraph: also long enough to be wrapped at eighty columns",
        False,
    ),
    # double quotes: the writer ends each wrapped line with a backslash
    "dq": (
        "Percentage of the population using an improved facility that is not "
        "shared with other households (improved facilities include: flush or "
        "pour flush to piped systems)",
        True,
    ),
    # double quotes holding double quotes and backslashes
    "dqq": (
        'Children in "Area 3: protection" and "Area 4: learning" who meet the '
        '"minimum" level: both, as filed under data' + BS + "in" + BS + " and work" + BS + "out" + BS
        + " on the server",
        True,
    ),
    # non-ASCII text: by default PyYAML writes it in double quotes, escaped
    "ue": (
        "Proportion d'élèves — niveau minimum: lecture et calcul, "
        "fin du primaire (définition: voir la note)",
        False,
    ),
}

HEADER = """\
# Fixture of QA test REG-24: quoted values wrapped over several lines.
# Written by PyYAML {version} (scripts/make_wrapped_quoted_fixture.py); do not
# edit by hand. The same values three times: under w written at width 80,
# under w40 at width 40, under f unwrapped. Each sentence is written {n} times
# behind a filler prefix of 0 to {last} characters, so the wrap point slides
# across it.
"""


def build() -> dict:
    doc = {}
    for name, (sentence, dq) in SETS.items():
        for off in range(N_OFFSETS):
            s = ("x" * off + " " if off else "") + sentence
            doc[f"{name}_{off:02d}"] = DQ(s) if dq else s
    return doc


def dump(key: str, doc: dict, width: int) -> str:
    return yaml.dump({key: doc}, Dumper=Dumper, width=width, sort_keys=False)


def check_shapes(wrapped: str) -> dict:
    """Count the shapes the test is for among the wrapped lines."""
    lines = wrapped.split("\n")
    c = dict.fromkeys(
        [
            "single quotes: a line ends in ''",
            "single quotes: a line opens with ''",
            "a continuation line opens with '- '",
            "a continuation line opens with '#'",
            "a continuation line ends in ':'",
            "a continuation line holds ': '",
            "a blank line inside a value",
            "double quotes: a line ends in a backslash",
            "double quotes: a line opens with an escaped space",
            "double quotes: a line ends in an escaped quote and a backslash",
            "double quotes: a line ends in three backslashes",
        ],
        0,
    )
    for i, line in enumerate(lines):
        t = line.strip()
        is_key = line.startswith("  ") and not line.startswith("   ")
        cont = line.startswith("    ")
        nxt = lines[i + 1] if i + 1 < len(lines) else ""
        runs_on = nxt.startswith("    ") or nxt.strip() == ""
        if is_key and ": '" in line and runs_on and t.endswith("''"):
            c["single quotes: a line ends in ''"] += 1
        if cont and t.startswith("''"):
            c["single quotes: a line opens with ''"] += 1
        if cont and t.startswith("- "):
            c["a continuation line opens with '- '"] += 1
        if cont and t.startswith("#"):
            c["a continuation line opens with '#'"] += 1
        if cont and t.endswith(":"):
            c["a continuation line ends in ':'"] += 1
        if cont and ": " in t:
            c["a continuation line holds ': '"] += 1
        if t == "" and 0 < i < len(lines) - 1:
            c["a blank line inside a value"] += 1
        if t.endswith(BS):
            c["double quotes: a line ends in a backslash"] += 1
        if cont and t.startswith(BS + " "):
            c["double quotes: a line opens with an escaped space"] += 1
        if t.endswith(BS + '"' + BS):
            c["double quotes: a line ends in an escaped quote and a backslash"] += 1
        if t.endswith(BS * 3) and not t.endswith(BS * 4):
            c["double quotes: a line ends in three backslashes"] += 1
    return c


def coverage(dumps: dict) -> None:
    """Print how many values of each set take more than one line, by width."""
    for label, text in dumps.items():
        lines = text.split("\n")
        counts = dict.fromkeys(SETS, 0)
        for i, line in enumerate(lines):
            if line.startswith("  ") and not line.startswith("   "):
                name = line.strip().split("_")[0]
                nxt = lines[i + 1] if i + 1 < len(lines) else ""
                if nxt.startswith("    ") or (nxt.strip() == "" and i + 2 < len(lines)):
                    counts[name] += 1
        print(f"       {label}: values on more than one line, of {N_OFFSETS} in each set: "
              + ", ".join(f"{k} {v}" for k, v in counts.items()))



def main() -> int:
    doc = build()
    wrapped = dump("w", doc, 80)
    narrow = dump("w40", doc, 40)
    flat = dump("f", doc, 10 ** 6)
    text = (
        HEADER.format(version=yaml.__version__, n=N_OFFSETS, last=N_OFFSETS - 1)
        + wrapped + narrow + flat
    )

    # the file must mean what was put in, wrapped or not
    back = yaml.safe_load(text)
    plain = {k: str(v) for k, v in doc.items()}
    if back != {"w": plain, "w40": plain, "f": plain}:
        print("error: PyYAML does not read the fixture back as written", file=sys.stderr)
        return 1
    if not text.isascii():
        print("error: the fixture is not ASCII", file=sys.stderr)
        return 1

    # nothing that the publishing check would take for a local path
    if re.search(r"\b[A-Za-z]:[\\/]", text):
        print("error: the fixture holds text that looks like a drive path", file=sys.stderr)
        return 1

    shapes = check_shapes(wrapped)
    missing = [k for k, v in shapes.items() if v == 0]
    for k, v in shapes.items():
        print(f"{v:5d}  {k}")
    if missing:
        print("error: shape not present in the wrapped values: " + "; ".join(missing), file=sys.stderr)
        return 1

    OUT.write_text(text, encoding="ascii", newline="\n")
    coverage({"w (80)": wrapped, "w40 (40)": narrow, "f (unwrapped)": flat})
    print(f"wrote {OUT.name}: {len(doc)} values under w, w40 and f, {len(text)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
