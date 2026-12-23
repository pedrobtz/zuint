source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
# EMIT: export each type, read the structs back with nanoarrow, compare bytes with gmp
lim <- list(
  int64 = c("-9223372036854775807", "9223372036854775807", "0", "-1", "1", "2147483648", "-2147483648"),
  uint64 = c("0", "18446744073709551614", "9223372036854775808", "1", "9223372036854775807"),
  int128 = c("-170141183460469231731687303715884105727", "170141183460469231731687303715884105727", "0", "-1", "-9223372036854775808", "18446744073709551615", "18446744073709551616", "-18446744073709551616"),
  uint128 = c("0", "340282366920938463463374607431768211454", "170141183460469231731687303715884105728", "18446744073709551615", "18446744073709551616", "1")
)
ctor <- list(int64 = int64, uint64 = uint64, int128 = int128, uint128 = uint128)
fails <- 0L
chk <- function(ok, ...) if (!isTRUE(ok)) { fails <<- fails + 1L; cat("FAIL:", ..., "\n") }
for (ty in names(lim)) {
  w <- if (grepl("128", ty)) 16L else 8L
  for (n in c(0L, 1L, 2L, 7L, 8L, 9L, 15L, 16L, 17L, 63L, 64L, 65L)) for (pat in c("none", "all", "first", "last", "alt", "one-mid")) {
    vals <- rep_len(lim[[ty]], n)
    na <- switch(pat, none = rep(FALSE, n), all = rep(TRUE, n), first = seq_len(n) == 1L, last = seq_len(n) == n, alt = seq_len(n) %% 2L == 0L, `one-mid` = seq_len(n) == (n %/% 2L + 1L))
    vals[na] <- NA
    x <- ctor[[ty]](vals)
    stopifnot(identical(is.na(x), na))
    a <- zuarrow::arrow_array(x)
    sch <- nanoarrow::infer_nanoarrow_schema(a)
    px <- nanoarrow:::nanoarrow_array_proxy_safe(a)
    chk(identical(sch$format, if (w == 16L) "w:16" else if (ty == "int64") "l" else "L"), ty, n, pat, "format", sch$format)
    chk(px$length == n && px$offset == 0 && px$null_count == sum(na), ty, n, pat, "len/null", px$length, px$null_count)
    chk(length(px$children) == 0 && is.null(px$dictionary), ty, n, pat, "children")
    chk(length(px$buffers) == 2, ty, n, pat, "nbuf")
    dat <- as.raw(px$buffers[[2]])
    val <- as.raw(px$buffers[[1]])
    # nanoarrow does not know the buffer sizes from our struct? count bytes it reports
    exp <- unlist(lapply(seq_len(n), function(i) if (na[i]) raw(w) else le_bytes(gmp::as.bigz(vals[i]), w)))
    if (is.null(exp)) exp <- raw(0)
    chk(length(dat) >= n * w && identical(dat[seq_len(n * w)], exp), ty, n, pat, "data bytes", length(dat))
    if (any(na)) chk(identical(val[seq_len((n + 7) %/% 8)], bitmap(!na)), ty, n, pat, "validity", paste(val, collapse = " "))
    else chk(length(val) == 0, ty, n, pat, "validity present without nulls", length(val))
    # metadata
    md <- sch$metadata
    if (w == 16L) {
      chk(identical(names(md), c("ARROW:extension:name", "ARROW:extension:metadata")), ty, "md names")
      chk(identical(md[[1]], "arrow.opaque"), ty, "ext name")
      chk(identical(md[[2]], sprintf('{"type_name":"%s","vendor_name":"DuckDB"}', if (ty == "int128") "hugeint" else "uhugeint")), ty, "ext md", md[[2]])
    } else chk(length(md) == 0, ty, "md on 64")
    chk(identical(sch$name, ""), ty, "name", sch$name)
    chk(sch$flags == 2L, ty, "flags", sch$flags)
    # round trip through zuarrow
    back <- zuarrow::arrow_to_r(a)
    chk(identical(back, x), ty, n, pat, "roundtrip")
  }
}
cat("emit matrix fails:", fails, "\n")
x <- int128(c("1", NA, "-5")); names(x) <- c("a", "b", "c")
P(zuarrow::arrow_to_r(zuarrow::arrow_array(x)))
P(attributes(zuarrow::arrow_to_r(zuarrow::arrow_array(x))))
P(zuarrow::arrow_to_r(zuarrow::arrow_array(data.frame(i = 1:3, x = unname(x)))))
P(str(nanoarrow::infer_nanoarrow_schema(zuarrow::arrow_array(data.frame(i = 1:3, x = unname(x))))$children$x))
