# zuint critical review, 2026-12-18

Commit `72a0274` (main after Stage 10). Review stage #53. Passes run: code
(Posit critical-code-reviewer), behaviour (pkg-bug-hunt: two hunters on
Fable, R layer then the Arrow boundary; the lifecycle and ownership slices
were covered by hunter 2's lifecycle probes and the code pass's two
inventories, so no third hunter ran), tests (Posit review-testing plus the
framework audit) and style (r-tidyverse-style). Built here: macOS x86_64,
native `__int128` and the `ZUF_NO_INT128` fallback; every probe agreed
byte for byte on both. Every reproduced trigger was re-run on a fresh
install of 72a0274 (`2026-12-18-bug-hunt-probes/rerun.R`; all reproduced).

Filed on 2026-12-22: the Required drafts r01 to r16 are #189 to #204, in
order, sub-issues of #53; the suggestions and questions below are #205 to
#231, the roll-ups #232 (code), #233 (tests) and #234 (style); the
comments are on #83, #141, #142 and #185. The Required set is fixed in
the Stage 11 pull request.

## Verdicts

- Code: no Blocking. PROTECT balance, the malloc-to-external-pointer
  handoff, the bounded readers and out-parameters all held. Two Required
  at the R surface and the Arrow handler.
- Behaviour: 16 findings from hunter 1 (R layer), 5 from hunter 2 (Arrow);
  F1 of hunter 2 is the code pass's R2, found independently.
- Tests: suite fails under shuffle (3 of 3 seeds); hand mutation killed 14
  of 21 non-equivalent guards (sample); every Arrow import refusal
  survived. No workflow run visible after 2026-10-23.
- Style: `air` clean; at most Strong Suggestions.

## Required (sub-issues of #53); drafted bodies in `2026-12-18-review-issues/`

| Draft | Title | Pass |
| --- | --- | --- |
| r01 | Make checked_*() and wrapping_*() refuse a non-whole double | code |
| r02 | One lossy condition per batch in the Arrow to handler | code, behaviour |
| r03 | Read a decimal column exactly under a prototype, not through a double | behaviour |
| r04 | x[, j] is an error: dimension check before missing(i) | behaviour, style |
| r05 | Convert a classed second argument in the Math fallback (log base) | behaviour |
| r06 | Exact expect_identical()/expect_equal() for NaN-pattern payloads | tests, behaviour |
| r07 | seq_zu(length.out = 2) across the full range: unclassed error | behaviour |
| r08 | Convert a plain integer64 X in zu_vapply() | behaviour |
| r09 | Document what computes on raw bits (data frames, data.table, base) | behaviour |
| r10 | test-parse-corpus.R under shuffle | tests |
| r11 | Test every Arrow import refusal (#27), and the length bound | tests |
| r12 | Test growing by exactly one element | tests |
| r13 | Count array and schema releases separately | tests |
| r14 | Arrow offset and seq length Limits rows, with straddle tests | tests |
| r15 | Full profile, gctorture, oracle, alloc-failure, mutation on the RC | tests |
| r16 | Test the big-endian branches or record them unverified | tests |

## Suggestions and questions to file (unattached)

Code: mix the 64-bit hash in `unique()`/`zu_match()` as `duplicated()`
does (`src/zu_hash.c:133,181,189`; quadratic on crafted uint64 keys);
classed recycling warning for `/`, `&`, `|` (`R/ops.R:55-62,272-277`);
check the `arrow.opaque` extension before claiming `l`/`L`
(`src/zu_arrow.c:104-127`); question: trust in handle internals
(`zu_check_own_schema()` class, `buffers == NULL`, `src/zu_arrow.c:161,272`).

Behaviour: `LC_NUMERIC` comma breaks `dec_double_key()` and
`zu_break_text()` (`R/decimal.R:1031`, `R/reduce.R:724`); `seq_zu()` keeps
`from`'s name on the first element (`R/reduce.R:503`); `summary()` prints
Median and Mean outside [Min, Max] (`R/vector.R:541-557`); question:
sentinel under a null struct row counted as lost (zuarrow's parent
validity); question: NaN and blank text under a prototype read as NA with
no condition (`R/arrow.R:164-177`); remove the zuarrow load hook on unload
(`R/zzz.R:13`); small unclassed errors (`format(big.mark = c(",", "."))`,
`[<-` warning call deparses the payload, decimal `round(digits =
decimal)` says double, `zu_vapply()` drops character `X` names,
`vctrs::vec_math()` raw bits).

Tests: uncovered R error branches and two survivors (`R/decimal.R:664,
717,797,1045,1128,1169`, `R/vctrs.R:467`, `R/bit64.R:87`,
`R/vector.R:425`, `R/types.R:49`, `test-reduce.R:246`); coverage runs on
docs-only PRs (`coverage.yml@72ecdaf` has no changes gate); mutation has
no floor and covers only three C files; fail instead of skip when
Suggests are expected on CI (`ZUINT_EXPECT_SUGGESTS`); no R 4.3 leg
(`test-vector.R:436` runs nowhere); `helper-engines.R` has no test of its
own; question: wall-clock `expect_lt(elapsed, 1)` under valgrind
(`test-conditions.R:106`). gctorture has no `test-timeout-minutes`: a
comment on #185.

Style: named type codes and `zu_is_signed()`/`zu_is_wide()`; parallel
`zu_*`/`dec_*` method copies; a test that `names(dec_methods)` equals
`names(zu_methods)`; `zu_unclass()` repeated in `R/types.R:208,224`;
no-op `zu_new(zu_bare(...))` (`R/reduce.R:78`, `R/ops.R:511`); misplaced
comments (`R/decimal.R:1024-1029,1065`); `zu_arrow_lost()`'s `error`,
`warning`, `format` names; `zu_cut()` reuses `code`; question:
`seq_zu()`'s shown default `by = 1L` is never used.

Roll-ups `Review notes: code|tests|style (72a0274)`: code N1-N9 (negative
decimal scale reason, `Rf_mkCharCE` on unvalidated names, slow first-lost
loop, `seq_zu(by = 0.5)` message, "arithmetic" in a comparison message,
test-only entry points without `EXTPTRSXP` checks, roadmap says nanoarrow
is a Suggests); tests (assurance row after `markdownlint-enable`,
`actual[-differ]` with empty `differ`, snapshot-first blocks skip on CRAN,
CLAUDE.md suite time and counts stale, `no-int128` cost); style (long
literals, roxygen rows over 80, operation codes as literals, five
spellings of "TRUE with NA as FALSE", duplicate abort wrappers, scattered
argument checkers, `zu_c()` through `dec_dbl_quiet()`, `c`/`t` shadowing,
small items, three wording questions).

Comments on open issues: #83 and #142 (items still present, listed by the
style pass), #141 (all still present), #185 (still present, plus no
gctorture time budget).
