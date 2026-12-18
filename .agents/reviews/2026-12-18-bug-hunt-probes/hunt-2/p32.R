source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
ext <- function(storage, name, json = NULL) nanoarrow::nanoarrow_schema_modify(storage, list(metadata = c(list("ARROW:extension:name" = name), if (!is.null(json)) list("ARROW:extension:metadata" = json))))
arr <- function(sch, strs, w, valid = NULL) mk(sch, length(strs), unlist(lapply(strs, function(s) le_bytes(gmp::as.bigz(s), w))), if (!is.null(valid)) bitmap(valid))
I64MIN <- "-9223372036854775808"; U64MAX <- "18446744073709551615"
e4 <- nanoarrow::nanoarrow_array_set_schema(nanoarrow::as_nanoarrow_array(c("12", "x")), ext(nanoarrow::na_string(), "zuint.int128"), validate = FALSE)
P(tryCatch(zuarrow::arrow_to_r(e4, lossy = "warn"), error = function(e) paste(class(e)[1], conditionMessage(e))))
# N. multi-batch 128-bit streams: combine keeps NA and values
h <- function(v) arr(ext(nanoarrow::na_fixed_size_binary(16L), "arrow.opaque", '{"type_name":"uhugeint","vendor_name":"DuckDB"}'), v, 16L, valid = !is.na(v))
hv <- function(v) { v2 <- v; v2[is.na(v2)] <- "0"; arr(ext(nanoarrow::na_fixed_size_binary(16L), "arrow.opaque", '{"type_name":"uhugeint","vendor_name":"DuckDB"}'), v2, 16L, valid = !is.na(v)) }
b1 <- c("340282366920938463463374607431768211454", NA); b2 <- character(0); b3 <- c(NA, "0", "170141183460469231731687303715884105728")
r <- zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(hv(b1), mk(nanoarrow::infer_nanoarrow_schema(hv(b1)), 0, raw(0)), hv(b3))))
P(identical(r, uint128(c(b1, b2, b3)))); P(r)
# B. sentinel bits under a null struct parent
child <- arr(nanoarrow::na_uint64(), c("1", U64MAX, "3"), 8L)
inner <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_struct(list(big = nanoarrow::na_uint64()))), list(length = 3, null_count = 1, buffers = list(bitmap(c(TRUE, FALSE, TRUE))), children = list(big = child)))
outer <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_struct(list(s = nanoarrow::infer_nanoarrow_schema(inner)))), list(length = 3, null_count = 0, children = list(s = inner)))
P(tryCatch(zuarrow::arrow_to_r(outer), error = function(e) paste(class(e)[1], conditionMessage(e))))
P(tryCatch(zuarrow::arrow_to_r(inner), error = function(e) paste(class(e)[1], conditionMessage(e))))
# list<int64>
P(tryCatch({ l <- nanoarrow::as_nanoarrow_array(list(bit64::as.integer64("9007199254740993"), bit64::as.integer64(c(1, 2))), schema = nanoarrow::na_list(nanoarrow::na_int64())); r <- zuarrow::arrow_to_r(l); list(class(r), lapply(r, class), r) }, error = function(e) paste(class(e)[1], conditionMessage(e))))
