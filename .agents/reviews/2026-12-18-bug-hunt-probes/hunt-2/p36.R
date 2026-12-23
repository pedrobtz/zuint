source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
df <- data.frame(i = 1:9)
df$a <- int64(c("-9223372036854775807", "9223372036854775807", NA, "0", "-1", "1", "2", "3", "4"))
df$b <- uint64(c("18446744073709551614", NA, "0", "1", "2", "3", "4", "5", "9223372036854775808"))
df$c <- int128(c("-170141183460469231731687303715884105727", "170141183460469231731687303715884105727", "0", NA, "1", "2", "3", "4", "5"))
df$d <- uint128(c("340282366920938463463374607431768211454", "0", "1", "2", NA, "3", "4", "5", "170141183460469231731687303715884105728"))
for (fmt in c("stream", "file")) {
  bytes <- zuarrow::arrow_write(df, NULL, format = fmt)
  cat(fmt, "eager:", identical(as.data.frame(zuarrow::arrow_read(bytes)), df), "\n")
  lz <- zuarrow::arrow_read(bytes, lazy = TRUE); cat(fmt, "lazy class:", class(lz)[1], "identical:", identical(as.data.frame(lz), df), "\n")
  cat(fmt, "columns:", identical(as.data.frame(zuarrow::arrow_read(bytes, columns = c("d", "a"))), df[c("d", "a")]), "\n")
  r <- Q(zuarrow::arrow_read(bytes, to = list(a = int128(), b = int128(), c = uint128(), d = int128()), lossy = "warn"))
  cat(fmt, "to: warnings", length(r$warnings), "\n"); for (w in r$warnings) cat("    ", conditionMessage(w), "\n"); print(as.data.frame(r$value)[c(1, 2, 9), ])
}
# file path on disk
f <- tempfile(fileext = ".arrow"); zuarrow::arrow_write(df, f); cat("disk:", identical(as.data.frame(zuarrow::arrow_read(f)), df), "\n")
# arrow reads what zuint wrote; zuint reads what arrow wrote, chunked
tab <- arrow::read_ipc_stream(zuarrow::arrow_write(df, NULL, format = "stream"), as_data_frame = FALSE)
tab2 <- arrow::concat_tables(tab, tab$Slice(3, 5), tab$Slice(8, 1), tab$Slice(0, 0))
raw2 <- arrow::write_to_raw(tab2, "stream")
exp <- rbind(df, df[4:8, ], df[9, ]); rownames(exp) <- NULL
cat("arrow chunked back:", identical(as.data.frame(zuarrow::arrow_read(raw2)), exp), "\n")
# arrow-sliced arrays through the C data interface (offset != 0): via nanoarrow stream of the table
st <- nanoarrow::as_nanoarrow_array_stream(tab2)
cat("arrow C stream back:", identical(as.data.frame(zuarrow::arrow_to_r(st)), exp), "\n")
st <- nanoarrow::as_nanoarrow_array_stream(tab$Slice(1, 7))
e2 <- df[2:8, ]; rownames(e2) <- NULL
cat("arrow sliced C stream back:", identical(as.data.frame(zuarrow::arrow_to_r(st)), e2), "\n")
# arrow compute on the storage: sum of int64/uint64 as arrow sees them
cat("arrow sees a:", identical(as.character(tab$a$cast(arrow::string())$as_vector()), as.character(df$a)), " b:", identical(tab$b$cast(arrow::string())$as_vector(), as.character(df$b)), "\n")
# arrow_stream / arrow_next
st <- zuarrow::arrow_stream(df); b1 <- zuarrow::arrow_next(st); T(class(b1)); cat("next:", identical(as.data.frame(zuarrow::arrow_to_r(b1)), df), "\n"); T(zuarrow::arrow_next(st))
# arrow_equal / arrow_validate
T(zuarrow::arrow_equal(zuarrow::arrow_array(df$c), zuarrow::arrow_array(df$c)))
T(zuarrow::arrow_equal(zuarrow::arrow_array(df$c), zuarrow::arrow_array(df$d)))
T(zuarrow::arrow_validate(zuarrow::arrow_array(df$d)))
T(zuarrow::arrow_validate(zuarrow::arrow_array(df$a)))
# C. dims, names, attributes on export
m <- int64(1:6); dim(m) <- c(2L, 3L)
T(tryCatch(zuarrow::arrow_to_r(zuarrow::arrow_array(m)), error = function(e) paste(class(e)[1], conditionMessage(e))))
n <- uint64(1:3); names(n) <- c("a", "b", "c"); attr(n, "foo") <- "bar"
T(attributes(zuarrow::arrow_to_r(zuarrow::arrow_array(n))))
# to = prototype with values / NA
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$a[4:6]), to = int128(c("7", NA))))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$a[4:6]), to = NA_uint64_))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$a[4:6]), to = bit64::integer64()))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$c[5:6]), to = double()))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$c[1:2]), to = character()))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$d[1:2]), to = character()))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$b[1:3]), to = character()))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$b[1:3]), to = double(), lossy = "warn"))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$c[1:3]), to = double(), lossy = "warn"))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$b[1:3]), to = integer(), lossy = "warn"))
T(zuarrow::arrow_to_r(zuarrow::arrow_array(df$b[1:3]), to = decimal128(character(), 10L, 0L)))
