# zuint: roadmap

Status: draft 2026-10-15. Implements [design.md](design.md).
Target: v0.1.0, the first CRAN release.
Tracking: [v0.1.0 (#1)](https://github.com/pedrobtz/zuint/issues/1), with one
sub-issue per stage;
[CRAN-submission (#12)](https://github.com/pedrobtz/zuint/issues/12).

Re-planned 2026-10-23 after the joint design review of `zubin`, `zuint` and
`zuarrow` (`zubin-zuint-zuarrow-2026-10-22.md` in `pedrobtz/packages`,
decisions X1 to X8). Stages 0 to 8 were done by then. The Arrow bridge
Stages 4 and 5 built is handed to `zuarrow` in a new Stage 9: the R
surface and the engine helpers leave, the C conversion stays as
`zuarrow` registrations, and `zuint` becomes types and arithmetic.
Readiness is renumbered to Stage 10 and a Review stage is appended. The
first release still does not link to `zubin`; that edge arrives with the
zero-copy work under [After 0.1.0](#after-010).

Re-planned 2026-11-25: fixed-point decimals (#88, design §2.2) move into
0.1.0 as Stages 9.1 and 9.2, ahead of readiness. #88 had placed them after
the first release; the maintainer moved them because Stage 10 waits on
zufast 0.1.1's release anyway (not before 2026-12-02), and shipping the C
table in the first release fixes its layout from the start.

The design numbers its milestones v0.1 (core semantics), v0.2 (interop) and
v0.3 (vector toolkit, first CRAN release). This roadmap takes all three to
0.1.0: Stages 1 to 3 are the design's v0.1, Stages 4 and 5 its v0.2, and
Stages 6 and 7 its v0.3. The design's v0.4 (ALTREP views) and "later" items
wait under [After 0.1.0](#after-010).

Starting point: a `create-pkg.sh` scaffold. `DESCRIPTION` has placeholder
fields and `LinkingTo: zufast (>= 0.1.0.9000)` with `Remotes:
pedrobtz/zufast`; `src/zuint.c` is an empty stub; `R/zuint-package.R` holds
`@useDynLib`; the `R-CMD-check`, `coverage` and `pkgdown` workflows exist;
`CLAUDE.md` is written. No functionality yet.

## Stages

| Stage | Title | CI | Issue | Pull request | Done |
| --- | --- | --- | --- | --- | --- |
| 0 | [Package identity](#stage-0--package-identity) | quick | [#2](https://github.com/pedrobtz/zuint/issues/2) | [#15](https://github.com/pedrobtz/zuint/pull/15) | 2026-10-16 |
| 1 | [Storage and construction](#stage-1--storage-and-construction) | full — first compiled code | [#3](https://github.com/pedrobtz/zuint/issues/3) | [#16](https://github.com/pedrobtz/zuint/pull/16) | 2026-10-16 |
| 2 | [Arithmetic and the promotion order](#stage-2--arithmetic-and-the-promotion-order) | quick | [#4](https://github.com/pedrobtz/zuint/issues/4) | [#17](https://github.com/pedrobtz/zuint/pull/17) | 2026-10-16 |
| 3 | [Parsing, formatting and bit operations](#stage-3--parsing-formatting-and-bit-operations) | quick | [#5](https://github.com/pedrobtz/zuint/issues/5) | [#18](https://github.com/pedrobtz/zuint/pull/18) | 2026-10-16 |
| 4 | [Arrow C Data Interface bridge](#stage-4--arrow-c-data-interface-bridge) | full — vendored header, external pointers and release callbacks | [#6](https://github.com/pedrobtz/zuint/issues/6) | [#19](https://github.com/pedrobtz/zuint/pull/19) | 2026-10-16 |
| 5 | [Engine bridges and the round-trip matrix](#stage-5--engine-bridges-and-the-round-trip-matrix) | quick | [#7](https://github.com/pedrobtz/zuint/issues/7) | [#20](https://github.com/pedrobtz/zuint/pull/20) | 2026-10-16 |
| 6 | [Sorting, hashing and reductions](#stage-6--sorting-hashing-and-reductions) | quick | [#8](https://github.com/pedrobtz/zuint/issues/8) | [#21](https://github.com/pedrobtz/zuint/pull/21) | 2026-10-16 |
| 7 | [vctrs, pillar and benchmarks](#stage-7--vctrs-pillar-and-benchmarks) | quick | [#9](https://github.com/pedrobtz/zuint/issues/9) | [#22](https://github.com/pedrobtz/zuint/pull/22) | 2026-10-16 |
| 8 | [Full CI](#stage-8--full-ci) | full | [#10](https://github.com/pedrobtz/zuint/issues/10) | [#23](https://github.com/pedrobtz/zuint/pull/23) | 2026-10-16 |
| 9 | [Arrow bridge handover](#stage-9--arrow-bridge-handover) | full — compiled code removed and a new Suggests guard | [#52](https://github.com/pedrobtz/zuint/issues/52) | [#89](https://github.com/pedrobtz/zuint/pull/89) | 2026-11-25 |
| 9.1 | [Fixed-point core and the C table](#stage-91--fixed-point-core-and-the-c-table) | full — new compiled code, a public C ABI and a thread contract | [#103](https://github.com/pedrobtz/zuint/issues/103) | [#106](https://github.com/pedrobtz/zuint/pull/106) | 2026-11-25 |
| 9.2 | [The decimal128 vector class](#stage-92--the-decimal128-vector-class) | quick | [#104](https://github.com/pedrobtz/zuint/issues/104) | [#107](https://github.com/pedrobtz/zuint/pull/107) | 2026-11-26 |
| 10 | [v0.1.0 readiness](#stage-10--v010-readiness) | full | [#11](https://github.com/pedrobtz/zuint/issues/11) | [#186](https://github.com/pedrobtz/zuint/pull/186) | |
| 11 | [Review](#stage-11--review) | full | [#53](https://github.com/pedrobtz/zuint/issues/53) | | |

## Stage 0 — Package identity

**Issue.** [#2](https://github.com/pedrobtz/zuint/issues/2), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`. See the CI policy in `CLAUDE.md`.

**Goal.** The package has a real identity and the complete CI the later
stages rely on, and a pull request finishes its checks in under five minutes.

**Work.**
- `DESCRIPTION`: Title, Description, `Authors@R` (`cre`, `aut`, `cph`),
  `Depends: R (>= 4.3.0)` (design §4.1), `Version: 0.0.0.9000`, `URL` and
  `BugReports`, the `LinkingTo: zufast (>= 0.1.0.9000)` and `Remotes:` lines
  kept (design §2.1), `Suggests` limited to testthat and withr for now.
- `LICENSE` and `LICENSE.md` for MIT with the right copyright holder.
- Workflows from `pedrobtz/r-actions`, each pinned to a released tag:
  `gctorture.yml`, `valgrind.yml`, `cran-special.yml`, and `asan: true` on the
  `r-cmd-check.yml` call. `coverage.yml` pinned to a commit with the tag in a
  comment. All profile-switched like `R-CMD-check.yaml` already is.
- `tests/testthat/test-zuint.R` replaced by a smoke test that loads the
  namespace, so every workflow has something to run.
- Tune `quick-step` or `quick-containers` if the quick profile is over five
  minutes, and record what was tuned here.

**Exit criteria.**
- `R CMD check` passes on the quick r-actions profile with 0 errors, 0
  warnings, 0 notes.
- Every workflow in `.github/workflows/` runs on the pull request and is
  green; the slowest finishes in under five minutes.
- `DESCRIPTION` has no placeholder text and `usethis::use_build_ignore()`
  needs nothing further.

**Design.** §2.1, §4.1 of design.md.

**Deviations (2026-10-16).**
- `r-cmd-check.yml` has no `asan` input; ASan is the `asan: true` job of
  `sanitizers.yml`. That workflow moves to Stage 1: it fails when the
  installed object has no `__ubsan` symbols, and Stage 0's `init.c` has no
  code UBSan instruments, so it would fail without checking anything.
- `native-checks.yml` takes the whole r-actions example for packages with
  C: `lto.yml`, `rchk.yml` and `analyzers.yml` join the three the work list
  names, and `R-CMD-check.yaml` turns on `nosuggests` and `nold`, which
  Stage 8 needs. All of these add nothing to the quick profile but `lto`,
  `rchk` and `analyzers`, which run in minutes.
- `coverage.yml` sends its badge to `gh-pages` (`badge-branch`), because
  the `main` ruleset rejected the badge commit on every push.
- `src/init.c` with empty routine registration lands here rather than in
  Stage 1: without it R CMD check gives a "no registration" note.

## Stage 1 — Storage and construction

**Issue.** [#3](https://github.com/pedrobtz/zuint/issues/3), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `full — first compiled code: allocation, PROTECT and the
NaN-payload storage need gctorture at the sensitive step, valgrind and ASan
before every later stage builds on them`.

**Goal.** All four types exist on plain storage with the bit64-compatible
`int64`, can be built from R values and printed exactly, and behave as
vectors in base R. No arithmetic yet.

**Work.**
- `src/zu_wide.h`: the type traits `ZU_INT64`, `ZU_UINT64`, `ZU_INT128`,
  `ZU_UINT128` over `zufast/wide.h`; NA sentinels; the REALSXP and CPLXSXP
  storage accessors. `src/init.c` with registration.
- `sanitizers.yml` with `asan: true` in `native-checks.yml`, moved here
  from Stage 0 (see its deviations).
- A CI leg that compiles with `ZUF_NO_INT128` defined, so the portable
  fallback never rots (mechanism chosen here and recorded in `CLAUDE.md`).
- R side: classes `c("zu_int64", "integer64")`, `zu_uint64`, `zu_int128`,
  `zu_uint128`; constructors `int64()`, `uint64()`, `int128()`, `uint128()`
  from logical, integer, double (integral and in range, else NA plus a
  warning), decimal character (through `zuf_parse_*`), `integer64` (class
  swap only) and each other (lossless or NA plus a warning); `NA_int64_` and
  friends.
- Base vector protocol: `length`, `[`, `[[`, `[<-`, `[[<-`, `c`, `rep`,
  `rev`, `is.na`, `is.na<-`, `anyNA`, `as.character`, `format`, `print`,
  `as.double` (warning beyond 2⁵³), `as.integer` (NA plus a warning outside
  ±(2³¹ − 1)), `as.list`, `as.data.frame`, `str`, `summary`.
- `chooseOpsMethod()` methods returning TRUE for every `zu_*` class (design
  §4.1).
- `zu_storage()` and `zu_from_storage()` (design §4.3).
- Test helpers: `helper-oracle.R` (gmp, skipped when absent) and
  `helper-bit64.R` that runs the int64 tests with bit64 attached and
  detached (design §12, "bit64 parity").
- A `nm -u` guard in CI that fails on `printf`, `abort`, `exit` and system
  RNG symbols in the built objects (`CLAUDE.md`, Vendored native code).

**Exit criteria.**
- Every constructor round-trips through `as.character()` exactly for 0, ±1,
  2⁵³ ± 1, MIN + 1, MAX − 1 and MAX of each type, against the gmp oracle.
- `inherits(int64(1), "integer64")` is TRUE and `bit64::as.integer64()` of
  it is bit-identical; the bit64-attached and bit64-detached runs agree.
- The suite is green under `devtools::test(shuffle = TRUE)` and under the
  full r-actions profile, including gctorture at the sensitive step,
  valgrind, ASan and the `ZUF_NO_INT128` leg.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §4, §4.1, §4.3, §8 (decimal only), §10 of design.md.

**Deviations (2026-10-16).**
- `summary()` reports Min., Max. and the NA count; quartiles need sorting
  and come with Stage 6.
- `length<-` and `as.logical()` join the vector protocol: bit64 defines
  both for `integer64`, so without them `zu_int64` would fall through to
  bit64 when it is loaded.
- `as.double()` warns when a value rounds, not whenever it exceeds 2⁵³:
  2⁶⁰ converts exactly and silently.
- `c()` converts every argument to the type of the first. Stage 2 moves it
  to the common type of the promotion order.
- The `nm -u` guard is a test (`test-symbols.R`) rather than a workflow
  step, so every CI leg but Windows runs it on the object it built.
- The edge values are each type's true minimum (one above the NA
  sentinel) and the one above that, as well as MAX − 1 and MAX.

## Stage 2 — Arithmetic and the promotion order

**Issue.** [#4](https://github.com/pedrobtz/zuint/issues/4), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`.

**Goal.** Exact arithmetic and comparison across the four types, with the
promotion order and the overflow policies the design specifies, and no
signed overflow reaching C.

**Work.**
- `src/zu_ops.h`: the NA and overflow-policy layer over zufast's checked and
  wrapping primitives (design §10). `src/zu_arith.c`: vectorised `Ops` with
  recycling, for each policy.
- Operators `+ - * %/% %% ^ abs sign` and unary minus under the R-like
  default (NA plus one warning per call); `checked_add()`, `checked_sub()`,
  `checked_mul()`, `checked_pow()`, `checked_neg()` (error); `wrapping_*`
  (modular). Division by zero per design §6. `/` returns double.
- Comparison `== != < <= > >=` exact across the promotion order, including
  against doubles (never errors).
- The promotion order and `zu_common_type()`; the `zuint.double` option;
  `c()` across types follows the same table.
- The decisions of 2026-10-15 (design §15): `integer ⊕ uint64 → uint64`,
  `integer ⊕ uint128 → uint128` with a negative integer handled by the
  policy, and the NA sentinel staying NA under `wrapping_`.
- Policy tests: each operation × each policy × each type pair, against the
  gmp oracle, with edge values and the NaN-pattern ranges.

**Exit criteria.**
- The policy matrix passes against gmp; every mixed-type case in design §5
  gives the listed type or the listed error class.
- `zu_int64 + integer64` and `integer64 + zu_int64` give exact results with
  no "incompatible methods" warning, with bit64 attached.
- UBSan (in the quick profile's clang container) reports nothing.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §5, §6, §10 of design.md.

**Deviations (2026-10-16).**
- `integer64 + zu_int64`, with the bit64 object on the left, runs bit64's
  method: bit64 4.8.2 defines `chooseOpsMethod.integer64()` returning TRUE,
  and R asks the left operand first. The result is exact and there is no
  warning, as the exit criterion asks, but its class is `integer64`.
  Claiming it would need a method on bare `integer64`, which design §4.1
  rules out. `zu_int64 + integer64` is zuint's.
- `abs()` and `sign()` are exact; `floor()`, `ceiling()`, `trunc()`,
  `round()` and `signif()` return the value; `cumsum()`, `cumprod()`,
  `cummax()` and `cummin()` are an error of class
  `zuint_unsupported_error` until Stage 6; the rest of the `Math` group
  computes in double. `!`, `&` and `|` work on the logical values.
- `NA ^ 0` is `NA`, not 1 as in base R: NA in, NA out, under every
  operator.

## Stage 3 — Parsing, formatting and bit operations

**Issue.** [#5](https://github.com/pedrobtz/zuint/issues/5), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`.

**Goal.** Character input and output are complete and exact, and the bit
operations exist for every type.

**Work.**
- `src/zu_parse.c`: decimal with sign, `0x` hex and `0b` binary prefixes,
  `_` digit separators, surrounding whitespace, `NA` and `""` as NA, overflow
  detection; one implementation for all widths. Document that exponents are
  not accepted.
- `src/zu_format.c`: exact decimal (128-bit via `zuf_write_*`),
  `format_hex()`, `format_bin()`; `format()` arguments `width` and
  `big.mark`; `print()` for long vectors.
- Bit operations `bit_and()`, `bit_or()`, `bit_xor()`, `bit_not()`,
  `shift_left()`, `shift_right()`, `popcount()`, `clz()`, `ctz()`; shifts
  beyond the width give NA.
- Snapshot tests for printed output; parsing and formatting property tests
  against gmp.

**Exit criteria.**
- `x == int64(format(x))` for random fills of every type, including hex and
  binary round trips, against gmp.
- Every malformed input in the test corpus gives NA plus a warning, never a
  wrong value.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §6 (bit operations), §8 of design.md.

**Deviations (2026-10-16).**
- `format_hex()` and `format_bin()` write a negative value as a sign and
  a magnitude (`-0x1`), so the round trip the exit criterion asks for
  holds for the signed types; they take `pad = TRUE` for the full width.
- A bit operation whose result is the NA bit pattern gives NA with a
  `zuint_overflow_warning`, as arithmetic does; a shift by a negative
  amount or by the width or more is NA without a warning, as division by
  zero is.
- Bit operations reject doubles (`zuint_type_error`) rather than applying
  the double rule: a bit pattern has no sensible double form.

## Stage 4 — Arrow C Data Interface bridge

**Issue.** [#6](https://github.com/pedrobtz/zuint/issues/6), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `full — a vendored header (`abi.h`), external pointers that own
engine buffers, and Arrow release callbacks: sanitizers, valgrind and
gctorture at the sensitive step, before Stage 5 builds the engine bridges on
it`.

**Goal.** zuint reads and writes `ArrowArray` and `ArrowSchema` structs for
every type in design §0 without any R package in between.

**Work.**
- Vendor `abi.h` from a stable Arrow release under `src/vendor/arrow/` with
  `LICENSE`, `NOTICE`, `PROVENANCE` (tag, commit, checksum, update
  procedure), `inst/COPYRIGHTS`, the `DESCRIPTION` declaration and the
  vendor-verify script, as `CLAUDE.md` requires.
- `src/zu_arrow.c`: import of `l`, `L`, `d:38,0` (bits as-is) and the
  `arrow.opaque` hugeint/uhugeint extension; export of `l`, `L` and the
  extension by default, `decimal = TRUE` for `d:38,0` with a digit check;
  validity bitmap to and from NA sentinels; sentinel values imported as NA
  with a warning; copies every buffer (zero-copy waits for ALTREP).
- R surface: `zu_from_arrow(array, schema)`, `zu_to_arrow(x)` on external
  pointers, `zu_sentinel_check()`.
- nanoarrow methods registered lazily on `packageEvent("nanoarrow",
  "onLoad")`: `convert_array()` targets `int64()`, `uint64()`, `int128()`,
  `uint128()` and `as_nanoarrow_array()` for zuint vectors. nanoarrow joins
  `Suggests`.
- The CI `nm -u` guard extended to the vendored object.

**Exit criteria.**
- For every type, `zu_from_arrow(zu_to_arrow(x))` is identical to `x`, with
  nulls, for the design §12 value set.
- Importing DuckDB's default `decimal128(38,0)` HUGEINT export of
  HUGEINT max gives int128 max; importing the `arrow.opaque` export of
  UHUGEINT max gives uint128 max.
- The release callback runs exactly once per imported array under
  gctorture; valgrind and ASan are clean.
- `tools/verify-vendor` passes; `R CMD check` passes with 0 errors, 0
  warnings, 0 notes, including the `nosuggests` leg of the full profile.

**Design.** §9.1, §10 of design.md; `CLAUDE.md`, Vendored native code.

**Deviations (2026-10-16).**
- UHUGEINT max, 2¹²⁸ − 1, is uint128's NA bit pattern, so it imports as NA
  with a warning (design §9.1's one lossy edge). The test imports
  2¹²⁸ − 2, uint128's largest value, through DuckDB's `arrow.opaque`
  export, and checks the 2¹²⁸ − 1 case through `zu_sentinel_check()`
  with UBIGINT's equivalent.
- The DuckDB criteria are tested against live DuckDB, so arrow, DBI and
  duckdb join `Suggests` here rather than in Stage 5 (tests skip without
  them).
- Import borrows the caller's structs and copies; it never releases them.
  "The release callback runs exactly once" is tested on the arrays zuint
  exports, through two internal test hooks so that no other collection can
  change the count: never during import, exactly once when released, a
  second release does nothing, and a struct moved into nanoarrow is
  released once by its new owner. A collected array is checked to be
  released; a double release on collection is what ASan and valgrind catch.
- `tools/valgrind.supp` suppressed two "possibly lost" blocks from the
  arrow package's worker threads, which the engine tests loaded; removed
  on 2026-11-27, when the tests stopped loading arrow (tools/oracle/).
- The vendor gate is `vendor.yml` from r-actions calling
  `tools/verify-vendor`; abi.h is a header of structs, so there is no
  vendored object for the `nm -u` guard beyond `zu_arrow.o`, which
  `test-symbols.R` already covers in the shared object.

## Stage 5 — Engine bridges and the round-trip matrix

**Issue.** [#7](https://github.com/pedrobtz/zuint/issues/7), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`.

**Goal.** The headline feature is demonstrable: DuckDB, Arrow and Parquet
round trips preserve schema and values for every type, in CI and in the
README.

**Work.**
- bit64 bridge: `as_integer64()` and `int64()` on an `integer64` swap only
  the class.
- DuckDB: `zu_duckdb_query(con, sql)` sets `arrow_lossless_conversion` on
  the connection, fetches through DuckDB's Arrow export and returns a data
  frame with zuint columns; write-back through `duckdb_register_arrow()`.
- arrow: `as_arrow_array()` and `infer_type()` methods, registered lazily;
  Parquet read and write through arrow.
- The round-trip matrix test (design §12): each engine type × each path,
  schema identical and every value identical, for 0, ±1, 2⁵³ ± 1, MIN, MAX,
  MIN + 1, MAX − 1, nulls and random fills. Skipped when duckdb or arrow is
  absent; always run in CI. bit64, arrow and duckdb join `Suggests`.
- README: the before/after table from design §0 and a worked round trip
  (`pkg-readme` skill).

**Exit criteria.**
- The round-trip matrix passes for every row of the design §0 table that
  0.1.0 covers, on CI's current duckdb and arrow.
- A UBIGINT column of 2⁶⁴ − 2 reads as that value, and a UHUGEINT column of
  2¹²⁸ − 2 reads as that value, through `zu_duckdb_query()`.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §0, §9.2, §12 of design.md.

**Deviations (2026-10-16).**
- arrow 24.0.0 aborts R when it makes an R object for the `arrow.opaque`
  type (`as_arrow_array()`, `infer_type()`, `as_data_type()`), whatever
  built the type; 25.0.1 too. Reported 2026-10-16 as
  [apache/arrow#53951](https://github.com/apache/arrow/issues/53951). The arrow methods are registered for int64 and uint64;
  for int128 and uint128 they raise `zuint_unsupported_error`.
  `zu_arrow_table()` and `zu_from_arrow_table()` go through nanoarrow
  instead and carry all four types through arrow, Parquet included.
- Write-back is `zu_duckdb_register(con, name, data)`, which registers an
  Arrow Table: a registered record batch reader is empty after one query.
- An engine value equal to a type's NA pattern (for example BIGINT's
  minimum) reads as NA with a warning; the matrix values are each type's
  representable range, and that edge has its own test.
- The quick profile runs UBSan on R-release and no R CMD check container.
  R-devel has no binaries for arrow and duckdb (Suggests since Stage 4), so
  those legs spent about half an hour building them, against the policy's
  five minutes. The full profile keeps CRAN's R-devel flavours.

## Stage 6 — Sorting, hashing and reductions

**Issue.** [#8](https://github.com/pedrobtz/zuint/issues/8), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`.

**Goal.** The vector toolkit is complete: ordering, set operations and
summaries are exact and type-correct for every type.

**Work.**
- `src/zu_sort.c`: stable LSD radix sort on the unsigned-key transform, with
  constant-byte passes skipped; `sort`, `order`, `rank`, `xtfrm` (integer
  ranks).
- `src/zu_hash.c`: open-addressing hash on the exact bits; `unique`,
  `duplicated`, `match`, `%in%`, `table`.
- `src/zu_reduce.c`: `sum` (type stable, 128-bit accumulator, NA plus a
  warning on overflow; design §7), `cumsum`, `cumprod`, `mean` and `median`
  as doubles, `min`, `max`, `range` with `na.rm`, `diff`, `seq_zu()`.
- Property tests against gmp and against base R on values below 2⁵³.

**Exit criteria.**
- `order()` on a data frame with an int64 key and a second key is exact
  beyond 2⁵³; `sort()` is stable and NA placement follows `na.last`.
- `match()` and `unique()` agree with gmp-based references on random fills
  with collisions in the low and high words.
- `sum(int64(c(2^62, 2^62)))` is NA with a warning,
  `sum(int128(c(2^62, 2^62)))` is 2⁶³, and `mean(int64(1:2))` is `1.5`.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §7, §10 of design.md.

**Deviations (2026-10-16).**
- Base `match()`, `%in%` and `table()` compare the exact decimal text
  through an `mtfrm()` method: `match()` is not generic, and no other atomic
  vector maps these values one to one. The hash serves `unique()`,
  `duplicated()`, `anyDuplicated()`, and new exported `zu_match()` and
  `%zin%`, which are the fast, exact equivalents of `match()` and `%in%`.
- `prod()`, `any()` and `all()` come with the `Summary` group;
  `summary()` reports the median and the mean as well as Stage 1's minimum
  and maximum. Quartiles wait for `quantile()` (After 0.1.0).
- `Imports: stats`, for the `median()` generic. stats is part of R, so
  design §2.1's rule (nothing outside the zu-* family and R) still holds.
- With bit64 attached, `rank()` on an int64 is bit64's function, which
  keeps NA as NA; base R ranks it last. bit64 masks the function rather
  than providing a method, so this is outside the parity rule.

## Stage 7 — vctrs, pillar and benchmarks

**Issue.** [#9](https://github.com/pedrobtz/zuint/issues/9), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `quick`.

**Goal.** zuint vectors work in tibbles, dplyr and data.table, and the
performance claim against bit64 has evidence.

**Work.**
- vctrs: `vec_ptype2`, `vec_cast` from the design §5 table, `vec_proxy`
  returning the payload, registered lazily; pillar `pillar_shaft` and
  `type_sum`. vctrs and pillar join `Suggests`.
- data.table: tests that int64 works natively and that the other types are
  documented as needing `as.character()` or `as_integer64()` for keyed joins.
- `zu_ifelse()` and `zu_vapply()` helpers for the class-stripping traps.
- Benchmarks against bit64 for `+`, `sum`, `sort`, `match` and `unique` at
  10⁶ to 10⁸ elements, as a script under `inst/bench/` with results in
  the README.
- `vignettes/zuint.Rmd`: the type table, the promotion order, the policies
  and the engine round trip.

**Exit criteria.**
- `dplyr::arrange()`, `group_by() |> summarise(sum())`, `bind_rows()` and
  `tibble` printing work for every type, with tests that skip when the
  packages are absent.
- The benchmark script runs and the README reports int64 no slower than
  bit64 on each of the five operations.
- `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

**Design.** §4.1 (helpers), §9.2 (vctrs, data.table), §12 (benchmarks) of
design.md.

**Deviations (2026-10-16).**
- The benchmark criterion holds for `+`, `sum` and `sort` at every size
  and for `match` and `unique` at 10⁷, but not everywhere: `match` is 1.13×
  bit64's time at 10⁶, and `match` and `unique` are 1.9× and 2.7× at 10⁸,
  where the hash table (2n slots of 12 bytes) outgrows the caches. Tried and
  measured slower: packed key/position slots, a load factor of 0.8, a
  non-power-of-two table, and hashing the smaller argument of `match`. The
  README reports the numbers as they are; a partitioned or sort-based path
  for very large inputs is left for after 0.1.0.
- `match` in the benchmark is `zu_match()` (Stage 6): base `match()` is not
  generic and goes through exact text.
- vctrs' `vec_proxy()` is the payload, but its equality, comparison and
  ordering proxies are a data frame of exact 32-bit pieces, because vctrs
  treats all NaN bit patterns as equal.
- The data.table tests use `merge()`: `dt[J(...)]` needs a data.table-aware
  calling package.
- dplyr, tibble, pillar, vctrs, data.table, knitr and rmarkdown join
  `Suggests`, with `VignetteBuilder: knitr`.

## Stage 8 — Full CI

**Issue.** [#10](https://github.com/pedrobtz/zuint/issues/10), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `full`.

**Goal.** No new features. The full r-actions profile is green on the
default branch's code.

**Work.**
- Run the full profile with the `full-ci` label: gctorture at the sensitive
  step, valgrind, ASan on both containers, every platform leg, `nosuggests`,
  `nold`, cran-special (`rcnst`, `rlibro`, `vnu`), and the `ZUF_NO_INT128`
  leg.
- Fix everything it finds, including failures recorded as comments on this
  stage's issue by the merges of Stages 2 to 7.

**Exit criteria.**
- A full-profile run is green on the pull request and on its merge commit.

**Design.** §12 of design.md.

**Result (2026-10-16).** The full profile on the merge of Stage 7
(`757cc52`) is green on every leg: the R CMD check runners and containers,
`nosuggests`, `nold`, the `no-int128` build, UBSan and ASan, valgrind, LTO,
rchk, the analyzer, rcnst, rlibro, vnu and gctorture at step 20. The
`Full CI` issue had no failures recorded from Stages 2 to 7: the full-only
failures that did appear (UBSan's shift, the argument-order bug, the
release-count test, arrow's thread blocks under valgrind) were fixed in the
stage that found them. This pull request carries only this note, so
r-actions skips its jobs; the run on `757cc52` covers the same code.
gctorture took 73 of its 120 minutes; if the suite grows, raise its `step`
before its timeout, as zufast did.

## Stage 9 — Arrow bridge handover

**Issue.** [#52](https://github.com/pedrobtz/zuint/issues/52), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1). Blocked by
[zuarrow#28](https://github.com/pedrobtz/zuarrow/issues/28), which ships
`arrow_duckdb()` and the handler contract this stage registers against.

**CI.** `full — compiled code is removed and a Suggests guard (zuarrow) is
added: the symbol audit, the nosuggests leg, and valgrind on the handlers
that still own release callbacks`.

**Goal.** zuint is types and arithmetic. The R-level Arrow surface and the
engine helpers live in `zuarrow`; what stays here is the C conversion,
reached only as `zuarrow` registrations, and the storage API as the public
representation contract.

**Work.**
- Remove from the R surface, each with its `zuarrow` replacement named in
  `NEWS.md`: `zu_from_arrow()`, `zu_to_arrow()`, `zu_arrow_table()`,
  `zu_from_arrow_table()`, `zu_sentinel_check()`, `zu_duckdb_query()`,
  `zu_duckdb_register()`, the nanoarrow `convert_array()`,
  `as_nanoarrow_array()` and `infer_nanoarrow_schema()` methods and the
  arrow `as_arrow_array()` and `infer_type()` methods (`R/arrow.R`,
  `R/nanoarrow.R`, `R/engines.R`).
- Keep `src/vendor/arrow/abi.h` (struct definitions only; review X1 under
  X2(b)) and the import and export kernels of `src/zu_arrow.c`, reduced to
  what the handlers need.
- Register with `zuarrow` lazily on `packageEvent("zuarrow", "onLoad")`,
  the pattern `R/zzz.R` already uses: `to` handlers for `l` (int64), `L`
  (uint64) and the `arrow.opaque` hugeint and uhugeint extension (int128,
  uint128), each taking `zuarrow`'s `lossy` policy and applying review X4
  to the sentinel edge; `from` handlers by class exporting `l`, `L` and the
  extension. No registration for `d:38,0` (review X5): `to =
  zuint::int128()` is the opt-in, and whether the `decimal = TRUE` export
  form survives as an option is decided here.
- `zu_storage()` and `zu_from_storage()` documented as the public
  representation contract (review X3): the payload shapes (REALSXP for the
  64-bit types, CPLXSXP for the 128-bit ones), the sentinel bit patterns,
  and stability under the same rule as the R API; design §4.3 rewritten.
- design.md records the handover with the date: §0 (success criterion 2
  becomes "`zuarrow::arrow_duckdb()` and `arrow_to_r()` return zuint
  columns once zuint is loaded"; the nanoarrow half of §9.3 goes, the
  duckdb half survives through the storage API), §2.1 (the bridge is
  `zuarrow`'s; zuint registers), §9 (the registration contract), §13 (the
  v0.2 milestone recorded as superseded), §15 (name check resolved on
  2026-10-23; schema-fidelity classes resolved as `zuarrow`'s, review X7).
- `DESCRIPTION`: Title and Description without 'Arrow' and 'DuckDB';
  `Suggests` loses `arrow`, `DBI`, `duckdb` and `nanoarrow` unless a test
  still needs one. The README's before-and-after table and worked round
  trip are rewritten over `zuarrow::arrow_duckdb()` (`pkg-readme`).
- The round-trip matrix of Stage 5 runs through `zuarrow` instead,
  skipped when it is absent; CI installs it from GitHub until it is on
  CRAN.

**Exit criteria.**
- `NAMESPACE` exports none of the removed functions, and `test-symbols.R`
  passes with the reduced `zu_arrow.o`.
- With `zuarrow` installed, `arrow_registry()` lists zuint's entries, and
  the round-trip matrix passes through `arrow_duckdb()`, `arrow_to_r()` and
  `arrow_array()` for every row of design §0's table that 0.1.0 covers.
- Without `zuarrow` the package loads, every test that needs it skips, and
  the nosuggests leg is green.
- A `UBIGINT` value of 2⁶⁴ − 1 raises `zuarrow_lossy_error` under the
  default policy and reads as `NA` with a warning under `lossy = "warn"`.
- `?zu_storage` states the contract above.
- `R CMD check` passes on the full profile with 0 errors, 0 warnings,
  0 notes.

**Design.** §0, §2.1, §4.3, §9, §13, §15 of design.md; review decisions X1
to X5.

**Deviations (2026-11-25).**
- `zuarrow::arrow_duckdb()` does not exist: zuarrow dropped it on
  2026-11-04 (its design §6.12), because moving data out of an engine is
  transport. Wherever this stage says `arrow_duckdb()`, the route is
  `SET arrow_lossless_conversion = true`, then
  `zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, sql))`, and the exit
  criteria are checked through it. The write-back into DuckDB registers an
  arrow Table read from `zuarrow::arrow_write()`'s IPC stream.
- `nanoarrow` stays in `Suggests`: the tests' DuckDB route calls
  `DBI::dbGetQueryArrow()`, which needs it. `arrow`, `DBI` and `duckdb`
  stay for the round-trip matrix. No test calls nanoarrow directly.
- The `decimal = TRUE` export form is dropped, not kept as an option
  (design §9.1).
- A sentinel value under `lossy = "character"` is an error, as under
  `"error"` (design §9.1).

## Stage 9.1 — Fixed-point core and the C table

**Issue.** [#103](https://github.com/pedrobtz/zuint/issues/103), sub-issue
of [v0.1.0](https://github.com/pedrobtz/zuint/issues/1); part of
[#88](https://github.com/pedrobtz/zuint/issues/88).

**CI.** `full — new compiled code, a public C ABI other packages call
through, and a thread contract`.

**Goal.** DuckDB's fixed-point `DECIMAL(p, s)` arithmetic exists in C,
without R, behind a versioned table another package can resolve.

**Work.**
- `src/zu_fixed.c` and `zu_fixed.h`, R-free: the precision check, rescale
  up and down (half away from zero), parse and format, conversion to and
  from double, and checked add, subtract, multiply and compare (design
  §2.2). Each is checked against DuckDB 2.0.0, and each choice DuckDB's
  behaviour makes (exponents and whitespace in text, digits past the scale,
  the double conversions' rounding) is written into design §2.2.
- `inst/include/zuint.h` (the table, `zuint_i128`, the statuses, the
  thread contract and the append rule) and `inst/include/zuint-r.h` (the
  resolver), after zukomp's pair; `src/zu_api.c` builds the table and
  `init.c` registers `zuint_get_api`.
- A C test binary in `tools/fixed/`, built without R: the General Decimal
  Arithmetic cases that apply to fixed-point (`.decTest` files fetched from
  CPython at a pinned tag, checked by SHA-256, never committed), a random
  differential run against Python's `decimal` at 100 digits, the limits,
  and a run of several threads through the table compared with one
  thread.
- `fixed.yaml`, the package's own workflow, gated by `changes.yml`: the
  binary under ASan and UBSan, then under TSan for the threads, then with
  `ZUF_NO_INT128`. A quick profile runs a small differential sample; the
  full one runs millions.
- The fuzz harness gains the decimal parser with a reference written from
  the spec, and the mutation driver with it.
- R tests through internal entry points, against DuckDB SQL; a header
  probe that compiles `zuint.h` with no R headers on the include path; a
  consumer fixture that resolves the table through `zuint-r.h`.
- `.agents/assurance.md` rows; `CLAUDE.md` invariants (the core never calls
  R; the table only grows); `NEWS.md`.

**Exit criteria.**
- The C binary passes every applicable `.decTest` case and the
  differential run, with no sanitizer report, with and without
  `ZUF_NO_INT128`.
- Parse, format, rescale and the double conversions agree with DuckDB
  2.0.0 for every (p, s) at the edges named below.
- `zuint.h` compiles alone, with no R headers, and `zuint_api()` returns
  the table from another translation unit.
- The full profile and the `fixed.yaml` jobs are green.

**Tests.**
- Applicable `.decTest` cases: the suite's expected results.
- Random parse, format, rescale, add, subtract, multiply and compare:
  Python's `decimal` at 100 digits, quantized half up.
- Parse, format, cast and the double conversions: DuckDB 2.0.0's SQL
  casts.
- Precision 37, 38 and 39; scale p - 1, p and p + 1; rescale at the
  overflow edge minus one, at it and plus one; `10^p - 1`, `10^p`,
  `±(2^127 - 1)` and the halfway points at each scale: both oracles above.
- Threads: one thread's results.
- The parser under fuzzing: the reference parser.

**Design.** §2.2, §10.

**Deviation (2026-11-25).** "Agree with DuckDB 2.0.0" holds except in the
two places DuckDB is wrong (design §2.2: a value wider than its type, and
digits dropped below precision 19), where zuint gives the exact answer and
the tests require each difference to be one of the two. Comparison across
scales has gmp and Python as oracles, not DuckDB, which can fail with a
conversion error there.

**Deviation (2026-11-26).** The oracle is DuckDB 2.0.1, not 2.0.0: CI
installed 2.0.1, whose cast to double at scale 0 past 18 digits is
correctly rounded where 2.0.0's was one unit in the last place off for
some values. zuint now rounds correctly at every scale (design §2.2).

## Stage 9.2 — The decimal128 vector class

**Issue.** [#104](https://github.com/pedrobtz/zuint/issues/104), sub-issue
of [v0.1.0](https://github.com/pedrobtz/zuint/issues/1); part of
[#88](https://github.com/pedrobtz/zuint/issues/88).

**CI.** `quick`.

**Goal.** R users and zugodb hold a `DECIMAL(p, s)` column without losing
a digit or its type.

**Work.**
- `decimal128()`, `is_decimal128()`, the `precision` and `scale`
  accessors, and the base vector methods of `R/vector.R` for the new class
  (design §2.2), padding with the type's `NA` as the others do.
- `Ops`: `+`, `-`, `*` with DuckDB's result types, exact comparison across
  scales, `/` and `Math` as doubles; integer and zuint operands by DuckDB's
  implicit casts; doubles under `zuint.double`.
- `c()`, vctrs and pillar with DuckDB's common type; `format()`, `print()`,
  `as.character()`, `as.double()`, conversion to and from the integer
  types (exact, or `NA` with a warning).
- `sort()`, `unique()`, `match()`, `sum()`, `min()`, `max()`, `range()`
  and `mean()` on the coefficients.
- `NEWS.md`, the README's type table and the Get started article.
- The DuckDB rules this stage follows are written into design §2.2.

**Exit criteria.**
- For every (p, s) pair the tests generate, the result type and value of
  each operator and cast match DuckDB 2.0.1.
- The vector protocol tests that run for the integer types run for
  `decimal128`, with and without bit64 attached.
- `R CMD check` 0/0/0 on the quick profile.

**Tests.**
- Operator result types and values: DuckDB 2.0.1, compared as text.
- Construction from text, integers and doubles: the Stage 9.1 core and
  DuckDB's casts.
- `c()` and `vec_ptype2()` of different scales: DuckDB's common type.
- `NA` padding, subsetting and assignment: the `int128` tests' oracles.
- Sorting, hashing and reductions: the same operations on the decimal
  text through gmp.

**Design.** §2.2.

**Deviation (2026-11-26).** "Each operator and cast match DuckDB 2.0.1"
holds for the types and for every value DuckDB gives, with four recorded
choices (design §2.2): an overflow is `NA` with a warning where DuckDB
raises; `c()` gives `NA` where DuckDB rounds a value into a cut scale;
conversion to the integer types is exact or `NA`, where DuckDB's `CAST`
rounds; and `%%` is computed in double. `mean()` is compared with
DuckDB's `avg()` within four ulps, whose last bit depends on the
platform. `uint128` takes DuckDB's `UHUGEINT` cast rather than the type
error the design first named.

## Stage 10 — v0.1.0 readiness

**Issue.** [#11](https://github.com/pedrobtz/zuint/issues/11), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1). Renumbered from Stage 9 on
2026-10-23.

**CI.** `full`.

**Goal.** Only the review and the submission are left.

**Work.**
- zufast 0.1.1 on CRAN: raise `LinkingTo` to `zufast (>= 0.1.1)` and delete
  `Remotes:` in the same commit (design §2.1). zufast 0.1.0 reached CRAN
  on 2026-10-21, so under the six-week cadence 0.1.1 cannot be submitted
  before 2026-12-02; this stage cannot close before that.
- `zuarrow` on CRAN: add `Suggests: zuarrow` so the registration tests run
  on CRAN. If it is not, the tests stay skip-only and `Suggests` omits it,
  since a CRAN package cannot suggest one that is not there.
- `Version: 0.1.0` and the matching `NEWS.md` heading.
- `cran-comments.md` listing the r-actions CI legs as test environments.
- `urlchecker::url_check()` and `spelling::spell_check_package()` clean.
- `CLAUDE.md` Architecture and Invariants sections brought up to date with
  what the stages established.

**Exit criteria.**
- A full-profile r-actions run is green on the merge commit.
- `R CMD check --as-cran` shows only the "New submission" note.
- `DESCRIPTION` has no `Remotes:` field and depends on a released zufast.

**Design.** §2.1, §13 of design.md; `CLAUDE.md`, Releasing to CRAN.

## Stage 11 — Review

**Issue.** [#53](https://github.com/pedrobtz/zuint/issues/53), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zuint/issues/1).

**CI.** `full`.

**Goal.** The release candidate is reviewed twice and only the submission
itself is left.

**Work.**
- **Deviation, 2026-11-25:** the critical review of 13dfd72 had already
  filed its findings (#55 to #66) under `v0.1.0`, and Stage 10 cannot
  close before zufast 0.1.1 is on CRAN (#86). So the findings are fixed
  ahead of Stage 10, in one pull request that closes them. This stage
  still runs both reviews on the release candidate once Stage 10 is done.
- Critical review: the `pkg-critical-review` skill over code, tests and
  style. Its blocking and required findings become sub-issues of `v0.1.0`,
  each fixed in a pull request that closes it.
- CRAN review: the `pkg-cran-review` skill, run after those fixes so it
  sees the code that is submitted, every FAIL and WARN resolved.
- `NEWS.md` reflects any user-visible fix.

**Exit criteria.**
- Every blocking and required review issue is closed.
- The `pkg-cran-review` table is clean.
- A full-profile r-actions run is green on the merge commit, which becomes
  the release commit.

**Design.** §13 of design.md; `CLAUDE.md`, Releasing to CRAN.

## After 0.1.0

- **ALTREP views** for uint64, int128 and uint128 (design §4.2, §13 v0.4),
  and with them `LinkingTo: zubin`, so that `zu_from_storage()` accepts a
  `zubin` foreign buffer as its payload (review X3): null-free arrays only,
  int64 last because it needs the bits-view wrapper. Then the rest:
  graceful degradation of class-stripped values, zero-copy wrapping of
  null-free Arrow buffers including the int64 bits-view wrapper, exact
  `Extract_subset`, `Is_sorted` and `No_NA` flags, and the
  `zuint.serialize` modes. Deferred because the semantics must be right
  first and the plain storage already round-trips exactly.
- **Upstream adoption** (design §9.3): approach the duckdb and
  nanoarrow/arrow maintainers once the round-trip matrix and benchmarks are
  public.
- **Schema fidelity** for uint32 and the small integer types is `zuarrow`'s,
  carried by the schema handle at export (review X7, 2026-10-23); no class
  here.
- **The Arrow mapping of `decimal128`** (design §15): a `d:*` key in
  zuarrow's registry, settled with zuarrow.
- **`saturating_*` operations, `mean_exact()` and `quantile()`** (design §6,
  §7, §13): cheap, but not needed for the engine round trip.
- A blog post with the before/after table and benchmarks, at release.

## Open questions

- **zufast 0.1.1 on CRAN**: required before Stage 10 can close; not before
  2026-12-02 under the six-week cadence.
- **zuarrow's Stage 9** ([zuarrow#28](https://github.com/pedrobtz/zuarrow/issues/28)):
  required before Stage 9 can start.

Resolved 2026-10-15, recorded in design §15: the `integer ⊕ unsigned`
promotion rule and the wrapping NA rule (Stage 2), and the type-stable
`sum()` (Stage 6).

Resolved 2026-10-23 by the joint design review (decisions X1 to X5, X7
and X8 of `zubin-zuint-zuarrow-2026-10-22.md` in `pedrobtz/packages`),
recorded in design.md by Stage 9: the Arrow bridge is `zuarrow`'s and
zuint registers (X1, X2), vectors are built through `zu_from_storage()`
(X3), the sentinel edge follows `zuarrow`'s policy (X4), `d:38,0` is not
registered (X5), schema fidelity is `zuarrow`'s (X7), and the first
release does not link to `zubin` (X8). The name check is done: no `zuint`
on CRAN, r-universe or PyPI.
