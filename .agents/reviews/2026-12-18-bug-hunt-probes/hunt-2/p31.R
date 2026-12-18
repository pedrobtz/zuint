source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
ext <- function(storage, name, json = NULL) nanoarrow::nanoarrow_schema_modify(storage, list(metadata = c(list("ARROW:extension:name" = name), if (!is.null(json)) list("ARROW:extension:metadata" = json))))
arr <- function(sch, strs, w, valid = NULL) mk(sch, length(strs), unlist(lapply(strs, function(s) le_bytes(gmp::as.bigz(s), w))), if (!is.null(valid)) bitmap(valid))
I64MIN <- "-9223372036854775808"; U64MAX <- "18446744073709551615"
# I. zuint's decimal128 class on export: does a `from` handler take it as int128?
d <- decimal128(c("1.50", "-2.25", NA), 10L, 2L)
P(class(d))
P(tryCatch({ a <- zuarrow::arrow_array(d); s <- nanoarrow::infer_nanoarrow_schema(a); list(s$format, s$metadata) }, error = function(e) paste(class(e)[1], conditionMessage(e))))
P(tryCatch(zuarrow::arrow_to_r(zuarrow::arrow_array(d)), error = function(e) paste(class(e)[1], conditionMessage(e))))
df <- data.frame(i = 1:3); df$d <- d
P(tryCatch({ a <- zuarrow::arrow_array(df); s <- nanoarrow::infer_nanoarrow_schema(a); s$children$d$format }, error = function(e) paste(class(e)[1], conditionMessage(e))))
P(tryCatch(zuarrow::arrow_to_r(zuarrow::arrow_array(df)), error = function(e) paste(class(e)[1], conditionMessage(e))))
# bit64 integer64 (not zuint) on export and back
b <- bit64::as.integer64(c("9007199254740993", NA))
P(class(zuarrow::arrow_to_r(zuarrow::arrow_array(b)))); P(zuarrow::arrow_to_r(zuarrow::arrow_array(b)))
# D. other opaque types
o1 <- arr(ext(nanoarrow::na_fixed_size_binary(16L), "arrow.opaque", '{"type_name":"hugeint","vendor_name":"Other"}'), c("1", "2"), 16L)
P(zuarrow::arrow_to_r(o1)); P(zuarrow::arrow_to_r(o1, to = int128())); P(zuarrow::arrow_to_r(o1, lossy = "allow", to = int128()))
o2 <- arr(ext(nanoarrow::na_int64(), "arrow.opaque", '{"type_name":"mytype","vendor_name":"Other"}'), c("1", I64MIN), 8L)
P(zuarrow::arrow_to_r(o2, lossy = "warn")); P(zuarrow::arrow_to_r(o2, to = int128()))
o3 <- arr(ext(nanoarrow::na_int64(), "arrow.opaque", 'not json'), c("1", "5"), 8L)
P(zuarrow::arrow_to_r(o3))
o4 <- arr(ext(nanoarrow::na_decimal128(38L, 0L), "arrow.opaque", '{"type_name":"money","vendor_name":"Other"}'), c("1", "5"), 16L)
P(zuarrow::arrow_to_r(o4, to = int128())); P(zuarrow::arrow_to_r(o4, to = int128(), lossy = "allow")); P(zuarrow::arrow_to_r(o4, to = int128(), lossy = "character"))
o5 <- arr(ext(nanoarrow::na_decimal128(38L, 2L), "arrow.opaque", '{"type_name":"uhugeint","vendor_name":"DuckDB"}'), c("1", "340282366920938463463374607431768211454"), 16L)
P(zuarrow::arrow_to_r(o5)); P(zuarrow::arrow_to_r(o5, to = int128(), lossy = "warn"))
o6 <- arr(ext(nanoarrow::na_int32(), "arrow.opaque", '{"type_name":"hugeint","vendor_name":"DuckDB"}'), c("1", "-2147483648"), 4L)
P(zuarrow::arrow_to_r(o6)); P(zuarrow::arrow_to_r(o6, to = uint64(), lossy = "warn"))
# uuid
uu <- arr(ext(nanoarrow::na_fixed_size_binary(16L), "arrow.uuid"), c("1", "2"), 16L)
P(class(zuarrow::arrow_to_r(uu))); P(tryCatch(zuarrow::arrow_to_r(uu, to = int128()), error = function(e) paste(class(e)[1], conditionMessage(e))))
plain <- arr(nanoarrow::na_fixed_size_binary(16L), c("1", "2"), 16L)
P(tryCatch(zuarrow::arrow_to_r(plain, to = uint128()), error = function(e) paste(class(e)[1], conditionMessage(e))))
# E. a column whose extension name is zuint's own key
e1 <- arr(ext(nanoarrow::na_int64(), "zuint.uint128"), c("1", "-5", I64MIN), 8L)
P(zuarrow::arrow_to_r(e1, lossy = "warn")); P(zuarrow::arrow_to_r(e1))
e2 <- arr(ext(nanoarrow::na_fixed_size_binary(16L), "zuint.int128"), c("1", "-5"), 16L)
P(tryCatch(zuarrow::arrow_to_r(e2), error = function(e) paste(class(e)[1], conditionMessage(e))))
e3 <- arr(ext(nanoarrow::na_decimal128(38L, 0L), "zuint.uint128"), c("1", "-5"), 16L)
P(tryCatch(zuarrow::arrow_to_r(e3, lossy = "warn"), error = function(e) paste(class(e)[1], conditionMessage(e))))
e4 <- nanoarrow::as_nanoarrow_array(c("12", "x"), schema = ext(nanoarrow::na_string(), "zuint.int128"))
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
