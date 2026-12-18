source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
ext <- function(storage, type) nanoarrow::nanoarrow_schema_modify(storage, list(metadata = list("ARROW:extension:name" = "arrow.opaque", "ARROW:extension:metadata" = sprintf('{"type_name":"%s","vendor_name":"DuckDB"}', type))))
arr <- function(sch, strs, w, valid = NULL) mk(sch, length(strs), unlist(lapply(strs, function(s) le_bytes(gmp::as.bigz(s), w))), if (!is.null(valid)) bitmap(valid))
show <- function(label, expr) {
  r <- Q(expr)
  cat("--", label, "\n")
  if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = "")
  for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = "")
  if (is.null(r$error)) cat("   VALUE<", paste(class(r$value), collapse = "/"), "> ", paste(format(r$value), collapse = " "), "\n", sep = "")
  invisible(r)
}
I64MIN <- "-9223372036854775808"; U64MAX <- "18446744073709551615"
st <- nanoarrow::as_nanoarrow_array(data.frame(col = c(1, 2)), schema = nanoarrow::na_struct(list(col = nanoarrow::na_int64())))
r <- show("struct col", zuarrow::arrow_to_r(st)); str(r$value)
# multi-batch stream
s1 <- arr(nanoarrow::na_int64(), c("1", I64MIN), 8L); s2 <- arr(nanoarrow::na_int64(), c("2", "3"), 8L); s3 <- arr(nanoarrow::na_int64(), c(I64MIN, I64MIN, I64MIN), 8L)
show("stream 3 batches warn", zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(s1, s2, s3)), lossy = "warn"))
show("stream 3 batches to=uint64 warn", zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(arr(nanoarrow::na_int64(), c("1", I64MIN), 8L), arr(nanoarrow::na_int64(), c("-2", "3"), 8L), arr(nanoarrow::na_int64(), c(I64MIN, "-7", "7"), 8L))), to = uint64(), lossy = "warn"))
show("stream 0 batches", zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_int64())))
show("stream 0 batches to=uint128", zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = nanoarrow::na_int64()), to = uint128()))
show("stream 0 batches uhugeint", zuarrow::arrow_to_r(nanoarrow::basic_array_stream(list(), schema = ext(nanoarrow::na_fixed_size_binary(16L), "uhugeint"))))
# struct with sentinel: column name
sa <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_struct(list(a = nanoarrow::na_int32(), big = nanoarrow::na_uint64()))),
  list(length = 2, null_count = 0, children = list(a = nanoarrow::as_nanoarrow_array(1:2), big = arr(nanoarrow::na_uint64(), c("1", U64MAX), 8L))))
show("struct sentinel error", zuarrow::arrow_to_r(sa))
r <- Q(zuarrow::arrow_to_r(sa)); str(unclass(r$error)[-1])
r <- Q(zuarrow::arrow_to_r(sa, lossy = "warn")); str(lapply(r$warnings, unclass)); print(r$value)
# other formats under prototypes
tp <- function(label, x, schema = NULL, protos = list(int64 = int64(), uint64 = uint64(), int128 = int128(), uint128 = uint128()), lossy = "warn") {
  a <- if (inherits(x, "nanoarrow_array")) x else if (is.null(schema)) nanoarrow::as_nanoarrow_array(x) else nanoarrow::as_nanoarrow_array(x, schema = schema)
  for (p in names(protos)) show(paste(label, "to =", p, lossy), zuarrow::arrow_to_r(a, to = protos[[p]], lossy = lossy))
}
tp("int32 min", arr(nanoarrow::na_int32(), c("-2147483648", "2147483647", "-1"), 4L), protos = list(int64 = int64(), uint64 = uint64(), int128 = int128(), uint128 = uint128()))
tp("uint32", arr(nanoarrow::na_uint32(), c("4294967295", "2147483648", "0"), 4L))
tp("int8", arr(nanoarrow::na_int8(), c("-128", "127", "-1"), 1L))
tp("uint8", arr(nanoarrow::na_uint8(), c("255", "128", "0"), 1L), protos = list(int64 = int64()))
tp("int16", arr(nanoarrow::na_int16(), c("-32768", "32767", "-1"), 2L), protos = list(uint128 = uint128()))
tp("uint16", arr(nanoarrow::na_uint16(), c("65535", "32768", "0"), 2L), protos = list(int64 = int64()))
tp("dec(38,2)", arr(nanoarrow::na_decimal128(38L, 2L), c("150", "100", "-250", "1234567890123456789012345678901234500"), 16L))
tp("dec(10,-2)", arr(nanoarrow::na_decimal128(10L, -2L), c("15", "-1"), 16L))
tp("dec256(76,0)", arr(nanoarrow::na_decimal256(76L, 0L), c("1", "-1", "1000000000000000000000000000001", "340282366920938463463374607431768211456"), 32L))
tp("dec256(38,0)", arr(nanoarrow::na_decimal256(38L, 0L), c("1", "-1", "9007199254740993"), 32L))
tp("dec64(18,0)", arr(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(18L, 0L), list(format = "d:18,0,64")), c("1", "-1", "900719925474099301"), 8L))
tp("dec32(9,0)", arr(nanoarrow::nanoarrow_schema_modify(nanoarrow::na_decimal128(9L, 0L), list(format = "d:9,0,32")), c("1", "-1", "999999999"), 4L))
tp("halffloat/float", nanoarrow::as_nanoarrow_array(c(1.5, 16777217, 3), schema = nanoarrow::na_float()))
tp("time64", arr(nanoarrow::na_time64("us"), c("1", I64MIN), 8L), protos = list(int64 = int64(), int128 = int128()))
tp("timestamp", arr(nanoarrow::na_timestamp("us"), c("1", I64MIN, "-5"), 8L), protos = list(int64 = int64(), int128 = int128()))
tp("duration", arr(nanoarrow::na_duration("ns"), c("1", "9007199254740993", "-5"), 8L), protos = list(int64 = int64(), int128 = int128()))
