source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
rel <- function() .Call(zns$zu_arrow_releases_c)
settle <- function() repeat { b <- rel(); invisible(gc(full = TRUE)); if (rel() == b) return(b) }
ex <- function(x) zuarrow::arrow_array(x)
# 1. export, drop, collect: 2 releases
b <- settle(); a <- ex(int128(c("1", NA))); rm(a); cat("drop both:", settle() - b, "\n")
# 2. explicit release then collect: array once, schema once
b <- settle(); a <- ex(int128(c("1", NA))); r1 <- .Call(zns$zu_arrow_release_c, a); r2 <- .Call(zns$zu_arrow_release_c, a); rm(a); cat("explicit:", r1, r2, "total", settle() - b, "\n")
# 3. keep only the schema tag alive
b <- settle(); a <- ex(uint64(1:3)); s <- .Call(zns$zu_arrow_schema_c, a); rm(a); n1 <- settle() - b; f <- .Call(zns$zu_arrow_format_c, s); rm(s); cat("schema outlives array:", n1, f, settle() - b, "\n")
# 4. consumer moves the array out (nanoarrow_pointer_move): source release NULL
b <- settle(); a <- ex(int128(c("5", NA, "-7"))); dst <- nanoarrow::nanoarrow_allocate_array(); nanoarrow::nanoarrow_pointer_move(a, dst)
cat("moved: src released flag", .Call(zns$zu_arrow_released_c, a), "releases", rel() - b, "\n")
P(tryCatch(zuarrow::arrow_to_r(a), error = function(e) class(e)[1]))
rm(a); n <- settle() - b; cat("after dropping the moved-from handle:", n, "\n")
nanoarrow::nanoarrow_array_set_schema(dst, nanoarrow::nanoarrow_schema_modify(nanoarrow::na_fixed_size_binary(16), list(metadata = list("ARROW:extension:name" = "arrow.opaque", "ARROW:extension:metadata" = '{"type_name":"hugeint","vendor_name":"DuckDB"}'))))
P(zuarrow::arrow_to_r(dst))
rm(dst); cat("after dropping the destination:", settle() - b, "\n")
# 5. move the schema out too
b <- settle(); a <- ex(int128(c("5", NA))); s <- .Call(zns$zu_arrow_schema_c, a); sd <- nanoarrow::nanoarrow_allocate_schema(); nanoarrow::nanoarrow_pointer_move(s, sd)
P(sd$format); P(sd$metadata)
P(tryCatch(zuarrow::arrow_to_r(a), error = function(e) paste(class(e)[1], conditionMessage(e))))
rm(a, s); n1 <- settle() - b; rm(sd); cat("schema moved: after src drop", n1, "after dst drop", settle() - b, "\n")
# 6. release through nanoarrow twice
b <- settle(); a <- ex(int64(1:3)); nanoarrow::nanoarrow_pointer_release(a); P(tryCatch(nanoarrow::nanoarrow_pointer_release(a), error = function(e) conditionMessage(e))); cat("nanoarrow release x2:", rel() - b, "\n"); rm(a); cat("then drop:", settle() - b, "\n")
# 7. values survive the R vector
x <- int128(c("170141183460469231731687303715884105727", NA, "-1")); a <- ex(x); rm(x); invisible(gc(full = TRUE)); junk <- lapply(1:50, function(i) complex(1000)); P(zuarrow::arrow_to_r(a))
# 8. the vector survives the array's release
x <- uint128(c("340282366920938463463374607431768211454", NA)); a <- ex(x); .Call(zns$zu_arrow_release_c, a); rm(a); invisible(gc(full = TRUE)); P(x)
# 9. export through a stream consumed by arrow, DuckDB
b <- settle()
df <- data.frame(i = 1:3); df$h <- int128(c("1", NA, "-3")); df$u <- uint64(c("18446744073709551614", "0", NA))
st <- zuarrow::arrow_stream(df); P(class(st))
bytes <- zuarrow::arrow_write(df, NULL, format = "stream")
tab <- arrow::read_ipc_stream(bytes, as_data_frame = FALSE)
rm(st); cat("stream path releases:", settle() - b, "\n")
# 10. import twice from the same handle; import does not release
b <- settle(); a <- ex(int64(c("1", NA))); r1 <- zuarrow::arrow_to_r(a); r2 <- zuarrow::arrow_to_r(a); cat("import twice identical:", identical(r1, r2), "releases during:", rel() - b, "released flag:", .Call(zns$zu_arrow_released_c, a), "\n")
# 11. zuarrow::arrow_release on our handle, then again
a <- ex(int64(c("1", NA))); b <- rel(); P(tryCatch(zuarrow::arrow_release(a), error = function(e) paste(class(e)[1], conditionMessage(e)))); cat("arrow_release:", rel() - b, .Call(zns$zu_arrow_released_c, a), "\n"); P(tryCatch(zuarrow::arrow_release(a), error = function(e) paste(class(e)[1], conditionMessage(e)))); cat("again:", rel() - b, "\n")
P(tryCatch(zuarrow::arrow_to_r(a), error = function(e) paste(class(e)[1], conditionMessage(e))))
# 12. zero-length export: buffers non-NULL data, released fine
b <- settle(); a <- ex(int128()); px <- nanoarrow:::nanoarrow_array_proxy_safe(a); cat("zero-length: len", px$length, "nulls", px$null_count, "\n"); rm(a, px); cat("releases", settle() - b, "\n")
# 13. zu_arrow_from on non-zuint / wrong payload
P(tryCatch(zns$zu_arrow_from(1:3), error = function(e) paste(class(e)[1], conditionMessage(e))))
P(tryCatch(.Call(zns$zu_to_arrow_c, c(1, 2), 3L), error = function(e) conditionMessage(e)))
P(tryCatch(.Call(zns$zu_to_arrow_c, complex(2), 1L), error = function(e) conditionMessage(e)))
P(tryCatch(.Call(zns$zu_to_arrow_c, c(1, 2), 5L), error = function(e) conditionMessage(e)))
P(tryCatch(.Call(zns$zu_to_arrow_c, c(1, 2), NA_integer_), error = function(e) conditionMessage(e)))
P(tryCatch(.Call(zns$zu_to_arrow_c, c(1, 2), 0L), error = function(e) conditionMessage(e)))
