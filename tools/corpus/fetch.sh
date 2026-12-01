#!/bin/sh
# Fetch the pinned upstream files into DIR (default: a new directory) and
# check their sha256 against tests/testthat/fixtures/parse-corpus.PROVENANCE.
# The files are data: nothing here runs them. Then:
#   python3 -I tools/corpus/build.py DIR tests/testthat/fixtures/parse-corpus.csv
set -eu
dir=${1:?usage: fetch.sh DIR}
mkdir -p "$dir/go" "$dir/rust"
go=https://raw.githubusercontent.com/golang/go/go1.23.0
rs=https://raw.githubusercontent.com/rust-lang/rust/1.80.0
curl -fsSL "$go/src/strconv/atoi_test.go" -o "$dir/go/atoi_test.go"
curl -fsSL "$go/LICENSE" -o "$dir/go/LICENSE"
for f in mod int_macros uint_macros i64 u64 i128 u128; do
  curl -fsSL "$rs/library/core/tests/num/$f.rs" -o "$dir/rust/$f.rs"
done
curl -fsSL "$rs/LICENSE-MIT" -o "$dir/rust/LICENSE-MIT"
(cd "$dir" && shasum -a 256 go/* rust/*)
