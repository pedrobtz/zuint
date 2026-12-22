# CLAUDE.md

<!-- markdownlint-disable-next-line MD013 -->
This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Shared conventions

<!-- r-skills: shared-rules -->

The portfolio's shared rules (`workflow`, `r-package`, `ci`, `native-code`,
`correctness`, `assurance`) come from the
[r-skills](https://github.com/pedrobtz/r-skills) plugin's `rules/`, loaded at
session start because of the marker above. Never copy them here. Where this
file and a shared rule disagree, this file wins for this package. Cloud
sessions do not load the plugin and run without them.

## What this is

zuint gives R lossless wide integer vectors, `int64`, `uint64`, `int128` and
`uint128`, so that every integer type Arrow and DuckDB produce survives the
trip into R and back with its schema and values intact. All four types share
one C core and one promotion lattice. `int64` keeps the bit64 `integer64`
layout so existing consumers read it unchanged, and within that layout it is
a stricter second implementation: exact or explicit, overflow as a policy,
summaries in the right type (design §0.1). Dependencies outside the zu-*
family are allowed only in `Suggests` (design §2.1): zufast (>= 0.1.1) is
`LinkingTo` only, R (>= 4.3.0) is required for `chooseOpsMethod()`, stats
(part of R) is imported for the `median()` generic, methods (part of R) for
`setOldClass()`, and bit64, zuarrow,
vctrs, pillar and gmp are Suggests used in tests and lazily registered
methods. DuckDB, arrow and nanoarrow are oracles but not Suggests: the tests
replay their answers from a fixture (Testing). It does not
fork bit64, do arithmetic on small integer types, offer arbitrary precision,
or do matrix algebra. Fixed-point `DECIMAL(p, s)` on `int128`, with an
R-free C table for zugodb, is in 0.1.0 as roadmap Stages 9.1 and 9.2
(design §2.2, #88). zuint does not depend on the `decimal` package, nor
it on zuint.

The specification is [`.agents/design.md`](.agents/design.md), adopted from
[RFC 0009](https://github.com/pedrobtz/packages/blob/main/rfcs/started/0009-zuint-wide-integers.md).
It outranks this file: `CLAUDE.md` orients, the design doc decides.

## Current state

Stages 0 to 9.2 of [`.agents/roadmap.md`](.agents/roadmap.md) are done
(2026-11-26): the four types, arithmetic, text and bits, sorting, hashing
and reductions, vctrs and pillar, the Arrow bridge handed to zuarrow, and
fixed-point decimals. Stage 10 (v0.1.0 readiness) is prepared on its
branch (2026-12-08) at `Version: 0.1.0`; it waits for zuarrow to reach
CRAN (in CRAN's incoming queue since 2026-12), when `Remotes:` goes and
the stage merges on a green full run. Stage 11 (Review) follows. The
`v0.1.0` issue is marked blocked by zuarrow's `v0.1.0`. The design's
milestones number versions differently (its first CRAN release is "v0.3");
the roadmap maps them onto 0.1.0.

## Versions and dependents

The current version's parent issue is
[#1](https://github.com/pedrobtz/zuint/issues/1) for `v0.1.0`. Sibling
packages that depend on this one before CRAN does: zuspark (Suggests,
through `Remotes:`). zugodb's engine and R package (libzugodb#55,
zugodb#72) are to use the fixed-point C table (#88) once zuint is on
CRAN.

zuint itself depends on two siblings, both of which must be on CRAN before
zuint is submitted:

- **zufast**, for the 128-bit primitives in its `wide.h` header:
  `LinkingTo: zufast (>= 0.1.1)`, on CRAN since 2026-12. The workflows
  that build without R (`fixed.yaml`, `fuzz.yaml`, `mutation.yaml`) take
  its headers from the `0.1.1` tag; move them with the bound.
- **zuarrow**, in Suggests, for the Arrow bridge. It is the last entry in
  `Remotes:`; drop it, and the field, once zuarrow is on CRAN.

CRAN rejects a `Remotes:` field, so removing it is part of entering
`Pre-flight`.

## Commands

The fallback for compilers without `__int128` is built by setting
`ZUINT_CPPFLAGS=-DZUF_NO_INT128` in the environment, which
[`src/Makevars`](src/Makevars) passes to the compiler. Clean the old objects
first, and set `ZUINT_EXPECT_INT128=false` so `test-storage.R` confirms the
fallback really was built:

```sh
Rscript -e 'devtools::clean_dll()'
ZUINT_CPPFLAGS=-DZUF_NO_INT128 ZUINT_EXPECT_INT128=false \
  Rscript -e 'devtools::test()'
Rscript -e 'devtools::clean_dll()'               # back to the native build
```

CI runs this as the `no-int128` job of `R-CMD-check.yaml`, on every pull
request. It is occasional locally; the default loop is the shared
`devtools` commands.

`tools/verify-vendor` checks the vendored Arrow header against upstream (see
Vendored native code); run it after touching `src/vendor/`.

`make -C tools/fuzz driver && tools/fuzz/driver tools/fuzz/corpus/*` runs
the fuzz harness locally without libFuzzer, under ASan and UBSan: the
corpus, then 200,000 generated inputs (`ZU_FUZZ_RUNS` changes the count).
Run it after touching `src/zu_parse.c`, `src/zu_metadata.c` or
`src/zu_fixed.c`.

The fixed-point core's C tests run without R (`fixed.yaml` in CI):

```sh
make -C tools/fixed
tools/fixed/fetch-dectest /tmp/dectest
tools/fixed/fixed dectest /tmp/dectest/*.decTest
python3 tools/fixed/diff.py 200000 1 | tools/fixed/fixed diff
tools/fixed/fixed threads 8
make -C tools/fixed clean
```

`make -C tools/fixed SAN=thread` builds it under ThreadSanitizer, and
`CPPFLAGS=-DZUF_NO_INT128` with zufast's fallback.

## Architecture

Grows with the stages; `.agents/design.md` §10 has the planned C layout.

- [`src/zu_wide.h`](src/zu_wide.h) is the type layer: the type codes, the
  NA sentinels, raw word access to the REALSXP and CPLXSXP payloads, and
  `zu_val`, a sign plus a 128-bit magnitude that slow paths use to move a
  value between types with one range check (`zu_val_fits()`).
- [`src/zu_cast.c`](src/zu_cast.c) holds construction and conversion. Entry
  points that can lose a value return `list(result, n_lost)` and R raises
  the warning, so condition classes live only in R. Text goes through the
  one parser in [`src/zu_parse.c`](src/zu_parse.c), and out through
  [`src/zu_format.c`](src/zu_format.c).
- [`src/zu_bits.c`](src/zu_bits.c) and [`R/bits.R`](R/bits.R) are the bit
  operations; [`R/text.R`](R/text.R) is `format_hex()` and `format_bin()`.
- [`src/zu_arrow.c`](src/zu_arrow.c) holds the Arrow C Data Interface
  kernels, [`src/zu_metadata.c`](src/zu_metadata.c) the reader of Arrow's
  binary schema metadata, and [`R/arrow.R`](R/arrow.R) the `to` and `from`
  handlers that [`R/zzz.R`](R/zzz.R) registers with zuarrow when zuarrow
  loads (design
  §9.4). zuint has no Arrow functions of its own since Stage 9; the R
  surface is zuarrow's.
- [`src/zu_sort.c`](src/zu_sort.c) is a stable LSD radix sort on unsigned
  keys (sign bit flipped for the signed types), behind `sort()` and
  `xtfrm()`; [`src/zu_hash.c`](src/zu_hash.c) an open-addressing hash on the
  raw words, behind `unique()`, `duplicated()` and `zu_match()`;
  [`src/zu_reduce.c`](src/zu_reduce.c) the exact sums, products, cumulative
  functions and the mean. [`R/reduce.R`](R/reduce.R) holds their methods
  and `seq_zu()`.
- [`R/vctrs.R`](R/vctrs.R) holds the vctrs and pillar methods, registered
  lazily like the others, and `zu_ifelse()` / `zu_vapply()`.
  [`inst/bench/bench.R`](inst/bench/bench.R) benchmarks int64 against bit64;
  its results are in the README.
- [`src/zu_fixed.c`](src/zu_fixed.c) is the fixed-point `DECIMAL(p, s)`
  core (design §2.2), R-free; [`src/zu_api.c`](src/zu_api.c) builds
  `zuint_api_v1`, the C table of
  [`inst/include/zuint.h`](inst/include/zuint.h), which `init.c`
  registers as the callable `zuint_get_api` and
  [`inst/include/zuint-r.h`](inst/include/zuint-r.h) resolves.
  [`src/zu_fixed_r.c`](src/zu_fixed_r.c) holds its R entry points, and
  [`tools/fixed/`](tools/fixed) its C tests.
- [`R/decimal.R`](R/decimal.R) is the `decimal128` class over the
  fixed-point core: its own methods table, `dec_methods`, registered for
  `zu_decimal128`, the structural methods through an int128 view of the
  payload, and DuckDB's result and common types. `zu_ops()`, `zu_c()`,
  `zu_cast()` and `zu_summary_group()` hand a decimal operand to it.
- [`R/bit64.R`](R/bit64.R) holds the bit64 methods and `as_integer64()`.
- [`R/types.R`](R/types.R) has the constructors, the `NA_*_` constants and
  `zu_storage()`; [`R/cast.R`](R/cast.R) is the one conversion path every
  method uses; [`R/conditions.R`](R/conditions.R) lists the condition
  classes.
- [`R/vector.R`](R/vector.R) holds the base vector methods, written once and
  registered for all four classes from the `zu_methods` table through
  `@evalNamespace`. To add a method, add it to that table.
- [`R/promote.R`](R/promote.R) is the promotion order (`zu_common2()`), and
  [`R/ops.R`](R/ops.R) the `Ops` and `Math` group methods and the
  `checked_*` / `wrapping_*` functions. R picks the common type and
  converts zuint and double operands to it; integer operands go to C as
  they are.
- [`src/zu_ops.h`](src/zu_ops.h) is the policy layer over zufast's checked
  and wrapping primitives: each operation reports OK, NA or overflow, and
  the caller applies the policy. [`src/zu_arith.c`](src/zu_arith.c) holds
  the vectorised loops, `^` by squaring, and exact comparison of any two
  operand kinds, doubles included.

## Invariants that are easy to break

- **`int64` keeps the bit64 layout**: a REALSXP whose bits are `int64_t`,
  class `c("zu_int64", "integer64")`. data.table, arrow, duckdb and others
  read `REAL(x)` as `int64_t*`; any other layout breaks them silently.
- **Never register methods on bare `integer64`**, only on `zu_*` classes.
  Otherwise zuint changes bit64's behaviour for everyone who loads it.
- **Every method bit64 defines for `integer64`, zuint defines for
  `zu_int64`.** A missing one falls through to bit64's method when bit64 is
  loaded and to base R on the raw bits when it is not, so the answer would
  depend on what else is attached.
- **`chooseOpsMethod()` must return TRUE for every `zu_*` class.** Without
  it, `zu_int64 + integer64` warns "incompatible methods" and R does double
  arithmetic on the bits. This is why `R (>= 4.3.0)`. bit64 4.8 defines
  `chooseOpsMethod.integer64()` returning TRUE as well, and R asks the left
  operand first, so `integer64 + zu_int64` runs bit64's (exact) method and
  returns an `integer64`. Changing that would need a method on bare
  `integer64`, which the rule above forbids. For the wider types bit64 asks
  `is.numeric()` (TRUE for every zuint type) and then `as.integer64()`,
  whose zuint methods (`R/bit64.R`, registered when bit64 loads) convert
  exactly or give NA with a `zuint_cast_warning`; without them bit64
  converted an int128 operand through double. For a `decimal128` that
  method is a `zuint_incompatible_error`: bit64 would make every fraction
  NA (#115).
- **`test-bit64-parity.R` diffs bit64's method list against ours.** A base
  generic bit64 gives an `integer64` method needs a `zu_int64` method, or an
  entry in that test's allowlist (group generics, functions bit64 masks).
- **128-bit values cross the Arrow bridge as the `arrow.opaque`
  hugeint/uhugeint extension**, not as `decimal128(38, 0)`: DuckDB reads the
  decimal back as DECIMAL, and the decimal form reads UHUGEINT ≥ 2¹²⁷ as
  negative (design §9.1).
- **128-bit arithmetic comes from `zufast/wide.h`**, not from code written
  here. `zu_ops.h` holds only the NA and overflow-policy layer, so zuint and
  zutempo share one implementation. The portable fallback
  (`ZUF_NO_INT128`) must keep building.
- **Signed overflow must never reach C undefined behaviour.** Check before
  the operation, using the checked or wrapping primitives.
- **Mixed-type operations are lossless or an error**, following the
  promotion lattice in design §5. Never coerce through double.
- **Base R pads with its own NA, which is a valid value here.** `x[i]` past
  the end, `x[i] <- v` past the end and `length<-` fill with `NA_real_` or
  `NA_complex_`, whose bits are an ordinary int64 or int128. The methods in
  `R/vector.R` find the padded positions and write the type's sentinel;
  any new method that can grow a vector must do the same.
- **Bits move between doubles and integers by `memcpy` only.** A cast
  through `double` would canonicalise the NaN payloads that negative int64
  values and the unsigned NAs occupy.
- **The `NA_*_` constants are built in pure R at install time**, from bit
  patterns (`-0` is INT64_MIN), because the shared object is not loaded
  when the package's R code is evaluated.
- **Integer operands reach the C arithmetic unconverted.** A negative
  integer meeting an unsigned type is part of the operation (an overflow,
  or under wrapping its value modulo 2^width). Converted to a payload
  first, -1 would wrap onto the unsigned NA pattern and read as NA.
- **A wrapped result on the NA pattern is NA, but an exact result on it is
  an overflow.** `zu_ops.h` reports both as overflow; only the wrapping
  policy stores the bits, which then read as NA (design §6).
- **Never write and read one variable in the arguments of a single call.**
  `f(g(&r), r)` reads `r` before or after `g()` writes it, as the compiler
  pleases: gcc at `-O0` read it first and stored garbage, which only the
  coverage build (gcc, `-O0`, Linux) showed. Compute into a local first.
- **Hex and binary text is sign and magnitude, never two's complement.**
  `format_hex(int64(-1))` is `"-0x1"`, so every string the package writes
  reads back as the same value; `"0xffffffffffffffff"` is a uint64.
- **Shifts by the full width are undefined.** `x >> 64` on a `uint64_t`
  is UB, and UBSan caught one in Stage 1; shift 128-bit values with
  zufast's `zuf_int_u128_shr()`/`shl()`, which take 0..127.
- **An exported Arrow struct must never call into R.** A consumer may call
  `release` from any thread, so `zu_to_arrow_c()` allocates the structs and
  buffers with `malloc`, and the release callbacks only `free`. It returns
  an array handle in nanoarrow's `r.h` layout (class `nanoarrow_array`, the
  schema's external pointer in its tag), which is what zuarrow requires of
  a `from` handler.
- **A lost value is zuarrow's policy, in zuarrow's classes.** A sentinel
  value, and a value a `to =` prototype's type cannot hold (#167), make the
  `to` handler raise `zuarrow_lossy_error` under `"error"` and
  `"character"` and `zuarrow_lossy_warning` under `"warn"` (design §9.1,
  §9.4, review X4), through `zu_arrow_lost()`, never a zuint class: the
  handler's casts go through `zu_arrow_cast()`, which counts the losses
  itself, so no `zuint_cast_warning` reaches the caller.
- **A named zuint prototype gives its type or a condition** (#167). Every
  exit of `zu_arrow_to()` with a target casts to it, including a format
  zuint does not read, which goes through `zuarrow::arrow_to_r()` first.
- **zuint registers five keys so that dispatch by prototype knows the
  type** (#167). zuarrow 0.1.0 picks a prototype's handler by its class,
  the first registration listing it winning, and passes the handler no
  prototype. So every class is in exactly one registration: `arrow.opaque`
  reads DuckDB's extension and claims no class, and `zuint.int128` and
  `zuint.uint128`, keys no column uses, carry the 128-bit classes and
  write the extension. Adding a class back to `arrow.opaque` would make it
  win `to = uint128()` and return int128.
- **Import borrows; it never releases the caller's structs.** The struct
  owner (nanoarrow, an engine) releases them. Our own exported structs are
  released by their external pointer's finalizer unless a consumer moved
  them out, which sets `release` to NULL; `test-arrow.R` counts the calls.
- **A decimal128 imports as its bits, with no 38-digit range check,** and
  only when the caller names a zuint prototype: zuint registers no `d:*`
  key (review X5). DuckDB's default export writes HUGEINT values beyond 38
  digits that way. `to = int128()` keeps the bits; any other prototype casts
  that int128 by value (#167), so `to = uint128()` loses a negative one, as
  it does DuckDB's default export of a UHUGEINT ≥ 2¹²⁷.
- **Under a 128-bit prototype an `l` or `L` column imports wide.**
  `zu_from_arrow_c(..., wide = TRUE)` reads int64 as int128 and uint64 as
  uint128, so INT64_MIN and UINT64_MAX, the 64-bit NA patterns, are values
  there and not sentinel losses (#167).
- **DuckDB's hugeint/uhugeint extension is recognised by parsing its JSON,**
  as DuckDB reads it through arrow (#154, #169): the metadata must be one
  valid JSON object whose own top-level `vendor_name` is `"DuckDB"` and
  `type_name` is `"hugeint"` or `"uhugeint"`. That is stricter than
  arrow's simdjson, which reads some invalid documents (a bad escape or
  number elsewhere, a trailing comma); zuint reads none of them, so such a
  column is zuarrow's to convert (design §9.1).
- **A schema past `ZU_METADATA_MAX_ENTRIES` is a `zuint_arrow_error`, not a
  fallback** (#166, #169). `zu_metadata_get_bounded()` sets `too_many`
  instead of returning "no such key", because reading the storage format
  in its place would change the column's type.
- **The Arrow import refuses what it cannot read as values.** A
  dictionary-encoded array has its indices' format (`l` for int64 indices)
  and a schema with children is nested; both are `zuint_arrow_error`. The
  binary metadata has no total length, so its parser rejects negative counts
  and lengths and caps the entries; `zu_metadata_get_c()` tests it bounded.
  An array's offset and length are the producer's: `zu_array_arg()`
  refuses any whose last index or byte position would overflow `int64_t`.
- **arrow aborts R on the `arrow.opaque` type as an R object.**
  `arrow::as_arrow_array()`, `infer_type()` and `as_data_type()` crash on
  it in arrow 24.0.0 and 25.0.1, with or without zuint: an unchecked cast in
  `ExtensionType__r6_class()`, reported as
  [apache/arrow#53951](https://github.com/apache/arrow/issues/53951). So
  `tools/oracle/live.R` moves tables between zuarrow and arrow as IPC
  streams, which never make that R object.
- **Register an Arrow Table with DuckDB, not a record batch reader.** A
  registered reader is consumed by the first query and is empty after.
- **Open DuckDB with `shared_home = FALSE` when recording** (#74), or it
  writes under `~/.duckdb`.
- **The tests load no engine.** DuckDB's, arrow's and nanoarrow's answers
  are replayed from `tests/testthat/fixtures/engines.rds`
  (`helper-engines.R`, `tools/oracle/README.md`); only `tools/oracle/live.R`
  calls them, and only when recording. A test that asks an engine
  something new, or a change to what zuint writes (its fingerprint is in
  the key), fails with "no recorded engine answer" until
  `tools/oracle/record` is run and the fixture committed. Recording draws no
  random numbers, so two recordings are identical.
- **An engine call's inputs must be the same bits on every platform,** or
  CI finds no recorded answer. The key holds numbers as their bytes, since
  `sprintf("%a")` writes a subnormal differently on glibc and macOS, and an
  int64 payload is one. Write a test's doubles in hex where a decimal
  literal could round differently: R on macOS arm64 has no long double,
  and its parser read `1e30` as a neighbouring double.
- **`xtfrm()` must return exact integer ranks.** Base `order()`, `rank()`
  and `sort()` on several keys go through it; a double proxy would tie
  values beyond 2^53. `match()`, `%in%` and `table()` go through `mtfrm()`,
  which returns the exact decimal text, because `match()` is not generic and
  no other atomic vector maps these values one to one. `zu_match()` and
  `%zin%` are the fast, hash-based equivalents.
- **A 128-bit sum counts its wrap-arounds.** `sum()` of an int128 that
  passes beyond the range and comes back is exact, so the accumulator wraps
  modulo 2^128 and counts each wrap; only a non-zero count, or the NA
  pattern, at the end is an overflow.
- **bit64 masks `order`, `match`, `%in%`, `table`, `rank`, `setdiff`,
  `union`, `intersect`, `is.element` and `setequal` as functions,** not
  methods. For int64 they agree with base R except `rank()`, which keeps
  NA as NA under bit64 and ranks it last under base R. The parity tests
  cover the generics; these are bit64's to define. The five set functions
  call `methods::as(x, "integer64")`, which works only because zuint
  declares `setOldClass(c("zu_int64", "integer64"))` (#161); the `sets`
  topic of `bit64_parity_code` compares them.
- **`%*%` is a bit64 method, not a mask.** bit64 defines `%*%.integer64`
  (R's `matrixOps` group), so every zuint class has a `%*%`,
  `crossprod()` and `tcrossprod()` method, the matrix refusal; it is off
  the parity allowlist (#160). `matrix()`, `array()`, `outer()` and
  `diag()` do not dispatch and cannot be refused.
- **bit64's `is.double()` generic must say FALSE for uint64.** bit64's `*`,
  `/`, `^`, `[<-` and `[[<-` use a `TRUE` operand's bits as a double, so
  `zu_register_bit64()` registers `is.double.zu_uint64` in bit64's
  namespace (#151). int64 inherits bit64's method; the 128-bit types and
  decimal128 are complex.
- **A plain `integer64` argument never reaches a base generic.** With bit64
  not loaded, `is.na()`, `as.logical()` and `==` on it read the bits (-1 is
  NaN, NA is -0.0, a value). Code that calls them on an argument that may
  be one converts it first with `zu_from_bit64()` (#150), and a count
  argument (`rep()`'s `times`, `head()`'s `n`, `length<-`, a width) goes
  through `zu_index()` like an index (#153). The `operands` topics of
  `bit64_parity_code` hold the probes.
- **Every new method keeps names as base R does.** The C results carry
  none, so each path restores them, double fallbacks included (#164).
- **The vctrs equality and ordering proxy is exact 32-bit pieces, never the
  payload.** vctrs treats every NaN bit pattern as one value, and many int64
  values are NaN patterns as doubles (-1 and -2 among them).
- **vctrs' proxy carries a flag next to the payload.** vctrs fills the slots
  it creates (`vec_init()`, padding, unmatched joins, an NA index) with
  `NA_real_` or `NA_complex_`, whose bits are a valid value here; the flag
  column, never NA for a real row, is how `vec_restore()` knows to write the
  type's NA instead. Every proxy must have the same columns, so vctrs
  operations drop names, as for vctrs' own records.
- **Hot paths pass classed objects straight to C.** `attributes(x) <- NULL`
  (`zu_bare()`) copies the vector; the C code ignores attributes. Strip only
  where an R-level `c()` would otherwise dispatch back to the method.
- **`src/zu_parse.c` and `src/zu_metadata.c` never call R.** The fuzz
  target and the mutation driver (`tools/fuzz/`) build them with R's
  headers but without libR; an `Rf_*` call there breaks both builds.
- **`src/zu_fixed.c` and `src/zu_api.c` never include R or call it.**
  Another package calls them through `zuint_api_v1` on any thread, and
  `tools/fixed/` builds them with no R headers at all; `zuint.h` includes
  only `<stddef.h>` and `<stdint.h>`.
- **`zuint_api_v1` only grows.** Members are appended, never reordered or
  removed; an append grows `struct_size` and keeps `ZUINT_ABI_VERSION`,
  any other change bumps it. `zu_api_c()` and `test-fixed.R` list every
  member, so a new one must be added there too.
- **The DECIMAL parser follows DuckDB 2.0.0's acceptance, not its
  values.** Which texts are read comes from the port of DuckDB's state
  machine (`dk_*`, credited in `inst/COPYRIGHTS`); the value comes from
  the digits, exactly. Its two deviations from DuckDB are in design §2.2,
  and `test-fixed.R` allows no other difference.
- **A decimal128's type is DuckDB's, probed, never derived.** Each rule
  in `R/decimal.R` (the 18-digit product, the scale cut in the common
  type) came from DuckDB 2.0.1's `typeof()`, and `test-decimal.R`
  compares `+`, `-` and `*` over 121 type pairs with it, and the rounding
  functions over ten types. Probe before changing one.
- **`c()` and `[<-` of decimals never round a number.** A value a cut
  scale, or x's type, cannot hold is `NA` with a `zuint_cast_warning`;
  only `decimal128(x, p, s)`, the explicit request, rounds (#109). Text is
  the exception design §2.2 decides: it is read as `decimal128()` reads
  it, rounding, so `c(d, "1.255")` at scale 2 is 1.26 (#197). Every new
  way into a decimal vector goes through `dec_cast_exact()`.
- **A decimal's `mtfrm()` is its value, not its text.** `match()`,
  `%in%` and `table()` compare it, so it drops trailing fractional zeros
  and equals the integer types' text for a whole value (#108).
- **Native routines are called through their registered symbols.**
  `init.c` calls `R_forceSymbols()`, so `.Call("name", ...)` with a string
  fails; use the symbol `useDynLib(.registration = TRUE)` defines.

Add each new one when a stage establishes it.

## Testing

- **`expect_identical()` and `expect_equal()` compare zuint values by
  their exact text.** `helper-compare.R` registers a waldo
  `compare_proxy` for the five classes, and for lists and data frames
  that hold one, because `identical()` and waldo read every NaN payload
  as one value: many negative int64 values and the unsigned NAs are NaN
  patterns (#194). `zu_storage()` results are bare doubles and still
  compare that way, so compare `as.character()` where it matters.
- **gmp is the oracle for values.** `helper-oracle.R` gives each type's
  range, edge values, out-of-range values and random fills, computed with
  gmp, and skips without it.
- **Run the int64 tests with and without bit64 attached.** Any difference
  means a method is missing on `zu_int64` (see Invariants). The
  bit64-attached run also covers mixed `zu_int64` ⊕ `integer64` dispatch.
  `helper-bit64.R` runs a string of R code in two fresh Rscript processes,
  one with bit64 attached and one where it never loaded, because S3 methods
  stay registered once a namespace has loaded; it skips on CRAN. The code it
  compares is the named list `bit64_parity_code`, evaluated once per run for
  every test.
- **The text parser is also tested against Go's and Rust's tables.**
  `test-parse-corpus.R` replays `fixtures/parse-corpus.csv`, built by
  `tools/corpus/build.py` from `strconv`'s `atoi_test.go` (go1.23.0, for
  int64 and uint64) and Rust's `library/core/tests/num` (1.80.0, for all
  four); `fixtures/parse-corpus.PROVENANCE` has the commits and hashes and
  `inst/COPYRIGHTS` the licences. Cases zuint's grammar has no syntax for
  (bases other than 2, 10, 16 and Go's 0) are skipped. Every other
  difference is a class in `deviations` with a reason and is listed case
  by case in `expected_deviations` (both in `helper-parse-corpus.R`, so
  the suite passes shuffled, #198), and zuint must give what the
  grammar written out with gmp gives for it. A new difference is a bug until
  it is a decision: add it to the list only with the reason.
- **The round-trip matrix is `test-roundtrip.R`** (design §12): DuckDB,
  Arrow and Parquet paths for BIGINT, UBIGINT, HUGEINT and UHUGEINT, through
  zuarrow, with the values of `matrix_values()` in `helper-arrow.R`, the
  engines' side replayed. It skips without zuarrow, installed from GitHub
  until it is on CRAN. Each Arrow test starts with `skip_without_zuarrow()`.
- **dplyr, tibble and data.table are not loaded by the tests either.** The
  suite checks the vctrs calls dplyr makes, and pillar prints a `tbl`
  without tibble (`helper-pillar.R`); dplyr and data.table themselves run
  in CI's oracle job, from `tools/oracle/test-interop.R`.
- **A test with a large input or a wide grid caps it under gctorture:**
  `test_size(full, small)` and `test_thin(x, every)` in
  `helper-gctorture.R` give the small form only when `gctorture2()` is on,
  and `skip_if_gctorture()` skips a timing test. gctorture costs
  allocations times the live heap, so a vector of a million strings or a
  loop over every type pair is what dominates the job. Cap the size or skip
  whole iterations, never change an engine query (the fixture is keyed by
  it), and every other leg still runs the full size.
- **The suite runs in about 10 seconds locally** (2026-10-16), most of it
  the bit64 processes.

## Continuous integration

The shared workflows this package calls:

- `R-CMD-check.yaml`: `r-cmd-check.yml` with `nosuggests` and `nold` on,
  and a second job, `no-int128`, that builds zufast's portable fallback (see
  Commands).
- `native-checks.yml`: `sanitizers.yml`, `valgrind.yml`, `lto.yml`,
  `gctorture.yml` (step 100 since 2026-12-03, r-actions v1.49.0, under a
  330-minute timeout set for step 20: there the full suite passed 180 on
  2026-11-26, and took 5h28m, 90 seconds under the limit, on 2026-11-28
  with 7,700 expectations; the large inputs and wide grids now take their
  small form there, see Testing, and the log's per-file times show where
  the rest goes), `rchk.yml`, `analyzers.yml`,
  `cran-special.yml` and `vendor.yml`. A second `sanitizers.yml` call,
  `sanitizers-no-int128`, runs UBSan and ASan over zufast's portable
  fallback (`ZUINT_CPPFLAGS`, as `R-CMD-check.yaml`'s `no-int128`), in the
  full profile only.
- `coverage.yaml`: `coverage.yml`, pinned to a commit, with its badge on
  `gh-pages` because `main` takes no direct pushes.
- `pkgdown.yaml`: `pkgdown.yml`, which keeps `CLAUDE.md` off the site.
- `cran-release.yaml`: `cran-release.yml`, pinned to a commit.
- `assurance.yaml`: `assurance.yml`, which checks
  [`.agents/assurance.md`](.agents/assurance.md).
- `fuzz.yaml`: `fuzz.yml` over `tools/fuzz/harness.c`, which compares the
  text parser and the metadata reader with references written from their
  specs. 120 seconds on a pull request, half an hour on a dispatch.
- `oracle.yaml`, the package's own, full profile only: records the
  engines' answers afresh (`tools/oracle/record`), fails if any differs
  from the committed fixture, and runs `tools/oracle/test-interop.R`.
- `fixed.yaml`, the package's own: `tools/fixed/fixed` (Commands) under
  ASan and UBSan, with zufast's fallback, and under ThreadSanitizer,
  gated by `changes.yml`; 200,000 differential cases on the quick
  profile, 5,000,000 on the full.
- `mutation.yaml` and `alloc-failure.yaml`, on dispatch only:
  `mutation.yml` runs `tools/fuzz/driver` against each mutant of the two
  readers, and `alloc-failure.yml` fails each allocation of
  `tools/alloc-exercise.R` in turn.
- `format.yaml`, the package's own: `air format . --check`, gated by
  `changes.yml`. Run `air format .` before pushing R code; `air.toml`
  sets the width, and `.git-blame-ignore-revs` lists formatting-only
  commits.

`R-CMD-check.yaml`, `coverage.yaml` and `native-checks.yml` check main
weekly, on Sundays at 07:09, 07:14 and 07:19 UTC. The schedule was removed
on 2026-11-15, while the repository was private, and restored on
2026-12-22.

One deliberate deviation from the shared CI rules:

- **The quick profile runs UBSan on R-release and no container.** R-devel
  has no binaries, so its dependencies build from source. The full profile
  keeps CRAN's R-devel flavours.

## Vendored native code

[`src/vendor/arrow/abi.h`](src/vendor/arrow/abi.h) is the Arrow C Data
Interface header from Apache Arrow 26.0.0 (Apache-2.0), byte for byte, with
its `LICENSE.txt` and `NOTICE.txt`. It declares structs only; only
`src/zu_arrow.c` includes it. [`src/vendor/PROVENANCE`](src/vendor/PROVENANCE)
records the tag, commit, URLs, checksums and update procedure, and
`tools/verify-vendor` re-downloads and compares them (`--canary` proves the
check can fail). CI runs it through `vendor.yml`, which also fails a pull
request that changes the vendor tree without changing `PROVENANCE`. There
are no local patches.
