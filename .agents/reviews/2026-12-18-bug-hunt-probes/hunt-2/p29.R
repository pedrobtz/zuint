source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
imp <- function(a, s = .Call(zns$zu_arrow_schema_c, a), wide = FALSE) .Call(zns$zu_from_arrow_c, a, s, wide)
ex <- function(x) zuarrow::arrow_array(x)
x <- int64(c("1", NA, "3"))
# guards through the test hook, both direct and through zuarrow
for (k in c(1:4, 6:7, 5)) {
  a <- ex(x); .Call(zns$zu_arrow_corrupt_c, a, k)
  cat("corrupt", k, "\n"); P(imp(a)); P(zuarrow::arrow_to_r(a))
  if (k %in% c(1, 2, 6, 7)) { }  # leave for the finalizer
}
# released array / schema
a <- ex(x); P(.Call(zns$zu_arrow_release_c, a)); P(.Call(zns$zu_arrow_release_c, a)); P(imp(a)); P(zuarrow::arrow_to_r(a)); P(zuarrow::arrow_array(a)); P(zuarrow::arrow_schema(a))
# not external pointers
P(.Call(zns$zu_from_arrow_c, 1, 2, FALSE)); P(.Call(zns$zu_from_arrow_c, ex(x), NULL, FALSE)); P(imp(ex(x), wide = NA)); P(imp(ex(x), wide = c(TRUE, FALSE))); P(imp(ex(x), wide = 1L)); P(imp(ex(x), wide = "a"))
# a schema that is not the array's own
a <- ex(x); b <- ex(int128(c("1", "2", "3")))
P(.Call(zns$zu_from_arrow_c, a, .Call(zns$zu_arrow_schema_c, b), FALSE))
P(.Call(zns$zu_from_arrow_c, b, .Call(zns$zu_arrow_schema_c, a), FALSE))
# same format, different extension: uhugeint schema on a hugeint array
b2 <- ex(uint128(c("1", "2", "3")))
P(.Call(zns$zu_from_arrow_c, b, .Call(zns$zu_arrow_schema_c, b2), FALSE))
# wide on a 128-bit column: no-op
P(imp(b, wide = TRUE))
P(imp(a, wide = TRUE))
# small-int kernel on other formats
P(.Call(zns$zu_from_arrow_small_c, a, .Call(zns$zu_arrow_schema_c, a)))
# nanoarrow-built: dictionary, children, n_buffers
d <- nanoarrow::as_nanoarrow_array(factor(c("a", "b")), schema = nanoarrow::na_dictionary(nanoarrow::na_string(), nanoarrow::na_int64()))
P(nanoarrow::infer_nanoarrow_schema(d)$format)
P(.Call(zns$zu_arrow_type_c, nanoarrow::infer_nanoarrow_schema(d)))
P(zuarrow::arrow_to_r(d)); P(zuarrow::arrow_to_r(d, to = int64(), lossy = "warn"))
d2 <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_dictionary(nanoarrow::na_int64(), nanoarrow::na_int64())), list(length = 3, null_count = 0, buffers = list(NULL, nanoarrow::as_nanoarrow_buffer(bit64::as.integer64(c(1, 0, 1)))), dictionary = nanoarrow::as_nanoarrow_array(bit64::as.integer64(c("9007199254740993", "-9223372036854775807")))))
P(zuarrow::arrow_to_r(d2)); P(zuarrow::arrow_to_r(d2, to = int128())); P(zuarrow::arrow_to_r(d2, to = uint64(), lossy = "warn"))
# dictionary whose values hold the int64 sentinel: one batch, how many warnings
d3 <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_dictionary(nanoarrow::na_int64(), nanoarrow::na_int8())), list(length = 4, null_count = 0, buffers = list(NULL, as.raw(c(0, 1, 1, 0))), dictionary = mk(nanoarrow::na_int64(), 3, c(le_bytes(5, 8), le_bytes("-9223372036854775808", 8), le_bytes(7, 8)))))
P(zuarrow::arrow_to_r(d3, lossy = "warn")); P(zuarrow::arrow_to_r(d3, to = int128()))
# an unused dictionary entry holding the sentinel must not be a loss
d4 <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_dictionary(nanoarrow::na_int64(), nanoarrow::na_int8())), list(length = 2, null_count = 0, buffers = list(NULL, as.raw(c(0, 2))), dictionary = mk(nanoarrow::na_int64(), 3, c(le_bytes(5, 8), le_bytes("-9223372036854775808", 8), le_bytes(7, 8)))))
P(zuarrow::arrow_to_r(d4))
# length beyond memory
a <- ex(x)
big <- nanoarrow::nanoarrow_array_modify(mk(nanoarrow::na_int64(), 1, le_bytes(1, 8)), list(length = 2^55), validate = FALSE)
P(imp(big, nanoarrow::na_int64()))
big <- nanoarrow::nanoarrow_array_modify(mk(nanoarrow::na_int64(), 1, le_bytes(1, 8)), list(length = 2^59 + 1), validate = FALSE)
P(imp(big, nanoarrow::na_int64()))
big <- nanoarrow::nanoarrow_array_modify(mk(nanoarrow::na_int64(), 1, le_bytes(1, 8)), list(length = 0, offset = 2^59 - 1), validate = FALSE)
P(imp(big, nanoarrow::na_int64()))
big <- nanoarrow::nanoarrow_array_modify(mk(nanoarrow::na_int64(), 1, le_bytes(1, 8)), list(length = 0, offset = 2^59), validate = FALSE)
P(imp(big, nanoarrow::na_int64()))
# null_count variants
v <- bitmap(c(TRUE, FALSE, TRUE)); dat <- c(le_bytes(1, 8), le_bytes(2, 8), le_bytes(3, 8))
for (nc in c(-1, 0, 1, 2, 3, -2, 100)) { cat("null_count", nc, ": "); r <- Q(imp(mk(nanoarrow::na_int64(), 3, dat, v, nc), nanoarrow::na_int64())); cat(if (is.null(r$error)) format(zns$zu_new(r$value[[1]], 1L)) else conditionMessage(r$error), "\n") }
for (nc in c(-1, 0, 1, 3)) { cat("no bitmap, null_count", nc, ": "); r <- Q(imp(mk(nanoarrow::na_int64(), 3, dat, NULL, nc), nanoarrow::na_int64())); cat(if (is.null(r$error)) format(zns$zu_new(r$value[[1]], 1L)) else conditionMessage(r$error), "\n") }
for (nc in c(-1, 0, 1, 3)) { cat("zuarrow: no bitmap, null_count", nc, ": "); r <- Q(zuarrow::arrow_to_r(mk(nanoarrow::na_int64(), 3, dat, NULL, nc))); cat(if (is.null(r$error)) format(r$value) else conditionMessage(r$error), "\n") }
for (nc in c(-1, 0, 1, 2, 3)) { cat("zuarrow: bitmap, null_count", nc, ": "); r <- Q(zuarrow::arrow_to_r(mk(nanoarrow::na_int64(), 3, dat, v, nc))); cat(if (is.null(r$error)) format(r$value) else conditionMessage(r$error), "\n") }
