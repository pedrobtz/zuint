source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
df <- data.frame(i = 1:9)
df$a <- int64(c("-9223372036854775807", "9223372036854775807", NA, "0", "-1", "1", "2", "3", "4"))
df$b <- uint64(c("18446744073709551614", NA, "0", "1", "2", "3", "4", "5", "9223372036854775808"))
df$c <- int128(c("-170141183460469231731687303715884105727", "170141183460469231731687303715884105727", "0", NA, "1", "2", "3", "4", "5"))
df$d <- uint128(c("340282366920938463463374607431768211454", "0", "1", "2", NA, "3", "4", "5", "170141183460469231731687303715884105728"))
st <- zuarrow::arrow_stream(df); b1 <- zuarrow::arrow_next(st); cat("next:", identical(b1, df), "
"); T(zuarrow::arrow_next(st))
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
