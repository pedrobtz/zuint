# F1: two warnings for one batch; the sentinel message hides the cast and the DuckDB hint
source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
a <- mk(nanoarrow::na_int64(), 3, c(le_bytes("-9223372036854775808", 8), le_bytes(-3, 8), le_bytes(5, 8)))
r <- Q(zuarrow::arrow_to_r(a, to = uint64(), lossy = "warn"))
cat("warnings for one batch:", length(r$warnings), "\n"); for (w in r$warnings) cat("  ", conditionMessage(w), "\n")
r <- Q(zuarrow::arrow_to_r(a, to = uint128(), lossy = "warn"))
cat("same column, to = uint128():", length(r$warnings), "\n"); for (w in r$warnings) cat("  ", conditionMessage(w), "\n")
r <- Q(zuarrow::arrow_to_r(a, to = uint64()))
cat("error:", conditionMessage(r$error), "\n")
# DuckDB's default export of UHUGEINT 2^127: the documented hint is missing
d <- mk(nanoarrow::na_decimal128(38L, 0L), 2, c(le_bytes("170141183460469231731687303715884105728", 16), le_bytes("340282366920938463463374607431768211454", 16)))
r <- Q(zuarrow::arrow_to_r(d, to = uint128())); cat("2^127 and 2^128-2:", conditionMessage(r$error), "\n")
d <- mk(nanoarrow::na_decimal128(38L, 0L), 1, le_bytes("340282366920938463463374607431768211454", 16))
r <- Q(zuarrow::arrow_to_r(d, to = uint128())); cat("2^128-2 alone:", conditionMessage(r$error), "\n")
