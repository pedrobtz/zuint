#!/bin/sh
# usage: LIB=<library with zuint at 72a0274> LIB_NOINT=<the ZUF_NO_INT128 build> run.sh script.R
# Runs the script on both builds, prints the native output and a diff.
D=$(cd "$(dirname "$0")" && pwd)
s=$1
mkdir -p "$D/out"
ZLIB=$LIB Rscript --vanilla "$D/$s" > "$D/out/$s.native" 2>&1
ZLIB=$LIB_NOINT Rscript --vanilla "$D/$s" > "$D/out/$s.noint" 2>&1
cat "$D/out/$s.native"
if diff -q "$D/out/$s.native" "$D/out/$s.noint" >/dev/null; then echo "== builds agree"; else echo "== BUILDS DIFFER"; diff "$D/out/$s.native" "$D/out/$s.noint" | head -40; fi
