source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
arr <- function(sch, strs, w, valid = NULL) mk(sch, length(strs), unlist(lapply(strs, function(s) le_bytes(gmp::as.bigz(s), w))), if (!is.null(valid)) bitmap(valid))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
# NaN, blank text and "NA" text: valid (non-null) Arrow values under a prototype and the default lossy = "error"
nan <- nanoarrow::as_nanoarrow_array(c(1, NaN, 3))
T(nanoarrow:::nanoarrow_array_proxy_safe(nan)$null_count)
T(zuarrow::arrow_to_r(nan, to = int64()))
T(zuarrow::arrow_to_r(nan, to = uint128(), lossy = "error"))
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c(1, Inf, 3)), to = int64()))
txt <- nanoarrow::as_nanoarrow_array(c("1", "", "NA", "  ", "na", "3"))
T(nanoarrow:::nanoarrow_array_proxy_safe(txt)$null_count)
T(zuarrow::arrow_to_r(txt, to = int64()))
T(zuarrow::arrow_to_r(txt, to = int64(), lossy = "warn"))
# first lost value named
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c("NA", "", "7", "0x", "abc")), to = uint64()))
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c(1, NaN, 1e19, 0.5)), to = int64()))
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c(1, -0.1)), to = uint64()))
# zero batches under a prototype for a format zuint does not read
T(zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_string()), to = uint128()))
T(zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_decimal128(38, 0)), to = int64()))
T(zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_int32()), to = uint64()))
T(zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_timestamp("us")), to = uint64()))
# the two spellings of decimal128
d1 <- arr(nanoarrow::na_decimal128(38L, 0L), c("1", "-170141183460469231731687303715884105727", "99999999999999999999999999999999999999999"[0]), 16L)
d2 <- arr(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(38L, 0L), list(format = "d:38,0,128")), c("1", "-170141183460469231731687303715884105727"), 16L)
T(identical(zuarrow::arrow_to_r(d1, to = int128()), zuarrow::arrow_to_r(d2, to = int128())))
T(zuarrow::arrow_to_r(d2, to = int128()))
# values beyond 38 digits in a decimal128(38,0): read as bits
d3 <- arr(nanoarrow::na_decimal128(38L, 0L), c("170141183460469231731687303715884105727", "100000000000000000000000000000000000000"), 16L)
T(zuarrow::arrow_to_r(d3, to = int128()))
T(zuarrow::arrow_to_r(d3, to = uint128()))
# decimal128(1,0) and (38,0) both read; precision is not enforced
T(zuarrow::arrow_to_r(arr(nanoarrow::na_decimal128(1L, 0L), c("12345", "-9"), 16L), to = int64()))
