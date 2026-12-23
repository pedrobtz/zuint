source(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "pre.R"))
T <- function(expr) { e <- substitute(expr); cat(">> ", paste(deparse(e, width.cutoff = 200L), collapse = " "), "\n", sep = ""); r <- Q(eval(e, parent.frame())); if (!is.null(r$error)) cat("   ERROR<", class(r$error)[1], "> ", conditionMessage(r$error), "\n", sep = ""); for (w in r$warnings) cat("   WARN<", class(w)[1], "> ", conditionMessage(w), "\n", sep = ""); if (is.null(r$error)) { print(r$value) }; invisible(r$value) }
con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
T(DBI::dbExecute(con, "SET arrow_output_version = '1.5'"))
q <- "SELECT CAST('900719925474099301' AS DECIMAL(18,0)) AS x UNION ALL SELECT 1"
T(nanoarrow::infer_nanoarrow_schema(DBI::dbGetQueryArrow(con, q))$children$x$format)
for (l in c("error", "warn", "character", "allow")) { cat(l, "\n"); T(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, q), to = list(x = int64()), lossy = l)$x) }
q2 <- "SELECT CAST('123456789012345678901234567890' AS DECIMAL(38,0)) AS x UNION ALL SELECT 1"
T(nanoarrow::infer_nanoarrow_schema(DBI::dbGetQueryArrow(con, q2))$children$x$format)
T(zuarrow::arrow_to_r(DBI::dbGetQueryArrow(con, q2), to = list(x = int128()), lossy = "allow")$x)
DBI::dbDisconnect(con, shutdown = TRUE)
# nested export bytes: list(int64) children
a <- zuarrow::arrow_array(list(int64(c("9007199254740993", NA)), int64("-9223372036854775807")))
ch <- nanoarrow:::nanoarrow_array_proxy_safe(a)$children[[1]]
T(list(ch$length, ch$null_count, vapply(split(as.raw(ch$buffers[[2]]), rep(1:3, each = 8)), function(b) as.character(from_le(b, TRUE)), ""), as.raw(ch$buffers[[1]])))
T(zuarrow::arrow_to_r(a, lossy = "character"))
# large string / string view / large binary under a prototype
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c("18446744073709551614", "x", NA), schema = nanoarrow::na_large_string()), to = uint64(), lossy = "warn"))
T(zuarrow::arrow_to_r(nanoarrow::as_nanoarrow_array(c("18446744073709551614", "x", NA), schema = nanoarrow::na_string_view()), to = uint64(), lossy = "warn"))
# dictionary<int8 values> and dictionary<uint32 values>: decoded, then the exact small-int kernel
d <- nanoarrow::nanoarrow_array_modify(nanoarrow::nanoarrow_array_init(nanoarrow::na_dictionary(nanoarrow::na_int32(), nanoarrow::na_int8())), list(length = 3, null_count = 0, buffers = list(NULL, as.raw(c(1, 0, 1))), dictionary = mk(nanoarrow::na_int32(), 2, c(le_bytes("-2147483648", 4), le_bytes(7, 4)))))
T(zuarrow::arrow_to_r(d, to = int64())); T(zuarrow::arrow_to_r(d, to = uint64(), lossy = "warn"))
