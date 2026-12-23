# Getting started with zuint

``` r

library(zuint)
```

## The four types

zuint has one type for each wide integer type that Arrow and DuckDB use.
Each type gives up one bit pattern to `NA`, so its range is one value
short of the full width.

| zuint     | Arrow                   | DuckDB     | Range         |
|-----------|-------------------------|------------|---------------|
| `int64`   | `int64`                 | `BIGINT`   | ±(2⁶³ − 1)    |
| `uint64`  | `uint64`                | `UBIGINT`  | 0 to 2⁶⁴ − 2  |
| `int128`  | `arrow.opaque` hugeint  | `HUGEINT`  | ±(2¹²⁷ − 1)   |
| `uint128` | `arrow.opaque` uhugeint | `UHUGEINT` | 0 to 2¹²⁸ − 2 |

The constructors convert from numbers, strings and each other. A
conversion is exact, or it gives `NA` with a warning:

``` r

uint64("18446744073709551614")
#> <uint64[1]>
#> [1] 18446744073709551614
int128("-0x7fff_ffff_ffff_ffff_ffff_ffff_ffff_ffff")
#> <int128[1]>
#> [1] -170141183460469231731687303715884105727
int64(c(2^53, 1.5))
#> Warning in int64(c(2^53, 1.5)): 1 value could not be represented as int64 and
#> became NA.
#> <int64[2]>
#> [1] 9007199254740992               NA
```

`int64` keeps the storage of bit64’s `integer64` and has it as its
second class, so packages that read `integer64` read `int64` unchanged.

## Mixing types

When two types meet, the result is the smallest type that holds both, so
no value is lost. `int128` and `uint128` hold different values, so they
have no common type, and mixing them is an error.

``` r

zu_common_type(int64(1), uint64(1))
#> [1] "int128"
int64(-1) + uint64("18446744073709551614")
#> <int128[1]>
#> [1] 18446744073709551613
try(int128(1) + uint128(1))
#> Error in Ops.zu_int128(int128(1), uint128(1)) : 
#>   int128 and uint128 have no common type: neither holds the other's range. Cast one explicitly, with `int128(y)` or `uint128(x)`; values out of range become NA with a `zuint_cast_warning`.
```

A double takes the zuint type if it is a whole number in range, and is
an error otherwise; comparisons with doubles are exact and never an
error:

``` r

int64(10) + 2
#> <int64[1]>
#> [1] 12
try(int64(10) + 0.5)
#> Error in Ops.zu_int64(int64(10), 0.5) : 
#>   A double must be integral and in range of int64 to mix with it. Convert it explicitly, or set options(zuint.double = "allow").
int64("9007199254740993") > 2^53
#> [1] TRUE
```

## Fixed-point decimals

[`decimal128()`](https://pedrobtz.github.io/zuint/reference/decimal128.md)
holds DuckDB’s `DECIMAL(precision, scale)`: up to 38 digits, `scale` of
them after the point, kept exactly. Arithmetic gives DuckDB’s types, so
a product’s scale is the sum of the operands’ scales, and comparison is
exact across scales:

``` r

price <- decimal128(c("19.99", "5.00"), 10, 2)
qty <- c(3L, 12L)
price * qty
#> <decimal128(18, 2)[2]>
#> [1] 59.97 60.00
sum(price * qty)
#> <decimal128(38, 2)[1]>
#> [1] 119.97
price == decimal128("5", 3, 0)
#> [1] FALSE  TRUE
```

`/` and functions such as [`log()`](https://rdrr.io/r/base/Log.html)
give doubles, as DuckDB’s do.

## Overflow policies

The operators give `NA` with a warning when a result is out of range, as
R’s integers do. The `checked_*()` functions make it an error, and the
`wrapping_*()` functions compute modulo 2⁶⁴ or 2¹²⁸:

``` r

big <- int64("9223372036854775807")
big + 1L
#> Warning in Ops.zu_int64(big, 1L): 1 result is out of range. NA produced.
#> <int64[1]>
#> [1] NA
try(checked_add(big, 1L))
#> Error in checked_add(big, 1L) : 1 result is out of range.
wrapping_mul(uint64("0xffffffff"), uint64("0xffffffff"))
#> <uint64[1]>
#> [1] 18446744065119617025
```

[`sum()`](https://rdrr.io/r/base/sum.html) keeps the type and is exact,
or `NA` with a warning; [`mean()`](https://rdrr.io/r/base/mean.html) and
[`median()`](https://rdrr.io/r/stats/median.html) are doubles computed
from the exact values:

``` r

x <- int128(c("170141183460469231731687303715884105727", "1", "-1"))
sum(x)
#> <int128[1]>
#> [1] 170141183460469231731687303715884105727
mean(int64(1:2))
#> [1] 1.5
```

## Through engines and back

zuint has no Arrow functions of its own. It registers its types with
[zuarrow](https://github.com/pedrobtz/zuarrow), so once zuarrow is
loaded its readers and writers handle zuint columns exactly
(`?zuint-arrow`).

From DuckDB, turn on `arrow_lossless_conversion`, so that `HUGEINT` and
`UHUGEINT` arrive as themselves rather than as decimals, and read the
result through zuarrow (with the duckdb, DBI and nanoarrow packages, so
this chunk is not run here):

``` r

library(zuarrow)
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
DBI::dbExecute(con, "SET arrow_lossless_conversion = true")
df <- arrow_to_r(DBI::dbGetQueryArrow(con, "
  SELECT 18446744073709551614::UBIGINT AS id,
         -170141183460469231731687303715884105727::HUGEINT AS total
"))
df
#>                     id                                    total
#> 1 18446744073709551614 -170141183460469231731687303715884105727
DBI::dbDisconnect(con, shutdown = TRUE)
```

The same columns are written with their types, so an Arrow IPC file, and
anything that reads one, gets them back exactly:

``` r

f <- tempfile(fileext = ".arrow")
arrow_write(df, f)
back <- arrow_read(f)
# compare types and exact text: identical() reads two payloads that are
# both NaN patterns as doubles, such as int64(-1) and int64(-2), as equal
identical(lapply(back, class), lapply(df, class))
#> [1] TRUE
identical(lapply(back, as.character), lapply(df, as.character))
#> [1] TRUE
```

A value equal to a type’s `NA` bit pattern, such as `UINT64_MAX` in a
`UBIGINT` column, has no zuint form. zuarrow’s `lossy` argument decides:
an error by default, `NA` with a warning under `lossy = "warn"`.

## Where the class gets lost

Base functions that build their result from the bare values read the raw
bits as numbers. The ones you meet first:

- `c(1L, x)` and `sum(2L, x)` dispatch on their first argument, so with
  a base number first they never reach zuint: put the zuint vector
  first.
- [`sapply()`](https://rdrr.io/r/base/lapply.html),
  [`unlist()`](https://rdrr.io/r/base/unlist.html) and
  [`tapply()`](https://rdrr.io/r/base/tapply.html) drop the class of
  what they collect: use
  [`zu_vapply()`](https://pedrobtz.github.io/zuint/reference/zu_ifelse.md),
  or `do.call(c, list)`.
- [`ifelse()`](https://rdrr.io/r/base/ifelse.html) builds its answer
  from `yes` and `no` without their class.
- [`as.matrix()`](https://rdrr.io/r/base/matrix.html),
  [`rowSums()`](https://rdrr.io/r/base/colSums.html) and
  [`unique()`](https://rdrr.io/r/base/unique.html) of a data frame,
  data.table’s grouping, joins and `fwrite()`, and functions that are
  not generic, such as [`atan2()`](https://rdrr.io/r/base/Trig.html) and
  `pmax(0L, x)`, read the payload:
  [`?zu_ifelse`](https://pedrobtz.github.io/zuint/reference/zu_ifelse.md)
  lists them.

[`zu_ifelse()`](https://pedrobtz.github.io/zuint/reference/zu_ifelse.md)
and
[`zu_vapply()`](https://pedrobtz.github.io/zuint/reference/zu_ifelse.md)
keep the type:

``` r

x <- int64(c("-9223372036854775807", "5"))
zu_ifelse(x > 0L, x, int64(0))
#> <int64[2]>
#> [1] 0 5
```

For the same reason, `serialize(ascii = TRUE)` and
[`dput()`](https://rdrr.io/r/base/dput.html) keep neither negative
`int64` numbers, nor `NA`, nor large positive ones: both write the
payload as a decimal double, so `dput(int64("9007199254740993"))` reads
back as 9007199254740984. R’s default binary serialization keeps every
value.
