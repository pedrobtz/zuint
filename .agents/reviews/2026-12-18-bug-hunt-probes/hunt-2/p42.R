source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
HJ <- '{"type_name":"hugeint","vendor_name":"DuckDB"}'
mdl <- function(n, first = FALSE) { pad <- stats::setNames(as.list(rep("v", n)), sprintf("k%04d", seq_len(n))); e <- list("ARROW:extension:name" = "arrow.opaque", "ARROW:extension:metadata" = HJ); if (first) c(e, pad) else c(pad, e) }
dat <- c(le_bytes(1, 16), le_bytes(-2, 16))
for (n in c(4094L, 4095L)) for (first in c(FALSE, TRUE)) {
  cat("entries:", n + 2L, "ext first:", first, "\n")
  sch <- nanoarrow::nanoarrow_schema_modify(nanoarrow::na_fixed_size_binary(16L), list(metadata = mdl(n, first)))
  T(zuarrow::arrow_to_r(mk(sch, 2, dat)))
  sch <- nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(38L, 0L), list(metadata = mdl(n, first)))
  T(zuarrow::arrow_to_r(mk(sch, 2, dat), to = int128()))
}
pad <- stats::setNames(as.list(rep("v", 4097L)), sprintf("k%04d", seq_len(4097L)))
T(zuarrow::arrow_to_r(mk(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(38L, 0L), list(metadata = pad)), 2, dat), to = int128()))
T(zuarrow::arrow_to_r(mk(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_int64(), list(metadata = pad)), 2, dat)))
T(zuarrow::arrow_to_r(mk(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_int32(), list(metadata = pad)), 2, dat), to = int128()))
T(class(zuarrow::arrow_to_r(mk(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_fixed_size_binary(16L), list(metadata = pad)), 2, dat))))
