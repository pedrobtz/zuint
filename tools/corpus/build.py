#!/usr/bin/env python3
"""Build tests/testthat/fixtures/parse-corpus.csv from Go's and Rust's tests.

    tools/corpus/fetch.sh DIR
    python3 -I tools/corpus/build.py DIR tests/testthat/fixtures/parse-corpus.csv

Reads the fetched upstream files (data, never run) and writes one row per case:

  source   go | rust
  table    the Go table or Rust test the case came from
  src_type the integer type the source tested (uint64, int64, i128, u8, ...)
  input    the text parsed, as the source wrote it
  base     the radix the source passed (empty when the source has none:
           Rust's from_str is radix 10)
  outcome  ok | syntax | range | error (Rust's Option::None names no kind)
  value    the decimal text of the expected value, for ok
  derived  TRUE when the row is the source's rule applied by this script
           (the Rust 128-bit boundaries), FALSE when it is a literal case

The mapping onto zuint's grammar is in tests/testthat/test-parse-corpus.R.
"""
import csv
import re
import sys
from pathlib import Path

src_dir = Path(sys.argv[1])
out_path = Path(sys.argv[2])
rows = []


def add(source, table, src_type, text, base, outcome, value=None, derived=False):
    rows.append(
        {
            "source": source,
            "table": table,
            "src_type": src_type,
            "input": text,
            "base": "" if base is None else str(base),
            "outcome": outcome,
            "value": "" if value is None else str(value),
            "derived": "TRUE" if derived else "FALSE",
        }
    )


# ---- Go: strconv/atoi_test.go ----------------------------------------------

def go_eval(expr):
    e = expr.strip()
    e = re.sub(r"\b0(\d+)\b", r"0o\1", e)  # Go's leading-0 octal literal
    e = re.sub(r"(-?\d+)\s*<<\s*(\d+)", r"(\1<<\2)", e)  # shifts bind tighter
    return eval(e, {"__builtins__": {}}, {})  # table literals only


GO_ERR = {"nil": "ok", "ErrSyntax": "syntax", "ErrRange": "range"}
go_text = (src_dir / "go" / "atoi_test.go").read_text(encoding="utf-8")
go_tables = {
    "parseUint64Tests": ("uint64", False),
    "parseUint64BaseTests": ("uint64", True),
    "parseInt64Tests": ("int64", False),
    "parseInt64BaseTests": ("int64", True),
}
for name, (typ, has_base) in go_tables.items():
    m = re.search(r"var %s = \[\][A-Za-z0-9]+\{\n(.*?)\n\}\n" % name, go_text, re.S)
    body = m.group(1)
    for line in body.split("\n"):
        line = line.split("//")[0].strip()
        if not line.startswith("{"):
            continue
        if has_base:
            r = re.fullmatch(r'\{"([^"]*)",\s*(\d+),\s*(.+),\s*(nil|ErrSyntax|ErrRange)\},?', line)
            text, base, out, err = r.group(1), int(r.group(2)), r.group(3), r.group(4)
        else:
            r = re.fullmatch(r'\{"([^"]*)",\s*(.+),\s*(nil|ErrSyntax|ErrRange)\},?', line)
            text, base, out, err = r.group(1), 10, r.group(2), r.group(3)
        outcome = GO_ERR[err]
        value = go_eval(out) if outcome == "ok" else None
        add("go", name, typ, text, base, outcome, value)

# ---- Rust: library/core/tests/num -------------------------------------------

def rs_int(expr):
    e = re.sub(r"\s+as\s+(\$T|[iu]\d+)", "", expr.strip())
    return int(e.replace("_", ""), 0)


KIND = {
    "InvalidDigit": "syntax",
    "Empty": "syntax",
    "PosOverflow": "range",
    "NegOverflow": "range",
}
rust = src_dir / "rust"
mod = (rust / "mod.rs").read_text(encoding="utf-8")

# mod.rs: test_parse::<T>("text", Ok(v) | Err(IntErrorKind::K)) in each test fn.
current = None
for line in mod.split("\n"):
    f = re.match(r"\s*fn (\w+)\(", line)
    if f:
        current = f.group(1)
    t = re.match(r'\s*test_parse::<(\w+)>\("((?:[^"\\])*)",\s*(.*)\);\s*$', line)
    if t:
        typ, text, res = t.groups()
        ok = re.fullmatch(r"Ok\((.+)\)", res)
        if ok:
            add("rust", current, typ, text, None, "ok", rs_int(ok.group(1)))
        else:
            k = re.fullmatch(r"Err\(IntErrorKind::(\w+)\)", res).group(1)
            add("rust", current, typ, text, None, KIND[k])
# from_str_issue7588: from_str_radix("1000", 10).ok() is None (overflow).
for m in re.finditer(r'let (\w+): Option<(\w+)> = \w+::from_str_radix\("([^"]*)", (\d+)\)\.ok\(\);', mod):
    add("rust", "from_str_issue7588", m.group(2), m.group(3), m.group(4), "range")
# _TEST_CONST_PARSE: from_str_radix in a const block.
for m in re.finditer(r'let Ok\((.+?)\) = (\w+)::from_str_radix\("([^"]*)", (\d+)\) else', mod):
    add("rust", "_TEST_CONST_PARSE", m.group(2), m.group(3), m.group(4), "ok", rs_int(m.group(1)))
for m in re.finditer(r'if let Err\(e\) = (\w+)::from_str_radix\("([^"]*)", (\d+)\)', mod):
    add("rust", "_TEST_CONST_PARSE", m.group(1), m.group(2), m.group(3), "syntax")

# int_macros.rs / uint_macros.rs: instantiated for i64 and i128 / u64 and u128
# by i64.rs, i128.rs, u64.rs, u128.rs (int_module!/uint_module!).
for macro_file, instances in (("int_macros.rs", ("i64", "i128")), ("uint_macros.rs", ("u64", "u128"))):
    inst_files = {"i64": "i64.rs", "i128": "i128.rs", "u64": "u64.rs", "u128": "u128.rs"}
    for inst in instances:
        assert re.search(r"(u?int)_module!\(%s\);" % inst, (rust / inst_files[inst]).read_text())
    text = (rust / macro_file).read_text(encoding="utf-8")
    current = None
    for line in text.split("\n"):
        f = re.match(r"\s*(?:pub )?fn (test_\w+)\(", line)
        if f:
            current = f.group(1)
        if current not in ("test_from_str", "test_parse_bytes", "test_from_str_radix"):
            continue
        a = re.search(r'from_str::<(\$T|\w+)>\("([^"]*)"\), (Some\((.+)\)|None)\);', line)
        b = re.search(r'(\$T|\w+)::from_str_radix\("([^"]*)", (\d+)\), Ok\((.+)\)\);', line)
        c = re.search(r'(\$T|\w+)::from_str_radix\("([^"]*)", (\d+)\)\.ok\(\), None::<\$T>\);', line)
        for m, kind in ((a, "a"), (b, "b"), (c, "c")):
            if not m:
                continue
            for typ in instances if m.group(1) == "$T" else (m.group(1),):
                if kind == "a":
                    if m.group(4) is not None:
                        add("rust", current, typ, m.group(2), None, "ok", rs_int(m.group(4)))
                    else:
                        add("rust", current, typ, m.group(2), None, "error")
                elif kind == "b":
                    add("rust", current, typ, m.group(2), m.group(3), "ok", rs_int(m.group(4)))
                else:
                    add("rust", current, typ, m.group(2), m.group(3), "error")
        # The same text for $T = i64 and i128 (u64, u128) is written once per
        # instance above; a non-$T type (u16, i32) is written once.

# Derived rows: Rust's test_int_from_str_overflow and test_can_not_overflow,
# applied to the types they leave out or only test through a length check.
RANGE = {
    "i64": (-(1 << 63), (1 << 63) - 1),
    "u64": (0, (1 << 64) - 1),
    "i128": (-(1 << 127), (1 << 127) - 1),
    "u128": (0, (1 << 128) - 1),
}
DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"


def to_base(n, base):
    s = ""
    while True:
        n, r = divmod(n, base)
        s = DIGITS[r] + s
        if n == 0:
            return s


for typ, (lo, hi) in RANGE.items():
    # test_int_from_str_overflow's four cases: MAX, MAX + 1, MIN, MIN - 1.
    add("rust", "test_int_from_str_overflow", typ, str(hi), None, "ok", hi, derived=True)
    add("rust", "test_int_from_str_overflow", typ, str(hi + 1), None, "range", derived=True)
    if lo < 0:
        add("rust", "test_int_from_str_overflow", typ, str(lo), None, "ok", lo, derived=True)
        add("rust", "test_int_from_str_overflow", typ, str(lo - 1), None, "range", derived=True)
    # test_can_not_overflow: the smallest overflowing number, MAX + 1, in each
    # base (here the bases zuint has a prefix for), and u128::MAX in base 16.
    for base in (2, 10, 16):
        add("rust", "test_can_not_overflow", typ, to_base(hi + 1, base), base, "range", derived=True)
        add("rust", "test_can_not_overflow", typ, to_base(hi, base), base, "ok", hi, derived=True)

# The i64 rows of test_int_from_str_overflow are literal in mod.rs, and come
# first: drop the derived duplicates of them.
seen = set()
deduped = []
for r in rows:
    key = (r["source"], r["table"], r["src_type"], r["input"], r["base"], r["outcome"], r["value"])
    if key in seen:
        continue
    seen.add(key)
    deduped.append(r)
rows = deduped

with open(out_path, "w", newline="", encoding="utf-8") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()), lineterminator="\n")
    w.writeheader()
    w.writerows(rows)

from collections import Counter

for k, n in sorted(Counter((r["source"], r["table"]) for r in rows).items()):
    print(k, n)
print("total", len(rows))
